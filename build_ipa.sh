#!/bin/bash
# Helper — 无签名 IPA 打包脚本（GitHub Actions macos-15 验证可行）
# 流程：xcodegen generate → xcodebuild archive（不签名）→ 取 Helper.app
#       → ldid 逐层伪签名（主二进制挂 App entitlements，appex 挂 Widget entitlements）
#       → 组装 Payload → zip 成 build/Helper.ipa
set -euo pipefail
cd "$(dirname "$0")"

echo "==> [1/6] xcodegen generate"
xcodegen generate

echo "==> [2/6] xcodebuild archive (unsigned)"
mkdir -p build
xcodebuild archive \
  -project Helper.xcodeproj \
  -scheme Helper \
  -destination 'generic/platform=iOS' \
  -archivePath build/Helper.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGN_IDENTITY="" | tee build/archive.log

APP="build/Helper.xcarchive/Products/Applications/Helper.app"
echo "==> [3/6] verify archive products"
test -d "$APP"
test -f "$APP/Helper"
test -d "$APP/PlugIns"
test -d "$APP/PlugIns/HelperWidget.appex"
test -f "$APP/PlugIns/HelperWidget.appex/HelperWidget"
echo "    PlugIns contents:"
ls -1 "$APP/PlugIns"

echo "==> [4/6] pseudo-sign with ldid"
ldid -SHelper/Helper.entitlements "$APP/Helper"
ldid -SHelperWidget/HelperWidget.entitlements "$APP/PlugIns/HelperWidget.appex/HelperWidget"
echo "    Signed main binary and appex with App Group entitlements."

echo "==> [5/6] assemble Payload"
rm -rf build/export
mkdir -p build/export/Payload
cp -R "$APP" build/export/Payload/Helper.app

echo "==> [6/6] zip IPA"
cd build/export
zip -q -r ../Helper.ipa Payload
cd ../..
echo "==> done: build/Helper.ipa"
