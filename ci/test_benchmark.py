import unittest
from unittest.mock import Mock

import numpy as np

from benchmark import check_records, metrics, skin_mask, spatial_metrics, summarize


def reference(i):
    label = i % 2
    return dict(file=f"{i}.jpg", subject=str(i), tone=i // 40 + 1,
                split="calibration" if i % 40 < 20 else "test",
                labels=dict(wrinkles=label, circle=label))


def example(i):
    row = reference(i)
    label = row["labels"]["wrinkles"]
    prediction = 1 - label if i % 5 == 0 else label
    return dict(row, accepted=True, outputs=dict(
        wrinkles=[0, 9] if prediction else [9, 0], circle=prediction))


class Benchmark(unittest.TestCase):
    def test_segformer_preserves_all_labels_for_app(self):
        engine = Mock()
        labels = np.zeros((1, 1024, 1024), np.uint8)
        labels[0, 0, :19] = np.arange(19)
        engine.run.return_value = [labels]
        image = np.zeros((1024, 1024, 3), np.uint8)
        image[0, 0] = [255, 0, 128]
        mask = skin_mask(engine, image)
        np.testing.assert_array_equal(mask, labels[0])
        tensor = engine.run.call_args.args[1]["pixel_values"]
        self.assertEqual(tensor.shape, (1, 3, 1024, 1024))
        np.testing.assert_allclose(tensor[0, :, 0, 0],
                                   [(1-.485)/.229, -.456/.224, (128/255-.406)/.225], atol=1e-6)
        labels[0, 0, 0] = 19
        with self.assertRaises(ValueError):
            skin_mask(engine, image)

    def test_isolation_and_coverage(self):
        rows = [example(i) for i in range(400)]
        check_records([reference(i) for i in range(400)])
        report = summarize(rows)
        wrinkle = report["tasks"]["wrinkles"]
        self.assertAlmostEqual(wrinkle["raw"]["accuracy"], .8)
        self.assertLess(wrinkle["held_out"]["nll"], wrinkle["raw"]["nll"])
        self.assertEqual(report["by_tone"][10]["circle"]["tn_fp_fn_tp"], [8, 2, 2, 8])
        for r in rows:
            if r["split"] == "test":
                r["labels"]["wrinkles"] = 1 - r["labels"]["wrinkles"]
        rows[-1]["outputs"] = {}
        second = summarize(rows)["tasks"]["wrinkles"]
        self.assertEqual(second["temperature"], wrinkle["temperature"])
        self.assertEqual(second["eligible"], 199)
        self.assertEqual(second["test_subjects"], 200)

    def test_spatial_duplicates_and_rejected_scans(self):
        box = [.3, .4, .1, .2]
        rows = [dict(reference(i), split="test", boxes=[box], labels={}) for i in range(10)]
        check_records(rows)
        for row in rows:
            row.update(accepted=True, predicted_boxes=[box])
        rows[0].update(accepted=False, predicted_boxes=[])
        rows[1]["predicted_boxes"].append(box)
        result = spatial_metrics(rows)
        self.assertEqual(result["eligible"], 9)
        self.assertEqual(result["fp"], 1)
        self.assertEqual(result["fn"], 1)
        for key in ("precision", "recall", "f1"):
            self.assertAlmostEqual(result[key], .9)
        self.assertAlmostEqual(result["matched_mean_iou"], 1)
        with self.assertRaises(ValueError):
            check_records([dict(reference(1), boxes=[[.9, .1, .2, .2]])])

    def test_reject_bad_inputs(self):
        with self.assertRaises(ValueError):
            check_records([reference(1), dict(reference(21), subject="1")])
        with self.assertRaises(ValueError):
            check_records([dict(reference(1), tone=11)])
        with self.assertRaises(ValueError):
            check_records([dict(reference(1), labels={"acne": 5})])
        with self.assertRaises(ValueError):
            metrics([[0, float("nan")]], [0])

    def test_abstention_and_missing_support(self):
        result = metrics([[0, 0], [1, 1]], [0, 1])
        self.assertIsNone(result["displayed_accuracy"])
        self.assertEqual(result["ece"], 0)
        self.assertEqual(result["brier"], .5)
        report = summarize([example(1)])
        self.assertNotIn("temperature", report["tasks"]["wrinkles"])
        self.assertEqual(report["by_tone"][1], "insufficient subjects")


if __name__ == "__main__":
    unittest.main()
