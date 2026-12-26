"""Generate the Harbor build-only Xcode project, with no Python dependencies."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
from xml.etree import ElementTree as ET

HERE = Path(__file__).resolve().parent
DEST = HERE / "Harbor.xcodeproj"
TARGETS = {
    "device": ("Harbor Device", "iphoneos", "Release"),
    "simulator": ("Harbor Simulator", "iphonesimulator", "Debug"),
    "debug": ("Harbor Debug", "iphoneos", "Debug"),
}


def identifier(label):
    return sha256(label.encode()).hexdigest()[:24].upper()


def openstep(value, depth=0):
    """Encode the string, array and dictionary subset used by the PBX file."""
    if isinstance(value, dict):
        indent = "\t" * depth
        fields = "".join(
            f"{indent}\t{k} = {openstep(v, depth + 1)};\n" for k, v in value.items()
        )
        return "{\n" + fields + indent + "}"
    if isinstance(value, list):
        return "(" + ", ".join(openstep(v) for v in value) + ")"
    if isinstance(value, str) and value.isalnum():
        return value
    return json.dumps(value)


def project():
    objects = {}

    def add(label, isa, **fields):
        key = identifier(label)
        if key in objects:
            raise ValueError(f"Duplicate PBX object {label}")
        objects[key] = dict(isa=isa, **fields)
        return key

    def configs(label, default, **settings):
        ids = [add(label + config, "XCBuildConfiguration", name=config,
                   buildSettings=settings) for config in ("Debug", "Release")]
        return add(label + "Configs", "XCConfigurationList", buildConfigurations=ids,
                   defaultConfigurationIsVisible=0, defaultConfigurationName=default)

    children = []
    for path in ("native", "input", "patches", "scripts", "runtime", "Examples", "tests"):
        children.append(add("folder:" + path, "PBXFileReference", name=path,
                            lastKnownFileType="folder", path="../../" + path,
                            sourceTree="SOURCE_ROOT"))
    for filename, filetype in (("build.py", "text.script.python"), ("generate.py", "text.script.python"),
                               ("README.md", "net.daringfireball.markdown")):
        children.append(add(filename, "PBXFileReference", lastKnownFileType=filetype,
                            path=filename, sourceTree="SOURCE_ROOT"))
    group = add("group", "PBXGroup", children=children, sourceTree="<group>")
    targets = []
    for mode, (name, sdk, config) in TARGETS.items():
        config_id = configs(mode, config, SDKROOT=sdk, SUPPORTED_PLATFORMS=sdk,
                            ARCHS="arm64", TARGETED_DEVICE_FAMILY="2",
                            IPHONEOS_DEPLOYMENT_TARGET="17.0")
        targets.append(add(mode, "PBXLegacyTarget", buildConfigurationList=config_id,
                           buildArgumentsString=f"python3 build.py {mode}",
                           buildToolPath="/usr/bin/env", buildWorkingDirectory="$(SRCROOT)",
                           passBuildSettingsInEnvironment=1, dependencies=[], buildPhases=[],
                           name=name, productName=name))
    project_settings = configs("project", "Release", CODE_SIGNING_ALLOWED="NO",
                               ENABLE_USER_SCRIPT_SANDBOXING="NO")
    root = add("root", "PBXProject", buildConfigurationList=project_settings,
               compatibilityVersion="Xcode 14.0", developmentRegion="en",
               hasScannedForEncodings=0, knownRegions=["en", "Base"], mainGroup=group,
               projectDirPath="", projectRoot="", targets=targets)
    return dict(archiveVersion=1, classes={}, objectVersion=56, objects=objects, rootObject=root)


def scheme(mode, name):
    root = ET.Element("Scheme", version="1.7")
    action = ET.SubElement(root, "BuildAction", parallelizeBuildables="NO",
                           buildImplicitDependencies="NO")
    entries = ET.SubElement(action, "BuildActionEntries")
    entry = ET.SubElement(entries, "BuildActionEntry", buildForRunning="YES",
                          buildForTesting="NO", buildForProfiling="NO",
                          buildForArchiving="NO", buildForAnalyzing="NO")
    ET.SubElement(entry, "BuildableReference", BuildableIdentifier="primary",
                  BlueprintIdentifier=identifier(mode), BuildableName=name,
                  BlueprintName=name, ReferencedContainer="container:Harbor.xcodeproj")
    ET.indent(root)
    return ET.tostring(root, encoding="unicode", xml_declaration=True) + "\n"


def files():
    yield Path("project.pbxproj"), "// !$*UTF8*$!\n" + openstep(project()) + "\n"
    for mode, (name, _, _) in TARGETS.items():
        yield Path("xcshareddata/xcschemes") / (name + ".xcscheme"), scheme(mode, name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail on missing or stale generated files")
    args = parser.parse_args()
    for relative, content in files():
        dest = DEST / relative
        if args.check:
            if not dest.is_file() or dest.read_bytes() != content.encode("utf-8"):
                parser.error(f"Regenerate {dest} with python3 tools/xcode/generate.py")
        else:
            dest.parent.mkdir(exist_ok=True, parents=True)
            dest.write_bytes(content.encode("utf-8"))


if __name__ == "__main__":
    main()
