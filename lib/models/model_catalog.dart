/// A single downloadable GGUF model entry.
class ModelEntry {
  final String id;
  final String displayName;
  final String filename;
  final int sizeBytes;
  final int estimatedRamBytes;
  final String downloadUrl;
  final String description;

  const ModelEntry({
    required this.id,
    required this.displayName,
    required this.filename,
    required this.sizeBytes,
    required this.estimatedRamBytes,
    required this.downloadUrl,
    required this.description,
  });

  String get sizeLabel {
    final gb = sizeBytes / (1024 * 1024 * 1024);
    return '${gb.toStringAsFixed(2)} GB';
  }

  String get ramLabel {
    final gb = estimatedRamBytes / (1024 * 1024 * 1024);
    return '~${gb.toStringAsFixed(1)} GB RAM';
  }
}

/// Hardcoded catalog of 5 curated GGUF models.
///
/// All models are:
/// - Q4_K_M quantisation (good quality/size tradeoff)
/// - No Hugging Face auth token required
/// - Fit comfortably in 6 GB RAM (model + runtime overhead)
///
/// Download URL pattern:
///   https://huggingface.co/{org}/{repo}/resolve/main/{filename}
const List<ModelEntry> kModelCatalog = [
  ModelEntry(
    id: 'llama-3.2-1b',
    displayName: 'Llama 3.2 · 1B',
    filename: 'Llama-3.2-1B-Instruct-Q4_K_M.gguf',
    sizeBytes: 858_993_664,  // ~0.8 GB
    estimatedRamBytes: 2_147_483_648,  // ~2 GB
    downloadUrl:
        'https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_K_M.gguf',
    description: 'Fastest. Good for quick tests.',
  ),
  ModelEntry(
    id: 'smollm2-1.7b',
    displayName: 'SmolLM2 · 1.7B',
    filename: 'SmolLM2-1.7B-Instruct-Q4_K_M.gguf',
    sizeBytes: 1_138_827_264,  // ~1.06 GB
    estimatedRamBytes: 2_684_354_560,  // ~2.5 GB
    downloadUrl:
        'https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct-GGUF/resolve/main/SmolLM2-1.7B-Instruct-Q4_K_M.gguf',
    description: 'Efficient 1.7B. Great balance of speed and quality.',
  ),
  ModelEntry(
    id: 'gemma-2-2b',
    displayName: 'Gemma 2 · 2B',
    filename: 'gemma-2-2b-it-Q4_K_M.gguf',
    sizeBytes: 1_825_766_400,  // ~1.7 GB
    estimatedRamBytes: 2_684_354_560,  // ~2.5 GB
    downloadUrl:
        'https://huggingface.co/bartowski/gemma-2-2b-it-GGUF/resolve/main/gemma-2-2b-it-Q4_K_M.gguf',
    description: 'Google Gemma 2. Strong reasoning.',
  ),
  ModelEntry(
    id: 'llama-3.2-3b',
    displayName: 'Llama 3.2 · 3B',
    filename: 'Llama-3.2-3B-Instruct-Q4_K_M.gguf',
    sizeBytes: 2_170_521_600,  // ~2.02 GB
    estimatedRamBytes: 3_758_096_384,  // ~3.5 GB
    downloadUrl:
        'https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF/resolve/main/Llama-3.2-3B-Instruct-Q4_K_M.gguf',
    description: 'Llama 3.2 3B. Good quality, still fits easily.',
  ),
  ModelEntry(
    id: 'phi-3.5-mini',
    displayName: 'Phi-3.5 Mini · 3.8B',
    filename: 'Phi-3.5-mini-instruct-Q4_K_M.gguf',
    sizeBytes: 2_566_914_048,  // ~2.39 GB
    estimatedRamBytes: 3_758_096_384,  // ~3.5 GB
    downloadUrl:
        'https://huggingface.co/bartowski/Phi-3.5-mini-instruct-GGUF/resolve/main/Phi-3.5-mini-instruct-Q4_K_M.gguf',
    description: 'Microsoft Phi-3.5. Best quality in the catalog.',
  ),
];
