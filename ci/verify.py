import review
import inspect_model as skin
import hashlib
import json
import re
import urllib.request
import zipfile
from pathlib import Path

REV = "48b10fa505aeb51fbd127fc60a5c660040e823b7"
BASE = f"opencv/opencv_zoo/{REV}/models/face_detection_yunet/"
NAME = "face_detection_yunet_2023mar.onnx"
ZIP = "dermis-model-bundle.zip"


def fetch(host, name):
    with urllib.request.urlopen(f"https://{host}/{BASE}{name}", timeout=60) as response:
        return response.read()


def source():
    pointer = fetch("raw.githubusercontent.com", NAME)
    match = re.search(rb"oid sha256:([a-f0-9]{64})", pointer)
    digest = match[1].decode() if match else hashlib.sha256(pointer).hexdigest()
    license_text = fetch("raw.githubusercontent.com", "LICENSE")
    if not license_text.startswith(b"MIT License") or b"2020 Shiqi Yu" not in license_text:
        raise ValueError("Unexpected license")
    return digest, license_text


if __name__ == "__main__":
    digest, license_text = source()
    with zipfile.ZipFile(ZIP) as z:
        manifest = json.loads(z.read("manifest.json"))
        data = z.read("yunet.onnx")
        review.verify(z, manifest)
        mask_sha = hashlib.sha256(z.read(skin.NAME)).hexdigest()
        terms = z.read(skin.LICENSE)
        if (manifest["version"] != 6 or manifest["detector"] != skin.DETECTOR
                or hashlib.sha256(z.read(skin.SPOTS)).hexdigest() != skin.DETECTOR["weights_sha256"] or manifest["segmentation"] != skin.CONTRACT
                or hashlib.sha256(terms).hexdigest() != manifest["segmentation_license_sha256"]
                or terms != skin.NOTICE
                or mask_sha != manifest["segmentation_sha256"] or manifest["revision"] != REV
                or manifest["sha256"] != digest or hashlib.sha256(data).hexdigest() != digest
                or manifest["input"] != [1, 3, 640, 640] or manifest["validated"] is not True
                or z.read("LICENSE") != license_text):
            raise ValueError("Incompatible model bundle")
        dest = Path("assets")
        dest.mkdir(exist_ok=True)
        for name in ("acne.onnx", "wrinkles.onnx", review.NOTICE, skin.NAME, skin.SPOTS, skin.LICENSE, "yunet.onnx", "LICENSE", "manifest.json"):
            (dest / name).write_bytes(z.read(name))

    # Ship only signed metadata and notices in Android packages.
    files = {}
    for path in sorted(dest.glob("*.onnx")):
        files[path.name] = dict(size=path.stat().st_size,
                                sha256=hashlib.file_digest(path.open("rb"), "sha256").hexdigest())
        path.unlink()
    assert set(files) == {"yunet.onnx", "segformer.onnx", "spots.onnx", "wrinkles.onnx", "acne.onnx"}
    version = re.search(r"^version: ([0-9.]+)\+", Path("pubspec.yaml").read_text(), re.M)[1]
    with open(ZIP, "rb") as stream:
        pack = dict(url=f"https://github.com/Jelofen1962/Dermis/releases/download/v{version}/{ZIP}",
                    bytes=Path(ZIP).stat().st_size,
                    sha256=hashlib.file_digest(stream, "sha256").hexdigest(), files=files)
    (dest / "pack.json").write_text(json.dumps(pack))
