#!/usr/bin/env bash
# 编译并生成 MacBook 本地应用：影像水印.app
set -euo pipefail
cd "$(dirname "$0")"

APP="$HOME/Applications/watermark.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 \
  -framework Cocoa -framework WebKit \
  App.swift -o "$APP/Contents/MacOS/Watermark"

cp Info.plist "$APP/Contents/Info.plist"
cp index.html "$APP/Contents/Resources/index.html"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "已生成：$APP"
