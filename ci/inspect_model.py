"""BiSeNet ResNet34 v2 for private, non-commercial research evaluation."""
import hashlib
from urllib.request import urlopen

REV = "1d65ad3ed5df47e2b5ae1b5cc2ffe9cabe6a4855"
URL = "https://github.com/yakhyo/face-parsing/releases/download/weights/resnet34_v2.onnx"
SHA = "7db1099d5ef1a76ae9a43d123c7f1e1c41532df386e1e222220274245751ea4e"
NAME = "bisenet.onnx"
LICENSE = "NOTICE-BiSeNet.txt"
MEAN = [.485, .456, .406]
STD = [.229, .224, .225]
CONTRACT = dict(model="BiSeNet ResNet34 v2", revision=REV, url=URL, weights_sha256=SHA,
                input=[1, 3, 512, 512], output=[1, 512, 512], classes=19,
                mean=MEAN, std=STD, skin_labels=[1, 10], use="private non-commercial research")
NOTICE = b"""BiSeNet ResNet34 v2 by Yakhyokhuja Valikhujaev
https://github.com/yakhyo/face-parsing/releases/tag/weights
Dermis uses these weights for private non-commercial research and evaluation.
Training dataset: https://github.com/switchablenorms/CelebAMask-HQ
The dataset is restricted to non-commercial research. No dataset images are bundled.
Dermis adds argmax and a byte cast to the output. The upstream code license follows.

"""


def download(url):
    with urlopen(url, timeout=180) as response:
        return response.read()


def acquire():
    import onnx
    from onnx import TensorProto, helper

    source = download(URL)
    if hashlib.sha256(source).hexdigest() != SHA:
        raise ValueError("Unexpected BiSeNet ResNet34 v2 weights")
    terms = download(f"https://raw.githubusercontent.com/yakhyo/face-parsing/{REV}/LICENSE")
    if not terms.startswith(b"MIT License") or b"Yakhyokhuja Valikhujaev" not in terms:
        raise ValueError("Unexpected face-parsing license")
    model = onnx.load_from_string(source)
    graph = model.graph
    if graph.input[0].name != "input" or graph.output[0].name != "output":
        raise ValueError("Unexpected face-parsing interface")
    # Keep the 19 score planes in native memory. Only the winning label
    # crosses into Android for each pixel, reducing the result to 256 KiB.
    graph.node.extend([
        helper.make_node("ArgMax", ["output"], ["winning_class"], axis=1, keepdims=0),
        helper.make_node("Cast", ["winning_class"], ["labels"], to=TensorProto.UINT8),
    ])
    del graph.output[:]
    graph.output.append(helper.make_tensor_value_info("labels", TensorProto.UINT8, CONTRACT["output"]))
    onnx.checker.check_model(model)
    return source, model.SerializeToString(), NOTICE + terms


def pixels(rgb):
    import numpy as np
    x = rgb.astype(np.float32) / 255
    x = (x - np.array(MEAN, np.float32)) / np.array(STD, np.float32)
    return x.transpose(2, 0, 1)[None]


def compare(source, packaged):
    import numpy as np
    import onnxruntime as ort

    original = ort.InferenceSession(source, providers=["CPUExecutionProvider"])
    engine = ort.InferenceSession(packaged, providers=["CPUExecutionProvider"])
    inp, = engine.get_inputs()
    out, = engine.get_outputs()
    assert inp.type == "tensor(float)" and inp.shape[1:] == CONTRACT["input"][1:]
    assert out.type == "tensor(uint8)" and out.shape == CONTRACT["output"]
    rng = np.random.default_rng(42)
    for image in (np.zeros((512, 512, 3), np.uint8), rng.integers(0, 256, (512, 512, 3), np.uint8)):
        feed = {"input": pixels(image)}
        logits, = original.run(["output"], feed)
        assert logits.shape == (1, 19, 512, 512) and np.isfinite(logits).all()
        labels, = engine.run(["labels"], feed)
        np.testing.assert_array_equal(labels, logits.argmax(axis=1))
