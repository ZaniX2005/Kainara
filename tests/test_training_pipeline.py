import tempfile
import unittest
import zipfile
from pathlib import Path

from ai_training.train_convnext_tiny_11class import (
    _classification_metrics,
    discover_dataset,
    split_by_class_and_hash,
)


class TrainingDatasetPipelineTests(unittest.TestCase):
    def test_metrics_include_per_class_and_macro_quality_measures(self):
        metrics = _classification_metrics([0, 0, 1, 1], [0, 1, 1, 1], ["A", "B"])

        self.assertEqual(metrics["accuracy"], 0.75)
        self.assertEqual(metrics["balanced_accuracy"], 0.75)
        self.assertEqual(metrics["macro_f1"], 0.7333333333333334)
        self.assertEqual(metrics["per_class"]["A"]["support"], 2)

    def _make_zip(self, root: Path, cross_class_duplicate: bool = False) -> Path:
        dataset = root / "dataset.zip"
        labels = [f"Tapis class {index:02d}" for index in range(11)]
        with zipfile.ZipFile(dataset, "w") as archive:
            for label_index, label in enumerate(labels):
                for image_index in range(6):
                    if cross_class_duplicate and label_index == 1 and image_index == 0:
                        content = b"0:0"
                    else:
                        content = f"{label_index}:{image_index}".encode("ascii")
                    archive.writestr(
                        f"DATASET/{label}/image-{image_index}.jpg",
                        content,
                    )
        return dataset

    def test_split_preserves_source_labels_and_keeps_exact_duplicates_together(self):
        with tempfile.TemporaryDirectory() as temporary:
            source = self._make_zip(Path(temporary))
            labels, entries = discover_dataset(source)
            self.assertEqual(len(labels), 11)
            self.assertEqual(entries[0].label, labels[0])

            splits = split_by_class_and_hash(entries, seed=42)
            self.assertEqual(sum(len(rows) for rows in splits.values()), 66)
            for label in labels:
                self.assertTrue(all(any(row.label == label for row in splits[name])
                                    for name in ("train", "validation", "test")))

            locations = {}
            for split_name, rows in splits.items():
                for row in rows:
                    locations.setdefault(row.digest, set()).add(split_name)
            self.assertTrue(all(len(split_names) == 1 for split_names in locations.values()))

    def test_rejects_same_image_hash_assigned_to_two_classes(self):
        with tempfile.TemporaryDirectory() as temporary:
            source = self._make_zip(Path(temporary), cross_class_duplicate=True)
            with self.assertRaisesRegex(ValueError, "multiple class folders") as raised:
                discover_dataset(source)
            self.assertIn("1 exact-image hash groups", str(raised.exception))
            self.assertIn("Resolve source annotations", str(raised.exception))


if __name__ == "__main__":
    unittest.main()

