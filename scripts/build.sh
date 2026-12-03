#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build
python3 scripts/bundles.py
xcrun swift scripts/icon.swift
mkdir -p build/VirtCam.app/Contents/Resources
iconutil -c icns build/VirtCam.iconset -o build/VirtCam.app/Contents/Resources/VirtCam.icns
xcrun swiftc Tests/main.swift Shared/Feed.swift -o build/check-frames
build/check-frames
app=build/VirtCam.app
ext="$app/Contents/Library/SystemExtensions/com.tekwiz17.VirtCam.Camera.systemextension"
for arch in arm64 x86_64; do
    target="$arch-apple-macos14.0"
    xcrun clang -target "$target" -fobjc-arc -c App/CameraPort.m -o "build/port-$arch.o"
    xcrun swiftc -swift-version 5 -O -target "$target" -import-objc-header App/CameraPort.h "build/port-$arch.o" -framework CoreMediaIO App/*.swift Shared/*.swift -o "build/app-$arch"
    xcrun swiftc -swift-version 5 -O -target "$target" Camera/main.swift Shared/*.swift -o "build/camera-$arch"
done
lipo -create build/app-arm64 build/app-x86_64 -output "$app/Contents/MacOS/VirtCam"
lipo -create build/camera-arm64 build/camera-x86_64 -output "$ext/Contents/MacOS/VirtCamCamera"
lipo "$ext/Contents/MacOS/VirtCamCamera" -verify_arch arm64 x86_64
if [[ -n "${TEAM_ID:-}" ]]; then
    cp "$HOST_PROFILE" "$app/Contents/embedded.provisionprofile"
    cp "$CAMERA_PROFILE" "$ext/Contents/embedded.provisionprofile"
    codesign --force --timestamp --options runtime --sign "$SIGN_ID" --entitlements build/camera.entitlements "$ext"
    codesign --force --timestamp --options runtime --sign "$SIGN_ID" --entitlements build/host.entitlements "$app"
else
    codesign --force --sign - --entitlements build/camera.entitlements "$ext"
    codesign --force --sign - --entitlements build/host.entitlements "$app"
fi
codesign --verify --deep --strict "$app"
lipo "$app/Contents/MacOS/VirtCam" -verify_arch arm64 x86_64
ditto -c -k --keepParent "$app" build/VirtCam-macOS.zip
