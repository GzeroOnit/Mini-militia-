"""Inspect a trusted RigForge test archive, without extracting or executing it."""
from pathlib import Path
import hashlib
import plistlib
import struct
import sys
import zipfile

archive = Path(sys.argv[1])
root = "Payload/RigForge.app/"
with zipfile.ZipFile(archive) as bundle:
    if bundle.testzip() is not None:
        raise ValueError("Corrupt IPA")
    info = plistlib.loads(bundle.read(root + "Info.plist"))
    if info["CFBundleSupportedPlatforms"] != ["iPhoneOS"] or info["UIDeviceFamily"] != [2]:
        raise ValueError("Expected an iPad-only device build")
    if any("_CodeSignature/" in name or name.endswith(".mobileprovision") for name in bundle.namelist()):
        raise ValueError("Unexpected signing data")
    if bundle.read(root + "Nova.rigforge") != (Path(__file__).resolve().parents[1] / "Examples/Nova.rigforge").read_bytes():
        raise ValueError("Bundled example differs from the checkout")
    binary = bundle.read(root + info["CFBundleExecutable"])
    magic, cpu, _, kind, count = struct.unpack_from("<5I", binary)
    if (magic, cpu, kind) != (0xFEEDFACF, 0x0100000C, 2):
        raise ValueError("Expected a thin arm64 executable")
    pointer = 32
    platforms = []
    for _ in range(count):
        command, size = struct.unpack_from("<II", binary, pointer)
        if command == 0x32:
            platforms.append(struct.unpack_from("<I", binary, pointer + 8)[0])
        if command == 0x1D:
            raise ValueError("Unexpected embedded code signature")
        if size < 8 or size > len(binary) - pointer:
            raise ValueError("Invalid Mach-O command size")
        pointer += size
    if platforms != [2]:
        raise ValueError("Unexpected Mach-O platform")
    print(info["CFBundleIdentifier"], info["CFBundleShortVersionString"], info["DTSDKName"])
    print("Unsigned arm64 iPadOS", info["MinimumOSVersion"], "SHA-256", hashlib.sha256(archive.read_bytes()).hexdigest())
