# 把 Noto Sans TC Bold 裁成遊戲要用的字，輸出 assets/fonts/NotoSansTC-Bold-subset.otf。
#
# 為什麼要內嵌字型：iPhone 的蘋方（PingFang）從 iOS 18 起改用 Apple 自己的字形格式（hvgl），
# Godot 4.7.2 用的 FreeType 沒有支援，交給系統字型可能整片缺字，而且 Windows 上看不出來。
#
# 留下的字：
#   - 專案裡所有 .gd、.tscn、.tres 出現過的字，註解不算。遊戲沒有打字的地方，這樣就夠
#   - 英數、注音、假名、全形標點、箭頭、幾何圖形
# 加了新的介面文字就要重跑一次，不然 iPhone 上新的字可能顯示不出來。漏跑時 tools/font/check_font.py 會報錯。
#
# 原檔不放進專案（5.8 MB），要重做時自己抓：
#   https://github.com/notofonts/noto-cjk/raw/Sans2.004/Sans/SubsetOTF/TC/NotoSansTC-Bold.otf
# 用法（在專案根目錄）：python tools/font/subset_font.py <抓下來的 NotoSansTC-Bold.otf>
import hashlib
import pathlib
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

SOURCE_SHA256 = "55420b259eb119bf5f2a0aadba10cf9d736c12d64ab93e78546d69ef5f43558b"
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/fonts/NotoSansTC-Bold-subset.otf"
# 一行字的上下高度照微軟正黑體粗體（原本在 Windows 上排版用的字型）。Noto 原本的行高多 9%，直接換上去介面會被撐高。
ASCENT = 1.0757
DESCENT = 0.2544
SCAN_DIRS = ["scripts", "scenes"]
SCAN_SUFFIXES = {".gd", ".tscn", ".tres"}
# （起, 迄）都含
RANGES = [
    (0x20, 0x7E), (0xA0, 0x17F),       # 英數、西歐（授權頁有人名）
    (0x2010, 0x2027), (0x2030, 0x203B),  # 破折號、引號、省略號、※
    (0x2190, 0x2199),                  # 箭頭
    (0x2460, 0x2473),                  # 圈數字
    (0x25A0, 0x25FF), (0x2605, 0x2606),  # 幾何圖形、星星
    (0x3000, 0x303F),                  # 中文標點
    (0x3041, 0x30FF),                  # 假名
    (0x3105, 0x312F),                  # 注音
    (0xFF01, 0xFF5E),                  # 全形英數標點
]


def project_chars() -> set[int]:
    found = set()
    for folder in SCAN_DIRS:
        for path in (ROOT / folder).rglob("*"):
            if path.suffix in SCAN_SUFFIXES:
                text = path.read_text(encoding="utf-8")
                if path.suffix == ".gd":
                    text = re.sub(r"(?m)(^|\s)##?\s.*$", "", text)   # 註解不會出現在畫面上
                found |= {ord(c) for c in text if ord(c) >= 0x20}
    return found


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("用法：python tools/font/subset_font.py <NotoSansTC-Bold.otf>")
    source = pathlib.Path(sys.argv[1])
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    if digest != SOURCE_SHA256:
        sys.exit(f"原檔的 SHA-256 不對：{digest}")

    used = project_chars()
    wanted = set(used)
    for start, end in RANGES:
        wanted |= set(range(start, end + 1))

    font = TTFont(source)
    missing = sorted(used - set(font.getBestCmap()))
    options = subset.Options()
    options.hinting = False
    options.desubroutinize = False
    options.name_IDs = ["*"]  # 版權與授權字串要留著
    options.layout_features = ["kern", "ccmp", "locl", "mark"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=wanted)
    subsetter.subset(font)
    units = font["head"].unitsPerEm
    ascent, descent = round(ASCENT * units), round(DESCENT * units)
    font["hhea"].ascent, font["hhea"].descent = ascent, -descent
    os2 = font["OS/2"]
    os2.sTypoAscender, os2.sTypoDescender, os2.sTypoLineGap = ascent, -descent, 0
    os2.usWinAscent, os2.usWinDescent = ascent, descent
    OUT.parent.mkdir(parents=True, exist_ok=True)
    font.save(OUT)
    print(f"寫出 {OUT.name}：{len(font.getBestCmap())} 個字，{OUT.stat().st_size / 1e6:.2f} MB")
    if missing:
        print("專案用到、原字型沒有的字（會退回系統字型）：" + " ".join(f"U+{c:04X}" for c in missing))


if __name__ == "__main__":
    main()
