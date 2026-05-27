import 'package:flutter/material.dart';

import 'services/inference_service.dart';
import 'services/model_repository.dart';
import 'services/http_api_server.dart';
import 'ui/home_screen.dart';

// ---------------------------------------------------------------------------
// Singleton service instances created once at app startup.
// Passed down to screens via constructor so widgets stay testable.
// ---------------------------------------------------------------------------
final _inferenceService = InferenceService();
final _modelRepository = ModelRepository();
final _httpApiServer = HttpApiServer();

void main() {
  runApp(const PhoneLMApp());
}

class PhoneLMApp extends StatelessWidget {
  const PhoneLMApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PhoneLM',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: HomeScreen(
        inferenceService: _inferenceService,
        repository: _modelRepository,
        httpApiServer: _httpApiServer,
      ),
    );
  }
}
