"""Aggregate evaluation on the model runner. No image or individual result is published."""
from collections import Counter
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
from urllib.request import urlopen
import zipfile

import cv2
import numpy as np
import onnxruntime as ort
from PIL import Image, ImageOps

import inspect_model
from review import MODELS
from verify import ZIP

PORTRAITS = ("jsc2005e02663", "jsc2005e20603", "JSC2001-03044", "S99-00858", "S92-40463")
PATTERNS = ("pore", "pit", "pigment", "circle")
TONES = range(1, 11)
MIN_GROUP = 10


def metrics(logits, labels, temperature=1.0):
    z = np.asarray(logits, dtype=float) / temperature
    if not np.isfinite(z).all():
        raise ValueError("Invalid scores")
    y = np.asarray(labels, dtype=int)
    z -= z.max(axis=1, keepdims=True)
    logp = z - np.log(np.exp(z).sum(axis=1, keepdims=True))
    prob = np.exp(logp)
    score = prob.max(axis=1)
    correct = prob.argmax(axis=1) == y
    shown = score >= .6
    bins = np.minimum((score * 10).astype(int), 9)
    ece = sum(abs((score - correct)[bins == b].sum()) for b in range(10)) / len(y)
    classes = z.shape[1]
    matrix = np.bincount(y * classes + prob.argmax(axis=1), minlength=classes**2)
    return dict(n=len(y), accuracy=float(correct.mean()), ece=float(ece),
                truth_by_prediction=matrix.reshape(classes, classes).tolist(),
                nll=float(-logp[np.arange(len(y)), y].mean()),
                brier=float(np.square(prob - np.eye(z.shape[1])[y]).sum(axis=1).mean()),
                displayed=int(shown.sum()),
                displayed_accuracy=float(correct[shown].mean()) if shown.any() else None)


def evaluate(rows, name, shared=None):
    labeled = [r for r in rows if name in r["labels"]]
    test = [r for r in labeled if r["split"] == "test"]
    used = [r for r in test if name in r["outputs"]]
    out = dict(test_subjects=len(test), eligible=len(used))
    if len(used) < MIN_GROUP:
        return dict(out, status="insufficient eligible test labels")
    if name in PATTERNS:
        truth = np.array([r["labels"][name] for r in used])
        guesses = np.array([r["outputs"][name] for r in used])
        matrix = np.bincount(2 * truth + guesses, minlength=4)
        return dict(out, accuracy=float((truth == guesses).mean()),
                    tn_fp_fn_tp=matrix.tolist())

    def scores(records, t=1.0):
        return metrics([r["outputs"][name] for r in records],
                       [r["labels"][name] for r in records], t)

    out["raw"] = scores(used)
    if shared is not None:
        if "temperature" in shared:
            out["held_out"] = scores(used, shared["temperature"])
        return out
    fit = [r for r in labeled if r["split"] == "calibration" and name in r["outputs"]]
    out["calibration_subjects"] = len(fit)
    counts = np.bincount([r["labels"][name] for r in fit], minlength=len(MODELS[name][2]))
    if counts.min() < MIN_GROUP:
        return dict(out, status="insufficient calibration coverage")
    # Temperature is fit once on the calibration partition, never on test subjects.
    temp = min(np.geomspace(.25, 4, 81), key=lambda t: scores(fit, t)["nll"])
    out.update(temperature=float(temp), held_out=scores(used, temp))
    return out


def box_iou(a, b):
    x, y, w, h = a
    u, v, p, q = b
    shared = (max(0, min(x+w, u+p) - max(x, u)) *
              max(0, min(y+h, v+q) - max(y, v)))
    return shared / (w*h + p*q - shared)


def spatial_metrics(rows):
    # Missing scans count as misses. An empty annotation is a labeled negative.
    test = [r for r in rows if r["split"] == "test" and "boxes" in r]
    out = dict(test_subjects=len(test), eligible=sum(r["accepted"] for r in test),
               minimum_iou=.5, matching="greedy descending IoU, one-to-one")
    if len(test) < MIN_GROUP:
        return dict(out, status="insufficient annotated test subjects")
    matches, predicted, actual = [], 0, 0
    for row in test:
        guesses = row.get("predicted_boxes", [])
        truth = row["boxes"]
        predicted += len(guesses)
        actual += len(truth)
        pairs = [(score, i, j) for i, a in enumerate(guesses)
                 for j, b in enumerate(truth) if (score := box_iou(a, b)) >= .5]
        used, assigned = set(), set()
        for score, i, j in sorted(pairs, reverse=True):
            if i not in used and j not in assigned:
                used.add(i)
                assigned.add(j)
                matches.append(score)
    tp = len(matches)
    return dict(out, tp=tp, fp=predicted-tp, fn=actual-tp,
                precision=tp/predicted if predicted else None,
                recall=tp/actual if actual else None,
                f1=2*tp/(predicted+actual) if predicted+actual else None,
                matched_mean_iou=float(np.mean(matches)) if matches else None)


def summarize(rows):
    tasks = (*MODELS, *PATTERNS)
    test = [r for r in rows if r["split"] == "test"]
    overall = {key: evaluate(rows, key) for key in tasks}
    tones = {}
    for tone in TONES:
        group = [r for r in test if r["tone"] == tone]
        if len(group) < MIN_GROUP:
            tones[tone] = "insufficient subjects"
            continue
        result = dict(subjects=len(group), accepted=sum(r["accepted"] for r in group))
        for key in tasks:
            result[key] = evaluate(group, key, overall[key])
        result['combined_boxes'] = spatial_metrics(group)
        tones[tone] = result
    return dict(tasks=overall, by_tone=tones, combined_boxes=spatial_metrics(test))


def check_records(records):
    people = set()
    if not isinstance(records, list) or not 1 <= len(records) <= 2000:
        raise ValueError("Invalid corpus size")
    for r in records:
        if set(r) - {"boxes"} != {"file", "subject", "split", "tone", "labels"}:
            raise ValueError("Unexpected metadata")
        if (not isinstance(r["subject"], str) or not r["subject"] or r["subject"] in people
                or r["split"] not in ("calibration", "test")
                or type(r["tone"]) is not int or r["tone"] not in TONES
                or not isinstance(r["labels"], dict) or not (r["labels"] or "boxes" in r)):
            raise ValueError("Invalid or repeated subject")
        boxes = r.get("boxes", [])
        if not isinstance(boxes, list) or len(boxes) > 1000:
            raise ValueError("Invalid annotation count")
        for box in boxes:
            if (not isinstance(box, list) or len(box) != 4 or
                    not all(type(v) in (float, int) and 0 <= v <= 1 for v in box)):
                raise ValueError("Expected normalized boxes")
            x, y, w, h = box
            if min(w, h) < 1e-6 or x+w > 1 or y+h > 1:
                raise ValueError("Invalid annotation extent")
        people.add(r["subject"])
        for task, label in r["labels"].items():
            classes = len(MODELS[task][2]) if task in MODELS else 2 if task in PATTERNS else 0
            if type(label) is not int or label not in range(classes):
                raise ValueError("Invalid reference label")


def corpus(url, sha):
    # Signed HTTPS URL and digest are supplied only in a manual trusted run.
    if not url.startswith("https://") or len(sha) != 64:
        raise ValueError("Invalid corpus configuration")
    with tempfile.TemporaryFile() as f:
        digest = hashlib.sha256()
        with urlopen(url, timeout=60) as response:
            while chunk := response.read(1024 * 1024):
                if f.tell() + len(chunk) > 1024**3:
                    raise ValueError("Corpus too large")
                digest.update(chunk)
                f.write(chunk)
        if digest.hexdigest() != sha:
            raise ValueError("Unexpected corpus")
        with zipfile.ZipFile(f) as z:
            if z.getinfo("labels.json").file_size > 1024**2:
                raise ValueError("Oversized metadata")
            records = json.loads(z.read("labels.json"))
            check_records(records)
            for record in records:
                if z.getinfo(record["file"]).file_size > 16 * 1024**2:
                    raise ValueError("Oversized portrait")
                yield record, z.read(record["file"])


def public():
    # Keep the fixed crop independent of face detection. A second, aligned
    # view tests detail availability without treating it as another subject.
    for key in PORTRAITS:
        for aligned, sizes in [(False, ("large", "medium")), (True, ("orig", "large"))]:
            for size in sizes:
                try:
                    url = f"https://images-assets.nasa.gov/image/{key}/{key}~{size}.jpg"
                    with urlopen(url, timeout=20) as response:
                        data = response.read(16 * 1024**2 + 1)
                    if len(data) > 16 * 1024**2 or not data.startswith(b"\xff\xd8"):
                        continue
                    with Image.open(io.BytesIO(data), formats=["JPEG"]) as image:
                        if image.width * image.height > 24000000:
                            continue
                        image.verify()
                    yield dict(source=key, aligned=aligned, sha256=hashlib.sha256(data).hexdigest()), data
                    break
                except (OSError, ValueError):
                    continue


def public_crop(image, faces, row):
    fw = int(640 * image.width / image.height)
    faces.setInputSize((fw, 640))
    preview = cv2.resize(np.asarray(image), (fw, 640))
    detected = faces.detect(cv2.cvtColor(preview, cv2.COLOR_RGB2BGR))[1]
    row["single"] = detected is not None and len(detected) == 1
    limit = min(image.size)
    if row["aligned"]:
        if not row["single"]:
            return None
        x, y, w, h = detected[0, :4] * (image.height / 640)
        side = min(limit, round(max(w, h) * 1.65))
        left = max(0, min(image.width - side, round(x + (w - side) / 2)))
        top = max(0, min(image.height - side, round(y + (h - side) / 2)))
    else:
        side = limit // 2
        left, top = (image.width - side) // 2, image.height // 16
    return image.crop((left, top, left + side, top + side))


def skin_mask(skin, rgb):
    labels, = skin.run(["labels"], {"pixel_values": inspect_model.pixels(rgb)})
    if labels.shape != (1, 1024, 1024) or labels.max() >= 19:
        raise ValueError("Invalid SegFormer labels")
    return labels[0].astype(np.uint8)


def spot_views(session, rgb, bounds):
    # Independent OpenCV approximation of the five Android Canvas views.
    height, width = rgb.shape[:2]
    x, y, w, h = bounds
    left = max(0, int(width * (x - .08*w)))
    top = max(0, int(height * (y - .15*h)))
    w = min(width, int(width * (x + 1.08*w))) - left
    h = min(height, int(height * (y + 1.06*h))) - top
    if w <= 0 or h <= 0:
        raise ValueError("Invalid detection window")
    views = [(left, top, w, h)]
    views.extend((left+u*(w//3), top+v*(h//3), w-w//3, h-h//3)
                 for u in (0, 1) for v in (0, 1))
    candidates = []
    for view, (x, y, w, h) in enumerate(views):
        scale = 640 / max(w, h)
        dx, dy = (640-scale*w)/2, (640-scale*h)/2
        crop = cv2.warpAffine(rgb[y:y+h, x:x+w], np.array([[scale, 0, dx], [0, scale, dy]]),
                              (640, 640), borderValue=(114, 114, 114))
        output, = session.run(None, {"images": crop.transpose(2, 0, 1)[None].astype(np.float32)/255})
        if output.shape != (1, 5, 8400) or not np.isfinite(output).all():
            raise ValueError("Unexpected detector output")
        for cx, cy, bw, bh, score in output[0].T[output[0, 4] >= .15]:
            a, b = (cx-dx)/scale, (cy-dy)/scale
            if 0 <= a < w and 0 <= b < h:
                candidates.append([(x+a)/width, (y+b)/height, bw/scale/width, bh/scale/height, score, view])
    return np.asarray(candidates, dtype='<f4')


def prepare(root, records):
    faces = cv2.FaceDetectorYN.create("yunet.onnx", "", (640, 640), .8)
    with zipfile.ZipFile(ZIP) as bundle:
        options = ort.SessionOptions()
        options.enable_cpu_mem_arena = False
        skin = ort.InferenceSession(bundle.read(inspect_model.NAME), options, providers=["CPUExecutionProvider"])
        spots = ort.InferenceSession(bundle.read(inspect_model.SPOTS), providers=["CPUExecutionProvider"])
    models = {k: ort.InferenceSession(k + ".onnx", providers=["CPUExecutionProvider"]) for k in MODELS}
    rows, seen = [], set()
    for index, (r, data) in enumerate(records):
        with Image.open(io.BytesIO(data), formats=["JPEG", "PNG"]) as image:
            if image.width * image.height > 24000000:
                raise ValueError("Image too large")
            image = ImageOps.exif_transpose(image).convert("RGB")
            r.update(outputs={}, accepted=False)
            rows.append(r)
            if "source" in r:
                image = public_crop(image, faces, r)
                if image is None:
                    continue
            image.thumbnail((8192, 8192))
            rgb = np.asarray(image)
        digest = hashlib.sha256(rgb.tobytes()).hexdigest()
        if digest in seen and "source" not in r:
            raise ValueError("Repeated image")
        seen.add(digest)
        w, h = image.size
        scale = 640 / max(w, h)
        size = (max(1, int(w * scale)), max(1, int(h * scale)))
        preview = cv2.resize(rgb, size)
        faces.setInputSize(size)
        boxes = faces.detect(cv2.cvtColor(preview, cv2.COLOR_RGB2BGR))[1]
        if boxes is None or len(boxes) != 1:
            continue
        x, y, a, b = map(float, boxes[0, :4])
        crop = preview[max(0, int(y+.1*b)):int(y+.9*b), max(0, int(x+.1*a)):int(x+.9*a)]
        if not crop.size:
            continue
        gray = cv2.cvtColor(crop, cv2.COLOR_RGB2GRAY)
        gray = cv2.resize(gray, (160, 160), interpolation=cv2.INTER_AREA)
        thumb = cv2.resize(rgb, (1024, 1024), interpolation=cv2.INTER_AREA)
        bounds = [x/size[0], y/size[1], a/size[0], b/size[1]]
        mask = skin_mask(skin, thumb)
        folder = root / str(index)
        folder.mkdir()
        thumb.tofile(folder / "rgb")
        mask.tofile(folder / "mask")
        spot_views(spots, rgb, bounds).tofile(folder / "boxes")
        detail = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY) if max(w, h) > 640 else np.empty(0)
        detail.tofile(folder / "gray")
        meta = dict(size=size, source=[w, h], points=boxes[0, 4:14].tolist(),
                    bounds=bounds,
                    quality=[float(gray.mean()), float(cv2.Laplacian(gray, cv2.CV_32F).var())])
        (folder / "input").write_text(json.dumps(meta))
    subprocess.run(["flutter", "test", "--no-pub", "ci/portrait_test.dart"], check=True,
                   env=dict(os.environ, PORTRAITS=str(root)))
    for index, row in enumerate(rows):
        folder = root / str(index)
        if not (folder / "output").exists():
            continue
        result = json.loads((folder / "output").read_text())
        row["accepted"] = result["regions"] > 0
        row["outputs"] = result["patterns"]
        row["predicted_boxes"] = result["boxes"]
        row["eye_limits"] = result["eye_limits"]
        if result["regions"] >= 3:
            thumb = np.fromfile(folder / "rgb", np.uint8).reshape(1024, 1024, 3)
            x = cv2.resize(thumb, (384, 384)).transpose(2, 0, 1)[None].astype(np.float32)/127.5-1
            for key, model in models.items():
                logits = model.run(None, {"pixels": x})[0][0]
                if not np.isfinite(logits).all():
                    raise ValueError("Invalid inference")
                row["outputs"][key] = logits.tolist()
    return rows


def main():
    url = os.environ.pop("PORTRAIT_URL", "")
    sha = os.environ.pop("PORTRAIT_SHA256", "")
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        rows = prepare(root, public())
        if not rows:
            print("::warning::Public portrait sources unavailable. See evaluation coverage.")
        report = dict(commit=os.getenv("GITHUB_SHA"), expected=len(PORTRAITS),
                      labeled="No independent labels supplied. Calibration unavailable.")
        for aligned, name in [(False, "fixed"), (True, "aligned")]:
            group = [r for r in rows if r["aligned"] == aligned]
            report[name] = dict(
                available=len(group), single_face_correct=sum(r["single"] for r in group),
                crop_accepted=sum(r["accepted"] for r in group),
                eye_limits=Counter(reason for r in group if r["accepted"]
                                   for reason in r["eye_limits"]),
                eligible={k: sum(k in r["outputs"] for r in group) for k in (*MODELS, *PATTERNS, "spot")},
                public_sources={r["source"]: r["sha256"] for r in group})
    if url or sha:
        try:
            with tempfile.TemporaryDirectory() as directory:
                records = prepare(Path(directory), corpus(url, sha))
                report["labeled"] = summarize(records)
                report["dataset_sha256"] = sha
        except Exception:
            raise RuntimeError("Private benchmark failed. Check source, digest and schema.") from None
    text = json.dumps(report, indent=2, allow_nan=False)
    print(text)
    Path("benchmark.json").write_text(text)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as summary:
        summary.write("## Portrait evaluation\nPublic portraits test face count and coverage only.\n")
        summary.write("\n```json\n" + text + "\n```\n")


if __name__ == "__main__":
    main()
