import hashlib
import json
import urllib.request
from tflite_support import metadata

URL = "https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/1/selfie_multiclass_256x256.tflite"
SHA = "c6748b1253a99067ef71f7e26ca71096cd449baefa8f101900ea23016507e0e0"
REPO = "litert-community/MediaPipe-ImageSegmenter-Selfie-Multiclass"

if __name__ == "__main__":
    with urllib.request.urlopen(f"https://huggingface.co/api/models/{REPO}?blobs=true",timeout=30) as r:
        m = json.load(r)
        print("CARD", m["sha"], m.get("cardData"), [s for s in m["siblings"] if s["rfilename"].endswith(".tflite")], flush=True)
    with urllib.request.urlopen(URL, timeout=60) as r:
        model = r.read()
    assert hashlib.sha256(model).hexdigest() == SHA
    print("DETAIL",metadata.MetadataDisplayer.with_model_buffer(model).get_metadata_json())
