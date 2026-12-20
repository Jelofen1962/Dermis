"""Private research weights. Pin by content, never execute repository code."""
import hashlib
from urllib.request import urlopen

NAME = "segformer.onnx"
SPOTS = "spots.onnx"
LICENSE = "NOTICE-Spatial.txt"
MEAN = [.485, .456, .406]
STD = [.229, .224, .225]
SHA = "6d4e67af60ff78184745ebf74cc15163c0adc27d45cdeba31e3a03d1096fb8c3"
CONTRACT = dict(model="SegFormer MiT-B5", revision=SHA,
                url="https://huggingface.co/Xenova/face-parsing/resolve/main/onnx/model.onnx",
                weights_sha256=SHA, input=[1, 3, 1024, 1024], low_memory_side=512,
                output=[1, 1024, 1024], classes=19, mean=MEAN, std=STD, skin_labels=[1, 2],
                use="private non-commercial research")
DETECTOR = dict(model="Glowlytics YOLOv8s", input=[1, 3, 640, 640], output=[1, 5, 8400],
                url="https://huggingface.co/mufasabrownie/glowlytics-skin-models/resolve/main/acne_detector.onnx",
                weights_sha256="de7b25f3d1e2af69ee18f2b55cb6d93edf3c8dd29662a1c64cf8d903c3fa8526",
                preprocessing="sRGB letterbox 114, /255, NCHW", labels=["acne"],
                license="AGPL-3.0 in model metadata, MIT on repository card")
NOTICE = b"""Private non-commercial research only.
SegFormer MiT-B5, jonathandinu/face-parsing, ONNX by Xenova/face-parsing.
https://huggingface.co/jonathandinu/face-parsing
https://huggingface.co/nvidia/mit-b5
Trained on CelebAMask-HQ (non-commercial research and education).
Dermis adds bilinear logit resizing and byte labels.
Glowlytics detector by mufasabrownie, Ultralytics YOLOv8s.
https://huggingface.co/mufasabrownie/glowlytics-skin-models
Repository card states MIT. Embedded metadata specifies AGPL-3.0.
https://www.gnu.org/licenses/agpl-3.0.html
Do not redistribute without resolving these terms.
"""


def download(contract):
    with urlopen(contract["url"], timeout=240) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != contract["weights_sha256"]:
        raise ValueError("Unexpected weights for " + contract["model"])
    return data


def detector():
    import numpy as np
    import onnxruntime as ort

    data = download(DETECTOR)
    engine = ort.InferenceSession(data, providers=["CPUExecutionProvider"])
    inp, = engine.get_inputs()
    assert inp.name == "images" and inp.shape == DETECTOR["input"]
    assert engine.get_modelmeta().custom_metadata_map["names"] == "{0: 'acne'}"
    boxes, = engine.run(None, {"images": np.full(inp.shape, 114/255, np.float32)})
    assert list(boxes.shape) == DETECTOR["output"] and np.isfinite(boxes).all()
    assert boxes[0, 4].min() >= 0 and boxes[0, 4].max() <= 1
    return data


def acquire():
    import onnx
    from onnx import TensorProto, helper

    source = download(CONTRACT)
    model = onnx.load_from_string(source)
    graph = model.graph
    assert graph.input[0].name == "pixel_values" and graph.output[0].name == "logits"
    graph.initializer.append(helper.make_tensor("target", TensorProto.INT64, [4], [1, 19, 1024, 1024]))
    graph.initializer.append(helper.make_tensor("unused_roi", TensorProto.FLOAT, [0], []))
    graph.initializer.append(helper.make_tensor("unused_scales", TensorProto.FLOAT, [0], []))
    graph.node.extend([
        helper.make_node("Resize", ["logits", "unused_roi", "unused_scales", "target"], ["full"], mode="linear",
                         coordinate_transformation_mode="half_pixel"),
        helper.make_node("ArgMax", ["full"], ["winner"], axis=1, keepdims=0),
        helper.make_node("Cast", ["winner"], ["labels"], to=TensorProto.UINT8),
    ])
    del graph.output[:]
    graph.output.append(helper.make_tensor_value_info("labels", TensorProto.UINT8, CONTRACT["output"]))
    onnx.checker.check_model(model)
    return source, model.SerializeToString(), NOTICE


def pixels(rgb):
    import numpy as np
    x = rgb.astype(np.float32) / 255
    x = (x - np.array(MEAN, np.float32)) / np.array(STD, np.float32)
    return x.transpose(2, 0, 1)[None]


def compare(source, packaged):
    import numpy as np
    import cv2
    import onnxruntime as ort

    options = ort.SessionOptions()
    options.enable_cpu_mem_arena = False
    original = ort.InferenceSession(source, options, providers=["CPUExecutionProvider"])
    engine = ort.InferenceSession(packaged, options, providers=["CPUExecutionProvider"])
    rng = np.random.default_rng(42)
    for side in (512, 1024):
        feed = {"pixel_values": pixels(rng.integers(0, 256, (side, side, 3), np.uint8))}
        logits, = original.run(None, feed)
        assert logits.shape == (1, 19, side//4, side//4) and np.isfinite(logits).all()
        expected = cv2.resize(logits[0].transpose(1, 2, 0), (1024, 1024)).argmax(axis=2)
        labels, = engine.run(["labels"], feed)
        assert labels.dtype == np.uint8 and list(labels.shape) == CONTRACT["output"]
        assert np.mean(labels[0] != expected) < 1e-5
