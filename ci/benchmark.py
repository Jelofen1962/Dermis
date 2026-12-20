"""Aggregate evaluation on the model runner. No image or individual result is published."""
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
from tflite_runtime.interpreter import Interpreter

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
    return dict(n=len(y), accuracy=float(correct.mean()), ece=float(ece),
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
        tones[tone] = result
    return dict(tasks=overall, by_tone=tones)


def check_records(records):
    people = set()
    if not isinstance(records, list) or not 1 <= len(records) <= 2000:
        raise ValueError("Invalid corpus size")
    for r in records:
        if set(r) != {"file", "subject", "split", "tone", "labels"}:
            raise ValueError("Unexpected metadata")
        if (not isinstance(r["subject"], str) or not r["subject"] or r["subject"] in people
                or r["split"] not in ("calibration", "test")
                or type(r["tone"]) is not int or r["tone"] not in TONES
                or not isinstance(r["labels"], dict) or not r["labels"]):
            raise ValueError("Invalid or repeated subject")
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
    for key in PORTRAITS:
        for size in ("large", "medium", "orig"):
            try:
                url = f"https://images-assets.nasa.gov/image/{key}/{key}~{size}.jpg"
                with urlopen(url, timeout=20) as response:
                    data = response.read(16 * 1024**2)
                if data.startswith(b"\xff\xd8"):
                    yield dict(source=key), data
                    break
            except OSError:
                continue


def prepare(root, records):
    faces = cv2.FaceDetectorYN.create("yunet.onnx", "", (640, 640), .8)
    with zipfile.ZipFile(ZIP) as bundle:
        skin = Interpreter(model_content=bundle.read(inspect_model.NAME), num_threads=2)
    skin.allocate_tensors()
    models = {k: ort.InferenceSession(k + ".onnx", providers=["CPUExecutionProvider"]) for k in MODELS}
    rows, seen = [], set()
    for index, (r, data) in enumerate(records):
        with Image.open(io.BytesIO(data), formats=["JPEG", "PNG"]) as image:
            if image.width * image.height > 24000000:
                raise ValueError("Image too large")
            image = ImageOps.exif_transpose(image).convert("RGB")
            if "source" in r:
                # Official portraits include the torso. Use a fixed upper-center
                # crop for the app, retaining the full image for face-count tests.
                full = np.asarray(image)
                side = min(image.width, image.height) // 2
                left, top = (image.width - side) // 2, image.height // 16
                image = image.crop((left, top, left + side, top + side))
                fw = int(640 * full.shape[1] / full.shape[0])
                faces.setInputSize((fw, 640))
                detected = faces.detect(cv2.cvtColor(cv2.resize(full, (fw, 640)), cv2.COLOR_RGB2BGR))[1]
                r["single"] = detected is not None and len(detected) == 1
            image.thumbnail((1920, 1920))
            rgb = np.asarray(image)
        digest = hashlib.sha256(rgb.tobytes()).hexdigest()
        if digest in seen:
            raise ValueError("Repeated image")
        seen.add(digest)
        w, h = image.size
        scale = 640 / max(w, h)
        size = (max(1, int(w * scale)), max(1, int(h * scale)))
        preview = cv2.resize(rgb, size)
        faces.setInputSize(size)
        boxes = faces.detect(cv2.cvtColor(preview, cv2.COLOR_RGB2BGR))[1]
        r.update(outputs={}, accepted=False, faces=0 if boxes is None else len(boxes))
        rows.append(r)
        if r["faces"] != 1:
            continue
        x, y, a, b = map(float, boxes[0, :4])
        crop = preview[max(0, int(y+.1*b)):int(y+.9*b), max(0, int(x+.1*a)):int(x+.9*a)]
        if not crop.size:
            continue
        gray = cv2.cvtColor(crop, cv2.COLOR_RGB2GRAY)
        gray = cv2.resize(gray, (160, 160), interpolation=cv2.INTER_AREA)
        thumb = cv2.resize(preview, (256, 256))
        skin.set_tensor(skin.get_input_details()[0]["index"], thumb[None].astype(np.float32)/127.5-1)
        skin.invoke()
        mask = skin.get_tensor(skin.get_output_details()[0]["index"])[0].argmax(axis=-1) == 3
        folder = root / str(index)
        folder.mkdir()
        thumb.tofile(folder / "rgb")
        mask.tofile(folder / "mask")
        detail = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY) if max(w, h) > 640 else np.empty(0)
        detail.tofile(folder / "gray")
        meta = dict(size=size, source=[w, h], points=boxes[0, 4:14].tolist(),
                    bounds=[x/size[0], y/size[1], a/size[0], b/size[1]],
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
        if result["regions"] >= 3:
            thumb = np.fromfile(folder / "rgb", np.uint8).reshape(256, 256, 3)
            x = cv2.resize(thumb, (224, 224)).transpose(2, 0, 1)[None].astype(np.float32)/127.5-1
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
            raise RuntimeError("No public portraits available for the benchmark")
        report = dict(commit=os.getenv("GITHUB_SHA"), expected=len(PORTRAITS),
                      public_sources=[r["source"] for r in rows],
                      public_single_face_correct=sum(r["single"] for r in rows),
                      public_crop_accepted=sum(r["accepted"] for r in rows),
                      public_crop_eligible={k: sum(k in r["outputs"] for r in rows)
                                            for k in (*MODELS, *PATTERNS)},
                      labeled="No independent labels supplied. Calibration unavailable.")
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
