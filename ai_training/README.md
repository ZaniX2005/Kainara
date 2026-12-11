# Optional 11-class ConvNeXt-Tiny training/export

This is a separate, opt-in pipeline. It never replaces the current five-output
Flutter model. It reads the original class-folder names from either an extracted
dataset directory or the supplied ZIP, creates deterministic stratified splits,
keeps identical image hashes in the same split, evaluates a held-out test set,
and exports artifacts only into a new output directory.

Install the optional training dependencies into a dedicated environment:

```powershell
python -m venv .venv-ai-training
.\.venv-ai-training\Scripts\python.exe -m pip install -r ai_training\requirements.txt
```

Native Windows TensorFlow uses CPU; current TensorFlow releases no longer
provide native-Windows CUDA support. To use the RTX 4050, a separately prepared
WSL2/CUDA training environment is required. The current laptop has 6 GiB GPU
memory and about 7.7 GiB system RAM, so batch size 8 is only a starting point;
monitor actual memory before a full run. The 2-vCPU/4-GiB VPS is not a suitable
training or local image-generation host.

Run only after reviewing the split and available disk/GPU memory:

```powershell
.\.venv-ai-training\Scripts\python.exe ai_training\train_convnext_tiny_11class.py `
  --dataset 'D:\DATASET MURNI (2).zip' `
  --output 'D:\KAINARA\Backup\convnext-11class-run-01' `
  --weights none
```

Choose `--weights imagenet` only when an Internet download of pretrained
weights is intended. The script does not run automatically and this repository
does not claim that this new model has been trained or validated. Check
`evaluation.json`, `labels.json`, `model_metadata.json`, and the exported TFLite
interpreter smoke check before considering integration. Export conversion or
runtime incompatibility terminates the run instead of replacing the installed
five-class model.
