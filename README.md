# PhoneLM

Turn your Android phone into an offline OpenAI-compatible LLM server. Run GGUF models fully on-device via llama.cpp and serve them to any client on the same WiFi network — no cloud, no data leaving the device.

```
Phone ──WiFi──▶ any OpenAI client
 └── llama.cpp (GGUF, CPU ARM64)
     └── /v1/chat/completions (streaming SSE)
```

---

## Quick Start (using the app)

1. Install the APK on your Android phone (API 24 / Android 7.0+, 6 GB RAM recommended)
2. Open **PhoneLM**, tap **Select Model** and download any model
3. Tap **Load** to load the model into memory (~5–15 s)
4. Tap **Start Server**
5. Note the IP address shown on screen (e.g., `192.168.1.42:8080`)

Then from any machine on the same WiFi:

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://192.168.1.42:8080/v1",  # use your phone's IP
    api_key="not-needed"
)

stream = client.chat.completions.create(
    model="phonelm",
    messages=[{"role": "user", "content": "What is 2+2?"}],
    stream=True
)

for chunk in stream:
    print(chunk.choices[0].delta.content or "", end="", flush=True)
```

---

## Build from Source

### Requirements
- [Flutter SDK](https://flutter.dev/docs/get-started/install) ≥ 3.22 (Dart ≥ 3.3)
- Android SDK with NDK **28.0.12433566** (install via Android Studio → SDK Manager → SDK Tools → NDK)
- A physical Android device running Android 7.0+ (API 24)

### Steps

```bash
git clone <this-repo>
cd phonelm

# ── One-time: generate missing Android scaffold (gradlew, gradle-wrapper.jar, etc.)
# This is safe: flutter create skips existing files and only creates missing ones.
flutter create . --org com.phonelm --project-name phonelm

# Install Dart/Flutter dependencies
flutter pub get

# Debug build (fastest; unsigned)
flutter build apk --debug

# Install and run on connected device
flutter run --release
```

> **After changing the `hooks:` block in pubspec.yaml** (e.g. to enable Vulkan),
> run `flutter clean && flutter pub get` to force a native library rebuild.

> **Note on `flutter create .`:** Run it once per clone to generate
> `android/gradlew`, `android/gradle/wrapper/gradle-wrapper.jar`, and the iOS
> project directory — none of which are committed (standard Flutter practice).
> If prompted about overwriting existing files in `android/app/src/main/`,
> answer **n** to keep the project's custom versions.

### Release APK

```bash
flutter build apk --release --split-per-abi
# Output: build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

---

## Models

All models use Q4_K_M quantisation and require no Hugging Face account.

| Model | Disk | Est. RAM | Best for |
|---|---|---|---|
| **Llama 3.2 · 1B** | 0.8 GB | ~2 GB | Fastest; quick tests |
| **SmolLM2 · 1.7B** | 1.06 GB | ~2.5 GB | Great speed/quality balance |
| **Gemma 2 · 2B** | ~1.7 GB | ~2.5 GB | Strong reasoning |
| **Llama 3.2 · 3B** | 2.02 GB | ~3.5 GB | Good quality |
| **Phi-3.5 Mini · 3.8B** | 2.39 GB | ~3.5 GB | Best quality in catalog |

---

## API Reference

The server exposes an OpenAI-compatible REST API on port **8080**.

### GET /v1/models
```bash
curl http://192.168.1.42:8080/v1/models
```

### POST /v1/chat/completions

**Streaming (default):**
```bash
curl -N http://192.168.1.42:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"phonelm","messages":[{"role":"user","content":"Hello"}],"stream":true}'
```

**Non-streaming:**
```bash
curl http://192.168.1.42:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"phonelm","messages":[{"role":"user","content":"Hello"}],"stream":false}'
```

Supports: `messages` (required), `stream` (bool, default true), `model` (string, ignored — always uses loaded model), `temperature`, `max_tokens` (acknowledged, not yet forwarded).

---

## Architecture

```
lib/
├── main.dart                    # App entry point
├── models/
│   └── model_catalog.dart       # 5 hardcoded GGUF models
├── services/
│   ├── model_repository.dart    # Download/delete/list GGUF files
│   ├── inference_service.dart   # llamadart wrapper (load/unload/generate)
│   └── http_api_server.dart     # shelf HTTP server (SSE streaming)
└── ui/
    ├── home_screen.dart         # IP display + start/stop
    └── model_list_screen.dart   # Model picker + download progress
```

**Key packages:**
- [`llamadart`](https://pub.dev/packages/llamadart) — llama.cpp Dart bindings, GGUF on Android ARM64
- [`shelf`](https://pub.dev/packages/shelf) + [`shelf_router`](https://pub.dev/packages/shelf_router) — HTTP server with SSE streaming
- [`dio`](https://pub.dev/packages/dio) — large file downloads with progress
- [`network_info_plus`](https://pub.dev/packages/network_info_plus) — WiFi IP lookup
- [`wakelock_plus`](https://pub.dev/packages/wakelock_plus) — keep screen on while serving

---

## Troubleshooting

| Problem | Fix |
|---|---|
| "No model loaded" — can't start server | Go to Select Model, download a model, tap Load |
| WiFi IP shows `···` | Grant Location permission (required by Android for WiFi info) |
| Download fails | Check WiFi connection; HuggingFace URLs require internet |
| Model load crashes | Free RAM by closing other apps; try the 1B model first |
| SSE stream hangs | Ensure `stream:true` in your request; use `curl -N` for curl |
| App closes during inference | Disable battery saver / unrestricted background for PhoneLM |
| Build fails: `gradle-wrapper.jar` not found | Run `flutter create . --org com.phonelm --project-name phonelm` (answer **n** to any overwrite prompts), then retry |

---

## Requirements

- **Android** 7.0+ (API 24), ARM64 architecture
- **RAM**: 6 GB recommended (2 GB free minimum for the 1B model)
- **Storage**: 1–3 GB free per model
- **WiFi**: phone and client must be on the same network

iOS: project compiles but inference is not supported (no llamadart native library for iOS currently).
