import json
from urllib.parse import quote
from urllib.request import urlopen

seen = set()
for term in ("acne", "skin concern", "skin analysis", "blemish", "wrinkle", "dark spot", "facial skin", "skin pore"):
    url = "https://huggingface.co/api/models?full=true&limit=100&sort=downloads&direction=-1&search=" + quote(term)
    with urlopen(url, timeout=40) as response:
        models = json.load(response)
    print("SEARCH", term, len(models))
    for model in models:
        name = model["id"]
        if name in seen:
            continue
        seen.add(name)
        licenses = [x[8:] for x in model.get("tags", []) if x.startswith("license:")]
        files = [s["rfilename"] for s in model.get("siblings", [])]
        weights = [x for x in files if x.lower().endswith((".onnx", ".tflite", ".safetensors", ".pt", ".h5"))]
        if weights and (licenses or any(x.endswith((".onnx", ".tflite")) for x in weights)):
            print("CANDIDATE", name, licenses, weights[:3])
