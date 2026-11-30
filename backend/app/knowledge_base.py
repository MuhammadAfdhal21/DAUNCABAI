from __future__ import annotations

import csv
import logging
import os
from pathlib import Path
from typing import Mapping

import httpx
from google import genai
from google.genai.errors import APIError


logger = logging.getLogger(__name__)
REQUIRED_COLUMNS = (
    "label",
    "condition",
    "cause",
    "symptoms",
    "treatment",
    "prevention",
    "limitation",
    "source",
    "source_url",
)


def load_knowledge_base(path: Path) -> dict[str, dict[str, str]]:
    try:
        with path.open(encoding="utf-8-sig", newline="") as source:
            reader = csv.DictReader(source)
            if reader.fieldnames is None or not set(REQUIRED_COLUMNS).issubset(
                reader.fieldnames
            ):
                raise ValueError(
                    "CSV knowledge base tidak memiliki kolom yang diwajibkan."
                )

            knowledge_base: dict[str, dict[str, str]] = {}
            for row in reader:
                label = (row.get("label") or "").strip()
                if not label:
                    raise ValueError("CSV knowledge base memiliki label kosong.")
                if label in knowledge_base:
                    raise ValueError(f"Label knowledge base duplikat: {label}")
                knowledge_base[label] = {
                    column: (row.get(column) or "").strip()
                    for column in REQUIRED_COLUMNS
                }
    except OSError as error:
        raise RuntimeError(f"CSV knowledge base tidak dapat dibaca: {path}") from error

    if not knowledge_base:
        raise ValueError("CSV knowledge base tidak berisi data.")
    return knowledge_base


def fallback_explanation(
    disease: str, severity: str, knowledge: Mapping[str, str]
) -> str:
    return "\n".join(
        (
            f"Label penyakit: {disease}",
            f"Kondisi: {knowledge['condition']}",
            f"Tingkat keparahan: {severity}",
            f"Kemungkinan penyebab: {knowledge['cause']}",
            f"Gejala: {knowledge['symptoms']}",
            f"Penanganan: {knowledge['treatment']}",
            f"Pencegahan: {knowledge['prevention']}",
            f"Batasan: {knowledge['limitation']}",
            f"Sumber: {knowledge['source']} ({knowledge['source_url']})",
            "Hasil ini merupakan klasifikasi awal, bukan diagnosis laboratorium.",
        )
    )


def generate_explanation(
    disease: str, severity: str, knowledge: Mapping[str, str]
) -> tuple[str, str]:
    fallback = fallback_explanation(disease, severity, knowledge)
    api_key = os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key:
        logger.info("GEMINI_API_KEY tidak diatur; memakai knowledge base.")
        return fallback, "Knowledge Base"

    prompt = f"""
Anda membantu petani memahami hasil klasifikasi daun cabai. Gunakan hanya data
knowledge base berikut. Jangan mendiagnosis secara pasti, mengarang dosis, atau
menambahkan penanganan yang tidak tercantum.

Label penyakit: {disease}
Kondisi: {knowledge['condition']}
Tingkat keparahan: {severity}
Penyebab: {knowledge['cause']}
Gejala: {knowledge['symptoms']}
Penanganan: {knowledge['treatment']}
Pencegahan: {knowledge['prevention']}
Batasan: {knowledge['limitation']}
Sumber: {knowledge['source']} — {knowledge['source_url']}

Jelaskan hasil dan langkah pemantauan secara ringkas dalam bahasa Indonesia.
Cantumkan sumber dan tegaskan bahwa ini bukan diagnosis laboratorium.
""".strip()

    try:
        response = genai.Client(api_key=api_key).models.generate_content(
            model="gemini-2.5-flash",
            contents=prompt,
        )
    except (APIError, httpx.HTTPError, TimeoutError) as error:
        logger.warning("Gemini gagal; memakai knowledge base: %s", error)
        return fallback, "Knowledge Base"

    explanation = (response.text or "").strip()
    if not explanation:
        logger.warning(
            "Gemini mengembalikan penjelasan kosong; memakai knowledge base."
        )
        return fallback, "Knowledge Base"
    return explanation, "Gemini"
