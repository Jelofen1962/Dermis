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
