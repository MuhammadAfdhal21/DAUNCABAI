from __future__ import annotations

import json
import math
import threading
from dataclasses import dataclass
from io import BytesIO
from pathlib import Path
from typing import Any

import numpy as np
from ai_edge_litert.interpreter import Interpreter
from PIL import Image, ImageOps, UnidentifiedImageError


PROJECT_ROOT = Path(__file__).resolve().parents[2]
MODEL_PATH = PROJECT_ROOT / "assets" / "models" / "mobilenetv2_cabai_embedding.tflite"
CLASS_NAMES_PATH = PROJECT_ROOT / "assets" / "models" / "class_names.json"
FOREST_PATH = PROJECT_ROOT / "assets" / "models" / "random_forest_severity_final_flutter.json"

DISEASE_CLASSES = (
    "Bacterial_Spot",
    "Cercospora_Leaf_Spot",
    "Curl_Virus",
    "Healthy_Leaf",
    "Nutrition_Deficiency",
    "Powdery_Mildew",
)
SEVERITY_CLASSES = ("Berat", "Ringan", "Sedang")
SEVERITY_RESPONSE_CLASSES = ("Sehat", "Ringan", "Sedang", "Berat")
IMAGE_SIZE = (224, 224)
EMBEDDING_SIZE = 1280
FEATURE_COUNT = EMBEDDING_SIZE + len(DISEASE_CLASSES)
MIN_LEAF_LIKE_COLOR_RATIO = 0.025


class InvalidImageError(ValueError):
    pass


class UnsupportedImageContentError(ValueError):
    pass


class ModelConfigurationError(RuntimeError):
    pass


@dataclass(frozen=True)
class DiseasePrediction:
    disease: str
    confidence_percent: float
    disease_index: int
    embedding: np.ndarray


@dataclass(frozen=True)
class SeverityPrediction:
    label: str
    probabilities: dict[str, float]


def preprocess_image(image_bytes: bytes) -> np.ndarray:
    if not image_bytes:
        raise InvalidImageError("File gambar kosong.")

    try:
        with Image.open(BytesIO(image_bytes)) as source:
            image = ImageOps.exif_transpose(source).convert("RGB")
            hsv = np.asarray(image.convert("HSV"), dtype=np.uint8)
            hue = hsv[:, :, 0]
            saturation = hsv[:, :, 1]
            value = hsv[:, :, 2]
            leaf_like_pixels = (
                (hue >= 26)
                & (hue <= 105)
                & (saturation >= 55)
                & (value >= 40)
            )
            leaf_like_ratio = float(np.mean(leaf_like_pixels))
            if leaf_like_ratio < MIN_LEAF_LIKE_COLOR_RATIO:
                raise UnsupportedImageContentError(
                    "Foto belum menunjukkan ciri visual daun cabai yang cukup."
                )
            image = image.resize(IMAGE_SIZE)
            pixels = np.asarray(image, dtype=np.float32)
    except UnsupportedImageContentError:
        raise
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError) as error:
        raise InvalidImageError(
            "File tidak dapat dibaca sebagai gambar yang didukung."
        ) from error

    return np.expand_dims(pixels, axis=0)


class SeverityForest:
    def __init__(self, forest_path: Path = FOREST_PATH) -> None:
        try:
            forest = json.loads(forest_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            raise ModelConfigurationError(
                f"Random Forest JSON tidak dapat dibaca: {forest_path}"
            ) from error

        if forest.get("model_type") != "RandomForestClassifier":
            raise ModelConfigurationError("Tipe model Random Forest tidak valid.")
        if forest.get("n_features") != FEATURE_COUNT:
            raise ModelConfigurationError(
                f"Random Forest harus menerima {FEATURE_COUNT} fitur."
            )
        if forest.get("embedding_dim") != EMBEDDING_SIZE:
            raise ModelConfigurationError("Dimensi embedding Random Forest salah.")
        if forest.get("disease_classes") != list(DISEASE_CLASSES):
            raise ModelConfigurationError(
                "Urutan kelas penyakit Random Forest tidak sesuai."
            )

        classes = forest.get("classes")
        trees = forest.get("trees")
        if (
            classes is None
            or len(classes) != len(SEVERITY_CLASSES)
            or set(classes) != set(SEVERITY_CLASSES)
            or not isinstance(trees, list)
            or not trees
            or forest.get("tree_count") != len(trees)
        ):
            raise ModelConfigurationError(
                "Kelas atau jumlah pohon Random Forest tidak valid."
            )

        self.classes = tuple(classes)
        self.n_features = FEATURE_COUNT
        self.trees = tuple(self._parse_tree(tree) for tree in trees)

    def _parse_tree(
        self, tree: dict[str, Any]
    ) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
        try:
            left = np.asarray(tree["left"], dtype=np.int32)
            right = np.asarray(tree["right"], dtype=np.int32)
            feature = np.asarray(tree["feature"], dtype=np.int32)
            threshold = np.asarray(tree["threshold"], dtype=np.float64)
            probabilities = np.asarray(tree["probabilities"], dtype=np.float64)
        except (KeyError, TypeError, ValueError) as error:
            raise ModelConfigurationError(
                "Struktur pohon Random Forest tidak valid."
            ) from error

        node_count = left.size
        if (
            node_count == 0
            or right.size != node_count
            or feature.size != node_count
            or threshold.size != node_count
            or probabilities.shape != (node_count, len(self.classes))
            or not np.isfinite(threshold).all()
            or not np.isfinite(probabilities).all()
            or np.any(probabilities < 0)
        ):
            raise ModelConfigurationError(
                "Array node pada pohon Random Forest tidak konsisten."
            )

        for node in range(node_count):
            if left[node] == -1:
                if right[node] != -1:
                    raise ModelConfigurationError(
                        "Node leaf Random Forest memiliki anak yang tidak valid."
                    )
                continue
            if (
                feature[node] < 0
                or feature[node] >= self.n_features
                or left[node] < 0
                or left[node] >= node_count
                or right[node] < 0
                or right[node] >= node_count
            ):
                raise ModelConfigurationError(
                    "Indeks node Random Forest berada di luar batas."
                )

        return left, right, feature, threshold, probabilities

    def predict_proba(self, features: np.ndarray) -> np.ndarray:
        values = np.asarray(features, dtype=np.float64)
        if values.shape != (self.n_features,) or not np.isfinite(values).all():
            raise ValueError(
                f"Random Forest memerlukan {self.n_features} fitur numerik."
            )

        accumulated = np.zeros(len(self.classes), dtype=np.float64)
        for left, right, feature, threshold, probabilities in self.trees:
            node = 0
            for _ in range(left.size):
                if left[node] == -1:
                    accumulated += probabilities[node]
                    break
                child = (
                    left[node]
                    if values[feature[node]] <= threshold[node]
                    else right[node]
                )
                node = int(child)
            else:
                raise ModelConfigurationError(
                    "Traversal pohon Random Forest tidak menemukan leaf."
                )

        result = accumulated / len(self.trees)
        total = float(result.sum())
        if not math.isfinite(total) or total <= 0:
            raise ModelConfigurationError(
                "Random Forest menghasilkan probabilitas yang tidak valid."
            )
        return result / total


class ChiliPredictor:
    def __init__(
        self,
        model_path: Path = MODEL_PATH,
        class_names_path: Path = CLASS_NAMES_PATH,
        forest_path: Path = FOREST_PATH,
    ) -> None:
        try:
            class_names = json.loads(class_names_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            raise ModelConfigurationError(
                f"Daftar kelas penyakit tidak dapat dibaca: {class_names_path}"
            ) from error
        if class_names != list(DISEASE_CLASSES):
            raise ModelConfigurationError(
                "Urutan kelas penyakit pada class_names.json tidak sesuai."
            )

        self.forest = SeverityForest(forest_path)
        self.interpreter = Interpreter(model_path=str(model_path), num_threads=2)
        self.interpreter.allocate_tensors()
        input_details = self.interpreter.get_input_details()
        output_details = self.interpreter.get_output_details()

        if len(input_details) != 1 or tuple(input_details[0]["shape"]) != (
            1,
            IMAGE_SIZE[1],
            IMAGE_SIZE[0],
            3,
        ):
            raise ModelConfigurationError(
                "Model TFLite harus menerima input [1, 224, 224, 3]."
            )

        output_indices: dict[int, dict[str, Any]] = {}
        for detail in output_details:
            element_count = int(np.prod(detail["shape"], dtype=np.int64))
            if element_count in (EMBEDDING_SIZE, len(DISEASE_CLASSES)):
                if element_count in output_indices:
                    raise ModelConfigurationError(
                        "Model TFLite memiliki output dengan ukuran yang ambigu."
                    )
                output_indices[element_count] = detail

        if (
            len(output_details) != 2
            or set(output_indices) != {EMBEDDING_SIZE, len(DISEASE_CLASSES)}
        ):
            raise ModelConfigurationError(
                "Output model TFLite harus berisi embedding 1.280 dan "
                "probabilitas 6 penyakit."
            )

        self.input_detail = input_details[0]
        self.embedding_detail = output_indices[EMBEDDING_SIZE]
        self.disease_detail = output_indices[len(DISEASE_CLASSES)]
        self._lock = threading.Lock()

    @staticmethod
    def _quantize_input(values: np.ndarray, detail: dict[str, Any]) -> np.ndarray:
        dtype = np.dtype(detail["dtype"])
        if np.issubdtype(dtype, np.integer):
            scale, zero_point = detail.get("quantization", (0.0, 0))
            if scale <= 0:
                raise ModelConfigurationError(
                    "Kuantisasi input model TFLite tidak valid."
                )
            limits = np.iinfo(dtype)
            return np.clip(
                np.rint(values / scale + zero_point), limits.min, limits.max
            ).astype(dtype)
        return values.astype(dtype, copy=False)

    @staticmethod
    def _read_output(
        interpreter: Interpreter, detail: dict[str, Any]
    ) -> np.ndarray:
        values = interpreter.get_tensor(detail["index"])
        dtype = np.asarray(values).dtype
        if np.issubdtype(dtype, np.integer):
            scale, zero_point = detail.get("quantization", (0.0, 0))
            if scale <= 0:
                raise ModelConfigurationError(
                    "Kuantisasi output model TFLite tidak valid."
                )
            values = (values.astype(np.float32) - zero_point) * scale
        return np.asarray(values, dtype=np.float32).reshape(-1)

    def predict_disease(self, image_bytes: bytes) -> DiseasePrediction:
        image_batch = preprocess_image(image_bytes)
        input_tensor = self._quantize_input(image_batch, self.input_detail)

        with self._lock:
            self.interpreter.set_tensor(self.input_detail["index"], input_tensor)
            self.interpreter.invoke()
            embedding = self._read_output(self.interpreter, self.embedding_detail)
            disease_scores = self._read_output(self.interpreter, self.disease_detail)

        if (
            embedding.size != EMBEDDING_SIZE
            or disease_scores.size != len(DISEASE_CLASSES)
            or not np.isfinite(embedding).all()
            or not np.isfinite(disease_scores).all()
            or np.any(disease_scores < 0)
            or np.any(disease_scores > 1.0001)
        ):
            raise ModelConfigurationError(
                "Model TFLite menghasilkan output yang tidak valid."
            )

        total = float(disease_scores.sum())
        if total <= 0:
            raise ModelConfigurationError(
                "Probabilitas penyakit dari model TFLite kosong."
            )
        disease_scores = disease_scores / total
        disease_index = int(np.argmax(disease_scores))
        disease = DISEASE_CLASSES[disease_index]
        confidence = float(disease_scores[disease_index] * 100)

        return DiseasePrediction(
            disease=disease,
            confidence_percent=confidence,
            disease_index=disease_index,
            embedding=embedding,
        )

    def predict_severity(
        self, disease_prediction: DiseasePrediction
    ) -> SeverityPrediction:
        if (
            disease_prediction.disease_index < 0
            or disease_prediction.disease_index >= len(DISEASE_CLASSES)
            or DISEASE_CLASSES[disease_prediction.disease_index]
            != disease_prediction.disease
            or disease_prediction.embedding.size != EMBEDDING_SIZE
            or not np.isfinite(disease_prediction.embedding).all()
        ):
            raise ValueError("Data klasifikasi penyakit untuk RF tidak valid.")

        disease = disease_prediction.disease
        if disease == "Healthy_Leaf":
            return SeverityPrediction(
                label="Sehat",
                probabilities={
                    "Sehat": 100.0,
                    "Ringan": 0.0,
                    "Sedang": 0.0,
                    "Berat": 0.0,
                },
            )

        disease_one_hot = np.zeros(len(DISEASE_CLASSES), dtype=np.float32)
        disease_one_hot[disease_prediction.disease_index] = 1.0
        features = np.concatenate((disease_prediction.embedding, disease_one_hot))
        severity_scores = self.forest.predict_proba(features)
        severity_index = int(np.argmax(severity_scores))

        severity_probabilities = {label: 0.0 for label in SEVERITY_RESPONSE_CLASSES}
        for index, label in enumerate(self.forest.classes):
            severity_probabilities[label] = float(severity_scores[index] * 100)

        return SeverityPrediction(
            label=self.forest.classes[severity_index],
            probabilities=severity_probabilities,
        )
