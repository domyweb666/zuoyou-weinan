# 替內嵌字型補幾個字，不用重抓 Noto 原檔。字形從 Windows 內建的 NotoSansTC-VF.ttf（同一套字，SIL OFL）取粗體。
# 要整份重做還是用 subset_font.py。這支只在手邊沒有原檔、又只差幾個字的時候用。
# 用法（在專案根目錄）：python tools/font/add_glyphs.py 隱私政策
import pathlib
import sys

from fontTools.pens.qu2cuPen import Qu2CuPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/fonts/NotoSansTC-Bold-subset.otf"
SOURCE = pathlib.Path("C:/Windows/Fonts/NotoSansTC-VF.ttf")
LIKE = "與"   # 新的字照這個字的設定放（同一組筆畫提示、直排資料）


def main() -> None:
    font = TTFont(OUT)
    cmap = font.getBestCmap()
    need = [c for c in dict.fromkeys(sys.argv[1]) if ord(c) not in cmap]
    if not need:
        print("都有了，不用補")
        return
    source = TTFont(SOURCE)
    source_map = source.getBestCmap()
    missing = [c for c in need if ord(c) not in source_map]
    if missing:
        sys.exit("來源字型沒有這些字：" + "".join(missing))
    bold = instantiateVariableFont(source, {"wght": 700})
    if bold["head"].unitsPerEm != font["head"].unitsPerEm:
        sys.exit("兩套字型的單位不一樣，不能直接搬")
    glyphs = bold.getGlyphSet()
    top = font["CFF "].cff.topDictIndex[0]
    like = cmap[ord(LIKE)]
    fd = top.FDSelect[font.getGlyphID(like)]
    private = top.FDArray[fd].Private
    order = font.getGlyphOrder()
    next_cid = max(int(name[3:]) for name in order if name.startswith("cid")) + 1
    for c in need:
        name = "cid%05d" % next_cid
        next_cid += 1
        width = round(bold["hmtx"][source_map[ord(c)]][0])
        pen = T2CharStringPen(None if width == private.defaultWidthX else width - private.nominalWidthX, None)
        glyphs[source_map[ord(c)]].draw(Qu2CuPen(pen, 0.5, all_cubic=True))
        char = pen.getCharString(private, top.GlobalSubrs)
        chars = top.CharStrings
        chars.charStringsIndex.append(char)
        chars.charStrings[name] = len(chars.charStringsIndex) - 1
        order.append(name)   # 跟 top.charset 是同一份清單
        if top.charset is not order:
            top.charset.append(name)
        top.FDSelect.gidArray.append(fd)
        box = char.calcBounds(None)
        font["hmtx"][name] = (width, round(box[0]))
        if "vmtx" in font:
            font["vmtx"][name] = font["vmtx"][like]
        for table in font["cmap"].tables:
            if table.isUnicode() and table.format != 14:
                table.cmap[ord(c)] = name
    font.setGlyphOrder(order)
    font["maxp"].numGlyphs = len(order)
    font.save(OUT)
    print("補了 %d 個字：%s" % (len(need), "".join(need)))


if __name__ == "__main__":
    main()
