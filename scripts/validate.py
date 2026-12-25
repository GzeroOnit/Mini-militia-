"""Validate the binary's architecture, platform, signature and bundled resources."""
from pathlib import Path
import plistlib, struct, sys, zipfile
app, mode = Path(sys.argv[1]), sys.argv[2]
device = mode != "simulator"
if device:
    package = zipfile.ZipFile(app.parent / f"Harbor-{mode}.ipa")
    assert package.testzip() is None
    assert not any("_CodeSignature/" in p or p.endswith(".mobileprovision") for p in package.namelist())
    def read(path): return package.read(f"Payload/Harbor.app/{path}")
else:
    def read(path): return (app / path).read_bytes()
info = plistlib.loads(read("Info.plist"))
assert info["UIDeviceFamily"] == [2] and info["CFBundleIdentifier"] == "org.harbor.editor"
assert info["DTPlatformName"] == ("iphoneos" if device else "iphonesimulator")
assert info["UIFileSharingEnabled"] and info["LSSupportsOpeningDocumentsInPlace"]
for f in ("AppIcon76x76@2x.png", "AppIcon83.5x83.5@2x.png", "Skyline/project.godot", "LICENSE.txt", "COPYRIGHT.txt", "PrivacyInfo.xcprivacy"):
    assert read(f)
binary = read(info["CFBundleExecutable"])
magic, cpu, _, kind, count = struct.unpack_from("<5I",binary)
assert magic == 0xfeedfacf and cpu == 0x0100000c and kind == 2
platform = None
pos = 32
for _ in range(count):
    cmd, size, arg = struct.unpack_from("<III", binary, pos)
    if cmd == 0x32: platform = arg
    if device: assert cmd != 0x1d, "Unexpected code signature"
    if cmd & 0x7fffffff in (0xc, 0x18, 0x1f, 0x23):
        name = binary[pos+arg:pos+size].split(b"\0")[0]
        assert name.startswith((b"/System/Library/", b"/usr/lib/", b"@rpath/libswift")), name
    pos += size
assert platform == (2 if device else 7), platform
print(f"Verified {mode} arm64 Mach-O, dependencies, bundle and metadata")
