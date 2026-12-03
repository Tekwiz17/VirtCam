# VirtCam

A small macOS camera switchboard. Click **Start**, choose **Photo**, **Video**, or **Screen**, then select the camera shown under the preview in your call. Screen sharing includes individual windows. Videos loop silently. Pause sends black video, Resume returns to the source, and Stop ends the session. Closing the window quits VirtCam.

## Install

Download **VirtCam-macOS.zip** from [Releases](https://github.com/Tekwiz17/VirtCam/releases/latest), unzip it, and move VirtCam.app to Applications. Requires macOS 14 or newer, Intel or Apple silicon.

Every build contains the app and its own **VirtCam** camera extension. Everything runs locally.

**Signed release:** On first Start, allow VirtCam’s camera extension in System Settings. Select **VirtCam** in the receiving app. If the app was open before activation, reopen its camera picker or relaunch it.

**Local preview build:** Start, Pause, Resume, and Stop work inside VirtCam for photos, videos, windows, and screens. The preview build opens without requesting system-extension privileges. Other apps can select VirtCam only with the Developer ID signed edition. If you downloaded build 5, replace the whole app with the new release.

The camera sends 1280 × 720 video at 15 fps. Sources retain their proportions. Audio stays on the microphone selected in the receiving app. Compatibility depends on the receiving app allowing virtual cameras.

## Build and release

Run `scripts/build.sh` on macOS with Xcode 16 or newer. It compiles and verifies a universal app and writes `build/VirtCam-macOS.zip`. Pushes to main and version tags run the same build and publish the zip through GitHub Releases.

To distribute the standalone camera, configure Actions secrets `APPLE_TEAM_ID`, `DEVELOPER_ID_P12`, `P12_PASSWORD`, `HOST_PROFILE`, `CAMERA_PROFILE`, `APPLE_ID`, and `APPLE_APP_PASSWORD`. Encode the Developer ID Application certificate/private-key archive and both Developer ID provisioning profiles as base64. Register the app IDs `com.tekwiz17.VirtCam` and `com.tekwiz17.VirtCam.Camera` and the shared macOS app group `TEAMID.com.tekwiz17.VirtCam.shared`. Enable System Extension installation for the host. The workflow signs the nested extension first, signs the host, notarizes, and staples before uploading. Without a team configured it packages the same camera extension with an ad-hoc signature.

## Check on a Mac

Open a video app and select the indicated camera. Start with a landscape photo, pause and check that the receiver turns black, resume, then stop. Repeat with a portrait video and watch it loop. Share one window, move its contents, then close that window. Confirm the receiver stops showing its contents. Cancel each source picker once and confirm another source can be started.
