"""True when the Android view dump contains this text.

The walk uses this to prove which screen it landed on: pixels changing only say
the screen changed, not where it changed to.
"""
import sys
import xml.etree.ElementTree as ET


def main(path: str, needle: str) -> int:
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return 1
    for node in root.iter("node"):
        blob = (node.get("text") or "") + " " + (node.get("content-desc") or "")
        if needle in blob:
            return 0
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
