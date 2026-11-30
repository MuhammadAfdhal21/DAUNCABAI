import os
import unittest
from unittest.mock import patch

import numpy as np
from PIL import Image
from fastapi.testclient import TestClient

from backend.app.inference import (
    DISEASE_CLASSES,
    FEATURE_COUNT,
    MODEL_PATH,
    SeverityForest,
    ChiliPredictor,
    InvalidImageError,
    preprocess_image,
)
from backend.app.knowledge_base import generate_explanation, load_knowledge_base
from backend.app.main import KNOWLEDGE_BASE_PATH, create_app


class InferenceTests(unittest.TestCase):
    def test_severity_forest_returns_three_class_probabilities(self) -> None:
        forest = SeverityForest()
        probabilities = forest.predict_proba(np.zeros(FEATURE_COUNT))

        self.assertEqual(set(forest.classes), {"Berat", "Ringan", "Sedang"})
        self.assertEqual(probabilities.shape, (3,))
        self.assertAlmostEqual(float(probabilities.sum()), 1.0, places=6)
        self.assertTrue(np.isfinite(probabilities).all())

    def test_image_preprocessing_decodes_and_resizes(self) -> None:
        image = Image.new("RGB", (32, 24), color=(0, 150, 0))
        from io import BytesIO

        encoded = BytesIO()
        image.save(encoded, format="PNG")

        batch = preprocess_image(encoded.getvalue())

        self.assertEqual(batch.shape, (1, 224, 224, 3))
        self.assertEqual(batch.dtype, np.float32)
        self.assertEqual(tuple(DISEASE_CLASSES)[3], "Healthy_Leaf")

    def test_invalid_image_is_rejected(self) -> None:
        with self.assertRaises(InvalidImageError):
            preprocess_image(b"not an image")

    def test_knowledge_base_contains_all_disease_labels(self) -> None:
        knowledge = load_knowledge_base(KNOWLEDGE_BASE_PATH)

        self.assertEqual(len(knowledge), len(DISEASE_CLASSES))
        self.assertEqual(set(knowledge), set(DISEASE_CLASSES))

    def test_missing_gemini_key_uses_csv_explanation(self) -> None:
        knowledge = load_knowledge_base(KNOWLEDGE_BASE_PATH)
        with patch.dict(os.environ, {"GEMINI_API_KEY": ""}):
            explanation, source = generate_explanation(
                "Powdery_Mildew", "Sedang", knowledge["Powdery_Mildew"]
            )

        self.assertEqual(source, "Knowledge Base")
        self.assertIn("Penanganan:", explanation)
        self.assertIn("Sumber:", explanation)

    def test_tflite_model_predicts_with_the_bundled_assets(self) -> None:
        self.assertTrue(MODEL_PATH.is_file())
        predictor = ChiliPredictor()
        image = Image.new("RGB", (32, 24), color=(0, 150, 0))
        from io import BytesIO

        encoded = BytesIO()
        image.save(encoded, format="PNG")

        result = predictor.predict_disease(encoded.getvalue())

        self.assertIn(result.disease, DISEASE_CLASSES)
        self.assertGreaterEqual(result.confidence_percent, 0.0)
        self.assertLessEqual(result.confidence_percent, 100.0)
        severity = predictor.predict_severity(result)
        self.assertEqual(
            set(severity.probabilities),
            {"Sehat", "Ringan", "Sedang", "Berat"},
        )
        self.assertAlmostEqual(
            sum(severity.probabilities.values()), 100.0, places=2
        )

    def test_real_model_serves_prediction_response(self) -> None:
        from io import BytesIO

        predictor = ChiliPredictor()
        knowledge = load_knowledge_base(KNOWLEDGE_BASE_PATH)
        application = create_app(
            predictor=predictor,
            knowledge_base=knowledge,
            explainer=lambda disease, severity, entry: (
                "Penjelasan dari knowledge base.",
                "Knowledge Base",
            ),
        )
        image = Image.new("RGB", (32, 24), color=(0, 150, 0))
        encoded = BytesIO()
        image.save(encoded, format="PNG")

        with TestClient(application) as client:
            response = client.post(
                "/predict",
                files={"file": ("leaf.png", encoded.getvalue(), "image/png")},
            )

        self.assertEqual(response.status_code, 200)
        payload = response.json()
        self.assertIn(payload["status"], {"ok", "ragu"})
        if payload["status"] == "ok":
            self.assertEqual(
                set(payload["severity_probs"]),
                {"Sehat", "Ringan", "Sedang", "Berat"},
            )
            self.assertEqual(payload["explanation_source"], "Knowledge Base")
        else:
            self.assertIn("message", payload)


if __name__ == "__main__":
    unittest.main()
