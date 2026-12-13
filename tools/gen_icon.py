#!/usr/bin/env python3
"""
whelper App 图标一次性生成脚本（保留以便复现）。

视觉方案（visual-design-architect 实测）：
- 源图 earth.png 212x287 RGBA，alpha 恒 255；四角 (254,254,254) 近白噪点。
- 主体包围盒 x=15..190, y=8..272 (176x265)；猫眼为封闭白区 (254,254,254) 约 511px。
- 背景 #FFFFFF；等比缩放 s=840/265=3.1698，内容盒缩放后 x=233,y=92,w=558,h=840。
- 抠白底必须用「从四边泛洪的连通域」，只去掉与画面外连通的近白像素，
  全局按颜色抠白会把猫眼挖掉。near 判定 min(c)>=245；
  对泛洪到的背景像素按软 alpha a=(255-min(c))/10*255 与 BG 合成，
  消除 252-255 噪点接缝。

所有作者参数与数值保持不变，仅补充了诊断输出、结果自检与缩略预览。
"""
from pathlib import Path
from collections import deque
from PIL import Image

SRC = r"C:\Users\sherr\Pictures\Screenshots\earth.png"
BG = (255, 255, 255)

ROOT = Path(__file__).resolve().parent.parent
ICON_OUT = ROOT / "Helper" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
PREVIEW_DIR = ROOT.parent / "helper-ipa"


def build_icon() -> Image.Image:
    im = Image.open(SRC).convert("RGB")
    w, h = im.size
    px = im.load()

    near = lambda c: min(c) >= 245

    # 从四条边泛洪：只标记与画面外连通的近白像素
    seen = [[False] * w for _ in range(h)]
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if near(px[x, y]) and not seen[y][x]:
                seen[y][x] = True
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if near(px[x, y]) and not seen[y][x]:
                seen[y][x] = True
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and near(px[nx, ny]):
                seen[ny][nx] = True
                dq.append((nx, ny))

    # 泛洪到的背景像素按软 alpha 与 BG 合成；其余像素原样保留（猫眼得以保留）
    base = Image.new("RGB", (w, h), BG)
    for y in range(h):
        for x in range(w):
            if seen[y][x]:
                p = px[x, y]
                a = max(0, min(255, round((255 - min(p)) / 10 * 255)))
                base.putpixel(
                    (x, y),
                    tuple(round(BG[i] * (255 - a) / 255 + p[i] * a / 255) for i in range(3)),
                )
            else:
                base.putpixel((x, y), px[x, y])

    art = base.crop((15, 8, 191, 273)).resize((558, 840), Image.LANCZOS)
    icon = Image.new("RGB", (1024, 1024), BG)
    icon.paste(art, (233, 92))
    return icon


def enclosed_white_stats() -> tuple[int, tuple[int, int, int, int], tuple[float, float]]:
    """统计未被泛洪的封闭近白区域（猫眼），返回 (像素数, bbox, 中心)。"""
    im = Image.open(SRC).convert("RGB")
    w, h = im.size
    px = im.load()
    near = lambda c: min(c) >= 245
    seen = [[False] * w for _ in range(h)]
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if near(px[x, y]) and not seen[y][x]:
                seen[y][x] = True
                dq.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if near(px[x, y]) and not seen[y][x]:
                seen[y][x] = True
                dq.append((x, y))
    while dq:
        x, y = dq.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and near(px[nx, ny]):
                seen[ny][nx] = True
                dq.append((nx, ny))

    pts = [(x, y) for y in range(h) for x in range(w)
           if not seen[y][x] and near(px[x, y])]
    if not pts:
        return 0, (0, 0, 0, 0), (0.0, 0.0)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    cx = sum(xs) / len(xs)
    cy = sum(ys) / len(ys)
    return len(pts), (min(xs), min(ys), max(xs), max(ys)), (cx, cy)


def verify(icon: Image.Image) -> None:
    print("=== 生成结果自检 ===")
    print("size:", icon.size, "mode:", icon.mode)
    assert icon.size == (1024, 1024), "尺寸必须为 1024x1024"
    assert icon.mode == "RGB", "模式必须为 RGB"

    corners = [icon.getpixel(p) for p in ((0, 0), (1023, 0), (0, 1023), (1023, 1023))]
    print("四角:", corners)
    assert all(c == (255, 255, 255) for c in corners), "四角必须为纯白"

    ip = icon.load()
    non_white = sum(1 for y in range(92, 932) for x in range(233, 791)
                    if min(ip[x, y]) < 245)
    print("主体盒内非白像素数:", non_white)
    assert non_white > 10000, "主体盒内应存在大量非白像素（主体内容）"

    count, bbox, (cx, cy) = enclosed_white_stats()
    print("源图封闭近白区(猫眼) 像素数:", count, "bbox:", bbox, "中心:", (round(cx, 1), round(cy, 1)))
    assert 400 <= count <= 600, "封闭白区应约 511px（猫眼未被挖掉）"

    # 把封闭白区 bbox 映射到 1024 画布坐标，统计区域内近白像素。
    # 不用质心邻域：两只眼睛分开时质心会落在中间的非白脸上。
    s = 840 / 265
    x0 = round(233 + (bbox[0] - 15) * s)
    x1 = round(233 + (bbox[2] + 1 - 15) * s)
    y0 = round(92 + (bbox[1] - 8) * s)
    y1 = round(92 + (bbox[3] + 1 - 8) * s)
    white_in_rect = sum(1 for y in range(y0, y1) for x in range(x0, x1)
                        if min(ip[x, y]) >= 245)
    print("猫眼映射区域:", (x0, y0, x1, y1),
          "区域内近白像素:", white_in_rect, "/", (x1 - x0) * (y1 - y0))
    assert white_in_rect >= 1000, "缩放后猫眼白区应保留"
    print("=== 自检全部通过 ===")


def main() -> None:
    icon = build_icon()
    ICON_OUT.parent.mkdir(parents=True, exist_ok=True)
    icon.save(ICON_OUT, format="PNG")
    print("已生成:", ICON_OUT, ICON_OUT.stat().st_size, "bytes")
    verify(Image.open(ICON_OUT))

    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    for size in (60, 40):
        out = PREVIEW_DIR / f"icon-preview-{size}.png"
        icon.resize((size, size), Image.LANCZOS).save(out, format="PNG")
        print("已生成预览:", out)


if __name__ == "__main__":
    main()
