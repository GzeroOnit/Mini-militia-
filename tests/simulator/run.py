"""Exercise a real Godot editor through a disposable, marker-gated EditorPlugin."""
import argparse
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

HERE = Path(__file__).resolve().parent
MODES = ("main", "current", "custom")


def sim(*args, timeout=90, strict=True):
    cmd = ["xcrun", "simctl", *map(str, args)]
    call = subprocess.run(cmd, capture_output=True, timeout=timeout, text=True)
    if strict and call.returncode:
        raise RuntimeError(f"simctl {args[0]} failed: {call.stderr} {call.stdout}")
    if call.stderr:
        print(call.stderr, file=sys.stderr)
    return call.stdout


def prepare(folder, ipad):
    target = folder / ("Probe-" + uuid.uuid4().hex[:10])
    shutil.copytree(HERE / "Probe", target, ignore=shutil.ignore_patterns(".godot", ".checks"))
    out = target / ".checks"
    out.mkdir()
    (out / "enabled").touch()
    if ipad:
        (out / "host").touch()
    return target


def evidence(project, out):
    data = project / ".checks"
    for p in data.glob("*.json"):
        shutil.copyfile(p, out / p.name)
    scene = project / "Playground.tscn"
    if scene.is_file():
        shutil.copyfile(scene, out / scene.name)


def verify(project, out, ipad):
    data = project / ".checks"
    summary = json.loads((data / "complete.json").read_text())
    if not summary["version"].startswith("4.7.2-"):
        raise RuntimeError("Expected the Godot 4.7.2 editor")
    startup = json.loads((out / "manager.json").read_text())
    if "[Startup] Project Manager" not in startup or "[Startup] Main::Start" not in startup:
        raise RuntimeError("Godot did not finish constructing the Project Manager")
    summary["checks"]["manager_started"] = True
    expected = {"create_level", "open_level", "save_sprite", "close_level", "reopen_level",
                "saved_texture", "save_project"}
    for mode in MODES:
        expected.update(key + "_" + mode for key in ("running", "physics", "stopped", "preserved"))
        if ipad:
            expected.add("isolated_tree_" + mode)
            expected.add("freed_tree_" + mode)
    if ipad:
        if summary["os"] != "iOS":
            raise RuntimeError("Expected iOS in the game report")
        expected.update({"capture_editor", "capture_play", "capture_stopped"})
    failed = sorted(k for k in expected if summary["checks"].get(k) is not True)
    if failed:
        raise RuntimeError(f"Missing or failed editor checks: {failed}")
    if "Sprite2D" not in (project / "Playground.tscn").read_text():
        raise RuntimeError("The saved scene must contain a Sprite2D")
    for mode in MODES:
        info = json.loads((data / (mode + ".json")).read_text())
        if not info["floor"] or info["editor_hint"] or info["distance"] < 80:
            raise RuntimeError(f"Game physics failed during {mode}")
        if (info["pid"] == summary["editor_pid"]) != ipad:
            raise RuntimeError(f"Unexpected game process during {mode}")
    summary["target"] = "iPad Simulator" if ipad else "Desktop headless"
    (out / "summary.json").write_text(json.dumps(summary, indent=2))
    print(f"{summary['target']}: {len(summary['checks'])} checks passed", flush=True)


def desktop(exe, out):
    # Isolate HOME, the editor cache and the generated project from user files.
    with tempfile.TemporaryDirectory() as tmp:
        project = prepare(Path(tmp), False)
        env = dict(os.environ, HOME=tmp, XDG_DATA_HOME=tmp + "/data",
                   XDG_CONFIG_HOME=tmp + "/config", XDG_CACHE_HOME=tmp + "/cache")
        try:
            with (out / "manager.log").open("w") as log:
                subprocess.run([exe, "--headless", "--project-manager", "--benchmark-file",
                                out / "manager.json", "--quit-after", "3"], env=env, cwd=tmp,
                               stdout=log, stderr=subprocess.STDOUT, timeout=45, check=True)
            with (out / "desktop.log").open("w") as log:
                subprocess.run([exe, "--headless", "--editor", "--path", project],
                               env=env, cwd=tmp,
                               stdout=log, stderr=subprocess.STDOUT, timeout=95, check=True)
            verify(project, out, False)
        finally:
            evidence(project, out)


def simulator(app, out):
    bundle = plistlib.loads((app / "Info.plist").read_bytes())["CFBundleIdentifier"]
    types = json.loads(sim("list", "devicetypes", "-j"))["devicetypes"]
    model = next((item for item in types if item["name"] == "iPad (10th generation)"), None)
    if model is None:
        raise RuntimeError("Missing iPad (10th generation) device type")
    runtimes = json.loads(sim("list", "runtimes", "-j"))["runtimes"]
    ios = sorted((r for r in runtimes if r.get("isAvailable") and ".iOS-" in r["identifier"]),
                 key=lambda r: tuple(map(int, r["version"].split("."))), reverse=True)
    if not ios:
        raise RuntimeError("No iOS Simulator runtime installed")
    device = str(uuid.UUID(sim("create", "Harbor Test", model["identifier"], ios[0]["identifier"]).strip())).upper()
    print(model["name"], ios[0]["name"], device, flush=True)
    docs = project = None
    limit = time.monotonic() + 1300

    def screenshot(name):
        image = out / (name + ".png")
        sim("io", device, "screenshot", image, timeout=110)
        if not image.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
            raise RuntimeError("Invalid simulator image")
        print("Captured", name, flush=True)

    def launch(name, *args):
        result = sim("launch", device, bundle, "--log-file", docs / (name + ".log"), *args)
        print(result, flush=True)
        if bundle + ":" not in result:
            raise RuntimeError(f"Failed to launch {bundle}")

    def exercise():
        nonlocal project
        marker = docs / "manager.json"
        launch("manager", "--project-manager", "--benchmark-file", marker)
        # Main::start writes this after attaching the ProjectManager node.
        # A new process or an engine banner alone would be insufficient.
        end = time.monotonic() + 70
        while time.monotonic() < end:
            if marker.is_file() and "[Startup] Project Manager" in marker.read_text():
                break
            time.sleep(1)
        else:
            raise RuntimeError("Missing project manager startup marker")
        time.sleep(6)
        if not any(line.split()[0].isdigit() and bundle in line
                   for line in sim("spawn", device, "launchctl", "list").splitlines() if line.strip()):
            raise RuntimeError("Project manager exited before capture")
        shutil.copyfile(marker, out / "manager.json")
        screenshot("manager")
        sim("terminate", device, bundle)
        project = prepare(docs, True)
        checks = project / ".checks"
        launch("editor", "--editor", "--path", project)
        while time.monotonic() < limit:
            failed = checks / "failed.json"
            if failed.is_file() and failed.stat().st_size:
                raise RuntimeError("Editor assertion failed: " + failed.read_text())
            for stage in ("editor", "play", "stopped"):
                ack = checks / (stage + ".ack")
                if (checks / (stage + ".ready")).exists() and not ack.exists():
                    time.sleep(1)
                    screenshot(stage)
                    ack.touch()
            if (checks / "complete.json").exists():
                time.sleep(0.5)
                verify(project, out, True)
                return
            time.sleep(1)
        raise TimeoutError("Editor probe timed out")
    def collect():
        if not (out / "summary.json").exists():
            try:
                screenshot("failure")
            except Exception as exc:
                print(exc, file=sys.stderr)
        if docs:
            for log in docs.glob("*.log"):
                shutil.copyfile(log, out / log.name)
                if not (out / "summary.json").exists():
                    print(log.read_text(errors="replace")[-3500:], flush=True)
        if project:
            evidence(project, out)

    try:
        sim("boot", device)
        sim("bootstatus", device, "-b", timeout=360)
        sim("install", device, app, timeout=240)
        container = Path(sim("get_app_container", device, bundle, "data").strip())
        if not container.is_absolute() or not container.is_dir():
            raise RuntimeError("Missing application data container")
        docs = container / "Documents"
        docs.mkdir(exist_ok=True)
        exercise()
    finally:
        try:
            collect()
        finally:
            for step in ("shutdown", "delete"):
                try:
                    sim(step, device, strict=False, timeout=60)
                except subprocess.TimeoutExpired:
                    print(f"::warning::Simulator {step} timeout", flush=True)


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("application", type=Path, help="Simulator .app or desktop Godot binary")
    args.add_argument("results", type=Path)
    args.add_argument("--desktop", action="store_true")
    options = args.parse_args()
    destination = options.results.resolve()
    destination.mkdir(parents=True, exist_ok=True)
    if any(destination.iterdir()):
        raise SystemExit("Specify an empty results folder for this run")
    try:
        (desktop if options.desktop else simulator)(options.application.resolve(), destination)
    except Exception as error:
        print("::error::" + str(error).replace("%", "%25").replace("\n", "%0A")[:950])
        raise
