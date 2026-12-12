"""Seconds left on the mock clock, read from the Android view dump.

Prints -1 when no clock is on screen. Arabic-Indic digits are converted, so the
walk can prove the timer is actually counting down instead of trusting one frame.
"""
import re
import sys
import xml.etree.ElementTree as ET

ARABIC = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
CLOCK = re.compile(r"(\d{1,3}):(\d{2})")


def main(path: str) -> int:
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return -1
    for node in root.iter("node"):
        blob = ((node.get("text") or "") + " " + (node.get("content-desc") or "")).translate(ARABIC)
        match = CLOCK.search(blob)
        if match:
            return int(match.group(1)) * 60 + int(match.group(2))
    return -1


if __name__ == "__main__":
    print(main(sys.argv[1]))
