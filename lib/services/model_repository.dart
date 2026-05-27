import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../models/model_catalog.dart';

/// Manages local storage of GGUF model files.
///
/// Models are stored in `{externalStorage}/phonelm/models/` with a fallback
/// to the app documents directory on devices where external storage is
/// unavailable.
class ModelRepository {
  final Dio _dio;

  ModelRepository({Dio? dio}) : _dio = dio ?? Dio();

  /// Returns (and creates if needed) the directory where GGUF files are stored.
  Future<String> _modelsDir() async {
    Directory? base;
    try {
      base = await getExternalStorageDirectory();
    } catch (_) {
      base = null;
    }
    base ??= await getApplicationDocumentsDirectory();

    final dir = Directory('${base.path}/phonelm/models');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  ModelEntry _entry(String id) {
    return kModelCatalog.firstWhere(
      (m) => m.id == id,
      orElse: () => throw ArgumentError('Unknown model id: $id'),
    );
  }

  /// Returns the absolute path where [id]'s GGUF file would live.
  Future<String> localPath(String id) async {
    final entry = _entry(id);
    final dir = await _modelsDir();
    return '$dir/${entry.filename}';
  }

  /// Returns true if the GGUF file for [id] is present on disk.
  Future<bool> isDownloaded(String id) async {
    final path = await localPath(id);
    return File(path).exists();
  }

  /// Returns a map of model-id → downloaded for every entry in the catalog.
  Future<Map<String, bool>> downloadedStatus() async {
    final result = <String, bool>{};
    for (final entry in kModelCatalog) {
      result[entry.id] = await isDownloaded(entry.id);
    }
    return result;
  }

  /// Downloads the GGUF file for [id] from HuggingFace.
  ///
  /// [onProgress] is called with values in [0.0, 1.0] as data arrives.
  /// [cancelToken] can be used to abort the download mid-flight.
  ///
  /// Writes to a `.part` sibling file and renames atomically on completion,
  /// so a partial download never leaves a corrupt GGUF in place.
  ///
  /// Throws [DioException] on network failure or cancellation.
  Future<void> download(
    String id, {
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final entry = _entry(id);
    final dir = await _modelsDir();
    final finalPath = '$dir/${entry.filename}';
    final partPath = '$finalPath.part';

    // Clean up any stale partial file from a previous attempt.
    final partFile = File(partPath);
    if (await partFile.exists()) {
      await partFile.delete();
    }

    try {
      await _dio.download(
        entry.downloadUrl,
        partPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = (received / total).clamp(0.0, 1.0);
            onProgress(progress);
          }
        },
      );

      // Atomic rename: part → final path.
      await File(partPath).rename(finalPath);
      onProgress(1.0);
    } catch (e) {
      // Clean up partial file on any error (including cancellation).
      if (await partFile.exists()) {
        await partFile.delete().catchError((_) {});
      }
      rethrow;
    }
  }

  /// Deletes the local GGUF file for [id].
  ///
  /// No-op if the file does not exist.
  Future<void> delete(String id) async {
    final path = await localPath(id);
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
