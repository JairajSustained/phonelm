import 'package:flutter_test/flutter_test.dart';
import 'package:phonelm/models/model_catalog.dart';

void main() {
  group('kModelCatalog', () {
    test('has exactly 5 models', () {
      expect(kModelCatalog.length, equals(5));
    });

    test('all models have non-empty ids', () {
      for (final model in kModelCatalog) {
        expect(model.id.isNotEmpty, isTrue,
            reason: 'Model ${model.displayName} has an empty id');
      }
    });

    test('all models have valid HuggingFace download URLs', () {
      const hfBase = 'https://huggingface.co/';
      for (final model in kModelCatalog) {
        expect(model.downloadUrl.startsWith(hfBase), isTrue,
            reason:
                '${model.id} URL does not start with $hfBase: ${model.downloadUrl}');
        // Must have a path component beyond the base (org/repo/resolve/...)
        final path = model.downloadUrl.substring(hfBase.length);
        expect(path.split('/').length, greaterThanOrEqualTo(4),
            reason: '${model.id} URL path looks too short: ${model.downloadUrl}');
        // Must contain "resolve/main"
        expect(model.downloadUrl.contains('resolve/main'), isTrue,
            reason:
                '${model.id} URL does not contain "resolve/main": ${model.downloadUrl}');
      }
    });

    test('all filenames end with .gguf', () {
      for (final model in kModelCatalog) {
        expect(model.filename.endsWith('.gguf'), isTrue,
            reason: '${model.id} filename does not end with .gguf: ${model.filename}');
      }
    });

    test('all sizeBytes > 0', () {
      for (final model in kModelCatalog) {
        expect(model.sizeBytes, greaterThan(0),
            reason: '${model.id} has non-positive sizeBytes');
      }
    });

    test('sizeLabel formats correctly', () {
      // Llama 1B: 858_993_664 bytes = ~0.80 GB
      final llama1b =
          kModelCatalog.firstWhere((m) => m.id == 'llama-3.2-1b');
      final label = llama1b.sizeLabel;
      // Must end with " GB"
      expect(label.endsWith(' GB'), isTrue,
          reason: 'sizeLabel should end with " GB", got: $label');
      // Must be a parseable decimal number before " GB"
      final numeric = double.tryParse(label.replaceAll(' GB', ''));
      expect(numeric, isNotNull, reason: 'sizeLabel prefix is not numeric: $label');
      expect(numeric!, greaterThan(0.0));
    });

    test('ramLabel formats correctly', () {
      // All models should start with "~" and end with " GB RAM"
      for (final model in kModelCatalog) {
        final label = model.ramLabel;
        expect(label.startsWith('~'), isTrue,
            reason: '${model.id} ramLabel should start with ~: $label');
        expect(label.endsWith(' GB RAM'), isTrue,
            reason: '${model.id} ramLabel should end with " GB RAM": $label');
        final numeric = double.tryParse(
            label.replaceAll('~', '').replaceAll(' GB RAM', ''));
        expect(numeric, isNotNull,
            reason: '${model.id} ramLabel numeric part is not parseable: $label');
        expect(numeric!, greaterThan(0.0));
      }
    });

    test('all ids are unique', () {
      final ids = kModelCatalog.map((m) => m.id).toList();
      final uniqueIds = ids.toSet();
      expect(uniqueIds.length, equals(ids.length),
          reason: 'Duplicate model ids found: $ids');
    });
  });
}
