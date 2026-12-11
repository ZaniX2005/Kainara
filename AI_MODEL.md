# AI model integration status

## Motif classifier (ConvNeXt-Tiny)

The Flutter project contains `assets/models/kainara_convnext_motif.tflite` (111,512,384 bytes; SHA-256 `75A5B6430FE4E9842ACBF958D262AAAB4510E54CB7BCBE26845C8839832FABD2`) and `kainara_classes.json`. The contract inspected in the graph and Flutter source is float32 `[1,224,224,3]` RGB in 0..255 to float32 `[1,5]`; preprocessing is embedded in the model. This is a five-output classifier, not an 11-output classifier for every folder in the supplied raw dataset.

The supplied ConvNeXt Colab notebook maps the five outputs to:

0. `Bintang perak - Koin50sen - Cucuk andak`
1. `Mata kibau Papa`
2. `Pucuk rebung`
3. `Pucuk rebung pink - Tajuk ayun`
4. `Selendang ketik bolak balik`

The notebook records 97.92% test accuracy in saved output. That figure has not been reproduced. The supplied ZIP has 11 source classes and 1,154 JPEG/JPEG-family images. The notebook merges two class groups and has no independent outputs for `Mata kibau mama`, `Raja tunggal`, or `raja medal`. Predictions on these unsupported source labels must not be presented as validated.

Host-side `ai-edge-litert==2.4.1` inference on one real `Bintang perak` archive image returned finite probabilities `[0.990399, 0.000152, 0.001047, 0.000568, 0.007834]` (top index 0; sum approximately 1). Inference on a real bundled Flutter photo also returned a nonzero five-class distribution, although the earlier Android run on that same asset returned all zeros. Single-image probes are diagnostics only and may include training data; they are not accuracy evidence.

## Skin Tone MobileNetV2

The current app asset is 9,553,016 bytes, SHA-256 `F6DC1C77C3A428CD73D5B65BA3FF4AB2E58520335A04B4D25B3E10F48A2FBAFC`. An older distinct variant is preserved separately (SHA-256 `7FCBA4C3E55BB72C8B96C83E61FF6B82DABA0F81CEFB60ACD653C52609490088`). Tensor contract is float32 `[1,224,224,3]` RGB 0..255 to float32 `[1,3]`; graph includes `x / 127.5 - 1` and Softmax. Do not normalize a second time.

The supplied SkinTone notebook declares class order `dark`, `fair`, `light`; its saved output reports 71.91% test accuracy and a Keras/TFLite parity sample. These are notebook records, not an independently reproduced evaluation. The notebook export has not been cryptographically linked to either local binary. Python diagnostics on synthetic inputs showed finite, varying outputs for both variants, but no actual labeled skin images were supplied for validation. The motif ZIP is not a skin-tone dataset.

## Flutter runtime status

Previous Android integration runs returned zero values under the former Flutter TFLite runtime. The Flutter project was migrated to `flutter_litert 4.3.0`. After migration, `flutter analyze --no-pub` passed, focused classifier unit tests passed 6/6, and a debug APK compiled. No Android device inference has been run with the migrated runtime; the former emulator must not be touched. The six-photo integration test remains pending a separately approved clean emulator or authorized physical device. Current signed release APK/AAB predate this migration and must be rebuilt later.

Both model features remain gated. Do not state accuracy, show class predictions, or enable color matching from these models until on-device runtime, label mapping, and representative holdout evaluation are verified. No source model or dataset was overwritten or extracted.


## Additional model inventory and retraining preparation (2026-12-10)

Read-only inventory found no valid 11-output ConvNeXt replacement. `D:\download\Backup_C\Model_AI\Downloads\best.pt` has a PyTorch ZIP checkpoint structure and static metadata identifies a YOLO-format artifact; it was not unpickled or run and has no proven 11-class ConvNeXt contract. `batik_resnet50.h5` and `batik_resnet50.weights.h5` are different ResNet50 artifacts. Six local SkinTone TFLite copies reduce to two distinct SHA-256 values; the app currently uses the `f6dc1c77...` binary, while the other copy is `7fcba4c3...`. The notebook found in Downloads documents MobileNetV2 SkinTone, not 11-class motif training.

Added `ai_training/train_convnext_tiny_11class.py` as an opt-in pipeline: it reads the original ZIP or class folders, preserves folder-name label order, makes deterministic stratified hash-grouped splits, reports per-class precision/recall/F1 and a confusion matrix, refuses output-directory overwrite, exports to a new directory, and smoke-checks TFLite input/output `[1,224,224,3]` to `[1,11]`. Synthetic pipeline tests pass. The supplied 4.6 GB dataset archive was not extracted and training was not run; no metric or new model is claimed.

Host GPU is RTX 4050 Laptop, 6,141 MiB VRAM; host RAM is about 7.7 GiB. Native Windows TensorFlow has no CUDA GPU support after TF 2.10, so current TensorFlow requires CPU or WSL2 for GPU. The optional training stack is pinned separately (`tensorflow==2.22.0`) and has not been installed. No large weights/model were downloaded.

## Quality-first data audit (2026-12-10)

The original ZIP was read-only audited by SHA-256 across all 1,154 image files. It contains **209 exact-image hash groups spanning multiple class folders**, totaling **527 file copies** in those conflicting groups. Most conflicts are among `Bintang perak`, `Cucuk andak`, and `Koin50sen`; further conflicts include `Pucuk rebung pink`/`Tajuk ayun`, and shared files in `Raja tunggal`/`Selendang ketik bolak balik`. The source ZIP was not changed. The training pipeline correctly refuses this dataset rather than silently assigning or rewriting labels. The owner must review and correct the source annotations, or provide a verified manifest defining the intended labels, before an 11-class single-label model can be trained.

The pipeline now computes inverse-frequency class weights from the training split and reports accuracy, balanced accuracy, macro-F1, per-class precision/recall/F1, support, and confusion matrix. This improves evaluation visibility but does not resolve the dataset label conflicts. Training/export was not run; there is no new model or accuracy result.

`flutter analyze --no-pub` passed on 2026-12-10. Existing focused preprocessing/output tests passed 6/6. These are source/unit checks only: no Android device is listed by ADB, so no device inference or camera/gallery end-to-end validation occurred. The scan screen still reports SkinTone analysis unavailable; this remains intentional until provenance and representative labeled validation are established.
