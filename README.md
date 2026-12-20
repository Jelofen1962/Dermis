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
