# Dermis technical guide

[Project overview](README.md) · [Design and motion](style.md) · [Scan audit](SCAN-AUDIT.md)

Android builds and model validation run exclusively on GitHub-hosted runners.
Keep model weights, user photos, signing keys and generated build output out of Git.

## Android application

The native interface follows **شکوفه**, the third design. [style.md](style.md) defines the reference layouts, product artwork, RTL behavior and motion. The floating pill opens Home, Calendar and Photo Analysis. Tap the avatar for profile editing, history, provider settings and saved plans. Use the vertical selector on the photo for regions and layers. Scroll below the analysis sheet to start another scan, request guidance or export a detailed report.

| Surface | Behavior |
| --- | --- |
| Home | The percentage measures completed daily steps. Tap a product to toggle its step or hold for directions. Before the first scan, the portrait is an illustration and the adjacent card offers camera and gallery. |
| Scan | Face location, segmentation, local measurements and classifiers run on device. A cancellation discards the current session after any in-flight native operation finishes. |
| Guide | One validated response from Aimony Gemini with a required image. No prompt clipboard, ZIP sharing, file imports or arbitrary provider selection. |
| Calendar | Solar Hijri display with Persian digits. The month picker uses Jalali years and months. Existing storage keys remain Gregorian. Tap the heading for another date and the bell for the selected period. Reminders start off. Android may defer notifications in idle mode. |
| History | Saves previews and measurements privately when enabled. The technical PDF stays English. |

### Returning to a session

- Startup opens the newest valid saved preview. Full history loads on demand. The million-pixel region pass runs on a worker isolate. Flutter creates drawing paths from the worker's rectangles on demand. Model inputs, weights and thresholds are unchanged.
- Private local checkpoints keep the current tab, scroll positions, date, period, selected region and metric, comparison pair, chart choices, guide and saved answers. A deleted scan loses its linked answers. Restarting never resumes a camera capture, unsaved scan, provider request or pending confirmation. Live overlays stay in memory.
- Smart scans use three optional questions. Historical answers retain their stable IDs. The guide allows users to review, change or skip the current answers before upload.
- Replacement is offered only for a newer Smart scan less than three hours after the last valid Smart scan. A dismissal keeps both. Replacement saves the new entry first, keeps the old title and then deletes the prior entry and its linked plan. Removing the active plan resets today's schedule. If the new save fails the old scan remains.
- The launcher and full-screen startup use the supplied [icon.png](icon.png). Three first-run previews introduce the app before profile setup.

### Compare the interface concepts

The reference site uses illustrative numbers. The app uses measured tone consistency, texture regularity, possible shine, local red contrast and dark spot counts. A dash indicates a missing measurement. Live scans can show region markers. Local measurement history keeps the image and measurements without face coordinates, so reopening a stored photo after restart gives a summary without markers.

The [Flutter rendering test](test/bloom_test.dart) uses the reference portrait and sample data to check both 390 × 806 and 320 × 700 layouts. Setting `BLOOM_PREVIEW=true` on the GitHub Actions runner also produces PNGs. The app uses `path_drawing` to render the original icon paths and `shamsi_date` to convert displayed dates.

[The Persian preview](design/index.html) shares the sample portrait and routine across three designs. **مروارید** emphasizes daily progress, **دفترچه** pairs large portraits with Markazi Text, and **شکوفه** uses dimensional product illustrations. On a wide screen the three views appear side by side. Use the floating navigation to focus on one view and «کنار هم» to return. On a phone, switch views with the floating navigation. Try checking a step, changing the day, or selecting a photo marker. The sample data resets on reload. The bell simulates a reminder and never schedules notifications.

The preview uses the existing portrait and Vazirmatn files. The GitHub Actions preview bundle also embeds the two display fonts and their licenses. The preview works offline with its bundled resources. The design selector changes only the preview.

### GitHub Actions build

A push to main that changes application or build files starts [Model export](.github/workflows/model-export.yml). A successful export triggers [Flutter build](.github/workflows/flutter-build.yml) using the same revision. The runners prepare Flutter 3.32.8, Java 17, Android 35 and the verified model bundle. The app targets Android 9 or newer. The launcher, FileProvider, scan service and alarm receiver are declared in the checked-in Android manifest. The rest of the Android host is generated in CI.

All interface text uses the bundled Vazirmatn variable font with multiple weights. Package verification also checks the OFL notice. The original HTML design reference keeps its original type.

Tabs mount on first visit. Hidden tabs pause animations and defer care updates. The history and guide screens share a metadata snapshot loaded on a worker and invalidated by saves, renames and deletions.

Android retains the RGB buffer until classification or cancellation. A Dart worker receives the native arrays, extracts regions, measures the photo and packs heatmap channels. Layer changes convert a single channel into RGBA on a worker. Rapid changes discard stale results. Comparison previews use a bounded display decode. The underlying scan and saved JPEG retain their original resolution.

### Optional photo models

From 2.6, GitHub Actions verifies the original export and produces a signed-in-package asset named `pack.json` with a version-specific GitHub Release URL, sizes and SHA-256 values. The APK and AAB checks reject ONNX files and the model ZIP. The release workflow verifies and publishes the same ZIP used by the Android archive test.

The user initiates the download. GitHub receives the file request without any photo, answers or other profile data. Android streams into a temporary directory under private no-backup storage. It checks available storage, file names, lengths and SHA-256 digests before renaming the directory. Cancelling or retrying discards partial data. Retry starts from the beginning. Compatible files survive app restarts. The switch in فضای من persists independently of the files and blocks new local measurements when disabled. Existing results and the calendar stay available. The basic guide can use selected answers alone.

 On 64-bit devices outside Android's low-RAM class, non-segmentation sessions up to 32 MiB per model can be reused until memory pressure or activity destruction. The large segmentation session closes after each use.

Product art is rasterized per size and pixel density. The photo view caches five 512 × 512 masks and changes their tint on selection. The display decode follows screen density up to 2048 pixels wide. The map view uses a 2048-pixel decode. These limits apply only to display. For frame timing, compare UI and raster times on the same physical phone in profile mode during startup, tab changes, scrolling and region selection. Widget checks verify texture reuse and decode targets but cannot measure device FPS.

### Network and privacy

Dermis generates optional guides with `gemini-4-hydrogen-medium` via Aimony. Every request requires separate opt-in. Online sends a re-encoded JPEG up to 1600 pixels on the long side and the structured prompt. Smart also sends region measurements, quality, classifier results and available model metadata plus optional answers for that scan. Raw masks, device history, unrelated profile data and local file paths are excluded. The relay does not write uploads to disk. Aimony retention has not been verified. No head-to-head accuracy claim has been validated.

The Smart upgrade on a live Online result reuses the already resized JPEG. To measure the full-resolution original, select it again in Smart. Archived Online results can enable the models for a new scan. Older measurements without a saved photo can still be viewed but cannot generate a new guide.

Deploy [the relay](server/guide.mjs) on Node 22 or later. Set `AIMONY_API_KEY` to a rotated credential in the deployment environment. The relay listens on loopback by default, on port 8787. Put it behind your HTTPS gateway and apply access controls suitable for the evaluation audience. Apply a 12 MiB body limit at the gateway. The process also caps concurrency and accepts up to `GUIDE_DAILY_LIMIT` upstream calls per UTC day. The default is 100. This in-memory limit resets on process restart. Configure a provider spending limit for shared deployments.

Set the GitHub Actions repository variable `DERMIS_GUIDE_URL` to the HTTPS endpoint ending in `/v1/guide` before building. The relay is used when no direct key is configured. The relay uses the fixed Aimony `/v1/ask` endpoint and sends multipart `prompt`, `model` and optional `image` fields. Builds with AIMONY_API_KEY supplied as a Dart define use the fixed multipart endpoint directly. Both scan modes use the same configured connection. Authentication errors leave the previous plan intact. The direct client refuses redirects. A retake response leaves the previous plan intact.

### Response contract

The relay returns a JSON object for validation by the app.

```json
{
  "explanation": {
    "summary": "نور عکس یکدست نیست.",
    "why": "سایه می‌تونه روی مقایسه‌ی رنگ اثر بذاره.",
    "caution": "قبل از استفاده، محصول جدید رو روی بخش کوچکی امتحان کن."
  },
  "products": [
    {"id":"p1","kind":"spf","name":"ضدآفتاب","reason":"محافظت در برابر آفتاب"},
    {"id":"p2","kind":"cream","name":"مرطوب‌کننده","reason":"کمک به حفظ رطوبت"}
  ],
  "routine": [
    {"period":"am","time":"08:00","product":"p1","use":"طبق راهنمای محصول استفاده کن."},
    {"period":"pm","time":"21:00","product":"p2","use":"یک لایه‌ی سبک بزن."}
  ]
}
```

The Mirror guide displays the portrait and a swipeable stack for the summary, observations, routines and products. A five-second hint runs once when visible, unless motion is reduced. The optional `regions` array supports up to three distinct entries. Each has a zone (cheek, forehead or nose), Persian title and note. Online scans can include approximate normalized x/y positions measured from the upper left of the image. These positions are part of the saved online guide. Smart scans use only local, in-memory map centers to place markers. When positions are unavailable, the card menu remains usable. Older guides without regions retain the summary, routine and products.

Three optional questions cover skin type, sensitivity and care goal. Users can finish or edit them before generating a Smart guide. The loading sweep uses a temporary thumbnail from the face detector or the selected online image. The rounded portrait keeps the scan animation inside the frame and respects reduced motion. Online camera and gallery scans work with battery saver enabled. Smart scans and Smart rescans still require battery saver to be off. Local processing reports measured progress and network requests highlight preparation, interpretation and routine saving without an estimated percentage.

 Products have unique IDs from p1 to p8. Both routine periods are required and ordered by 24-hour time. A failed response preserves the existing plan. Calendar displays product names and times, with usage instructions in a bottom sheet.

### Finding a saved plan
Open **تاریخچه** and choose **برنامه‌ی ذخیره‌شده** on the scan, or open its detail page and choose **برنامه‌ی مراقبت این عکس**. Previewing a guide leaves the calendar unchanged. Apply it explicitly to keep completed matches by time of day, category and product name. With history auto-save disabled, a confirmed plan still saves independently of the photo. Find it under **راهنما**. Deleting the active guide returns the calendar to the starter routine. Earlier days with recorded checkmarks keep their steps.

### Device acceptance

- Check onboarding, variable type, RTL navigation, reduced motion and large text on a narrow phone.
- Try the camera and picker with battery saver both on and off. Switch apps during a scan. Check wake-lock release after success, failure and cancellation. The Android short service and CPU lock are bounded to 150 seconds.
- Review profile editing, comparison, deletion and restart. Test cancelling generation and disconnecting midway. Confirm both preserve the previous routine.
- Check a valid plan, time changes, reminder permission denial, reboot and disabling notifications. Test provider connections only with authorized inputs. Automated relay and client tests use simulated responses.

## Portrait regions

Choose a single well-lit, front-facing photo. Tap a region to isolate it,
All to restore the map, or switch off the overlay to view the original.
Left and right refer to the displayed image. Clear photo removes the current
preview and map. History is optional. Clearing the current photo leaves
saved analyses and exported PDFs intact.

This build is for **private, non-commercial research and evaluation**. All rights reserved by JelofenTheDev. Commercial use requires the creator’s prior permission. Third-party components remain subject to their own licenses.
[SegFormer MiT-B5](https://huggingface.co/jonathandinu/face-parsing)
uses CelebAMask-HQ. [Xenova](https://huggingface.co/Xenova/face-parsing)
provides the ONNX conversion. [Glowlytics](https://huggingface.co/mufasabrownie/glowlytics-skin-models)
provides the YOLOv8s weights. Its card says MIT and the file metadata says
AGPL-3.0. Preserve both notices. Both notices apply to the redistribution review.

YuNet supplies five landmarks. SegFormer assigns one of 19 labels per pixel.
Dermis uses skin (1) and nose (2), and excludes glasses, brows, eyes, hair,
lips and other labels. The contours are semantic masks with approximate
landmark-relative subdivisions. See [scan audit and retest guide](SCAN-AUDIT.md).

GitHub Actions uploads each signed APK, the AAB and the JSON build report directly.
The release workflow checks the hashes against the report before publishing.
Choose the arm64-v8a APK for most phones.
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
The classifiers run sequentially offline. A runtime failure leaves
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
portrait validation has been performed. These patterns need no additional download beyond the photo pack.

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

Open **تاریخچه** for the newest entries first. Tap one to review it or
tap **مقایسه** and choose two Online or Smart entries in any order.
The earlier entry appears on the right. After confirmation the app sends
selected measurements or observations and available previews as a single
1280 × 800 PNG with empty space for missing photos. A text-only pair omits
the image. The chart shows qualitative AI estimates for tone consistency,
texture, redness and spots. Each row includes an explanation. Uncertain
results carry no direction. A separate request sends just the comparison
for a morning and evening guide. The guide is saved as a separate preview
and only changes the calendar on explicit application.

For two Smart entries, open **جزئیات اندازه‌گیری‌ها** to compare locally. Pinch
to zoom both previews together. Measurements can be compared even without
photos. Use **روند تغییرات** to chart an individual measurement for the
whole photo or a region, oldest first. Missing values stay unavailable.
Change uses the first and last available values. Percentage differences
are percentage points. Check region coverage, sample quality, lighting,
pose and distance before interpreting a change. These comparisons describe
images and cannot establish improvement or deterioration in skin health.

Use an entry's menu to rename or delete it. **حذف کل تاریخچه** requires
confirmation. Deleting entries removes their saved previews, leaving the
original photos and exported files untouched. History uses Android's
app-private no-backup directory. No cloud sync or account is required.
Uninstalling or clearing app data removes history. The research builds
use temporary signing keys. If installing a newer APK requires uninstalling,
save any needed PDF reports first. PDFs cannot restore history.


## Saved plans

The app writes validated plans under the local analysis ID. A new response for that ID replaces the previous version. The active routine and previous days with recorded checkmarks persist separately from JPEG previews. Deleting a scan removes its linked guide. Previously completed calendar days retain their step snapshots. Clearing application storage removes local data. Data created by older manual recommendation tools is never automatically uploaded.
