from __future__ import annotations

import csv
from pathlib import Path
from typing import Mapping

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
    """Build deterministic fallback text; Gemini runs in Firebase on mobile."""
    return fallback_explanation(disease, severity, knowledge), "Knowledge Base"