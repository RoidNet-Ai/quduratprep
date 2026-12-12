"""True when two screenshots show the same app screen.

The status bar and the system button strip are cropped out, so a clock minute
rolling over or a battery icon changing never counts as a screen change.
"""
import sys

from PIL import Image, ImageChops


def main(a_path: str, b_path: str) -> int:
    try:
        a = Image.open(a_path).convert("RGB")
        b = Image.open(b_path).convert("RGB")
    except Exception:
        return 1
    if a.size != b.size:
        return 1
    w, h = a.size
    box = (0, int(h * 0.06), w, int(h * 0.94))
    return 0 if ImageChops.difference(a.crop(box), b.crop(box)).getbbox() is None else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
