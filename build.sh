#!/bin/bash
# 不需要 Xcode：只用 Apple 命令行工具编译「草莓计时」
set -e
cd "$(dirname "$0")"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "没有找到 Swift 编译器，正在请求安装 Apple 命令行工具（不是完整 Xcode）…"
  xcode-select --install || true
  echo "安装完成后再运行一次 ./build.sh"
  exit 1
fi

APP="build/草莓计时.app"
ARCH="$(uname -m)"
echo "▶ 编译中（$ARCH）…"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

xcrun swiftc -O -parse-as-library \
  -sdk "$(xcrun --show-sdk-path --sdk macosx)" \
  -target "$ARCH-apple-macos14.0" \
  Sources/*.swift \
  -o "$APP/Contents/MacOS/StrawberryTimer"

cp Info.plist "$APP/Contents/"
cp Resources/* "$APP/Contents/Resources/"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "✅ 完成：$APP"

if [ "$1" == "install" ]; then
  pkill -x StrawberryTimer 2>/dev/null || true
  rm -rf "/Applications/草莓计时.app"
  cp -R "$APP" /Applications/
  echo "✅ 已安装到「应用程序」"
  open "/Applications/草莓计时.app"
else
  open "$APP"
fi
