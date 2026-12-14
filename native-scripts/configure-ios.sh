#!/usr/bin/env bash
# Applies Dera Nepal's iOS settings to the Capacitor-generated project.
#
# Capacitor 9 generates iOS projects with Swift Package Manager (there is no Podfile and no
# .xcworkspace), so everything here edits Info.plist and project.pbxproj directly. The edits are
# plain Python (plistlib / re) so they run, and can be tested, on any OS.
set -euo pipefail

PLIST="ios/App/App/Info.plist"
PBXPROJ="ios/App/App.xcodeproj/project.pbxproj"

[[ -f "$PLIST" && -f "$PBXPROJ" ]] || {
  echo "Capacitor iOS project was not generated (expected $PLIST and $PBXPROJ)." >&2
  exit 1
}

python3 - <<'PY'
import json
import plistlib
import re
from pathlib import Path

version = json.loads(Path("package.json").read_text(encoding="utf-8"))["version"]
major, minor, patch = (int(part) for part in (version.split(".") + ["0", "0"])[:3])
build = major * 10000 + minor * 100 + patch  # 1.3.0 -> 10300; always increases with the version

# ---- Info.plist -------------------------------------------------------------------------------
plist_path = Path("ios/App/App/Info.plist")
with plist_path.open("rb") as handle:
    info = plistlib.load(handle)

info.update({
    "NSCameraUsageDescription": "Dera Nepal uses the camera when you choose to take a property or profile photograph.",
    "NSPhotoLibraryUsageDescription": "Dera Nepal uses your photo library when you choose photographs for a listing or your profile.",
    "NSLocationWhenInUseUsageDescription": "Dera Nepal uses your approximate location to find rental spaces nearby and place a listing on the map.",
    # The app only uses standard HTTPS; this skips the export-compliance questionnaire on every TestFlight/App Store upload.
    "ITSAppUsesNonExemptEncryption": False,
    # The generated template lists the obsolete 32-bit "armv7" requirement; every supported iPhone is arm64.
    "UIRequiredDeviceCapabilities": ["arm64"],
})

url_types = info.setdefault("CFBundleURLTypes", [])
if not any("deranepal" in item.get("CFBundleURLSchemes", []) for item in url_types):
    url_types.append({"CFBundleURLName": "np.com.deranepal.app", "CFBundleURLSchemes": ["deranepal"]})

with plist_path.open("wb") as handle:
    plistlib.dump(info, handle, sort_keys=False)

# ---- Version numbers (Info.plist reads these from the build settings) -------------------------
pbx_path = Path("ios/App/App.xcodeproj/project.pbxproj")
pbx = pbx_path.read_text(encoding="utf-8")
pbx, marketing = re.subn(r"MARKETING_VERSION = [^;]+;", f"MARKETING_VERSION = {version};", pbx)
pbx, current = re.subn(r"CURRENT_PROJECT_VERSION = [^;]+;", f"CURRENT_PROJECT_VERSION = {build};", pbx)
if not marketing or not current:
    raise SystemExit("Could not set MARKETING_VERSION / CURRENT_PROJECT_VERSION in project.pbxproj.")
pbx_path.write_text(pbx, encoding="utf-8")

print(f"Configured iOS permissions, deranepal:// links and version {version} (build {build}).")
PY

if [[ -f native-config/ios/GoogleService-Info.plist ]]; then
  echo "::warning::native-config/ios/GoogleService-Info.plist was found, but iOS remote push is not wired into this build. It needs an Apple-signed build with an APNs key, so it is intentionally off. See README > Push notifications."
fi
