"""أدوات بسيطة للتحكم في المحاكي عن طريق adb (للتجربة الأوتوماتيك).

python3 tool/ui.py shot NAME
python3 tool/ui.py tap "نص أو وصف"      (يدوّر على العنصر ويضغط عليه)
python3 tool/ui.py tapxy X Y
python3 tool/ui.py has "نص"             (exit 0 لو موجود)
python3 tool/ui.py dump NAME
"""
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

OUT = os.environ.get("SHOTS_DIR", "shots")
os.makedirs(OUT, exist_ok=True)
LOG = os.path.join(OUT, "log.txt")


def adb(*args, binary=False):
    r = subprocess.run(["adb", *args], capture_output=True)
    return r.stdout if binary else r.stdout.decode("utf-8", "ignore")


def log(msg):
    print(msg, flush=True)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(msg + "\n")


def dump():
    for _ in range(3):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
        xml = adb("shell", "cat", "/sdcard/ui.xml")
        if "<hierarchy" in xml:
            return ET.fromstring(xml[xml.index("<hierarchy"):])
        time.sleep(2)
    return None


def nodes(root):
    for n in root.iter("node"):
        b = n.get("bounds", "")
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", b)
        if not m:
            continue
        x1, y1, x2, y2 = map(int, m.groups())
        if x2 - x1 < 4 or y2 - y1 < 4:
            continue
        label = (n.get("text", "") + " " + n.get("content-desc", "")).strip()
        yield label, (x1 + x2) // 2, (y1 + y2) // 2, (x2 - x1) * (y2 - y1)


def find(text, prefer_small=True):
    root = dump()
    if root is None:
        return None
    hits = []
    for (l, x, y, a) in nodes(root):
        if text not in l:
            continue
        exact = l == text or l.startswith(text + "\n") or l.startswith(text + " ")
        hits.append((0 if exact else 1, a if prefer_small else -a, x, y))
    if not hits:
        return None
    hits.sort()
    return hits[0][2], hits[0][3]


def main():
    cmd = sys.argv[1]
    if cmd == "shot":
        name = sys.argv[2]
        png = adb("exec-out", "screencap", "-p", binary=True)
        with open(os.path.join(OUT, name + ".png"), "wb") as f:
            f.write(png)
        log(f"[shot] {name}")
    elif cmd == "dump":
        root = dump()
        name = sys.argv[2]
        with open(os.path.join(OUT, name + ".txt"), "w", encoding="utf-8") as f:
            if root is not None:
                for l, x, y, a in nodes(root):
                    if l:
                        f.write(f"{x},{y}\t{l}\n")
        log(f"[dump] {name}")
    elif cmd == "tap":
        text = sys.argv[2]
        for _ in range(4):
            pos = find(text)
            if pos:
                adb("shell", "input", "tap", str(pos[0]), str(pos[1]))
                log(f"[tap] '{text}' at {pos}")
                return 0
            time.sleep(3)
        log(f"[tap] NOT FOUND: '{text}'")
        return 1
    elif cmd == "tapxy":
        adb("shell", "input", "tap", sys.argv[2], sys.argv[3])
        log(f"[tapxy] {sys.argv[2]},{sys.argv[3]}")
    elif cmd == "has":
        ok = find(sys.argv[2]) is not None
        log(f"[has] '{sys.argv[2]}': {'YES' if ok else 'NO'}")
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main() or 0)
