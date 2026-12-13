"""Whether the control carrying this label is enabled, read from the view dump.

Used after tapping an answer: the check button turns from disabled to enabled,
which is a fact about the app, not a guess about pixels settling.
"""
import sys
import xml.etree.ElementTree as ET


def main(path: str, label: str) -> int:
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return 1
    for node in root.iter("node"):
        blob = (node.get("text") or "") + " " + (node.get("content-desc") or "")
        if label in blob:
            return 0 if node.get("enabled") == "true" else 1
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
