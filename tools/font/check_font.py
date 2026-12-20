# 介面用到的字，內嵌字型裡是不是都有。缺了會印出來並回傳 1。
# 用法：python tools/font/check_font.py（要有 fonttools）
import sys

from fontTools.ttLib import TTFont

from subset_font import OUT, project_chars

missing = sorted(project_chars() - set(TTFont(OUT).getBestCmap()))
if missing:
    print("::error::內嵌字型少了這些字，重跑 tools/font/subset_font.py：" + "".join(map(chr, missing)))
    sys.exit(1)
print("介面用到的字，內嵌字型裡都有")
