"""Print "x y" for the centre of the first node whose text carries a label."""
import re
import sys
import xml.etree.ElementTree as ET

BOUNDS = re.compile(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]")


def main(path: str, label: str) -> int:
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return 1
    for node in root.iter("node"):
        blob = (node.get("text") or "") + " " + (node.get("content-desc") or "")
        if label in blob:
            match = BOUNDS.match(node.get("bounds") or "")
            if not match:
                continue
            left, top, right, bottom = (int(v) for v in match.groups())
            print((left + right) // 2, (top + bottom) // 2)
            return 0
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
