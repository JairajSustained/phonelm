import 'dart:io';

import 'package:llamadart/llamadart.dart';

/// Wraps [llamadart]'s [LlamaEngine] with a clean load/unload/generate
/// lifecycle suitable for a long-running server.
///
/// Usage:
/// ```dart
/// final svc = InferenceService();
/// await svc.loadModel('/path/to/model.gguf', 'my-model-id');
/// await for (final token in svc.generate([{'role': 'user', 'content': 'Hi'}])) {
///   print(token);
/// }
/// await svc.unloadModel();
/// ```
class InferenceService {
  LlamaEngine? _engine;
  String? _loadedModelId;

  /// Whether a model is currently loaded and ready for inference.
  bool get isLoaded => _engine != null;

  /// The id of the currently loaded model, or null if none is loaded.
  String? get loadedModelId => _loadedModelId;

  /// Loads the GGUF file at [path] into memory.
  ///
  /// If another model is already loaded it is unloaded first.
  /// Context is capped at 2 048 tokens to stay within 6 GB RAM.
  /// GPU layers are set to 0 (CPU-only) for reliability.
  ///
  /// Throws on failure; the service is left in the unloaded state.
  Future<void> loadModel(String path, String modelId) async {
    // Tear down any previously loaded model.
    await unloadModel();

    final engine = LlamaEngine(LlamaBackend());
    try {
      final threads = (Platform.numberOfProcessors - 1).clamp(1, 8);
      await engine.loadModel(
        path,
        modelParams: ModelParams(
          contextSize: 2048,
          numberOfThreads: threads,
          gpuLayers: 0, // CPU-only for reliability; Vulkan opt-in later
          batchSize: 512,
        ),
      );
      _engine = engine;
      _loadedModelId = modelId;
    } catch (e) {
      // Ensure we don't leak a half-constructed engine.
      try {
        await engine.dispose();
      } catch (_) {}
      _engine = null;
      _loadedModelId = null;
      rethrow;
    }
  }

  /// Unloads the current model and frees native memory.
  ///
  /// Safe to call even if no model is loaded.
  Future<void> unloadModel() async {
    final engine = _engine;
    _engine = null;
    _loadedModelId = null;
    if (engine != null) {
      try {
        await engine.dispose();
      } catch (_) {}
    }
  }

  /// Generates a response for [messages] as a stream of token strings.
  ///
  /// [messages] is a list of `{role, content}` maps matching the OpenAI
  /// chat format. Roles: `"user"`, `"assistant"`, `"system"`.
  ///
  /// Uses [LlamaEngine.create] — the stateless API that takes the full
  /// conversation history per call, exactly matching the OpenAI Chat
  /// Completions contract.
  ///
  /// Throws [StateError] if no model is loaded.
  Stream<String> generate(
    List<Map<String, String>> messages, {
    double temperature = 0.7,
    int maxTokens = 2048,
  }) async* {
    final engine = _engine;
    if (engine == null) {
      throw StateError('No model loaded. Call loadModel() first.');
    }

    // Convert OpenAI-format message maps → LlamaChatMessage objects.
    final chatMessages = <LlamaChatMessage>[];
    for (final msg in messages) {
      final role = msg['role'] ?? 'user';
      final content = msg['content'] ?? '';

      final LlamaChatRole chatRole;
      switch (role) {
        case 'system':
          chatRole = LlamaChatRole.system;
        case 'assistant':
          chatRole = LlamaChatRole.assistant;
        default:
          chatRole = LlamaChatRole.user;
      }
      chatMessages.add(LlamaChatMessage.fromText(role: chatRole, text: content));
    }

    if (chatMessages.isEmpty) {
      // Nothing to generate.
      return;
    }

    // engine.create() is the stateless chat completions API — pass the full
    // conversation history and stream back tokens.
    await for (final chunk in engine.create(chatMessages)) {
      final content = chunk.choices.first.delta.content;
      if (content != null && content.isNotEmpty) {
        yield content;
      }
    }
  }
}
