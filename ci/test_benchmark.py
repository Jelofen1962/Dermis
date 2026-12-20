import unittest

from benchmark import check_records, metrics, summarize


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
