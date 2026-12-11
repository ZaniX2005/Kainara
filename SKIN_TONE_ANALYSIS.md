# Skin-tone analysis status

The Flutter app contains a MobileNetV2 TFLite model, but skin-tone classification remains gated. The graph uses float32 `[1,224,224,3]` RGB values in 0..255, embeds `x / 127.5 - 1`, and produces float32 `[1,3]` with Softmax. Flutter must not apply a second normalization.

The supplied Colab notebook declares output labels `dark`, `fair`, `light` and records a 71.91% test score plus one Keras/TFLite parity sample. Those saved outputs have not been independently reproduced, and the local TFLite binary has not been cryptographically tied to that notebook export. Python LiteRT inference on synthetic gradient/black/gray/white inputs yields finite, varying scores for both preserved model variants. Synthetic images do not validate skin-tone accuracy.

An earlier Android run with the previous Flutter runtime returned invalid zero outputs. Flutter migrated to `flutter_litert 4.3.0`; analyze, six focused unit tests, and debug compilation pass, but device inference has not been retested. No labeled skin-tone images were provided: `DATASET MURNI (2).zip` contains Tapis motif images. Do not display a predicted label or use model-based color recommendations until a safe Android test, export-to-binary provenance, and representative labeled validation are complete. No dummy model or heuristic substitute is used.

See [AI_MODEL.md](AI_MODEL.md), [PROGRESS.md](PROGRESS.md), and [BLOCKERS.md](BLOCKERS.md) for evidence and remaining actions.
