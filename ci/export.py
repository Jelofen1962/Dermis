import review
import inspect_model as skin
import hashlib
import json
import zipfile
from pathlib import Path

import cv2
import numpy as np
import onnxruntime as ort

from verify import NAME, REV, ZIP, fetch, source

digest, license_text = source()
model = fetch("media.githubusercontent.com/media", NAME)
if hashlib.sha256(model).hexdigest() != digest:
    raise ValueError("Model checksum mismatch")
Path("yunet.onnx").write_bytes(model)
ref = ort.InferenceSession(model, providers=["CPUExecutionProvider"])
inp, = ref.get_inputs()
shape = [1, 3, 640, 640]
assert inp.shape == shape and inp.type == "tensor(float)"
outputs = {f"{kind}_{s}": [1, (640 // s)**2, channels]
           for kind, channels in (("cls", 1), ("obj", 1), ("bbox", 4), ("kps", 10))
           for s in (8, 16, 32)}
assert {x.name for x in ref.get_outputs()} == outputs.keys()
net = cv2.dnn.readNetFromONNX("yunet.onnx")
detector = cv2.FaceDetectorYN.create("yunet.onnx", "", (640, 640), 0.8)
errors = {}
for img in (np.zeros((640, 640, 3), np.uint8),
            np.random.default_rng(42).integers(0, 256, (640, 640, 3), dtype=np.uint8)):
    blob = cv2.dnn.blobFromImage(img)
    expected = ref.run(list(outputs), {inp.name: blob})
    net.setInput(blob)
    actual = net.forward(list(outputs))
    for name, a, b in zip(outputs, expected, actual, strict=True):
        assert list(a.shape) == outputs[name] and b.shape == a.shape
        assert np.isfinite(a).all() and np.isfinite(b).all()
        np.testing.assert_allclose(a, b, atol=0.001, rtol=0.001)
        errors[name] = max(errors.get(name, 0), float(np.max(np.abs(a-b))))
    assert detector.detect(img)[1] is None
original, weights, terms = skin.acquire()
with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr(skin.NAME, weights)
    z.writestr(skin.LICENSE, terms)
with zipfile.ZipFile(ZIP) as z:
    skin.compare(original, z.read(skin.NAME))
mask_sha = hashlib.sha256(weights).hexdigest()
del original, weights
classifiers = {key: review.export(key) for key in review.MODELS}
report = dict(version=6, detector=skin.DETECTOR, classifiers=classifiers, segmentation=skin.CONTRACT, segmentation_sha256=mask_sha,
              segmentation_license_sha256=hashlib.sha256(terms).hexdigest(), revision=REV, sha256=digest, license="MIT", input=shape,
              outputs=outputs, max_abs_error=errors, validated=True, format="ONNX")
Path("manifest.json").write_text(json.dumps(report, indent=2))
with zipfile.ZipFile(ZIP, "a", zipfile.ZIP_DEFLATED) as z:
    z.writestr("yunet.onnx", model)
    z.writestr(skin.SPOTS, skin.detector())
    z.writestr("LICENSE", license_text)
    for name in classifiers:
        z.write(name + ".onnx")
    z.write(Path("ci", review.NOTICE), review.NOTICE)
    z.write("manifest.json")
with zipfile.ZipFile(ZIP) as z:
    review.verify(z, report)
print(report)
