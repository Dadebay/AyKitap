"""Compose App Store artwork from real iPad captures and generated cutouts.

The Flutter UI pixels are kept intact inside the screenshot frames.
Run: python3 docs/store-assets/ipad-13-2026-11-25-v2/build_store_images.py
"""

from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont


OUT = Path(__file__).resolve().parent
PROJECT = OUT.parents[2]
CAPTURES = OUT.parent / "ipad-13-2026-11-25"
WIDTH, HEIGHT = 2064, 2752

FONT_BOLD = PROJECT / "assets/fonts/Gilroy-Bold.ttf"
FONT_MEDIUM = PROJECT / "assets/fonts/Gilroy-Medium.ttf"
ICON = PROJECT / "ios/Runner/Assets.xcassets/AppIcon.appiconset/icon-ios-1024x1024.png"

PAGES = [
    {
        "name": "01-kitaphana.png",
        "source": "01-kitaplik.png",
        "art": "book-stack.png",
        "eyebrow": "01  /  KITAPHANA",
        "title": ("Kitaplaryň", "jübüňde."),
        "subtitle": "Öz EPUB we PDF kitaplaryň elmydama ýanyňda.",
        "glow": (107, 47, 175),
        "wide": True,
    },
    {
        "name": "02-okamak.png",
        "source": "02-kitap-okuma.png",
        "art": "open-book.png",
        "eyebrow": "02  /  OKAMAK",
        "title": ("Kitaby aç,", "hekaýa çüm."),
        "subtitle": "Arassa, ünsüňi bölmeýän okamak tejribesi.",
        "glow": (198, 82, 48),
    },
    {
        "name": "03-galan-yerinden.png",
        "source": "03-okuma-yuzde-50.png",
        "art": "pages.png",
        "eyebrow": "03  /  DOWAM ET",
        "title": ("Galan ýeriňden", "dowam et."),
        "subtitle": "Öňe gidişiňi bir seredişde gör.",
        "glow": (116, 52, 186),
    },
    {
        "name": "04-mazmun.png",
        "source": "04-icindekiler.png",
        "art": "pages.png",
        "eyebrow": "04  /  MAZMUN",
        "title": ("Baplary", "aňsat tap."),
        "subtitle": "Mazmun boýunça isläniňe geç.",
        "glow": (147, 69, 146),
    },
    {
        "name": "05-sazlamalar.png",
        "source": "05-okuma-ayarlari.png",
        "art": "book-stack.png",
        "eyebrow": "05  /  SAZLAMALAR",
        "title": ("Okaýşyňy", "özüňe görä sazla."),
        "subtitle": "Şrift, reňk we ýagtylygy özüň saýla.",
        "glow": (180, 69, 65),
    },
]


def font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size)


def background(glow: tuple[int, int, int], seed: int) -> Image.Image:
    image = Image.new("RGB", (WIDTH, HEIGHT))
    pixels = image.load()
    for y in range(HEIGHT):
        t = y / HEIGHT
        color = (int(15 + 6 * t), int(13 + 4 * t), int(30 + 15 * t))
        for x in range(WIDTH):
            pixels[x, y] = color

    haze = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(haze)
    r, g, b = glow
    draw.ellipse((1090, -300, 2600, 950), fill=(r, g, b, 95))
    draw.ellipse((-620, 1710, 870, 3190), fill=(99, 42, 151, 72))
    draw.ellipse((940, 1810, 2790, 3430), fill=(224, 91, 38, 38))
    image = Image.alpha_composite(image.convert("RGBA"), haze.filter(ImageFilter.GaussianBlur(190)))

    details = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    draw = ImageDraw.Draw(details)
    draw.arc((-250, 1670, 1590, 3380), 225, 340, fill=(224, 145, 231, 38), width=3)
    draw.arc((510, -920, 2440, 1090), 25, 142, fill=(244, 173, 84, 42), width=3)
    randomizer = random.Random(seed)
    for _ in range(3300):
        x = randomizer.randrange(WIDTH)
        y = randomizer.randrange(HEIGHT)
        draw.point((x, y), fill=(245, 236, 255, randomizer.randrange(5, 16)))
    return Image.alpha_composite(image, details)


def paste_art(canvas: Image.Image, name: str, box: tuple[int, int, int, int], opacity: float) -> None:
    art = Image.open(OUT / "art" / name).convert("RGBA")
    art.thumbnail((box[2], box[3]), Image.Resampling.LANCZOS)
    alpha = art.getchannel("A").point(lambda value: round(value * opacity))
    art.putalpha(alpha)
    canvas.alpha_composite(art, (box[0], box[1]))


def rounded_capture(canvas: Image.Image, source: Image.Image, rect: tuple[int, int, int, int],
                    crop: tuple[int, int, int, int] | None = None) -> None:
    x, y, w, h = rect
    shadow = Image.new("RGBA", (WIDTH, HEIGHT), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle((x - 27, y - 27, x + w + 27, y + h + 27), radius=82,
                         fill=(0, 0, 0, 190))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(65)))

    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((x - 18, y - 18, x + w + 18, y + h + 18), radius=66,
                           fill=(24, 23, 34, 255), outline=(143, 115, 154, 180), width=5)
    if crop:
        source = source.crop(crop)
    source = source.resize((w, h), Image.Resampling.LANCZOS).convert("RGBA")
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=48, fill=255)
    canvas.paste(source, (x, y), mask)


def make_page(page: dict, index: int) -> None:
    canvas = background(page["glow"], index + 101)
    draw = ImageDraw.Draw(canvas)

    icon = Image.open(ICON).convert("RGBA").resize((100, 100), Image.Resampling.LANCZOS)
    icon_mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(icon_mask).rounded_rectangle((0, 0, 99, 99), radius=24, fill=255)
    canvas.paste(icon, (136, 106), icon_mask)
    draw.text((256, 117), "Aýkitap", font=font(FONT_BOLD, 68), fill="#F9F3F5")
    draw.text((1804, 129), "iPad", font=font(FONT_MEDIUM, 40), fill="#AFABC2")
    draw.line((136, 237, 1928, 237), fill=(255, 255, 255, 39), width=2)

    paste_art(canvas, page["art"], (1375, 263, 650, 435), 0.78)
    draw = ImageDraw.Draw(canvas)
    draw.text((138, 313), page["eyebrow"], font=font(FONT_BOLD, 39), fill="#FF974C")

    title_font = font(FONT_BOLD, 135 if index != 4 else 122)
    for line_no, line in enumerate(page["title"]):
        draw.text((134, 375 + 132 * line_no), line, font=title_font, fill="#FAF7F7")
    draw.text((139, 678), page["subtitle"], font=font(FONT_MEDIUM, 43), fill="#CEC8D6")
    draw.rounded_rectangle((140, 761, 286, 772), radius=5, fill="#F77D2C")

    source = Image.open(CAPTURES / page["source"]).convert("RGB")
    if page.get("wide"):
        rounded_capture(canvas, source, (146, 847, 1772, 1218), (0, 80, 2064, 1500))
        paste_art(canvas, page["art"], (845, 2020, 1160, 773), 0.95)
        draw = ImageDraw.Draw(canvas)
        draw.text((149, 2235), "EPUB", font=font(FONT_BOLD, 46), fill="#FFF1E6")
        draw.text((318, 2235), "·", font=font(FONT_BOLD, 46), fill="#FF914A")
        draw.text((362, 2235), "PDF", font=font(FONT_BOLD, 46), fill="#FFF1E6")
        draw.text((494, 2235), "·", font=font(FONT_BOLD, 46), fill="#FF914A")
        draw.text((540, 2235), "ÖZ KITAPLARYM", font=font(FONT_BOLD, 46), fill="#FFF1E6")
    else:
        rounded_capture(canvas, source, (272, 834, 1520, 2027))

    canvas.convert("RGB").save(OUT / page["name"], "PNG", optimize=True)


if __name__ == "__main__":
    for i, page_spec in enumerate(PAGES):
        make_page(page_spec, i)
