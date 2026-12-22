# 檢查要放進 iPhone 的遊戲檔（.pck）：不該帶出去的不能在裡面，遊戲要用的一個都不能少。
# 用法：python3 tools/ios/check_pck.py build/zuoyou.pck [--list]
import hashlib
import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
# 開頭是這些的都不准進包（開發用的檔案）
FORBIDDEN = [
    "tests/", "docs/", "tools/", "shots/", "sim/", "build/", "dl/", ".vibe/", ".claude/", ".github/",
    "addons/admob/gdscript/sample/", "addons/admob/assets/", "addons/admob/internal/mock/", "addons/admob/internal/editor/",
]
# 難度表不是 Godot 的資源，漏了不會報錯，只會悄悄退回內建的數字，所以寫死在這裡
REQUIRED = [
    "project.binary", "scripts/main.gdc", "data/difficulty.json", "assets/fonts/OFL.txt", "assets/icon/splash.png.import",
    "scripts/ads.gdc", "addons/admob/LICENSE", "addons/admob/gdscript/src/api/AdView.gdc",
    "scripts/look.gdc", "scripts/look_split.gdc", "scripts/draw_layer.gdc",
]


def read_paths(path: pathlib.Path) -> dict[str, int]:
    """讀 .pck 的目錄，回傳 路徑 → 大小。格式見 Godot 原始碼 core/io/file_access_pack.cpp。"""
    with path.open("rb") as f:
        magic, version, *_engine, flags, _base = struct.unpack("<4sIIIIIQ", f.read(32))
        if magic != b"GDPC" or version not in (3, 4) or flags & 1:
            sys.exit(f"{path} 不是看得懂的 .pck（標頭 {magic!r}、格式 {version}、旗標 {flags}）")
        f.seek(struct.unpack("<Q", f.read(8))[0])
        files = {}
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            length = struct.unpack("<I", f.read(4))[0]
            name = f.read(length).rstrip(b"\0").decode("utf-8").removeprefix("res://")
            _offset, size = struct.unpack("<QQ", f.read(16))
            f.read(20)
            files[name] = size
    return files


def required_assets() -> list[str]:
    """專案裡有的音樂、音效、字型，包裡就要有（看 .import）。"""
    found = list(REQUIRED)
    for folder in ("assets/music", "assets/sfx", "assets/fonts"):
        for item in sorted((ROOT / folder).rglob("*.import")):
            found.append(item.relative_to(ROOT).as_posix())
    return found


def forbidden_imports() -> set[str]:
    """不准進包的素材匯入後叫什麼（.godot/imported/原檔名-路徑的 md5），只有原檔路徑被擋、匯入檔漏出去也抓得到。"""
    found = set()
    for folder in FORBIDDEN:
        for item in ROOT.glob(folder.rstrip("/") + "/**/*.import"):
            rel = item.relative_to(ROOT).as_posix().removesuffix(".import")
            found.add(f".godot/imported/{item.stem}-{hashlib.md5(f'res://{rel}'.encode()).hexdigest()}")
    return found


def main() -> None:
    files = read_paths(pathlib.Path(sys.argv[1]))
    if "--list" in sys.argv:
        for name in sorted(files):
            print(f"{files[name]:>9}  {name}")
    banned = forbidden_imports()
    leaked = [n for n in files if n.startswith(tuple(FORBIDDEN)) or n.rsplit(".", 1)[0] in banned]
    missing = [n for n in required_assets() if n not in files]
    for name in leaked:
        print(f"::error::不該進包：{name}")
    for name in missing:
        print(f"::error::包裡少了：{name}")
    if leaked or missing:
        sys.exit(1)
    print(f"包裡 {len(files)} 個檔，共 {sum(files.values()) / 1e6:.1f} MB，沒有不該帶的，要用的都在")


if __name__ == "__main__":
    main()
