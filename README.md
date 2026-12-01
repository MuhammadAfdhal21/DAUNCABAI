# ChiliCare Mobile

Flutter mobile client for ChiliCare disease detection. Photos are sent to the
ChiliCare API for MobileNetV2 classification and severity estimation. The app
uses Firebase AI Logic for Gemini explanations and the API knowledge base as
a fallback.

## Running the local API on Windows

From the repository root, create and activate a Python environment, then install
the backend dependencies. Python 3.12 is the validated backend runtime:

```powershell
python -m venv backend\.venv
.\backend\.venv\Scripts\Activate.ps1
python -m pip install -r backend\requirements.txt
```

Start the API so a phone on the same Wi-Fi network can reach it:

```powershell
python -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000
```

The API uses the existing TFLite CNN and exported Random Forest JSON assets.
Healthy leaves map directly to `Sehat`; the Random Forest estimates `Ringan`,
`Sedang`, or `Berat` only for disease predictions. The Colab test output reports
65.33% accuracy and a 0.576 macro F1 on 75 test images, so predictions should
be treated as preliminary guidance rather than a laboratory diagnosis.

Run backend tests from the repository root:

```powershell
python -m unittest discover -s backend\tests -v
```

## Connecting to the API

Provide the backend base URL when running the app:

```shell
flutter run --dart-define=CHILICARE_API_BASE_URL=https://your-backend-host
```

For the phone and computer addresses shared in this chat:

```powershell
flutter run -d RRCW5026M7H --dart-define=CHILICARE_API_BASE_URL=http://192.168.2.2:8000
```

Replace the IP if the computer's Wi-Fi address changes.

For an Android emulator, a local FastAPI server on the development computer
is usually reachable at `http://10.0.2.2:8000`. A physical phone must use a
host address reachable from the phone, such as the computer's LAN IP. Use
HTTPS outside local development. Android debug builds allow HTTP for local
development; release builds should use HTTPS.

Before each prediction, the mobile app requests `GET /`, then uploads the
selected image to `POST /predict` as multipart form data in the `file` field.
The status endpoint should return HTTP 200 and JSON such as
`{"status":"ok"}`.

A successful prediction response follows the proposal contract:

```json
{
  "status": "ok",
  "disease": "Powdery_Mildew",
  "confidence": 92.0,
  "severity": "Sedang",
  "severity_probs": {
    "Sedang": 70.0
  },
  "explanation": "Penjelasan dan rekomendasi berdasarkan sumber pertanian.",
  "explanation_source": "Knowledge Base"
}
```

The API always returns the knowledge-base explanation. The mobile app can
replace it with a Firebase AI Logic response when Firebase AI is enabled and
App Check is configured; if generation fails, the fallback remains available.

When confidence is below 70%, return `status: "ragu"` and a user-facing
`message`; the app says the photo could not be recognized as a chili leaf and
does not continue to severity, recommendation, or history saving. This uses
the classifier confidence and a preliminary leaf-color screen as rejection
heuristics. The model has no separate non-chili-leaf class, so green non-leaf
objects may still require a dedicated out-of-scope detector.
`severity_probs` contains only the dominant severity label and its probability.
Confidence can be returned as a fraction (`0.92`) or percentage (`92`).
