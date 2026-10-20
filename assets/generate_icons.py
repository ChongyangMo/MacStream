"""生成两端共用的应用图标；仅重新设计图标时需要 Pillow。"""

from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
SIZE = 2048
SCALE = SIZE / 1024


def box(coords):
    return tuple(round(value * SCALE) for value in coords)


def generate():
    image = Image.new("RGBA", (SIZE, SIZE))
    background = Image.new("RGBA", image.size)
    pixels = background.load()
    for y in range(SIZE):
        for x in range(SIZE):
            blend = min(1, max(0, (x * 0.3 + y * 0.7) / SIZE))
            pixels[x, y] = (
                round(24 - 5 * blend),
                round(150 - 92 * blend),
                round(244 - 77 * blend),
                255,
            )
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).rounded_rectangle(box((64, 64, 960, 960)), radius=200 * SCALE, fill=255)
    image.paste(background, (0, 0), mask)
    draw = ImageDraw.Draw(image)
    # 屏幕与底座；小尺寸下仍保留清晰的轮廓。
    draw.rounded_rectangle(box((222, 258, 802, 686)), radius=58 * SCALE, fill="#f4faff")
    draw.rounded_rectangle(box((264, 300, 760, 644)), radius=22 * SCALE, fill="#124caa")
    draw.rounded_rectangle(box((484, 672, 540, 752)), radius=12 * SCALE, fill="#f4faff")
    draw.rounded_rectangle(box((388, 744, 636, 786)), radius=21 * SCALE, fill="#f4faff")

    def arrow(points, color):
        draw.line([box(point) for point in points], fill=color, width=round(34 * SCALE), joint="curve")
        for x, y in (points[0], points[-1]):
            draw.ellipse(box((x - 17, y - 17, x + 17, y + 17)), fill=color)

    # 双向串流：上下两个方向，无文字。
    arrow([(346, 414), (666, 414)], "#67e8f9")
    arrow([(612, 360), (666, 414), (612, 468)], "#67e8f9")
    arrow([(678, 530), (358, 530)], "#f4faff")
    arrow([(412, 476), (358, 530), (412, 584)], "#f4faff")

    icon = image.resize((1024, 1024), Image.Resampling.LANCZOS)
    icon.save(ROOT / "assets" / "MacStream.png")
    windows = ROOT / "windows" / "assets"
    windows.mkdir(parents=True, exist_ok=True)
    icon.save(windows / "MacStream.ico", sizes=[(n, n) for n in (16, 20, 24, 32, 40, 48, 64, 96, 128, 256)])
    icon.save(ROOT / "mac" / "app" / "MacStream.icns")
    print("已生成 Windows 和 Mac 应用图标")


if __name__ == "__main__":
    generate()
