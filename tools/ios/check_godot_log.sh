#!/usr/bin/env bash
# Godot 匯入、匯出就算腳本編不過、資源讀不到，結束代碼也常常是 0。所以自己翻紀錄，有錯就讓流程變紅。
# 用法：bash tools/ios/check_godot_log.sh <紀錄檔>...
set -euo pipefail
[ $# -gt 0 ] || { echo "::error::要給紀錄檔"; exit 1; }
BAD='SCRIPT ERROR|SHADER ERROR|USER ERROR|^ *ERROR:|Parse Error|Compile Error|Failed loading resource|Project export for preset .* failed'
STATUS=0
for LOG in "$@"; do
  if [ ! -s "$LOG" ]; then
    echo "::error::$LOG 是空的或不存在，Godot 可能根本沒跑起來"
    STATUS=1
  elif grep -nE -A3 "$BAD" "$LOG"; then
    echo "::error::$LOG 裡有上面這些錯誤"
    STATUS=1
  fi
done
[ $STATUS -eq 0 ] && echo "紀錄裡沒有錯誤：$*"
exit $STATUS
