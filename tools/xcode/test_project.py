"""Validate the project graph and execute its launcher with offline fixture scripts."""
from pathlib import Path
import os
import shlex
import shutil
import subprocess
from tempfile import TemporaryDirectory
import unittest
from xml.etree import ElementTree as ET

import generate


class ProjectTests(unittest.TestCase):
    def test_generated_files(self):
        for path, content in generate.files():
            self.assertEqual((generate.DEST / path).read_bytes(), content.encode())
        if shutil.which("plutil"):
            subprocess.run(["plutil", "-lint", "--", str(generate.DEST / "project.pbxproj")],
                           check=True)

    def test_graph(self):
        graph = generate.project()
        objects = graph["objects"]
        project = objects[graph["rootObject"]]
        self.assertEqual(project["isa"], "PBXProject")
        self.assertEqual(len(project["targets"]), 3)
        for mode, (name, sdk, default) in generate.TARGETS.items():
            scheme = generate.DEST / "xcshareddata/xcschemes" / (name + ".xcscheme")
            reference = ET.parse(scheme).find(".//BuildableReference")
            target_id = reference.attrib["BlueprintIdentifier"]
            self.assertIn(target_id, project["targets"])
            target = objects[target_id]
            self.assertEqual(target["isa"], "PBXLegacyTarget")
            self.assertEqual(target["name"], name)
            self.assertEqual(target["buildArgumentsString"], "python3 build.py " + mode)
            configs = objects[target["buildConfigurationList"]]
            self.assertEqual(configs["defaultConfigurationName"], default)
            for config_id in configs["buildConfigurations"]:
                settings = objects[config_id]["buildSettings"]
                self.assertEqual(settings["SDKROOT"], sdk)
                self.assertEqual(settings["ARCHS"], "arm64")


class LauncherTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory(prefix="Test Harbor ", dir=generate.HERE)
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.source = self.root / "tools/xcode"
        self.source.mkdir(parents=True)
        for file in ("build.py", "generate.py"):
            shutil.copy(generate.HERE / file, self.source)
        (self.root / "GODOT_REV").write_text("fixture")
        scripts = self.root / "scripts"
        scripts.mkdir()
        (scripts / "fetch.sh").write_text(
            "set -e\necho fetch >> calls\nmkdir -p .work/godot\ntouch .work/godot/SConstruct\n")
        (scripts / "engine.sh").write_text(
            'echo engine "$1" >> calls\nif [ "$FAIL_ENGINE" = yes ]; then exit 9; fi\n')
        (scripts / "package.sh").write_text('echo package "$1" >> calls\n')

    def invoke(self, mode, **env):
        target = generate.project()["objects"][generate.identifier(mode)]
        command = [target["buildToolPath"], *shlex.split(target["buildArgumentsString"])]
        work = target["buildWorkingDirectory"].replace("$(SRCROOT)", str(self.source))
        return subprocess.run(command, cwd=work, env={**os.environ, "HARBOR_REFRESH": "",
                                                       "FAIL_ENGINE": "", **env}).returncode

    def calls(self):
        return (self.root / "calls").read_text().splitlines()

    def test_build_order_and_cache(self):
        self.assertEqual(self.invoke("device"), 0)
        self.assertEqual(self.invoke("simulator"), 0)
        (self.root / "GODOT_REV").write_text("updated")
        self.assertEqual(self.invoke("debug"), 0)
        self.assertEqual(self.calls(), ["fetch", "engine device", "package device",
                                        "engine simulator", "package simulator",
                                        "fetch", "engine debug", "package debug"])
        self.assertEqual(self.invoke("device", HARBOR_REFRESH="1"), 0)
        self.assertEqual(self.calls()[-3:], ["fetch", "engine device", "package device"])

    def test_build_failure_skips_packaging(self):
        self.assertEqual(self.invoke("simulator", FAIL_ENGINE="yes"), 9)
        self.assertEqual(self.calls(), ["fetch", "engine simulator"])


if __name__ == "__main__":
    unittest.main()
