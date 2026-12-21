# Dermis

Android builds and model validation run exclusively on GitHub-hosted runners.
Keep model weights, user photos, signing keys and generated build output out of Git.
Only the model export and Flutter build workflows belong in this repository.

## Persian Android MVP · 1.9

The interface is right-to-left. The bundled variable Vazirmatn font comes
from Google Fonts under the SIL OFL (see fonts/OFL.txt). The supplied
emoji font is used for the welcome only. The editorial portrait is a
generated illustration, never a scan result. The daily ring shows completed
routine steps. The technical PDF and machine-readable keys remain in English.

On first launch, enter a name and optionally choose an avatar. Review
automatic private history storage before continuing. Change either setting
under **من**. The local display name and avatar stay separate from the
optional skincare fields. The app uses its no-backup directory.
The system camera receives a temporary grant to a private cache file.
A scan requires battery saver to be off. While scanning, the screen stays
on in the foreground. Android short-service protection and the CPU wake
lock are bounded to 150 seconds. Leaving the app does not guarantee recovery
from process death. Cancel discards the result before history storage.
An in-flight model operation may need to finish before dismissal.

### Device handover checks

- Check the welcome font, timed feature reveal, profile edit and restart.
- With battery saver on, verify that both capture paths are blocked. Turn it
  off and check camera cancellation, portrait rotation and a gallery scan.
  Switch apps during processing. Verify that success, rejection and cancellation
  release the wake lock and only successful scans appear in history.
- Compare two entries, delete one, disable auto-save and check manual storage.
- Try a response with the two example lines below. Confirm product cards,
  review the plan and accept replacement. Check off a step and change dates.
  Reminders start off. Test denial, granting permission, changing time,
  reboot and disabling alerts. Android may defer delivery under idle policies.
- Confirm that GapGPT is hidden until enabled, and cancel the final send dialog
  to verify that no portrait is sent. Use only authorized test data.

## Portrait regions

Choose a single well-lit, front-facing photo. Tap a region to isolate it,
All to restore the map, or switch off the overlay to view the original.
Left and right refer to the displayed image. Clear photo removes the current
preview and map. History is optional. Clearing the current photo leaves
saved analyses and exported PDFs intact.

This build is for **private, non-commercial research and evaluation**.
[SegFormer MiT-B5](https://huggingface.co/jonathandinu/face-parsing)
uses CelebAMask-HQ. [Xenova](https://huggingface.co/Xenova/face-parsing)
provides the ONNX conversion. [Glowlytics](https://huggingface.co/mufasabrownie/glowlytics-skin-models)
provides the YOLOv8s weights. Its card says MIT and the file metadata says
AGPL-3.0. Preserve both notices. Resolve terms before any distribution.

YuNet supplies five landmarks. SegFormer assigns one of 19 labels per pixel.
Dermis uses skin (1) and nose (2), and excludes glasses, brows, eyes, hair,
lips and other labels. The contours are semantic masks with approximate
landmark-relative subdivisions. See [scan audit and retest guide](SCAN-AUDIT.md).

GitHub Actions publishes one standalone 7z archive per ABI and another for
the AAB and build report. Extract the arm64-v8a APK for most phones.
Each archive uses LZMA2 at level 9 and is checked against the signed files.
The Flutter workflow accepts a successful main model export run ID.
Builds use temporary debug keys, so installing over a previous build may
fail. Uninstalling erases local history and recommendations.

## Appearance measurements

Android decodes upright sRGB up to 24 MP and 8192 pixels per side. A separate
640-pixel thumbnail locates the face. The display and optional portrait JPEG
retain the decoded dimensions. Color, mask and maps share a 1024 × 1024
grid in normalized image coordinates. SegFormer normally takes 1024 × 1024
RGB. A 32-bit process, low-memory flag or less than 3200 MiB available selects
512 × 512 parsing. In both paths the graph bilinearly interpolates all
19 logits to 1024 before selecting labels. CI compares these labels against
the source model and a separate OpenCV resize. Small inputs cannot gain
detail by enlargement. Read the recorded dimensions before interpreting a scan.

Color is mean CIELAB under D65. Relative redness subtracts the mean a*
of eligible regions. Cheek difference is CIE76 on the two mean colors.
Three within-region rings at radii 3, 7 and 13 estimate local background.
Lightness differences reduce the weight of samples across sharp edges
when subtracting broad illumination changes
from local L* residuals. Tone variation is their RMS. Color spread adds
squared a* and b* deviations before averaging and taking the square root.
Dark area counts residuals below −4.5 L*. Texture is the fraction of
nonuniform 8-neighbor binary patterns with a 2 L* noise threshold.
Roughness averages absolute neighbor differences at offsets of one and three cells.

The app rejects poor framing, exposure and focus. It excludes likely
reflections and very dark samples, halves support in moderate shadow, and requires 256 mapped pixels across the face,
100 usable pixels and 40 complete neighborhoods per reported region,
and at least 55% usable parsed skin. Sample quality is a heuristic based on
exposure, focus, neighborhood count and usable coverage. These thresholds
are uncalibrated. White balance, light, makeup, resolution and device image
processing affect results. Do not infer melanin, oil production or disease.

## Spatial spot detection

A dedicated YOLOv8s detector scans the face and four overlapping crops of
the decoded image. It uses five 640 × 640 inputs with aspect-preserving
padding. A center must land on usable measured skin. Scores below 0.20
are dropped and non-maximum suppression merges boxes at IoU 0.40.
Across different views, nested boxes also merge when at least 90% of the
smaller area overlaps and each center offset is at most 25% of the smaller
span on that axis. Higher scores win, with earlier views breaking ties.
These thresholds are provisional. See [Phase 12](SCAN-AUDIT.md#phase-12-private-retest).
Open **Model spot candidates** to inspect them. These uncalibrated candidates
can overlap local color and texture groups. Never add those counts.

## Experimental photo patterns

After quality checks, at least three measured regions enable the whole-photo
classifiers. They take a bilinear 384 × 384 view of the measurement image scaled
to [-1, 1]. Each ViT averages logits from a 224 × 224 view and a 384 × 384
view with interpolated positional embeddings. Both use the same trained
weights. The larger view is experimental and may change predictions.
The classifiers run sequentially offline. Only
temporary model weights pass through private cache. A runtime failure leaves
measurements available and labels the classifier outputs unavailable.

The MIT-licensed imfarzanansari Skintelligent checkpoints are pinned in
ci/review.py. Both are converted on GitHub Actions to dynamically quantized
ONNX. The five blemish outputs correspond in order to checkpoint labels
level -1 through level 3. No sixth class exists in these weights. The two
wrinkle outputs correspond to non-wrinkle and wrinkle. The top softmax score
is displayed from 60% upward. This cutoff is heuristic and scores are
uncalibrated. Synthetic parity checks verify export fidelity only. Neither
model has been validated by Dermis on a representative portrait dataset.

Use Local patterns to circle nearby groups of similar pixels in the five
regions. The circles are independent of classifier output. They use local
CIELAB contrast, irregular texture and elongated dark group shapes. Groups
smaller than four pixels (six for texture) are suppressed. These estimates
can reflect shadows, hair or makeup. A dark spot is not evidence of a lesion,
scar or pore. Lines need not be wrinkles. These visual estimates cannot establish a diagnosis. No training or fine-tuning is performed.

## Experimental detail patterns

Choose a sharp original photo in even light. Select a pattern under Local
patterns to circle candidates. Filter by region and open the report for
counts, area fractions and separate left and right under-eye measurements.
Unavailable means the sample did not qualify. Zero means no matches in
eligible samples.

- Pore-like dots and pitted texture use a temporary grayscale image capped
  at 3072 pixels on its longest side, without enlargement. The face needs
  at least 200 pixels between eyes. The app searches for local minima with
  two surrounding rings scaled to eye spacing. Small contrasting dots and
  broader depressions with asymmetric rim brightness are separate patterns.
  Neither confirms actual pores, depth, acne scars or their cause.
- Pigmentation-like area counts darker, more yellow patches relative to the
  local background (at least 5 L* darker and 2 b* higher, at most 6 a* redder).
  It excludes the under-eye bands and groups smaller than 12 pixels.
- Both bands must have comparable coverage and a near-frontal pose.
  Each band needs at least 20 usable samples and 16 adjacent pairs.
  Darkness is the same-side cheek median L* minus band mean L*. Negative
  values mean a brighter band. Roughness is mean absolute adjacent L*
  difference. Dark area includes all samples at least 6 L* below the cheek
  median. Dark circle markers require groups of at least 12 such pixels.

Higher resolution changes the image area covered by local neighborhoods.
Measurements and counts are not directly comparable to earlier builds.

All detail patterns require good regional quality and 100 usable non-eye
samples. Fine detail requires 400 eligible centers. The skin mask and
color measurements remain on the 1024 grid. Hair, shadows, makeup, noise
and compression can imitate these patterns. Thresholds are experimental.
Synthetic tests exercise detection logic only. No representative labeled
portrait validation has been performed. No extra models are downloaded.

## Interactive maps

Tap Explore skin maps on a measured portrait. Pinch or pan, tap a skin
region or select a region in the menu. The image button toggles the original
at the same zoom. The Original slider moves a split comparison across the
image. Reset zoom returns the portrait to fit.

The viewer uses the 1024 × 1024 measurement grid. Redness is a* minus the
local mean. Tone is absolute deviation from local mean L*. Both require
at least eight valid ring samples. Texture averages
absolute L* differences with eight neighbors. Shine shows positive lightness
above the face median, including suspected reflections. Sampling support
multiplies local usable fraction, zone coverage, exposure and focus factors.
Glare and near-black pixels receive zero support. Values outside each color scale are
clipped for display only. Fewer than 20 samples suppress the selected map.
Unmeasured skin remains transparent. These are uncalibrated image statistics.

The five parent regions include 14 landmark-based subdivisions. Forehead
includes temples, cheeks include below-eye bands and the chin group includes
jawline and perioral samples. The T-zone groups upper and central forehead, bridge and
nose tip and sides. The U-zone is the remaining sampled skin. Boundaries are approximate.
The maps do not detect individual pores or establish pigment or oil levels.

## Experimental reports

After a successful measurement, choose View report and save PDF. The report
covers all five parent regions regardless of map filters. Limited samples
retain descriptive measurements. The summary separates model candidates,
red and dark group density, local tone variation, surface contrast,
pigmentation-like area and usable coverage. Averages weight eligible
regions equally. Older history entries can still show a legacy index.

A report contains the local analysis time, sample quality, methods,
regional measurements, mark counts, classifier outputs and source revisions.
It contains no portrait, coordinates or image path. Saving uses Android's
document picker. The chosen provider may sync files, so use a local folder
for private storage. Clearing a photo does not delete exported documents.
CI validates a synthetic PDF generated from artificial colors and labels.

## Phase 9 evaluation on GitHub Actions

Model export publishes `portrait-evaluation/benchmark.json` and an Actions
summary. The public check compares YuNet's face count with one expected face
per NASA official portrait. It reports source availability, how many fixed
upper-center crops yield measurements, and eligibility for each pattern.
A second view uses original resolution when available and a face-centered
square 1.65 times the longer detected face dimension, clipped to the image.
These views reuse subjects. Never pool them as independent observations.
Source IDs in the report refer to https://images.nasa.gov/details/ followed
by the ID. NASA supplies the portraits only. It has no role in this evaluation.
No cosmetic labels or skin tones are inferred from the subjects. The ten
synthetic colors in the Flutter tests check measurement behavior only.

### Independent accuracy and calibration

For a labeled evaluation, run Model export manually from main with repository
secrets `PORTRAIT_URL` (short-lived HTTPS link to an approved ZIP) and
`PORTRAIT_SHA256` (lowercase hex digest of that archive). Only provide images
and annotations cleared for processing on GitHub-hosted runners and publication
of aggregate metrics. No credentials, photos or annotation files belong in Git.
Without both secrets the default run cannot estimate classification accuracy.
The runner rejects partial configuration, duplicate subjects and duplicate
decoded images. Use one sRGB JPEG or PNG per subject (up to 24 MP and 16 MiB,
2,000 subjects and 1 GiB total compressed). Include a root `labels.json` array:

```json
[
  {"file":"001.jpg","subject":"s01","split":"calibration","tone":4,"labels":{"acne":2,"wrinkles":1}},
  {"file":"002.jpg","subject":"s02","split":"test","tone":7,"labels":{"pore":1,"pit":0,"pigment":1,"circle":0}}
]
```

Use independent human annotations. Exclude training subjects and assign
subjects to calibration or test before scoring. Tone is an externally annotated
Monk Skin Tone category (1–10). Acne indices 0–4 map in order to the five
checkpoint labels from level -1 to level 3. Wrinkles use 0 for non-wrinkle
and 1 for wrinkle. Phase 8 labels record absence (0) or presence (1) anywhere
in the relevant facial regions of visible dots, pits, darker warm patches
and under-eye dark areas. Omit unknown labels. These targets do not assess
cause, localization, counts or clinical severity.

The runner uses Pillow and OpenCV to approximate Android decoding and resizing,
the exported model weights, and the app's Dart quality, region and detail code.
Metrics include eligible and labeled counts, confusion matrices (reference
rows, predicted columns), top-class accuracy, ten-bin
expected calibration error, multiclass Brier score, negative log likelihood,
and accuracy and count at the app's 60% display threshold. Binary patterns
include confusion counts in TN, FP, FN, TP order. Each temperature minimizes
calibration-set log loss over 81 log-spaced values from 0.25 to 4. The same
temperature applies across all test groups. Only the held-out results should
be used to assess calibration. No temperature is automatically deployed.

The report withholds metrics below 10 eligible test subjects and skips fitting
below 10 calibration examples per class. These are reporting floors, not
evidence of representativeness. Verify class balance, subgroup coverage, label
agreement and device effects before drawing conclusions. A successful build
alone does not establish accuracy or parity across skin tones.


## Phase 10 history and progress

History auto-save is enabled at setup unless switched off. Each successful
scan saves a re-encoded JPEG preview and analysis together. With auto-save
off, choose **ذخیره‌ی عکس و نتیجه** on the results page to save manually.
The archive contains no original path, landmark coordinates or per-pixel maps.

Open **History** for the newest entries first. Tap one to review it or
select two and tap **Compare**. The earlier analysis appears first. Pinch
to zoom both previews together. Measurements can be compared even without
photos. Use **View progress** to chart an individual measurement for the
whole photo or a region, oldest first. Missing values stay unavailable.
Change uses the first and last available values. Percentage differences
are percentage points. Check region coverage, sample quality, lighting,
pose and distance before interpreting a change. These comparisons describe
images and cannot establish improvement or deterioration in skin health.

Use an entry's menu to rename or delete it. **Delete all history** requires
confirmation. Deleting entries removes their saved previews, leaving the
original photos and exported files untouched. History uses Android's
app-private no-backup directory. No cloud sync or account is required.
Uninstalling or clearing app data removes history. The research builds
use temporary signing keys. If installing a newer APK requires uninstalling,
save any needed PDF reports first. PDFs cannot restore history.

## Phase 11 recommendations

Tap **راهنما** in the floating navigation or **راهنمای هوش مصنوعی** after analysis.
Choose the current analysis or a saved entry. The default contains only
that analysis. Earlier measurements, your optional skincare profile, current
skin maps and the selected portrait preview are separate opt-ins. Each earlier
portrait requires an additional opt-in. Combined previews are limited to
8 MiB. History does not retain maps.

### Get files and prompt

This is the default route and works offline. Review the content, then use
**Download all files** to save a ZIP with analysis.json, report.pdf and
prompt.txt. The current analysis adds schema version 3 provenance,
map scales, rejection flags and individual normalized boxes. Saved
entries retain summary data only. **Region mask and model boxes** adds
transparent PNG overlays. For GapGPT that switch also opts into sending
the detailed detections. Optional selections add history.json, profile.json, PNG maps
and JPEG portraits. The current report uses the standard PDF. Archived
entries use a summary of the saved measurements. **Share files** saves
the ZIP first, then opens the Android share sheet. A cloud storage provider
may sync it. Extract the files if your AI does not accept ZIP archives.
Attach the chosen inputs and use **Copy prompt** for the instructions.
Only share data you are comfortable disclosing to that service.

### Use GapGPT API

Enable **اتصال به GapGPT** in **من** first. The API screen asks for a key each time. **Load models** makes an authenticated
GET request to https://api.gapgpt.ir/v1/models with no analysis attached.
If discovery is unavailable, enter the exact chat model ID manually. Choose
a vision-capable model for any images. Review the prompt, JSON and images.
**Send request** confirms a potentially billable POST to /v1/chat/completions.
There is no automatic retry. The key stays out of stored data and exports.
Dermis does not send files to a different host on redirects. Model capabilities vary and Dermis
cannot verify whether a search took place or guarantee citation accuracy.
The service and upstream model provider may retain submitted information.

### Routine calendar

The offline prompt and GapGPT use the same Persian daily step format.

```text
صبح | شوینده | با آب ولرم بشور
شب | مرطوب‌کننده | لایه‌ای نازک بزن
```

The complete response remains readable even if it has no recognized steps.
Review the extracted product cards before replacing the calendar. Replacement
clears checkmarks and turns both reminders off. Imported routines persist
independently of saved responses. Weekly and conditional advice belongs in
free text. The date picker follows the Gregorian calendar in Persian.

### Review and manage responses

Use **Import AI response** to paste or open UTF-8 plain text up to 60,000
characters. Responses are linked to the selected analysis time. Save
explicitly to retain one or export a PDF. Use **Recommendation history**
to review, compare two responses or delete individual entries. Saved
recommendations may quote profile or analysis details. Deleting a profile
or an analysis does not delete responses or files already exported.
Profiles and recommendations are stored separately in the app-private
no-backup directory. Uninstalling or clearing app data removes local copies.
All responses are unverified suggestions for research, not diagnoses.
