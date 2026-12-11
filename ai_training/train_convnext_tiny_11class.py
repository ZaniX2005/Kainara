"""Train and export a fresh 11-class ConvNeXt-Tiny model.

This script never overwrites the five-class production model. It accepts either
an extracted class-folder dataset or the original ZIP and writes all artifacts
to a new, explicitly selected output directory.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import random
import zipfile
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Iterator


IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".bmp"}
EXPECTED_CLASSES = 11
IMAGE_SIZE = (224, 224)


@dataclass(frozen=True)
class DatasetEntry:
    path: str
    label: str
    digest: str


def _sha256(stream) -> str:
    digest = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(chunk)
    return digest.hexdigest()


def discover_dataset(source: Path) -> tuple[list[str], list[DatasetEntry]]:
    """Read image paths and exact source-folder labels without extracting ZIPs."""
    entries: list[DatasetEntry] = []
    if source.is_file() and source.suffix.casefold() == ".zip":
        with zipfile.ZipFile(source) as archive:
            members = [
                info for info in archive.infolist()
                if not info.is_dir()
                and PurePosixPath(info.filename).suffix.casefold() in IMAGE_SUFFIXES
            ]
            for info in members:
                label = PurePosixPath(info.filename).parent.name
                with archive.open(info) as stream:
                    digest = _sha256(stream)
                entries.append(DatasetEntry(info.filename, label, digest))
    elif source.is_dir():
        for path in sorted(source.rglob("*")):
            if path.is_file() and path.suffix.casefold() in IMAGE_SUFFIXES:
                with path.open("rb") as stream:
                    digest = _sha256(stream)
                entries.append(DatasetEntry(str(path), path.parent.name, digest))
    else:
        raise ValueError("Dataset must be an existing folder or ZIP archive.")

    labels = sorted({entry.label for entry in entries}, key=lambda value: (value.casefold(), value))
    if len(labels) != EXPECTED_CLASSES:
        raise ValueError(
            f"Expected exactly {EXPECTED_CLASSES} image-class folders; found {len(labels)}."
        )
    counts = defaultdict(int)
    for entry in entries:
        counts[entry.label] += 1
    too_small = {label: count for label, count in counts.items() if count < 6}
    if too_small:
        raise ValueError("Every class needs at least six images for train/validation/test splits.")

    entries_for_hash: dict[str, list[DatasetEntry]] = defaultdict(list)
    for entry in entries:
        entries_for_hash[entry.digest].append(entry)
    conflicts = [
        group for group in entries_for_hash.values()
        if len({entry.label for entry in group}) > 1
    ]
    if conflicts:
        sample = conflicts[0]
        sample_labels = ", ".join(sorted({entry.label for entry in sample}, key=str.casefold))
        raise ValueError(
            f"Found {len(conflicts)} exact-image hash groups "
            f"({sum(len(group) for group in conflicts)} files) assigned to "
            f"multiple class folders. Example labels: {sample_labels}. "
            "Resolve source annotations before training; labels are never rewritten."
        )
    return labels, entries


def split_by_class_and_hash(
    entries: list[DatasetEntry], seed: int, train_fraction: float = 0.70,
    validation_fraction: float = 0.15,
) -> dict[str, list[DatasetEntry]]:
    """Make deterministic, stratified splits while keeping exact duplicates together."""
    grouped: dict[str, dict[str, list[DatasetEntry]]] = defaultdict(lambda: defaultdict(list))
    for entry in entries:
        grouped[entry.label][entry.digest].append(entry)

    result = {"train": [], "validation": [], "test": []}
    for class_index, label in enumerate(sorted(grouped, key=lambda v: (v.casefold(), v))):
        groups = list(grouped[label].values())
        random.Random(seed + class_index).shuffle(groups)
        if len(groups) < 3:
            raise ValueError(f"Class {label!r} has fewer than three unique image groups.")
        n_validation = max(1, round(len(groups) * validation_fraction))
        n_test = max(1, round(len(groups) * (1 - train_fraction - validation_fraction)))
        if n_validation + n_test >= len(groups):
            raise ValueError(f"Not enough unique images to split class {label!r}.")
        assignments = {
            "validation": groups[:n_validation],
            "test": groups[n_validation:n_validation + n_test],
            "train": groups[n_validation + n_test:],
        }
        for split, selected_groups in assignments.items():
            result[split].extend(entry for group in selected_groups for entry in group)

    return result


def _iter_records(source: Path, entries: list[DatasetEntry]) -> Iterator[tuple[bytes, int]]:
    label_order = sorted({entry.label for entry in entries}, key=lambda value: (value.casefold(), value))
    label_index = {label: index for index, label in enumerate(label_order)}
    if source.is_file() and source.suffix.casefold() == ".zip":
        with zipfile.ZipFile(source) as archive:
            for entry in entries:
                yield archive.read(entry.path), label_index[entry.label]
    else:
        for entry in entries:
            yield Path(entry.path).read_bytes(), label_index[entry.label]


def _classification_metrics(y_true, y_pred, labels: list[str]) -> dict:
    matrix = [[0 for _ in labels] for _ in labels]
    for actual, predicted in zip(y_true, y_pred):
        matrix[int(actual)][int(predicted)] += 1
    per_class = {}
    for index, label in enumerate(labels):
        true_positive = matrix[index][index]
        false_positive = sum(row[index] for row in matrix) - true_positive
        false_negative = sum(matrix[index]) - true_positive
        precision = true_positive / max(1, true_positive + false_positive)
        recall = true_positive / max(1, true_positive + false_negative)
        f1 = 2 * precision * recall / max(1e-12, precision + recall)
        per_class[label] = {
            "support": sum(matrix[index]),
            "precision": precision,
            "recall": recall,
            "f1": f1,
        }
    total = sum(sum(row) for row in matrix)
    recalls = [per_class[label]["recall"] for label in labels]
    f1_scores = [per_class[label]["f1"] for label in labels]
    return {
        "accuracy": float(sum(matrix[index][index] for index in range(len(labels))) / max(1, total)),
        "balanced_accuracy": float(sum(recalls) / max(1, len(recalls))),
        "macro_f1": float(sum(f1_scores) / max(1, len(f1_scores))),
        "confusion_matrix": matrix,
        "labels": labels,
        "per_class": per_class,
        "test_count": total,
    }


def train(args: argparse.Namespace) -> Path:
    try:
        import numpy as np
        import tensorflow as tf
    except ImportError as error:
        raise RuntimeError(
            "Install the pinned optional training dependencies from ai_training/requirements.txt."
        ) from error

    source = args.dataset.resolve()
    labels, entries = discover_dataset(source)
    splits = split_by_class_and_hash(entries, seed=args.seed)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)

    class_counts = {
        split: {label: sum(1 for item in rows if item.label == label) for label in labels}
        for split, rows in splits.items()
    }
    # The source archive is materially imbalanced. Weight each class inversely
    # to its training support so the 22-image class is not drowned out by the
    # 137-image class. Metrics still report per-class outcomes and macro scores.
    train_counts = class_counts["train"]
    total_train = sum(train_counts.values())
    class_weights = {
        index: total_train / (len(labels) * train_counts[label])
        for index, label in enumerate(labels)
    }

    def make_dataset(split: str, training: bool):
        rows = splits[split]

        def generator():
            yield from _iter_records(source, rows)

        dataset = tf.data.Dataset.from_generator(
            generator,
            output_signature=(
                tf.TensorSpec(shape=(), dtype=tf.string),
                tf.TensorSpec(shape=(), dtype=tf.int32),
            ),
        )

        def decode_image(image_bytes, label):
            image = tf.io.decode_image(image_bytes, channels=3, expand_animations=False)
            image.set_shape([None, None, 3])
            image = tf.image.resize(image, IMAGE_SIZE, antialias=True)
            return tf.cast(image, tf.float32), tf.one_hot(label, len(labels))

        dataset = dataset.map(decode_image, num_parallel_calls=tf.data.AUTOTUNE)
        cache_file = output / f"{split}.cache"
        dataset = dataset.cache(str(cache_file))
        if training:
            dataset = dataset.shuffle(
                min(len(rows), 2048), seed=args.seed, reshuffle_each_iteration=True
            )
        return dataset.batch(args.batch_size).prefetch(tf.data.AUTOTUNE)

    weights = "imagenet" if args.weights == "imagenet" else None
    base = tf.keras.applications.ConvNeXtTiny(
        include_top=False,
        weights=weights,
        input_shape=(*IMAGE_SIZE, 3),
        pooling="avg",
        include_preprocessing=True,
    )
    base.trainable = weights is None
    inputs = tf.keras.Input(shape=(*IMAGE_SIZE, 3), dtype=tf.float32)
    features = base(inputs, training=False)
    features = tf.keras.layers.Dropout(0.25)(features)
    outputs = tf.keras.layers.Dense(len(labels), activation="softmax", name="motif_classes")(features)
    model = tf.keras.Model(inputs, outputs, name="kainara_convnext_tiny_11class")
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=args.learning_rate),
        loss="categorical_crossentropy",
        metrics=["accuracy"],
    )

    train_data = make_dataset("train", training=True)
    validation_data = make_dataset("validation", training=False)
    test_data = make_dataset("test", training=False)
    callbacks = [
        tf.keras.callbacks.EarlyStopping(
            monitor="val_loss", patience=5, restore_best_weights=True
        ),
        tf.keras.callbacks.ModelCheckpoint(
            filepath=str(output / "best.keras"),
            monitor="val_loss",
            save_best_only=True,
        ),
    ]
    model.fit(
        train_data,
        validation_data=validation_data,
        epochs=args.epochs,
        callbacks=callbacks,
        class_weight=class_weights,
    )
    model = tf.keras.models.load_model(output / "best.keras")

    true_labels = []
    predicted_labels = []
    for image_batch, label_batch in test_data:
        probabilities = model(image_batch, training=False).numpy()
        if not np.isfinite(probabilities).all():
            raise RuntimeError("Evaluation produced non-finite values; refusing export.")
        true_labels.extend(np.argmax(label_batch.numpy(), axis=1).tolist())
        predicted_labels.extend(np.argmax(probabilities, axis=1).tolist())

    metrics = _classification_metrics(true_labels, predicted_labels, labels)
    metrics["split_counts"] = class_counts
    metrics["class_weights"] = {
        labels[index]: weight for index, weight in class_weights.items()
    }
    metrics["seed"] = args.seed
    metrics["weights"] = args.weights
    (output / "evaluation.json").write_text(
        json.dumps(metrics, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    model.save(output / "model_11class.keras")

    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    converter.optimizations = []
    tflite_bytes = converter.convert()
    interpreter = tf.lite.Interpreter(model_content=tflite_bytes)
    interpreter.allocate_tensors()
    input_info = interpreter.get_input_details()[0]
    output_info = interpreter.get_output_details()[0]
    if list(input_info["shape"]) != [1, *IMAGE_SIZE, 3]:
        raise RuntimeError(f"Unexpected TFLite input shape: {input_info['shape']}.")
    if list(output_info["shape"]) != [1, EXPECTED_CLASSES]:
        raise RuntimeError(f"Unexpected TFLite output shape: {output_info['shape']}.")
    interpreter.set_tensor(input_info["index"], np.zeros((1, *IMAGE_SIZE, 3), dtype=np.float32))
    interpreter.invoke()
    sample_output = interpreter.get_tensor(output_info["index"])
    if not np.isfinite(sample_output).all() or not np.any(sample_output != 0):
        raise RuntimeError("TFLite smoke inference failed; refusing export.")
    (output / "model_11class.tflite").write_bytes(tflite_bytes)

    (output / "labels.json").write_text(
        json.dumps(
            {"index_to_label": {str(index): label for index, label in enumerate(labels)}},
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    metadata = {
        "architecture": "ConvNeXtTiny",
        "class_count": len(labels),
        "input": {"shape": [1, *IMAGE_SIZE, 3], "dtype": "float32", "range": "0..255"},
        "output": {"shape": [1, len(labels)], "dtype": "float32", "activation": "softmax"},
        "quantized": False,
        "preprocessing": "ConvNeXt Keras embedded preprocessing; RGB float32 0..255",
        "training_source": str(source),
        "training_weights": args.weights,
        "metrics_file": "evaluation.json",
    }
    (output / "model_metadata.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    return output


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset", type=Path, required=True, help="11-class folder or source ZIP")
    parser.add_argument("--output", type=Path, required=True, help="New, non-existing output directory")
    parser.add_argument("--weights", choices=("none", "imagenet"), required=True,
                        help="imagenet downloads pretrained weights; none trains from scratch")
    parser.add_argument("--epochs", type=int, default=30)
    parser.add_argument("--batch-size", type=int, default=8)
    parser.add_argument("--learning-rate", type=float, default=0.0001)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    if args.epochs < 1 or args.batch_size < 1 or args.learning_rate <= 0:
        parser.error("epochs, batch-size, and learning-rate must be positive")
    return args


if __name__ == "__main__":
    destination = train(parse_args())
    print(f"Artifacts written to: {destination}")
