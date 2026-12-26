"""Build a trusted standard Godot project on x86-64 Linux, in a temporary copy."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

RELEASE = "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable"
EDITOR = "Godot_v4.7.2-stable_linux.x86_64.zip"
TEMPLATES = "Godot_v4.7.2-stable_export_templates.tpz"
# Pinned from the official 4.7.2-stable SHA512-SUMS.txt.
DIGEST = {
    EDITOR: "9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65",
    TEMPLATES: "ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079",
}
FILES = {
    "pck": "Game.pck", "web": "index.html", "windows": "Game.exe",
    "linux": "Game.x86_64", "android": "Game-debug.apk",
}
RUNTIMES = {
    "web": "web_nothreads_release.zip", "windows": "windows_release_x86_64.exe",
    "linux": "linux_release.x86_64", "android": "android_debug.apk",
}


def download(folder, name):
    folder.mkdir(exist_ok=True, parents=True)
    path = folder / name
    if not path.exists():
        partial = folder / (name + ".part")
        subprocess.run(["curl", "--proto", "=https", "--proto-redir", "=https", "-fsSL",
                        "--retry", "3", "--max-time", "600", "-o", partial,
                        f"{RELEASE}/{name}"], check=True)
    else:
        partial = path
    with partial.open("rb") as f:
        if hashlib.file_digest(f, "sha512").hexdigest() != DIGEST[name]:
            raise ValueError(f"SHA-512 mismatch for {partial}")
    if partial != path:
        partial.rename(path)
    return path


def install(root, cache, targets):
    with ZipFile(download(cache, EDITOR)) as z:
        binary = Path(z.extract(EDITOR[:-4], root))
        binary.chmod(0o755)
    if any(t in RUNTIMES for t in targets):
        with ZipFile(download(cache, TEMPLATES)) as z:
            if z.read("templates/version.txt").strip() != b"4.7.2.stable":
                raise ValueError("Unexpected export template version")
            templates = root / "data/godot/export_templates/4.7.2.stable"
            templates.mkdir(parents=True)
            for target in targets:
                if target in RUNTIMES:
                    name = RUNTIMES[target]
                    with z.open("templates/" + name) as src, (templates / name).open("wb") as dst:
                        shutil.copyfileobj(src, dst)
    return binary


def debug_key(env, root):
    java = Path(env["JAVA_HOME"]) / "bin"
    key = root / "debug.keystore"
    # The key is disposable and only usable for this run's debug package.
    env.update(GODOT_ANDROID_KEYSTORE_DEBUG_PATH=str(key),
               GODOT_ANDROID_KEYSTORE_DEBUG_USER="androiddebugkey",
               GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="android")
    subprocess.run([java / "keytool", "-genkeypair", "-alias", "androiddebugkey",
                    "-keystore", key, "-storepass", "android", "-keypass", "android",
                    "-dname", "CN=Android Debug,O=Android,C=US", "-keyalg", "RSA",
                    "-keysize", "2048", "-validity", "365"], check=True, env=env)


def check_output(target, path, env):
    def verify(name, expected):
        with (path.parent / name).open("rb") as f:
            if f.read(len(expected)) != expected:
                raise ValueError(f"Unexpected output format for {name}")

    if target in ("linux", "windows", "pck"):
        verify("Game.pck", b"GDPC")
    if target == "linux":
        verify(path.name, b"\x7fELF")
        path.chmod(0o755)
    elif target == "windows":
        verify(path.name, b"MZ")
    elif target == "web":
        verify("index.pck", b"GDPC")
        verify("index.wasm", b"\0asm")
        if not path.stat().st_size or not path.with_suffix(".js").stat().st_size:
            raise ValueError("Empty Web export")
    elif target == "android":
        signer = Path(env["ANDROID_HOME"]) / "build-tools/36.1.0/apksigner"
        subprocess.run([signer, "verify", "--verbose", path], check=True, env=env)
        with ZipFile(path) as apk:
            if not any(name.startswith("lib/arm64-v8a/") for name in apk.namelist()):
                raise ValueError("Missing arm64 Android libraries")


def export(root, binary, source, targets, output):
    project = root / "project"
    shutil.copytree(source, project, ignore=shutil.ignore_patterns(".git", ".godot", ".github"))
    shutil.copyfile(Path(__file__).with_name("presets.cfg"), project / "export_presets.cfg")
    if "android" in targets or "web" in targets:
        # Only adjust texture imports in this disposable build tree.
        with (project / "project.godot").open("a") as settings:
            settings.write("\n[rendering]\ntextures/vram_compression/import_etc2_astc=true\n")
    env = dict(os.environ, HOME=str(root), XDG_CONFIG_HOME=str(root / "config"),
               XDG_DATA_HOME=str(root / "data"), XDG_CACHE_HOME=str(root / "cache"))
    if "android" in targets:
        debug_key(env, root)

    def godot(*args):
        result = subprocess.run([binary, "--headless", "--path", project, *args],
                                cwd=project, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, timeout=900)
        print(result.stdout, flush=True)
        result.check_returncode()
        if "ERROR:" in result.stdout:
            raise RuntimeError("Godot reported an error, inspect the log")

    godot("--import")
    output.mkdir(parents=True, exist_ok=True)
    for target in targets:
        path = root / "build" / target / FILES[target]
        path.parent.mkdir(parents=True)
        flag = {"pck": "--export-pack", "android": "--export-debug"}.get(target, "--export-release")
        godot(flag, "linux" if target == "pck" else target, path)
        check_output(target, path, env)
        with ZipFile(output / f"{target}.zip", "x", ZIP_DEFLATED) as z:
            for item in sorted(path.parent.rglob("*")):
                if item.is_file():
                    z.write(item, item.relative_to(path.parent))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("target", choices=[*FILES, "all"])
    parser.add_argument("output", type=Path)
    parser.add_argument("--cache", type=Path, help="Reuse verified official archives")
    args = parser.parse_args()
    source = args.project.resolve()
    if not (source / "project.godot").is_file():
        parser.error("Pass the directory containing project.godot")
    if any(path and path.resolve().is_relative_to(source) for path in (args.output, args.cache)):
        parser.error("Keep the output and archive cache outside the game project")
    if os.getenv("GITHUB_WORKSPACE") and not source.is_relative_to(Path(os.environ["GITHUB_WORKSPACE"]).resolve()):
        parser.error("The game must be in this checkout")
    selected = list(FILES) if args.target == "all" else [args.target]
    with tempfile.TemporaryDirectory(prefix="game-export-") as work:
        root = Path(work)
        exe = install(root, args.cache or root, selected)
        export(root, exe, source, selected, args.output)
