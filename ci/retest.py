"""Opt-in private repeat scan. Never upload inputs or per-region outputs."""
import hashlib
import io
import json
import math
import os
from pathlib import Path
import tempfile
from urllib.request import urlopen
import zipfile

from PIL import Image, ImageOps

from benchmark import box_iou, prepare

MIB = 1024 ** 2
ZONES = {"left", "right", "forehead", "nose", "chin"}


def load(data, digest):
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("Digest mismatch")
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        names = archive.namelist()
        if len(names) != 2 or "analysis.json" not in names:
            raise ValueError("Expected two files")
        names.remove("analysis.json")
        name, = names
        if name not in ("original.jpg", "original.png"):
            raise ValueError("Expected original photo")
        if archive.getinfo(name).file_size > 20*MIB or archive.getinfo("analysis.json").file_size > 8*MIB:
            raise ValueError("Oversized input")
        photo = archive.read(name)
        prior = json.loads(archive.read("analysis.json"))
    with Image.open(io.BytesIO(photo), formats=["JPEG", "PNG"]) as image:
        if image.width * image.height > 24000000 or max(image.size) > 8192:
            raise ValueError("Photo exceeds native scan limits")
        size = ImageOps.exif_transpose(image).size
    meta = prior["image"]
    if size != (meta["decodedWidth"], meta["decodedHeight"]):
        raise ValueError("Different upright dimensions")
    if prior["schemaVersion"] not in (2, 3) or prior.get("detectorAvailable") is False:
        raise ValueError("Need full spatial export with detector")
    return photo, prior["regions"]


def checked(box):
    x, y, w, h = box
    if (not all(type(v) in (float, int) and math.isfinite(v) for v in box)
            or min(x, y) < 0 or min(w, h) <= 0 or x+w > 1.000001 or y+h > 1.000001):
        raise ValueError("Invalid box")
    return box


def compare(regions, first, second):
    if not first.get("audit") or first != second:
        raise ValueError("Rejected or inconsistent repeat")
    current = first["audit"]
    if len(regions) != len(ZONES) or {r["id"] for r in regions} != ZONES:
        raise ValueError("Invalid regions")
    previous = {r["id"]: r for r in regions if isinstance(r["detections"], list)}
    if not previous or not previous.keys() <= current.keys():
        raise ValueError("Lost regional coverage")
    old, new = [], []
    limited = False
    for zone, row in previous.items():
        now = current[zone]
        limited |= bool(row.get("eligibleForDetailedAnalysis")) and not now["strong"]
        old.extend(checked(d["bboxNormalized"]) for d in row["detections"] if d["type"] == "spot")
        new.extend(checked(box) for box in now["spot"])
    # Match globally so a small region boundary shift cannot count twice.
    pairs = [(score, i, j) for i, a in enumerate(old) for j, b in enumerate(new)
             if (score := box_iou(a, b)) >= .5]
    used, assigned = set(), set()
    for _, i, j in sorted(pairs, reverse=True):
        if i not in used and j not in assigned:
            used.add(i)
            assigned.add(j)
    return dict(removed=len(old)-len(used), added=len(new)-len(assigned),
                limited=limited, expanded=len(current) > len(previous))


def scan(photo):
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        rows = prepare(root, [({}, photo)])
        if not rows[0]["accepted"]:
            raise ValueError("No usable regions")
        return json.loads((root / "0" / "output").read_text())


def main():
    url = os.environ.pop("RETEST_URL", "")
    digest = os.environ.pop("RETEST_SHA256", "")
    if not url.startswith("https://") or len(digest) != 64:
        raise SystemExit("Configure RETEST_URL and RETEST_SHA256 in Actions.")
    try:
        with urlopen(url, timeout=60) as response:
            data = response.read(30*MIB + 1)
            if len(data) > 30*MIB or not response.url.startswith("https://"):
                raise ValueError("Invalid download")
        photo, regions = load(data, digest)
    except Exception:
        raise SystemExit("Check private ZIP, SHA-256, original size and spatial export.") from None
    os.environ["RETEST"] = "1"
    try:
        result = compare(regions, scan(photo), scan(photo))
    except Exception:
        raise SystemExit("Private scan failed, lost regions or did not repeat exactly.") from None
    print("Two runner measurements agreed and preserved measured regions.")
    if result["limited"]:
        raise SystemExit("Detailed eligibility declined. Review the original privately.")
    if result["removed"] or result["added"] or result["expanded"]:
        print("::warning::Spatial results changed. Check old and new overlays privately.")
    else:
        print("Prior model boxes matched one-to-one at IoU >= 0.50 in common regions.")


if __name__ == "__main__":
    main()
