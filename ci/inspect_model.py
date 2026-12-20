import hashlib, io, re, urllib.request, zipfile, json
from tflite_runtime.interpreter import Interpreter

with urllib.request.urlopen("https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/1/selfie_multiclass_256x256.tflite", timeout=60) as r:
    model = r.read()
    print("SOURCE", r.headers.get("x-goog-hash"), hashlib.sha256(model).hexdigest(),len(model))
interpreter = Interpreter(model_content=model)
interpreter.allocate_tensors()
print("CONTRACT",interpreter.get_input_details(),interpreter.get_output_details())
for s in re.findall(rb'[ -~]{6,}',model):
    if re.search(rb'apache|license|copyright|https:|segmentation|normalization',s,re.I):
        print("META",s[:300])
if zipfile.is_zipfile(io.BytesIO(model)):
    z = zipfile.ZipFile(io.BytesIO(model))
    print("LABELS", [(n,z.read(n)[:240]) for n in z.namelist()])
for url in ["https://www.kaggle.com/api/v1/models/list?search=mediapipe%20image%20segmenter",
            "https://ai.google.dev/edge/mediapipe/solutions/vision/image_segmenter/index"]:
    try:
        page=urllib.request.urlopen(url,timeout=30).read().decode()
        print("URL",url, len(page))
        if "kaggle" in url:
            for m in json.loads(page)["models"]:
                for i in m["instances"]:
                    if "selfie" in str(i.get("slug")).lower():
                        print("KAGGLE",m["ref"],i["slug"],i.get("licenseName"),i.get("url"))
        else:
            for line in page.splitlines():
                if "multiclass" in line.lower() or "selfie" in line.lower() and "pdf" in line:
                    print("CARD",line[:400])
    except Exception as e:
        print("LOOKUP",str(e)[:160])
