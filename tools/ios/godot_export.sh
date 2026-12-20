#!/usr/bin/env bash
# 匯入專案、匯出、檢查紀錄和包的內容。CI 的 Linux（只包遊戲檔）和 Mac（產生 Xcode 專案）共用這一支。
# 用法：bash tools/ios/godot_export.sh <Godot 執行檔> <pack|xcode>
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${1:?要給 Godot 執行檔}"
MODE="${2:?要給 pack 或 xcode}"
mkdir -p build

# 剛抓下來的專案第一次匯入時，class_name 的清單還沒建好，會冒出一堆假的錯誤。
# 所以第一次只負責建清單，第二次才認真看錯誤。
"$GODOT" --headless --path . --import > build/import-first.log 2>&1 || true
"$GODOT" --headless --path . --import > build/import.log 2>&1 || true
bash tools/ios/check_godot_log.sh build/import.log

# Godot 匯出的結束代碼不準，看紀錄和產出的檔案
case "$MODE" in
  pack) "$GODOT" --headless --path . --export-pack iOS build/zuoyou.pck > build/export.log 2>&1 || true ;;
  xcode) "$GODOT" --headless --path . --export-release iOS build/zuoyou.ipa > build/export.log 2>&1 || true ;;
  *) echo "::error::看不懂的模式：$MODE"; exit 1 ;;
esac
tail -5 build/export.log
bash tools/ios/check_godot_log.sh build/export.log
python3 tools/ios/check_pck.py build/zuoyou.pck

if [ "$MODE" = xcode ]; then
  plutil -lint build/zuoyou.xcodeproj/project.pbxproj build/zuoyou/zuoyou-Info.plist
  # 出口合規：沒有這行的話，每次上傳後都要到後台回答一次加密問題
  [ "$(plutil -extract ITSAppUsesNonExemptEncryption raw build/zuoyou/zuoyou-Info.plist)" = false ] \
    || { echo "::error::Info.plist 沒有 ITSAppUsesNonExemptEncryption=false"; exit 1; }
  # 少了 AdMob 編號，app 一打開就會當掉
  [ "$(plutil -extract GADApplicationIdentifier raw build/zuoyou/zuoyou-Info.plist)" = "ca-app-pub-7643759977011671~9455277942" ] \
    || { echo "::error::Info.plist 的 AdMob 編號不對或沒有，外掛沒裝好"; exit 1; }
  # Godot 的範本一定會帶這三個用途說明，留空的話上傳可能被 Apple 擋（遊戲其實不會用到）
  for KEY in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
    [ -n "$(plutil -extract "$KEY" raw build/zuoyou/zuoyou-Info.plist)" ] \
      || { echo "::error::Info.plist 的 $KEY 是空的"; exit 1; }
  done
fi
