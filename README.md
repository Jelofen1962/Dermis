# Dermis

Android builds and model validation run exclusively on GitHub-hosted runners.
Keep model weights, user photos, signing keys and generated build output out of Git.
Only the model export and Flutter build workflows belong in this repository.

## Portrait regions

Choose a single well-lit, front-facing photo. Tap a region to isolate it,
All to restore the map, or switch off the overlay to view the original.
Left and right refer to the displayed image. Clear photo removes the current
preview and map. No photos or region measurements are saved by Dermis.

YuNet supplies the eye, nose and mouth landmarks. Google MediaPipe Selfie Multiclass v1
(Apache 2.0) provides the face-skin class. Dermis intersects its mask with
five landmark-relative regions. The model stays in its original TFLite format.
The bundle carries both licenses and the model card revision. Eye, brow and lip margins are approximate.
The mask can miss skin or include hair, makeup or background, especially
with occlusion, unusual lighting or head rotation. These are visual guides
only. No skin health or disease classification is performed.

The Flutter workflow accepts the successful main model export run ID for
manual builds. For most phones download the arm64-v8a artifact and extract
the APK. Builds use temporary Android debug keys, so installing over a prior
build signed by another runner can fail.

## Appearance measurements

Select a region or expand its row below the photo. The app measures the
same 256 × 256 sRGB image used for segmentation, in a Dart worker isolate.
Color is mean CIELAB under D65. Relative redness subtracts the mean a*
of eligible regions. Cheek difference is CIE76 on the two mean colors.
An 11 × 11 within-region moving average removes broad lighting changes
from local L* residuals. Tone variation is their RMS. Color spread adds
squared a* and b* deviations before averaging and taking the square root.
Dark area counts residuals below −6 L*. Texture is the fraction of
nonuniform 8-neighbor binary patterns with a 2 L* noise threshold.
Roughness averages absolute neighbor differences on that same grid.

The app rejects poor framing, exposure and focus. It excludes likely
shadows and reflections, requires 256 mapped pixels across the face,
100 usable pixels and 40 complete neighborhoods per reported region,
and at least 55% usable area. Sample quality is a heuristic based on
exposure, focus, neighborhood count and usable coverage. These thresholds
are uncalibrated. White balance, light, makeup, resolution and device image
processing affect results. Do not infer melanin, oil production or disease.

## Experimental photo patterns

After quality checks, at least three measured regions enable the whole-photo
classifiers. They take the same sRGB thumbnail as the mask, resized bilinearly
to 224 × 224 and scaled to [-1, 1]. Both run sequentially offline. Only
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
smaller than four pixels (nine for texture) are suppressed. These estimates
can reflect shadows, hair or makeup. A dark spot is not evidence of a lesion,
scar or pore. Lines need not be wrinkles. These visual estimates cannot establish a diagnosis. No training or fine-tuning is performed.

## Experimental detail patterns

Choose a sharp original photo in even light. Select a pattern under Local
patterns to circle candidates. Filter by region and open the report for
counts, area fractions and separate left and right under-eye measurements.
Unavailable means the sample did not qualify. Zero means no matches in
eligible samples. These measurements do not affect the consistency index.

- Pore-like dots and pitted texture use a temporary grayscale image capped
  at 1920 pixels on its longest side, without enlargement. The face needs
  at least 200 pixels between eyes. The app searches for local minima with
  two surrounding rings scaled to eye spacing. Small contrasting dots and
  broader depressions with asymmetric rim brightness are separate patterns.
  Neither confirms actual pores, depth, acne scars or their cause.
- Pigmentation-like area counts darker, more yellow patches relative to the
  regional median (at least 5 L* darker and 2 b* higher, at most 6 a* redder).
  It excludes the under-eye bands and groups smaller than 12 pixels.
- Each under-eye band needs at least 20 usable samples and 16 adjacent pairs.
  Darkness is the same-side cheek median L* minus band mean L*. Negative
  values mean a brighter band. Roughness is mean absolute adjacent L*
  difference. Dark area includes all samples at least 6 L* below the cheek
  median. Dark circle markers require groups of at least 12 such pixels.

All detail patterns require good regional quality and 100 usable non-eye
samples. Fine detail requires 400 eligible centers. The skin mask and
color measurements remain on the 256 grid. Hair, shadows, makeup, noise
and compression can imitate these patterns. Thresholds are experimental.
Synthetic tests exercise detection logic only. No representative labeled
portrait validation has been performed. No extra models are downloaded.

## Interactive maps

Tap Explore skin maps on a measured portrait. Pinch or pan, tap a skin
region or select a region in the menu. The image button toggles the original
at the same zoom. The Original slider moves a split comparison across the
image. Reset zoom returns the portrait to fit.

The viewer uses the 256 × 256 segmentation grid. Redness is a* minus the
local mean. Tone is absolute deviation from local mean L*. Both require
at least 20 usable samples in an 11 × 11 neighborhood. Texture averages
absolute L* differences with eight neighbors. Shine shows positive lightness
above the face median, including suspected reflections. Sampling support
multiplies local usable fraction, zone coverage, exposure and focus factors.
Glare and shadows receive zero support. Values outside each color scale are
clipped for display only. Fewer than 20 samples suppress the selected map.
Unmeasured skin remains transparent. These are uncalibrated image statistics.

The five parent regions include 12 landmark-based subdivisions. Forehead
includes temples, cheeks include below-eye bands and the chin group includes
jawline samples. The T-zone groups upper and central forehead, bridge and
nose tip. The U-zone is the remaining sampled skin. Boundaries are approximate.
The maps do not detect individual pores or establish pigment or oil levels.

## Experimental reports

After a successful measurement, choose View report and save PDF. The report
covers all five parent regions regardless of map filters. Limited samples
retain descriptive measurements. Each scored region needs good sample
quality and 100 valid local comparisons. At least three qualifying regions
are needed for the overall index. Equal-weight components are the fractions
within 6 L* of local lightness, at most 6 a* above local redness and uniform
binary texture patterns. The photo index averages qualifying region indices
on a 0-100 scale. This is an experimental description of image uniformity.
It has no validated relationship to health, age, severity or treatment.

A report contains the local analysis time, sample quality, indices, methods,
regional measurements, mark counts, classifier outputs and source revisions.
It contains no portrait, coordinates or image path. Saving uses Android's
document picker. The chosen provider may sync files, so use a local folder
for private storage. Clearing a photo does not delete exported documents.
CI validates a synthetic PDF generated from artificial colors and labels.
