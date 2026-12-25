from pathlib import Path
import plistlib, os, sys
app, sdk, version = sys.argv[1:]
plist = dict(
    CFBundleName="Harbor", CFBundleDisplayName="Harbor", CFBundleExecutable="Harbor",
    CFBundleIdentifier="org.harbor.editor", CFBundleDevelopmentRegion="en", CFBundlePackageType="APPL",
    CFBundleInfoDictionaryVersion="6.0", CFBundleShortVersionString="4.7.2",
    CFBundleVersion=os.environ.get("GITHUB_RUN_NUMBER", "1"),
    CFBundleSupportedPlatforms=["iPhoneOS" if sdk == "iphoneos" else "iPhoneSimulator"],
    DTPlatformName=sdk, DTPlatformVersion=version, DTSDKName=sdk + version,
    MinimumOSVersion="17.0", LSRequiresIPhoneOS=True, UIDeviceFamily=[2],
    UIRequiredDeviceCapabilities=["arm64"], UIRequiresFullScreen=False, UIStatusBarHidden=True,
    UILaunchScreen={}, UIApplicationSceneManifest={"UIApplicationSupportsMultipleScenes":False},
    UIApplicationSupportsIndirectInputEvents=True, UIFileSharingEnabled=True,
    LSSupportsOpeningDocumentsInPlace=True, ITSAppUsesNonExemptEncryption=False,
    NSMicrophoneUsageDescription="Allow audio capture in projects that request microphone input.",
    NSLocalNetworkUsageDescription="Connect to local devices for project networking and debugging.",
    NSPhotoLibraryUsageDescription="Select images to import into your project."
)
plist["UISupportedInterfaceOrientations~ipad"] = ["UIInterfaceOrientation" + s for s in
    ("LandscapeLeft","LandscapeRight","Portrait","PortraitUpsideDown")]
plist["CFBundleIcons~ipad"] = {"CFBundlePrimaryIcon":{"CFBundleIconFiles":["AppIcon76x76","AppIcon83.5x83.5"]}}
(Path(app) / "Info.plist").write_bytes(plistlib.dumps(plist,fmt=plistlib.FMT_BINARY))
