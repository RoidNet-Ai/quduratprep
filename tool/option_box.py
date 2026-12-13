"""Print "left top right bottom" for the nth answer option on screen.

The centre is not enough when the question is whether a control is fully
readable: the bottom edge has to be compared with whatever sits under it.
"""
import re
import sys
import xml.etree.ElementTree as ET

BOUNDS = re.compile(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]")
OPTION = re.compile(r"^[أ-ي]\s*\n")


def main(path: str, index: int = 1) -> int:
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return 1
    seen = 0
    for node in root.iter("node"):
        blob = ((node.get("text") or "") + "\n" + (node.get("content-desc") or "")).strip()
        if OPTION.match(blob):
            match = BOUNDS.match(node.get("bounds") or "")
            if not match:
                continue
            seen += 1
            if seen < index:
                continue
            print(" ".join(match.groups()))
            return 0
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1))
