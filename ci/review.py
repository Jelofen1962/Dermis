"""Pinned Skintelligent classifiers. Verification also runs without ML dependencies."""
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen

MODELS = {
    "acne": ("f6ac6218b590f518d0a831472c7528b12bd53ae2",
             "973ff1be5f2142c7daa6de784f39bf5838fdbaa73e816c107a1b8dafdc35571a",
             ["level -1", "level 0", "level 1", "level 2", "level 3"]),
    "wrinkles": ("32ddddd41a7e035bbe3abbe4510e0a0ca4b6fb12",
                 "b779f987998b90193cd855eed27243fd5ebf8aa8fce7e178d7570372b50dae1c",
                 ["non-wrinkle", "wrinkle"]),
}
SHAPE = [1, 3, 384, 384]
NOTICE = "LICENSE-Skintelligent.txt"


def contract(name):
    rev, sha, labels = MODELS[name]
    return dict(repository="imfarzanansari/skintelligent-" + name, revision=rev,
                weights_sha256=sha, labels=labels, license="mit", input=SHAPE,
                output=[1, len(labels)], format="onnx-opset17-dynamic-uint8",
                preprocessing="sRGB bilinear 384x384 NCHW float32 /127.5 -1; mean logits at 224 and 384")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(url):
    with urlopen(url, timeout=180) as response:
        return response.read()


def share_weights(path):
    # The exporter aliases reused transposed weights through Identity nodes.
    # ORT quantizes only direct initializer inputs. Resolve these aliases first
    # so both resolutions use the same quantized matrices.
    import onnx

    model = onnx.load(path)
    graph = model.graph
    weights = {v.name for v in graph.initializer}
    outputs = {v.name for v in graph.output}
    aliases = {}
    keep = []
    for node in graph.node:
        for i, key in enumerate(node.input):
            if key in aliases:
                node.input[i] = aliases[key]
        if (node.op_type == "Identity" and node.input[0] in weights
                and node.output[0] not in outputs):
            aliases[node.output[0]] = node.input[0]
        else:
            keep.append(node)
    print("Shared weight aliases", len(aliases), flush=True)
    del graph.node[:]
    graph.node.extend(keep)
    onnx.save(model, path)


def export(name):
    import numpy as np
    import torch
    import onnxruntime as ort
    from onnxruntime.quantization import quantize_dynamic, QuantType
    from transformers import ViTForImageClassification

    spec = contract(name)
    repo, rev = spec["repository"], spec["revision"]
    card = json.loads(read(f"https://huggingface.co/api/models/{repo}/revision/{rev}?blobs=true"))
    item, = [f for f in card["siblings"] if f["rfilename"] == "model.safetensors"]
    if (card["sha"] != rev or card["cardData"]["license"] != "mit"
            or item["lfs"]["sha256"] != spec["weights_sha256"]):
        raise ValueError(f"{name} provenance mismatch")
    root = Path(name)
    root.mkdir(exist_ok=True)
    for file in ("config.json", "preprocessor_config.json", "model.safetensors"):
        data = read(f"https://huggingface.co/{repo}/resolve/{rev}/{file}")
        if file.endswith("safetensors") and digest(data) != spec["weights_sha256"]:
            raise ValueError("Invalid source checksum")
        (root / file).write_bytes(data)
        del data
    pre = json.loads((root / "preprocessor_config.json").read_text())
    assert all(pre[k] for k in ("do_resize", "do_normalize", "do_rescale"))
    assert pre["image_mean"] == pre["image_std"] == [.5] * 3
    assert pre["resample"] == 2 and pre["rescale_factor"] == 1/255
    assert pre["size"] == dict(width=224, height=224)
    torch.set_num_threads(2)
    torch.manual_seed(42)
    model = ViTForImageClassification.from_pretrained(
        root, local_files_only=True, use_safetensors=True,
        attn_implementation="eager", return_dict=False).eval()
    assert model.config.id2label == dict(enumerate(spec["labels"]))
    # Preserve the trained 224 view alongside the larger patch grid. Both
    # branches share the checkpoint, including the classification head.
    class TwoScale(torch.nn.Module):
        def __init__(self, backbone):
            super().__init__()
            self.backbone = backbone

        def forward(self, pixels):
            small = torch.nn.functional.interpolate(
                pixels, size=(224, 224), mode="bilinear", align_corners=False)
            # The head is affine. Projecting the mean CLS token produces the
            # same mean logits, with a single weight transpose for quantization.
            base = self.backbone.vit(small)[0][:, 0]
            large = self.backbone.vit(pixels, interpolate_pos_encoding=True)[0][:, 0]
            return self.backbone.classifier((base + large) * .5)

    model = TwoScale(model).eval()
    original = str(root / "fp32.onnx")
    path = name + ".onnx"
    dummy = torch.zeros(SHAPE)
    with torch.inference_mode():
        torch.onnx.export(model, (dummy,), original, opset_version=17,
                          input_names=["pixels"], output_names=["logits"])
    share_weights(original)
    quantize_dynamic(original, path, op_types_to_quantize=["MatMul", "Gemm"],
                     weight_type=QuantType.QUInt8)
    print("Classifier bytes", name, Path(path).stat().st_size, flush=True)
    if Path(path).stat().st_size > 110_000_000:
        raise ValueError("Unexpected duplicate or unquantized classifier weights")
    session = ort.InferenceSession(path, providers=["CPUExecutionProvider"])
    inp, = session.get_inputs()
    out, = session.get_outputs()
    assert inp.name == "pixels" and out.name == "logits"
    assert inp.type == out.type == "tensor(float)"
    assert inp.shape == SHAPE and out.shape == spec["output"]
    errors = []
    rng = np.random.default_rng(42)
    for image in (np.zeros(SHAPE, np.float32), rng.uniform(-1, 1, SHAPE).astype("float32"),
                  np.linspace(-1, 1, np.prod(SHAPE), dtype="float32").reshape(SHAPE)):
        with torch.inference_mode():
            source = torch.from_numpy(image)
            smaller = torch.nn.functional.interpolate(
                source, size=(224, 224), mode="bilinear", align_corners=False)
            base = model.backbone(smaller)[0]
            large = model.backbone(source, interpolate_pos_encoding=True)[0]
            ref = ((base + large) * .5).softmax(-1).numpy()
        logits, = session.run(None, {"pixels": image})
        prob = torch.from_numpy(logits).softmax(-1).numpy()
        assert np.isfinite(prob).all() and np.isfinite(ref).all()
        error = float(np.max(np.abs(ref - prob)))
        print("PARITY", name, error, flush=True)
        if error > .05 or (ref.max() >= .65 and ref.argmax() != prob.argmax()):
            raise ValueError("Classifier parity failed")
        errors.append(error)
    return dict(**spec, sha256=digest(Path(path).read_bytes()), max_probability_error=max(errors))


def verify(z, manifest):
    for name in MODELS:
        entry = manifest["classifiers"][name]
        if (z.getinfo(name + ".onnx").file_size > 110_000_000
                or any(entry[k] != v for k, v in contract(name).items())
                or entry["sha256"] != digest(z.read(name + ".onnx"))
                or not 0 <= entry["max_probability_error"] <= .05):
            raise ValueError("Unverified classifier")
    if z.read(NOTICE) != Path("ci", NOTICE).read_bytes():
        raise ValueError("Missing classifier terms")
