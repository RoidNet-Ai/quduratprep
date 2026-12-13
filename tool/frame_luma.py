"""Mean luminance of a screenshot, 0-255, ignoring the status and system bars.

Used to prove a theme actually applied: a dark frame must be dark and a light
frame must be light, which a view dump cannot tell you.
"""
import sys

from PIL import Image, ImageStat


def main(path: str) -> int:
    try:
        image = Image.open(path).convert("L")
    except Exception:
        print(-1)
        return 1
    w, h = image.size
    page = image.crop((0, int(h * 0.06), w, int(h * 0.94)))
    print(round(ImageStat.Stat(page).mean[0]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
