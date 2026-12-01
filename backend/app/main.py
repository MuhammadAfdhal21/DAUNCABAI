from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Callable, Mapping, Protocol

from fastapi import FastAPI, File, HTTPException, UploadFile
from starlette.concurrency import run_in_threadpool

from .inference import (
    ChiliPredictor,
    DiseasePrediction,
    InvalidImageError,
    SeverityPrediction,
    UnsupportedImageContentError,
)
from .knowledge_base import generate_explanation, load_knowledge_base


logger = logging.getLogger(__name__)
KNOWLEDGE_BASE_PATH = (
    Path(__file__).resolve().parents[1] / "data" / "knowledge_base_cabai.csv"
)
MAX_IMAGE_BYTES = 16 * 1024 * 1024
MIN_CONFIDENCE_PERCENT = 70.0


class Predictor(Protocol):
    def predict_disease(self, image_bytes: bytes) -> DiseasePrediction: ...

    def predict_severity(
        self, disease_prediction: DiseasePrediction
    ) -> SeverityPrediction: ...


ExplanationGenerator = Callable[
    [str, str, Mapping[str, str]], tuple[str, str]
]


def create_app(
    predictor: Predictor | None = None,
    knowledge_base: dict[str, dict[str, str]] | None = None,
    explainer: ExplanationGenerator = generate_explanation,
) -> FastAPI:
    @asynccontextmanager
    async def lifespan(application: FastAPI):
        application.state.predictor = predictor or ChiliPredictor()
        application.state.knowledge_base = (
            knowledge_base
            if knowledge_base is not None
            else load_knowledge_base(KNOWLEDGE_BASE_PATH)
        )
        application.state.explainer = explainer
        yield

    application = FastAPI(
        title="ChiliCare API",
        description="Klasifikasi penyakit dan keparahan daun cabai.",
        version="1.0.0",
        lifespan=lifespan,
    )

    @application.get("/")
    def health() -> dict[str, str]:
        return {"status": "ok"}

    @application.post("/predict")
    async def predict(file: UploadFile = File(...)) -> dict[str, object]:
        image_bytes = await file.read(MAX_IMAGE_BYTES + 1)
        if not image_bytes:
            raise HTTPException(status_code=422, detail="File gambar kosong.")
        if len(image_bytes) > MAX_IMAGE_BYTES:
            raise HTTPException(
                status_code=413,
                detail="Ukuran gambar melebihi batas 16 MB.",
            )

        try:
            disease_result = await run_in_threadpool(
                application.state.predictor.predict_disease, image_bytes
            )
        except UnsupportedImageContentError as error:
            logger.info("Foto ditolak oleh pemeriksaan subjek: %s", error)
            return {
                "status": "ragu",
                "disease": "Tidak_Dikenali",
                "confidence": 0.0,
                "message": (
                    "Objek pada foto tidak dikenali sebagai daun cabai, "
                    "sehingga deteksi tidak dapat dilanjutkan. Unggah foto "
                    "daun cabai dengan warna dan bentuk daun terlihat jelas."
                ),
            }
        except InvalidImageError as error:
            raise HTTPException(status_code=422, detail=str(error)) from error

        confidence = disease_result.confidence_percent
        if not 0 <= confidence <= 100:
            raise RuntimeError("Confidence model berada di luar rentang 0–100.")
        response: dict[str, object] = {
            "disease": disease_result.disease,
            "confidence": round(confidence, 2),
        }
        if confidence < MIN_CONFIDENCE_PERCENT:
            response.update(
                {
                    "status": "ragu",
                    "message": (
                        "Foto belum dapat dikenali sebagai daun cabai, "
                        "sehingga deteksi tidak dapat dilanjutkan. Jika objek "
                        "yang diunggah bukan daun cabai, ChiliCare tidak dapat "
                        "menganalisisnya. Jika ini foto daun cabai, ambil ulang "
                        "dari jarak dekat dengan fokus dan pencahayaan baik."
                    ),
                }
            )
            return response

        severity_result = await run_in_threadpool(
            application.state.predictor.predict_severity, disease_result
        )
        knowledge = application.state.knowledge_base.get(disease_result.disease)
        if knowledge is None:
            raise RuntimeError(
                f"Knowledge base tidak memiliki label penyakit "
                f"{disease_result.disease}."
            )

        explanation, source = await run_in_threadpool(
            application.state.explainer,
            disease_result.disease,
            severity_result.label,
            knowledge,
        )
        if not explanation.strip() or not source.strip():
            raise RuntimeError("Generator penjelasan mengembalikan data kosong.")

        expected_severities = {"Sehat", "Ringan", "Sedang", "Berat"}
        if (
            severity_result.label not in expected_severities
            or set(severity_result.probabilities) != expected_severities
            or any(
                not 0 <= probability <= 100
                for probability in severity_result.probabilities.values()
            )
        ):
            raise RuntimeError("Probabilitas severity tidak memuat empat kelas.")
        return {
            "status": "ok",
            "disease": disease_result.disease,
            "confidence": round(confidence, 2),
            "severity": severity_result.label,
            "severity_probs": {
                severity_result.label: round(
                    float(severity_result.probabilities[severity_result.label]), 2
                )
            },
            "explanation": explanation,
            "explanation_source": source,
            "knowledge_base": knowledge,
        }

    return application


app = create_app()
