import os
import plistlib
from pathlib import Path

app = Path("build/VirtCam.app/Contents")
camera_id = "com.tekwiz17.VirtCam.Camera"
extension = app / "Library/SystemExtensions" / (camera_id + ".systemextension/Contents")
team = os.getenv("TEAM_ID") or "DEVELOPMENT"
group = team + ".com.tekwiz17.VirtCam.shared"
signed = bool(os.getenv("TEAM_ID"))
def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(plistlib.dumps(data))

def bundle(path, name, identifier, package, extra):
    (path / "MacOS").mkdir(parents=True, exist_ok=True)
    save(path / "Info.plist", dict(CFBundleName=name, CFBundleExecutable=name,
         CFBundleIdentifier=identifier, CFBundlePackageType=package, CFBundleInfoDictionaryVersion="6.0",
         CFBundleShortVersionString="1.0.0", CFBundleVersion=os.getenv("GITHUB_RUN_NUMBER", "1"),
         LSMinimumSystemVersion="14.0", VirtCamGroup=group, **extra))

bundle(app, "VirtCam", "com.tekwiz17.VirtCam", "APPL", dict(VirtCamExternal=not signed,
    CFBundleIconFile="VirtCam.icns", NSPrincipalClass="NSApplication", NSSystemExtensionUsageDescription="VirtCam adds a camera for the source you choose.",
    NSCameraUsageDescription="VirtCam connects to the virtual camera output."))
if signed:
    bundle(extension, "VirtCamCamera", camera_id, "SYSX", dict(
        NSSystemExtensionUsageDescription="Shares VirtCam video with your camera apps.",
        CMIOExtension=dict(CMIOExtensionMachServiceName=group + ".camera")))
    for name, ident in [("host", "com.tekwiz17.VirtCam"), ("camera", camera_id)]:
        ent = {"com.apple.security.application-groups": [group], "com.apple.application-identifier": team + "." + ident,
               "com.apple.developer.team-identifier": team}
        if name == "host":
            ent["com.apple.developer.system-extension.install"] = True
        else:
            ent["com.apple.security.app-sandbox"] = True
        save(Path("build") / (name + ".entitlements"), ent)
