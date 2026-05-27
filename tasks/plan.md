# Implementation Plan: PhoneLM

## Architecture
- Inference: llamadart (GGUF via llama.cpp)  
- HTTP: shelf + shelf_router (OpenAI-compatible SSE)
- Models: 5 curated HuggingFace models, in-app download
- Storage: getExternalStorageDirectory()/phonelm/models/

## Phase 1: Foundation (Tasks 1-2)
- Task 1: Flutter scaffold + Android config (minSdk 24, NDK 28, permissions)
- Task 2: ModelCatalog + ModelRepository (download, delete, path)

## Phase 2: Core Services (Tasks 3-4)  
- Task 3: InferenceService (llamadart wrapper, Stream<String>)
- Task 4: HttpApiServer (shelf, OpenAI SSE streaming)

## Phase 3: UI (Tasks 5-6)
- Task 5: ModelListScreen (picker, download progress, load)
- Task 6: HomeScreen (IP display, start/stop, wakelock)

## Model Catalog
| Model | Size | RAM |
|---|---|---|
| Llama 3.2 1B | 0.8 GB | ~2 GB |
| SmolLM2 1.7B | 1.06 GB | ~2.5 GB |
| Gemma 2 2B | ~1.7 GB | ~2.5 GB |
| Llama 3.2 3B | 2.02 GB | ~3.5 GB |
| Phi-3.5 Mini | 2.39 GB | ~3.5 GB |

## Acceptance Test
```python
from openai import OpenAI
client = OpenAI(base_url="http://<phone-ip>:8080/v1", api_key="x")
stream = client.chat.completions.create(
    model="phonelm",
    messages=[{"role": "user", "content": "What is 2+2?"}],
    stream=True
)
for chunk in stream:
    print(chunk.choices[0].delta.content or "", end="", flush=True)
```
