# PhoneLM — Task List

## Phase 1: Foundation
- [x] Task 1: Flutter scaffold + Android config
  - [x] pubspec.yaml with all deps
  - [x] android/app/build.gradle minSdk 24 + NDK 28
  - [x] AndroidManifest.xml INTERNET + WiFi + cleartext
  - [x] MainActivity.kt
- [x] Task 2: Model catalog + repository
  - [x] lib/models/model_catalog.dart (5 models)
  - [x] lib/services/model_repository.dart (download/delete/path)

## Phase 2: Core Services
- [x] Task 3: InferenceService
  - [x] lib/services/inference_service.dart
- [x] Task 4: HttpApiServer
  - [x] lib/services/http_api_server.dart (SSE streaming)

## Phase 3: UI
- [x] Task 5: ModelListScreen
  - [x] lib/ui/model_list_screen.dart
- [x] Task 6: HomeScreen
  - [x] lib/ui/home_screen.dart

## Checkpoints
- [ ] flutter pub get succeeds
- [ ] flutter build apk --debug succeeds
- [ ] APK installs on physical device
- [ ] Model downloads successfully
- [ ] Inference produces tokens
- [ ] Python acceptance test passes
