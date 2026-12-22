#!/usr/bin/env bash
# Compile the pinned ShiftGlue runtime for actual iPhone hardware.
# No game binaries or generated game code are needed or uploaded.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdk="$root/thirdparty/shiftglue-sdk"
build="$root/out/ios-arm64-runtime"
logs="$root/out/ios-runtime-logs"
mkdir -p "$build" "$logs"
cd "$root"
git submodule status --recursive > "$logs/submodules.txt"
xcodebuild -version | tee "$logs/xcode.txt"
sdk_path="$(xcrun --sdk iphoneos --show-sdk-path)"
args=(
  -S "$sdk" -B "$build" -G Ninja
  -DCMAKE_SYSTEM_NAME=iOS
  -DCMAKE_SYSTEM_PROCESSOR=arm64
  "-DCMAKE_OSX_SYSROOT=$sdk_path"
  -DCMAKE_OSX_ARCHITECTURES=arm64
  -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY
  "-DCMAKE_C_COMPILER=$(xcrun --sdk iphoneos --find clang)"
  "-DCMAKE_CXX_COMPILER=$(xcrun --sdk iphoneos --find clang++)"
  "-DREXGLUE_OUTPUT_DIRECTORY=$build/products"
  -DREXGLUE_BUILD_TESTS=OFF
  -DREXGLUE_ENABLE_TRACY=OFF
  -DREXGLUE_ENABLE_FIDELITYFX=OFF
  -DREXGLUE_USE_VULKAN=ON
  -DREXGLUE_USE_D3D12=OFF
  -DREXGLUE_USE_D3D11=OFF
  -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
)
if command -v ccache >/dev/null 2>&1; then
  args+=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi
cmake "${args[@]}" 2>&1 | tee "$logs/configure.log"
cmake --build "$build" --target rexruntime rexgpu-fh1 vulkan --parallel "${IOS_BUILD_JOBS:-4}" 2>&1 | tee "$logs/build.log"
find "$build/products" -type f -name '*.dylib' -exec xcrun vtool -show-build {} \; > "$logs/macho-platforms.txt"
if command -v ccache >/dev/null 2>&1; then ccache -s | tee "$logs/cache.txt"; fi
echo "Runtime cross-compilation complete; no game or IPA has been built."
