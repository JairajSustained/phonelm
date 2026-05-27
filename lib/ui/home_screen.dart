import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../services/inference_service.dart';
import '../services/model_repository.dart';
import '../services/http_api_server.dart';
import 'model_list_screen.dart';

class HomeScreen extends StatefulWidget {
  final InferenceService inferenceService;
  final ModelRepository repository;
  final HttpApiServer httpApiServer;

  const HomeScreen({
    super.key,
    required this.inferenceService,
    required this.repository,
    required this.httpApiServer,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _wifiIp;
  bool _isRunning = false;

  static const int _port = 8080;

  @override
  void initState() {
    super.initState();
    _loadWifiIp();
    _isRunning = widget.httpApiServer.isRunning;
  }

  @override
  void dispose() {
    // Release wakelock if we leave the screen while server is running.
    if (_isRunning) {
      WakelockPlus.disable();
    }
    super.dispose();
  }

  Future<void> _loadWifiIp() async {
    final ip = await NetworkInfo().getWifiIP();
    if (!mounted) return;
    setState(() => _wifiIp = ip);
  }

  String get _baseUrl {
    final ip = _wifiIp ?? '...';
    return 'http://$ip:$_port/v1';
  }

  Future<void> _toggleServer() async {
    if (_isRunning) {
      await widget.httpApiServer.stop();
      WakelockPlus.disable();
      if (!mounted) return;
      setState(() => _isRunning = false);
    } else {
      await widget.httpApiServer.start(widget.inferenceService);
      WakelockPlus.enable();
      if (!mounted) return;
      setState(() => _isRunning = true);
    }
  }

  Future<void> _openModelList() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ModelListScreen(
          inferenceService: widget.inferenceService,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _isRunning = widget.httpApiServer.isRunning;
    });
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _baseUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Base URL copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bool modelLoaded = widget.inferenceService.isLoaded;
    final String? loadedId = widget.inferenceService.loadedModelId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PhoneLM'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Models',
            onPressed: _openModelList,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Status card ----
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // IP + port
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _wifiIp ?? '···',
                            style: tt.headlineMedium?.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            ':$_port',
                            style: tt.headlineSmall?.copyWith(
                              fontFamily: 'monospace',
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Base URL + copy button
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _baseUrl,
                              style: tt.bodyMedium?.copyWith(
                                fontFamily: 'monospace',
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18),
                            tooltip: 'Copy base URL',
                            onPressed: _copyToClipboard,
                          ),
                        ],
                      ),
                      const Divider(height: 28),
                      // Server status indicator
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isRunning ? Colors.green : cs.outline,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isRunning ? 'Running' : 'Stopped',
                            style: tt.bodyMedium?.copyWith(
                              color: _isRunning
                                  ? Colors.green
                                  : cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Active model badge
                      Row(
                        children: [
                          Icon(
                            Icons.memory_outlined,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              loadedId != null
                                  ? loadedId
                                  : 'No model loaded',
                              style: tt.bodySmall?.copyWith(
                                color: loadedId != null
                                    ? cs.onSurface
                                    : cs.onSurfaceVariant,
                                fontFamily:
                                    loadedId != null ? 'monospace' : null,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // ---- Start / Stop button ----
              Tooltip(
                message: modelLoaded ? '' : 'Load a model first',
                child: FilledButton.icon(
                  onPressed: modelLoaded ? _toggleServer : null,
                  icon: Icon(
                    _isRunning ? Icons.stop_circle_outlined : Icons.play_circle_outlined,
                  ),
                  label: Text(_isRunning ? 'Stop Server' : 'Start Server'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    backgroundColor:
                        _isRunning ? cs.error : cs.primary,
                    foregroundColor:
                        _isRunning ? cs.onError : cs.onPrimary,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ---- Select Model button ----
              OutlinedButton.icon(
                onPressed: _openModelList,
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Select Model'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: tt.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
