# VirtCam

A small macOS camera switchboard. Click **Start**, choose **Photo**, **Video**, or **Screen**, then select the camera shown under the preview in your call. Screen sharing includes individual windows. Videos loop silently. Pause sends black video, Resume returns to the source, and Stop ends the session. Closing the window quits VirtCam.

## Install

Download **VirtCam-macOS.zip** from [Releases](https://github.com/Tekwiz17/VirtCam/releases/latest), unzip it, and move VirtCam.app to Applications. Requires macOS 14 or newer, Intel or Apple silicon.

- **Default release:** Uses the camera extension from [OBS Studio](https://obsproject.com/download). Install OBS in Applications. In OBS click **Start Virtual Camera**, allow its extension in System Settings if prompted, then stop the virtual camera and quit OBS. Start VirtCam and select **OBS Virtual Camera** in your call. OBS can stay closed. This build is ad-hoc signed. macOS may require approval to open the downloaded app.
- **Developer ID release:** Includes its own **VirtCam** camera. On first Start, allow the extension in System Settings. Select **VirtCam** in the receiving app. If the app was open before activation, reopen its camera picker or relaunch it.

The camera sends 1280 × 720 video at 15 fps. Sources retain their proportions. Audio stays on the microphone selected in the receiving app. Compatibility depends on the receiving app allowing virtual cameras.

## Build and release

Run `scripts/build.sh` on macOS with Xcode 16 or newer. It compiles and verifies a universal app and writes `build/VirtCam-macOS.zip`. Pushes to main and version tags run the same build and publish the zip through GitHub Releases.

To distribute the standalone camera, configure Actions secrets `APPLE_TEAM_ID`, `DEVELOPER_ID_P12`, `P12_PASSWORD`, `HOST_PROFILE`, `CAMERA_PROFILE`, `APPLE_ID`, and `APPLE_APP_PASSWORD`. Encode the Developer ID Application certificate/private-key archive and both Developer ID provisioning profiles as base64. Register the app IDs `com.tekwiz17.VirtCam` and `com.tekwiz17.VirtCam.Camera` and the shared macOS app group `TEAMID.com.tekwiz17.VirtCam.shared`. Enable System Extension installation for the host. The workflow signs the nested extension first, signs the host, notarizes, and staples before uploading. Without a team configured it builds the OBS-compatible edition.

## Check on a Mac

Open a video app and select the indicated camera. Start with a landscape photo, pause and check that the receiver turns black, resume, then stop. Repeat with a portrait video and watch it loop. Share one window, move its contents, then close that window. Confirm the receiver stops showing its contents. Cancel each source picker once and confirm another source can be started.
