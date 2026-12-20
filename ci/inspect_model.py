import hashlib
import json
import urllib.request
import io
import zipfile

URL = "https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/1/selfie_multiclass_256x256.tflite"
SHA = "c6748b1253a99067ef71f7e26ca71096cd449baefa8f101900ea23016507e0e0"
REPO = "litert-community/MediaPipe-ImageSegmenter-Selfie-Multiclass"

REV = "c7b7e9e0f1e73c10a12114379077b5257e60c25c"
NAME = "selfie_multiclass_256x256.tflite"
LICENSE = "LICENSE-MediaPipe.txt"
LABELS = ["background", "hair", "body-skin", "face-skin", "clothes", "others"]
CONTRACT = dict(sha256=SHA, url=URL, revision=REV, license="apache-2.0",
                card=f"https://huggingface.co/{REPO}/tree/{REV}",
                input=[1, 256, 256, 3], output=[1, 256, 256, 6],
                dtype="float32", normalization=[127.5, 127.5], labels=LABELS)


def download(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return response.read()


def check(data):
    if hashlib.sha256(data).hexdigest() != SHA:
        raise ValueError("Invalid MediaPipe weights")
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        if archive.read("labels.txt").decode().splitlines() != LABELS:
            raise ValueError("Unexpected classes")


def acquire():
    card = json.loads(download(f"https://huggingface.co/api/models/{REPO}/revision/{REV}?blobs=true"))
    item, = [s for s in card["siblings"] if s["rfilename"] == NAME]
    if (card["sha"] != REV or card["cardData"]["license"] != CONTRACT["license"]
            or item["lfs"]["sha256"] != SHA):
        raise ValueError("MediaPipe license or revision mismatch")
    license_text = download("https://www.apache.org/licenses/LICENSE-2.0.txt")
    if b"Apache License" not in license_text or b"Version 2.0, January 2004" not in license_text:
        raise ValueError("Invalid license text")
    data = download(URL)
    check(data)
    return data, license_text


def compare(original, packaged):
    import numpy as np
    from tflite_runtime.interpreter import Interpreter, OpResolverType

    def run(data, resolver):
        engine = Interpreter(model_content=data, num_threads=1,
                             experimental_op_resolver_type=resolver)
        engine.allocate_tensors()
        inp, = engine.get_input_details()
        out, = engine.get_output_details()
        for tensor, key in [(inp, "input"), (out, "output")]:
            assert list(tensor["shape"]) == CONTRACT[key] and tensor["dtype"] == np.float32
        pixels = np.random.default_rng(42).integers(0, 256, CONTRACT["input"], dtype=np.uint8)
        engine.set_tensor(inp["index"], pixels.astype(np.float32) / 127.5 - 1)
        engine.invoke()
        result = engine.get_tensor(out["index"])
        assert np.isfinite(result).all() and np.ptp(result) > 0
        return result

    reference = run(original, OpResolverType.BUILTIN_WITHOUT_DEFAULT_DELEGATES)
    result = run(packaged, OpResolverType.AUTO)
    np.testing.assert_allclose(reference, result, atol=.003, rtol=.003)
    return float(np.max(np.abs(reference - result)))
