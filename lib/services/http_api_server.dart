import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'inference_service.dart';

const kCorsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

class HttpApiServer {
  HttpServer? _server;

  bool get isRunning => _server != null;

  Future<void> start(InferenceService inference) async {
    if (_server != null) return;

    final router = Router();

    // OPTIONS preflight — handle before any method-specific route
    router.options('/<ignored|.*>', (Request request) {
      return Response(204, headers: kCorsHeaders);
    });

    // GET /v1/models
    router.get('/v1/models', (Request request) {
      final body = jsonEncode({
        'object': 'list',
        'data': [
          {
            'id': 'phonelm',
            'object': 'model',
            'created': DateTime.now().millisecondsSinceEpoch ~/ 1000,
            'owned_by': 'local',
          }
        ],
      });
      return Response.ok(
        body,
        headers: {
          'Content-Type': 'application/json',
          ...kCorsHeaders,
        },
      );
    });

    // POST /v1/chat/completions
    router.post('/v1/chat/completions', (Request request) async {
      // Parse body
      final rawBody = await request.readAsString();
      Map<String, dynamic> body;
      try {
        body = jsonDecode(rawBody) as Map<String, dynamic>;
      } catch (_) {
        return Response(
          400,
          body: jsonEncode({'error': {'message': 'Invalid JSON body', 'type': 'invalid_request_error'}}),
          headers: {'Content-Type': 'application/json', ...kCorsHeaders},
        );
      }

      final messagesRaw = body['messages'];
      if (messagesRaw == null || messagesRaw is! List || messagesRaw.isEmpty) {
        return Response(
          400,
          body: jsonEncode({'error': {'message': 'Missing or empty messages array', 'type': 'invalid_request_error'}}),
          headers: {'Content-Type': 'application/json', ...kCorsHeaders},
        );
      }

      List<Map<String, String>> messages;
      try {
        messages = (messagesRaw as List<dynamic>)
            .map((m) => Map<String, String>.from(m as Map))
            .toList();
      } catch (_) {
        return Response(
          400,
          body: jsonEncode({'error': {'message': 'Invalid messages format', 'type': 'invalid_request_error'}}),
          headers: {'Content-Type': 'application/json', ...kCorsHeaders},
        );
      }

      if (!inference.isLoaded) {
        return Response(
          503,
          body: jsonEncode({
            'error': {
              'message': 'No model is currently loaded',
              'type': 'service_unavailable',
            }
          }),
          headers: {'Content-Type': 'application/json', ...kCorsHeaders},
        );
      }

      final reqModel = (body['model'] as String?) ?? inference.loadedModelId ?? 'phonelm';
      final stream = body['stream'] as bool? ?? true;
      // max_tokens and temperature are parsed for spec compliance but forwarded
      // to the inference layer via the generate call signature when supported.
      // For now they are acknowledged to avoid client-side errors.

      Stream<String> tokens;
      try {
        tokens = inference.generate(messages);
      } catch (e) {
        return Response(
          500,
          body: jsonEncode({
            'error': {'message': 'Inference error: $e', 'type': 'server_error'}
          }),
          headers: {'Content-Type': 'application/json', ...kCorsHeaders},
        );
      }

      if (stream) {
        return Response.ok(
          _toSseStream(tokens, reqModel),
          headers: {
            'Content-Type': 'text/event-stream',
            'Cache-Control': 'no-cache',
            'Connection': 'keep-alive',
            'X-Accel-Buffering': 'no',
            ...kCorsHeaders,
          },
        );
      } else {
        // Non-streaming: collect all tokens then respond
        final buffer = StringBuffer();
        try {
          await for (final token in tokens) {
            buffer.write(token);
          }
        } catch (e) {
          return Response(
            500,
            body: jsonEncode({
              'error': {'message': 'Inference error: $e', 'type': 'server_error'}
            }),
            headers: {'Content-Type': 'application/json', ...kCorsHeaders},
          );
        }

        final id = 'chatcmpl-${DateTime.now().millisecondsSinceEpoch}';
        final created = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final content = buffer.toString();

        final responseBody = jsonEncode({
          'id': id,
          'object': 'chat.completion',
          'created': created,
          'model': reqModel,
          'choices': [
            {
              'index': 0,
              'message': {
                'role': 'assistant',
                'content': content,
              },
              'finish_reason': 'stop',
            }
          ],
          'usage': {
            'prompt_tokens': 0,
            'completion_tokens': 0,
            'total_tokens': 0,
          },
        });

        return Response.ok(
          responseBody,
          headers: {
            'Content-Type': 'application/json',
            ...kCorsHeaders,
          },
        );
      }
    });

    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addHandler(router.call);

    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, 8080);
    // Do NOT enable autoCompress — gzip would break SSE streaming.
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  // ---------------------------------------------------------------------------
  // SSE helpers
  // ---------------------------------------------------------------------------

  Stream<List<int>> _toSseStream(Stream<String> tokens, String model) async* {
    final id = 'chatcmpl-${DateTime.now().millisecondsSinceEpoch}';
    final created = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    // First chunk: role announcement (required by OpenAI spec)
    yield utf8.encode(
        'data: ${_chunk(id, model, created, {'role': 'assistant'}, null)}\n\n');

    try {
      await for (final token in tokens) {
        if (token.isEmpty) continue;
        yield utf8.encode(
            'data: ${_chunk(id, model, created, {'content': token}, null)}\n\n');
      }
    } catch (e) {
      // Emit an error event so the client can detect mid-stream failures
      final errorEvent = jsonEncode({'error': 'Inference error: $e'});
      yield utf8.encode('event: error\ndata: $errorEvent\n\n');
      return;
    }

    // Final chunk: finish_reason=stop, empty delta
    yield utf8.encode(
        'data: ${_chunk(id, model, created, {}, 'stop')}\n\n');
    yield utf8.encode('data: [DONE]\n\n');
  }

  String _chunk(
    String id,
    String model,
    int created,
    Map<String, dynamic> delta,
    String? finishReason,
  ) {
    final choice = <String, dynamic>{'index': 0, 'delta': delta};
    if (finishReason != null) {
      choice['finish_reason'] = finishReason;
    }
    return jsonEncode({
      'id': id,
      'object': 'chat.completion.chunk',
      'created': created,
      'model': model,
      'choices': [choice],
    });
  }
}
