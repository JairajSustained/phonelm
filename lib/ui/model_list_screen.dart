// NOTE: This file assumes ModelRepository.download() has the signature:
//   Future<void> download(
//     String id, {
//     required void Function(double progress) onProgress,
//     required CancelToken cancelToken,
//   })
// where progress is a value in [0.0, 1.0].
// If the actual implementation differs, adjust accordingly.

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../models/model_catalog.dart';
import '../services/inference_service.dart';
import '../services/model_repository.dart';

class ModelListScreen extends StatefulWidget {
  final InferenceService inferenceService;
  final ModelRepository repository;

  const ModelListScreen({
    super.key,
    required this.inferenceService,
    required this.repository,
  });

  @override
  State<ModelListScreen> createState() => _ModelListScreenState();
}

class _ModelListScreenState extends State<ModelListScreen> {
  // Per-model state, keyed by ModelEntry.id
  final Map<String, bool> _isDownloaded = {};
  final Map<String, double?> _progress = {}; // null = not downloading
  final Map<String, CancelToken?> _cancelTokens = {};
  final Map<String, bool> _isLoadingIntoEngine = {};

  @override
  void initState() {
    super.initState();
    _initDownloadedState();
  }

  Future<void> _initDownloadedState() async {
    for (final model in kModelCatalog) {
      final downloaded = await widget.repository.isDownloaded(model.id);
      if (!mounted) return;
      setState(() {
        _isDownloaded[model.id] = downloaded;
        _progress[model.id] = null;
        _cancelTokens[model.id] = null;
        _isLoadingIntoEngine[model.id] = false;
      });
    }
  }

  Future<void> _startDownload(ModelEntry model) async {
    final token = CancelToken();
    setState(() {
      _cancelTokens[model.id] = token;
      _progress[model.id] = 0.0;
    });

    try {
      await widget.repository.download(
        model.id,
        onProgress: (p) {
          if (!mounted) return;
          setState(() => _progress[model.id] = p);
        },
        cancelToken: token,
      );
      if (!mounted) return;
      setState(() {
        _isDownloaded[model.id] = true;
        _progress[model.id] = null;
        _cancelTokens[model.id] = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.type == DioExceptionType.cancel) {
        // User cancelled — silently return to Not Downloaded state.
        setState(() {
          _progress[model.id] = null;
          _cancelTokens[model.id] = null;
        });
      } else {
        setState(() {
          _progress[model.id] = null;
          _cancelTokens[model.id] = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: ${e.message}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _progress[model.id] = null;
        _cancelTokens[model.id] = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e')),
      );
    }
  }

  void _cancelDownload(ModelEntry model) {
    _cancelTokens[model.id]?.cancel('User cancelled');
  }

  Future<void> _loadModel(ModelEntry model) async {
    setState(() => _isLoadingIntoEngine[model.id] = true);

    try {
      final path = await widget.repository.localPath(model.id);
      if (!mounted) return;
      await widget.inferenceService.loadModel(path, model.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Model loaded: ${model.displayName}')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingIntoEngine[model.id] = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load model: $e')),
      );
    }
  }

  Future<void> _deleteModel(ModelEntry model) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete model?'),
        content: Text(
          'This will remove ${model.displayName} from local storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: TextStyle(
                color: Theme.of(ctx).colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    try {
      await widget.repository.delete(model.id);
      if (!mounted) return;
      setState(() => _isDownloaded[model.id] = false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Models'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        itemCount: kModelCatalog.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final model = kModelCatalog[index];
          return _ModelRow(
            model: model,
            isDownloaded: _isDownloaded[model.id] ?? false,
            progress: _progress[model.id],
            isLoadingIntoEngine: _isLoadingIntoEngine[model.id] ?? false,
            onDownload: () => _startDownload(model),
            onCancel: () => _cancelDownload(model),
            onLoad: () => _loadModel(model),
            onDelete: () => _deleteModel(model),
          );
        },
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  final ModelEntry model;
  final bool isDownloaded;
  final double? progress; // null = not downloading; 0.0–1.0 = in progress
  final bool isLoadingIntoEngine;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onLoad;
  final VoidCallback onDelete;

  const _ModelRow({
    required this.model,
    required this.isDownloaded,
    required this.progress,
    required this.isLoadingIntoEngine,
    required this.onDownload,
    required this.onCancel,
    required this.onLoad,
    required this.onDelete,
  });

  bool get _isDownloading => progress != null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---- Header row: name + status chip ----
            Row(
              children: [
                Expanded(
                  child: Text(
                    model.displayName,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _StatusChip(
                  isDownloaded: isDownloaded,
                  isDownloading: _isDownloading,
                  progress: progress,
                ),
              ],
            ),
            const SizedBox(height: 4),

            // ---- Description ----
            Text(
              model.description,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 4),

            // ---- Size + RAM ----
            Text(
              '${model.sizeLabel}  ·  ${model.ramLabel}',
              style: tt.bodySmall?.copyWith(color: cs.outline),
            ),

            // ---- Download progress bar ----
            if (_isDownloading) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: progress,
                borderRadius: BorderRadius.circular(4),
              ),
            ],

            const SizedBox(height: 12),

            // ---- Action buttons ----
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_isDownloading)
                  TextButton(
                    onPressed: onCancel,
                    child: const Text('Cancel'),
                  )
                else if (isDownloaded) ...[
                  // Delete icon button
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: cs.error),
                    tooltip: 'Delete',
                    onPressed: onDelete,
                  ),
                  const SizedBox(width: 4),
                  // Load button
                  isLoadingIntoEngine
                      ? const SizedBox(
                          width: 80,
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : FilledButton(
                          onPressed: onLoad,
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Load'),
                        ),
                ] else
                  // Not downloaded
                  FilledButton.tonal(
                    onPressed: onDownload,
                    child: const Text('Download'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool isDownloaded;
  final bool isDownloading;
  final double? progress;

  const _StatusChip({
    required this.isDownloaded,
    required this.isDownloading,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (isDownloading) {
      final pct = ((progress ?? 0) * 100).toStringAsFixed(0);
      return Chip(
        label: Text(
          'Downloading $pct%',
          style: const TextStyle(fontSize: 11),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        backgroundColor: cs.secondaryContainer,
        labelStyle: TextStyle(color: cs.onSecondaryContainer),
        visualDensity: VisualDensity.compact,
      );
    }

    if (isDownloaded) {
      return Chip(
        label: const Text(
          'Downloaded ✓',
          style: TextStyle(fontSize: 11),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        backgroundColor: Colors.green.withOpacity(0.15),
        labelStyle: const TextStyle(color: Colors.green),
        visualDensity: VisualDensity.compact,
      );
    }

    return Chip(
      label: const Text(
        'Not Downloaded',
        style: TextStyle(fontSize: 11),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      backgroundColor: cs.surfaceContainerHighest,
      labelStyle: TextStyle(color: cs.onSurfaceVariant),
      visualDensity: VisualDensity.compact,
    );
  }
}
