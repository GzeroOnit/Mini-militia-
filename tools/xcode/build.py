"""Run Harbor's normal build stages from a PBXLegacyTarget."""
import argparse
import fcntl
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys

from generate import TARGETS

ROOT = Path(__file__).resolve().parents[2]


def fingerprint(root):
    digest = sha256()
    for pattern in ("GODOT_REV", "scripts/fetch.sh", "patches/*.py", "input/*.py",
                    "input/*.inc", "native/*.mm", "native/*.inc"):
        for path in sorted(root.glob(pattern)):
            digest.update(path.relative_to(root).as_posix().encode())
            digest.update(sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def build(root, mode):
    # The engine checkout and out/Harbor.app are shared by all three targets.
    work = root / ".work"
    work.mkdir(exist_ok=True)
    with (work / "xcode.lock").open("a") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        env = os.environ.copy()
        env["PATH"] = os.pathsep.join([str(root / "tools/xcode/.venv/bin"),
                                       env.get("PATH", ""), "/opt/homebrew/bin", "/usr/local/bin"])

        def run(script, *args):
            subprocess.run(["/bin/bash", "scripts/" + script + ".sh", *args],
                           cwd=root, env=env, check=True)

        stamp = work / "godot/.harbor-xcode"
        inputs = fingerprint(root)
        if (env.get("HARBOR_REFRESH") == "1" or not stamp.is_file()
                or stamp.read_text() != inputs or not (work / "godot/SConstruct").is_file()):
            run("fetch")
            stamp.write_text(inputs)
        run("engine", mode)
        run("package", mode)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=TARGETS)
    try:
        build(ROOT, parser.parse_args().mode)
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
