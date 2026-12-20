import json
from urllib.request import urlopen


def read(url):
    with urlopen(url, timeout=30) as r:
        return r.read().decode()


names = [m["id"] for m in json.loads(read("https://huggingface.co/api/models?author=imfarzanansari&search=skintelligent"))]
print("SERIES", names)
for repo in dict.fromkeys(names + ["ardaygc/skin-analysis-routine", "drpauloreis/dermapro-acne-yolov8m", "Hemg/Acne-classification"]):
    try:
        m = json.loads(read("https://huggingface.co/api/models/" + repo + "?blobs=true"))
        root = f"https://huggingface.co/{repo}/raw/{m['sha']}/"
        print("ENTRY",repo, m["sha"], m.get("cardData",{}).get("license"), [(x["rfilename"], x.get("size"), x.get("lfs",{}).get("sha256")) for x in m["siblings"] if x["rfilename"] in ("model.safetensors","skin_model_fp16.onnx","acne-yolov8m.onnx","LICENSE")])
        for file in ("README.md","config.json","preprocessor_config.json"):
            if not any(x["rfilename"] == file for x in m["siblings"]):
                continue
            doc = read(root + file)
            if file == "config.json":
                doc = str({k:v for k,v in json.loads(doc).items() if k in ["architectures","id2label","image_size"]})
            print("INFO",repo,file,repr(doc[:4500]))
    except Exception as e:
        print("LOOKUP",repo,str(e))
