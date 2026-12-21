# Dermis 1.8 scan audit

## Schema 3 checks

- The Android document picker decodes the chosen file directly in sRGB. Source and decoded dimensions appear in the report. Images up to 24 MP and 8192 pixels on either axis keep their resolution. Larger images scale down to those limits. The preview JPEG is created after analysis. If the source itself is 452 × 678, select the camera original from device storage. No processing step can recover the missing pixels.
- Start with **Combined candidates**. Each retained YOLO box contributes once. A red or dark group whose center lies inside a box and whose rectangle overlaps it by at least 50% of the group area supports the highest-IoU qualifying box. Each other color group must cover at least four grid cells and the larger of three decoded pixels or a disk 1% of eye spacing in diameter. These are provisional filters. Counts across layers overlap.
- Live JSON includes `sourceIds` on fused candidates and `belowSizeFloor` for rejected groups. Compare `maps/detections.png`, `maps/fused.png` and `maps/excluded.png` with the upright original. The segmentation PNG stores each parser class as grayscale 12 times its ID. Skin and nose have intensities 12 and 24. The region mask applies landmark exclusions.
- Usability divides valid samples by assigned parsed skin. Window coverage measures parsed skin in landmark windows before semantic nose reassignment. Core coverage estimates the fraction of a smaller expected skin area actually parsed there. Below 70% limits detailed analysis. These cores are geometric approximations and require validation across poses.
- A cheek gap of 10 L* or 20 percentage points of shadow limits color comparisons and withholds bilateral under-eye readings. Both eyes need enough segmented area near their landmarks. This is a visibility check and can miss closed eyes. Positive darkness means darker than the cheek. Wide pigmentation-like patches require warmer and darker samples than opposing neighbors on at least two axes.
- The private benchmark accepts optional `boxes` in each labels.json record. Use an array of normalized upright [x, y, width, height] rectangles for all visible red and dark candidates. An empty array labels a negative. Omit the field for unannotated photos. Use unique subjects and split before tuning. At least ten labeled test subjects are required for aggregate metrics. Matching uses descending IoU at 0.50, each box once. Rejected captures count as misses. Public portraits measure coverage only. No private annotations are stored here.
- Research use only. The detector card and embedded AGPL terms conflict. The face parser also has non-commercial restrictions. Do not treat successful checks as permission to distribute or commercialize these models.

## Recheck the same photograph

1. Keep the source photo and previous export privately. If Android asks you to uninstall a previous research build, save needed reports first. Uninstalling erases the app's local history.
2. Select the original using **Choose photo**. Record the displayed dimensions. Use even light, a relaxed expression and a frontal view. Wait for measurements and model results.
3. Under **Local patterns**, compare **Combined candidates** with **Model spot candidates**, **Red areas** and **Dark spots** separately. Switch to the original to check misses and false alarms. Compare the forehead, cheeks, chin, sides of nose and upper lip first. The same mark can appear in more than one layer.
4. Open **AI recommendations**, select **Current**, leave **All maps and boxes in offline ZIP** on and optionally select **Portrait preview**. Use **Get files and prompt**. On that screen, **Include original file in ZIP** copies the selected document unchanged, including any location or camera metadata. It supports JPEG, PNG, WebP, HEIC, HEIF and AVIF up to 20 MiB while the document remains accessible. Leave this off for sharing. No key is required.
5. Extract the analysis ZIP. The Android installer downloads are separate 7z archives. Use the inspection table below. Saved history entries deliberately keep compact measurements and optional JPEGs. Use a fresh scan for coordinates and masks.

| Check | Where to look | What to flag |
|---|---|---|
| Input loss | `analysis.json` → `image`, optional `photos/original.*` and `photos/portrait.jpg` | If the input was 1024 × 1536, check that both original and decoded dimensions match. A smaller original means the picker supplied a smaller document or the decoder reported smaller bounds. Check EXIF orientation. |
| Inference | `image.parserSide`, `grid`, `models`, `detectorAvailable`, `processingMs` | Measurements should be 1024 × 1024. Flag unavailable models and unexpected low-memory parsing. Processing time excludes time in the picker. |
| Coverage | `maps/regions.png`, `regionMask.rgb`, `regions[].subregionsPx` | Stretch the square mask to the upright portrait dimensions. Flag transparent skin, missed sides, neck contamination, hair, lips and eyes marked as skin. |
| Missed spots | `maps/model-boxes.png`, `regions[].detections` | Check whether the point is excluded, lacks sample support or is in eligible skin without a box. Empty detections mean no matches among eligible types. Null means the region was withheld. |
| Coordinates | `bboxNormalized`, `centerEyeDistances`, `view` | Multiply x and width by upright width, y and height by upright height. Origin is top left. Compare box edges with the PNG. The app draws padded circles for visibility. |
| False positives | `confidence`, `support`, `areaGridPx`, `localDeltaA`, `localAbsDeltaL` | Flag model boxes on glare, hair and shadow edges, and duplicate boxes on a single mark. Model scores are uncalibrated. Heuristics have null confidence. Pixel areas count connected cells only. |
| Lighting | `qualityMetrics`, `values`, `maps/support.png`, `maps/red.png` | Compare cheek lightness, shadow and support. Check if a mark disappears on the darker side. A valid measurement can still be biased. |
| Repeatability | History → Compare and Progress | Repeat the same document, then make independent captures with fixed distance, light and camera settings. Compare eye spacing, focus, pose and exposure before comparing counts. Keep generations separate. |

For a useful issue report, record the app version, device and ABI, source and decoded sizes, parser side, elapsed time, region, detection ID or missing center (x,y), expected behavior and observed result. Include the relevant JSON excerpt. Keep photos, GPS data, API keys and private profile fields out of public issues.

## Historical 1.7 findings and fixes

| Priority | Finding | Change and remaining check |
|---|---|---|
| Critical | Color and masks used a 512 grid. Only fine grayscale used the larger decode. The old 1536 preview cap alone cannot explain a 452 × 678 export from 1024 × 1536. | A 1024 grid, optional original and decoded-size JPEG separate the image stages. The 3072 long-edge decode cap remains. Test picker variants. |
| Critical | A whole-photo classifier cannot produce boxes. Fixed local thresholds missed subtle contrast. | A dedicated [YOLOv8s detector](https://huggingface.co/mufasabrownie/glowlytics-skin-models) runs on five overlapping views. Filter centers by usable skin, merge duplicate boxes, and inspect local color groups separately. Check recall and false positives on independent labels. |
| Critical | Landmark windows dropped perioral skin, nose sides and large parts of cheeks and jaw. | [SegFormer MiT-B5](https://huggingface.co/jonathandinu/face-parsing) replaces BiSeNet. Fourteen subregions use dense semantic labels and landmark guards. Boundaries remain approximate. This does not implement a 3D mesh or canonical UV map. |
| Critical | Averaging near-saturated fractions concealed sparse marks. | The report separates density, tone variation, pigmentation-like area, texture and usable fraction. Legacy history remains readable. |
| High | Median-relative shadow rejection removed potentially useful samples. | Three locally weighted LAB rings reduce cross-edge influence. Moderate shadow halves support. Very dark pixels and likely glare remain excluded. Compare against the original. |
| High | Individual findings lacked coordinates and scores. | Live offline JSON lists normalized boxes, representative cell, subregion and local evidence. Detection confidence exists only for learned boxes. Scores do not estimate clinical probability. |
| High | Pigmentation used regional medians and could follow uneven light. | Local LAB contrast and connected patches replace the regional baseline. This remains a color heuristic. Validate with independently outlined patches. |
| High | Missing dimensions, provenance and quality details made failures hard to reproduce. | Schema 2 includes model hashes, thresholds, selected map scales, sampling gaps, timing and quality. Null ICC marks missing repeatability evidence. |
| Further | Texture used only immediate neighbors. | Contrast uses one- and three-cell offsets. Test noise, smoothing and camera sharpening. |
| Further | An isolated under-eye band could be reported alone. | Require frontal landmark offsets, comparable bilateral bands, usable cheek references and support on both sides. Test occlusions, glasses and tilted poses. |
| Further | No independent spatial validation set accompanied this review. | Synthetic regressions and CI model checks cover plumbing. Manual annotations across skin tones, cameras and lighting remain necessary. |
| Further | Historical comparisons could mix different lighting, crop and model generations. | Store acquisition measures and export eye-relative centers for comparison. Automatic image registration and controlled-capture verification remain open. |

## Validation still required

The original review is a single-photo observation. The source photograph and reference annotations were not in the repository. No measured improvement on that photograph or population-level accuracy can be inferred from these changes.

For a blinded evaluation, freeze the detector thresholds before inspecting held-out cases. Separate subjects between development and evaluation. Have independent reviewers label visible candidates and draw skin and pigmentation masks, then adjudicate disagreements. Use one-to-one matching of boxes at a declared IoU threshold such as 0.50. Count duplicate predictions as false positives. Include rejected photos and missing measures in the coverage report. Report precision, recall and F1, pixel IoU, usable reference-skin coverage and absolute-agreement ICC for repeated controlled captures with confidence intervals, overall and by acquisition group. The proposed 85% precision and recall, 90% skin IoU and coverage, 75% pigmentation IoU and 0.90 ICC remain targets.

## Phase 12 private retest

Fine-detail sampling assigns each native pixel by its center, including on
non-integer grid scales. Cross-view detection now checks near-concentric
nested boxes as well as IoU. The live export records both thresholds.
These changes require visual review for missed adjacent marks.

1. Keep the previous spatial export and camera original private. Prepare a ZIP
   with exactly two top-level files, `original.jpg` or `original.png` (20 MiB
   maximum, up to 24 MP and 8192 px per side) and `analysis.json` (8 MiB
   maximum, schema 2 or 3 with detections, from that same photo). Confirm
   identity yourself. The ZIP checksum protects transfer, and matching
   dimensions alone cannot establish identity. For different decoded sizes
   use the manual input-loss check above.
2. Only with permission to process this portrait on GitHub-hosted runners,
   configure repository Actions secrets `RETEST_URL` (short-lived signed
   HTTPS download) and `RETEST_SHA256` (lowercase ZIP digest). Select
   **Model export → Run workflow → main** and enable the private comparison.
   Remove the secrets and revoke the URL after the run. Ordinary pushes
   use synthetic regressions and public evaluation without this input.
3. The runner repeats inference and Dart measurement twice. It checks
   exact agreement of the recorded outputs, retention of measured regions
   and detailed eligibility. It matches prior and current model boxes in
   shared regions one-to-one at IoU ≥ 0.50. A change triggers a review
   warning. Logs expose check status, never the photo, box coordinates or
   counts. Temporary private inputs and measurements are excluded from artifacts.
4. Complete the same-photo checklist above with the resulting Android build.
   The runner approximates Canvas with OpenCV and uses full-resolution parsing.
   It cannot verify the document picker, low-memory fallback or device rendering.
   Record misses, duplicates and false alarms against the original privately.
   Agreement with a previous prediction does not establish accuracy.
