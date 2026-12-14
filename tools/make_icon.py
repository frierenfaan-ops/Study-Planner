"""
Study Planner app logo.
একটি খোলা বই, তার উপর একটি টিক চিহ্ন। ব্যাকগ্রাউন্ড ডার্ক।
GitHub Actions এই স্ক্রিপ্ট চালিয়ে সব Android density-র জন্য আইকন বানায়।
"""
import os
import sys
from PIL import Image, ImageDraw

BG = (14, 16, 20, 255)          # kBg
CARD = (31, 35, 44, 255)        # kSurface2
ACCENT = (124, 156, 255, 255)   # kAccent
OK = (110, 231, 168, 255)       # kOk
PAGE = (238, 240, 244, 255)     # kText

SIZE = 1024  # সব কাজ এখানে করে পরে ছোট করা হয়


def draw_logo() -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), BG)
    d = ImageDraw.Draw(img)

    # গোল কোণের কার্ড
    pad = 120
    d.rounded_rectangle([pad, pad, SIZE - pad, SIZE - pad], radius=180, fill=CARD)

    # বইয়ের দুই পাতা
    cx, top, bottom = SIZE // 2, 330, 700
    gap = 28
    left_page = [(cx - gap, top + 40), (cx - 290, top), (cx - 290, bottom), (cx - gap, bottom + 30)]
    right_page = [(cx + gap, top + 40), (cx + 290, top), (cx + 290, bottom), (cx + gap, bottom + 30)]
    d.polygon(left_page, fill=PAGE)
    d.polygon(right_page, fill=PAGE)

    # মাঝের বাঁধাই
    d.rounded_rectangle([cx - 14, top + 30, cx + 14, bottom + 30], radius=12, fill=ACCENT)

    # টিক চিহ্ন (বইয়ের উপরে, সবুজ)
    width = 46
    check = [(cx - 110, 520), (cx - 25, 610), (cx + 130, 430)]
    d.line(check, fill=OK, width=width, joint="curve")
    for p in (check[0], check[2]):
        r = width // 2
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=OK)

    return img


# Android launcher icon sizes (px)
DENSITIES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}


def main(res_dir: str) -> None:
    logo = draw_logo()
    for name, px in DENSITIES.items():
        folder = os.path.join(res_dir, f"mipmap-{name}")
        os.makedirs(folder, exist_ok=True)
        logo.resize((px, px), Image.LANCZOS).convert("RGB").save(
            os.path.join(folder, "ic_launcher.png"), "PNG"
        )
        print("wrote", folder)
    # প্রিভিউয়ের জন্য বড় ছবি
    logo.resize((512, 512), Image.LANCZOS).save("app_logo_preview.png", "PNG")
    print("wrote app_logo_preview.png")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "android/app/src/main/res")
