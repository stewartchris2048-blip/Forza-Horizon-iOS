#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/Payload/PinyonShift.app"
mkdir -p "$app"
version="0.$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT"
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun --sdk iphoneos clang++ -target arm64-apple-ios17.0 -isysroot "$sdk" -fobjc-arc -std=c++17 -O2 -c ios/Probe.mm -o "$work/probe.o"
xcrun --sdk iphoneos swiftc -sdk "$sdk" -target arm64-apple-ios17.0 -O -parse-as-library \
  -import-objc-header ios/Probe.h ios/Launcher.swift "$work/probe.o" -lc++ -framework Metal -o "$app/PinyonShift"
cp LICENSE config/supported-extracted-ms-2505.json "$app/"
python3 - "$app" "$version" <<'PY'
import plistlib,sys
from pathlib import Path
app,version=sys.argv[1:]
info=dict(CFBundleDisplayName="FH1 Preview",CFBundleName="PinyonShift",
    CFBundleIdentifier="org.pinyonshift.fh1.preview",CFBundleExecutable="PinyonShift",
    CFBundlePackageType="APPL",CFBundleInfoDictionaryVersion="6.0",
    CFBundleShortVersionString=version,CFBundleVersion=version[2:],
    CFBundleSupportedPlatforms=["iPhoneOS"],UIDeviceFamily=[1,2],
    MinimumOSVersion="17.0",UILaunchScreen={},LSRequiresIPhoneOS=True,
    UISupportedInterfaceOrientations=["UIInterfaceOrientation"+s for s in
        ("Portrait","PortraitUpsideDown","LandscapeLeft","LandscapeRight")])
Path(app,"Info.plist").write_bytes(plistlib.dumps(info))
PY
plutil -lint "$app/Info.plist"
xcrun lipo "$app/PinyonShift" -verify_arch arm64
xcrun vtool -show-build "$app/PinyonShift" | grep -E 'platform[[:space:]]+IOS$'
ipa="$PWD/FH1-Preview-$version.ipa"
(cd "$work" && zip -qry "$ipa" Payload)
unzip -tq "$ipa"
echo "TAG=ios-preview-$version" >> "$GITHUB_ENV"
echo "IPA=$ipa" >> "$GITHUB_ENV"
