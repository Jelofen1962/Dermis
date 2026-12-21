import hashlib
import io
import json
import unittest
import zipfile

from PIL import Image

from retest import ZONES, compare, load


class Retest(unittest.TestCase):
    def test_private_input(self):
        buf = io.BytesIO()
        photo = io.BytesIO()
        Image.new("RGB", (32, 48)).save(photo, "PNG")
        prior = dict(schemaVersion=3, image=dict(decodedWidth=32, decodedHeight=48), regions=[])
        with zipfile.ZipFile(buf, "w") as archive:
            archive.writestr("original.png", photo.getvalue())
            archive.writestr("analysis.json", json.dumps(prior))
        data = buf.getvalue()
        self.assertEqual(load(data, hashlib.sha256(data).hexdigest())[0], photo.getvalue())
        with self.assertRaises(ValueError):
            load(data, "0"*64)

    def test_spatial_repeat(self):
        box = [.3, .4, .02, .02]
        spot = dict(type="spot", bboxNormalized=box)
        regions = [dict(id=z, detections=[spot, spot] if z == "left" else None,
                        eligibleForDetailedAnalysis=True) for z in ZONES]
        scan = dict(audit=dict(left=dict(strong=True, spot=[box])))
        self.assertEqual(compare(regions, scan, scan),
                         dict(removed=1, added=0, limited=False, expanded=False))
        with self.assertRaises(ValueError):
            compare(regions, scan, {})
        with self.assertRaises(ValueError):
            compare(regions, {}, {})
        other = dict(audit=dict(right=dict(strong=True, spot=[box])))
        with self.assertRaises(ValueError):
            compare(regions, other, other)
        scan["audit"]["left"]["strong"] = False
        self.assertTrue(compare(regions, scan, scan)["limited"])


if __name__ == "__main__":
    unittest.main()
