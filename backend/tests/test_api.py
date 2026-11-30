import unittest

from fastapi.testclient import TestClient
import numpy as np

from backend.app.inference import DiseasePrediction, SeverityPrediction
from backend.app.main import create_app


KNOWLEDGE = {
    "label": "Powdery_Mildew",
    "condition": "Penyakit embun tepung",
    "cause": "Jamur",
    "symptoms": "Lapisan putih pada daun",
    "treatment": "Buang bagian yang terinfeksi.",
    "prevention": "Jaga sirkulasi udara.",
    "limitation": "Gejala visual belum memastikan penyebab.",
    "source": "Referensi pertanian",
    "source_url": "https://example.test/source",
}


class FakePredictor:
    def __init__(
        self,
        disease_prediction: DiseasePrediction,
        severity_prediction: SeverityPrediction,
    ) -> None:
        self.disease_prediction = disease_prediction
        self.severity_prediction = severity_prediction
        self.severity_calls = 0

    def predict_disease(self, image_bytes: bytes) -> DiseasePrediction:
        return self.disease_prediction

    def predict_severity(
        self, disease_prediction: DiseasePrediction
    ) -> SeverityPrediction:
        self.severity_calls += 1
        return self.severity_prediction


class ApiContractTests(unittest.TestCase):
    def make_client(
        self,
        disease_prediction: DiseasePrediction,
        severity_prediction: SeverityPrediction | None = None,
        explainer=None,
    ) -> TestClient:
        return TestClient(
            create_app(
                predictor=FakePredictor(
                    disease_prediction,
                    severity_prediction
                    or SeverityPrediction(
                        "Sedang",
                        {
                            "Sehat": 0.0,
                            "Ringan": 20.0,
                            "Sedang": 70.0,
                            "Berat": 10.0,
                        },
                    ),
                ),
                knowledge_base={"Powdery_Mildew": KNOWLEDGE},
                explainer=explainer
                or (lambda disease, severity, knowledge: ("Penjelasan.", "Gemini")),
            )
        )

    def test_root_reports_backend_health(self) -> None:
        disease = DiseasePrediction(
            "Powdery_Mildew", 85.0, 5, np.empty(0, dtype=np.float32)
        )
        with self.make_client(disease) as client:
            response = client.get("/")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok"})

    def test_low_confidence_stops_before_severity_and_explanation(self) -> None:
        calls = []
        disease = DiseasePrediction(
            "Powdery_Mildew", 69.99, 5, np.empty(0, dtype=np.float32)
        )
        predictor = FakePredictor(
            disease,
            SeverityPrediction("Sedang", {}),
        )
        with TestClient(
            create_app(
                predictor=predictor,
                knowledge_base={"Powdery_Mildew": KNOWLEDGE},
                explainer=lambda *args: calls.append(args),
            )
        ) as client:
            response = client.post(
                "/predict",
                files={"file": ("leaf.png", b"image-bytes", "image/png")},
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["status"], "ragu")
        self.assertIn("message", response.json())
        self.assertNotIn("severity", response.json())
        self.assertEqual(predictor.severity_calls, 0)
        self.assertEqual(calls, [])

    def test_success_response_has_proposal_fields(self) -> None:
        disease = DiseasePrediction(
            "Powdery_Mildew", 92.0, 5, np.empty(0, dtype=np.float32)
        )
        severity = SeverityPrediction(
            label="Sedang",
            probabilities={
                "Sehat": 0.0,
                "Ringan": 20.0,
                "Sedang": 70.0,
                "Berat": 10.0,
            },
        )
        with self.make_client(disease, severity) as client:
            response = client.post(
                "/predict",
                files={"file": ("leaf.png", b"image-bytes", "image/png")},
            )

        payload = response.json()
        self.assertEqual(response.status_code, 200)
        self.assertEqual(payload["status"], "ok")
        self.assertEqual(payload["severity"], "Sedang")
        self.assertEqual(
            set(payload["severity_probs"]),
            {"Sehat", "Ringan", "Sedang", "Berat"},
        )
        self.assertEqual(payload["explanation_source"], "Gemini")
        self.assertEqual(payload["knowledge_base"], KNOWLEDGE)

    def test_confidence_at_threshold_is_accepted(self) -> None:
        disease = DiseasePrediction(
            "Powdery_Mildew", 70.0, 5, np.empty(0, dtype=np.float32)
        )
        severity = SeverityPrediction(
            label="Ringan",
            probabilities={
                "Sehat": 0.0,
                "Ringan": 100.0,
                "Sedang": 0.0,
                "Berat": 0.0,
            },
        )
        with self.make_client(disease, severity) as client:
            response = client.post(
                "/predict",
                files={"file": ("leaf.png", b"image-bytes", "image/png")},
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["status"], "ok")

    def test_healthy_prediction_uses_four_class_response(self) -> None:
        disease = DiseasePrediction(
            "Healthy_Leaf", 95.0, 3, np.empty(0, dtype=np.float32)
        )
        severity = SeverityPrediction(
            label="Sehat",
            probabilities={
                "Sehat": 100.0,
                "Ringan": 0.0,
                "Sedang": 0.0,
                "Berat": 0.0,
            },
        )
        predictor = FakePredictor(disease, severity)
        with TestClient(
            create_app(
                predictor=predictor,
                knowledge_base={
                    "Healthy_Leaf": {**KNOWLEDGE, "label": "Healthy_Leaf"}
                },
                explainer=lambda disease, severity, knowledge: (
                    "Daun tampak sehat.",
                    "Knowledge Base",
                ),
            )
        ) as client:
            response = client.post(
                "/predict",
                files={"file": ("leaf.png", b"image-bytes", "image/png")},
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["severity"], "Sehat")
        self.assertEqual(response.json()["severity_probs"]["Sehat"], 100.0)
        self.assertEqual(predictor.severity_calls, 1)


if __name__ == "__main__":
    unittest.main()
