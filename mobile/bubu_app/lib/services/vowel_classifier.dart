import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class PredictionResult {
  final bool found;
  final String label;
  final double confidence;
  final String modelName;
  final String? message;

  const PredictionResult({
    required this.found,
    required this.label,
    required this.confidence,
    required this.modelName,
    this.message,
  });
}

class VowelClassifier {
  String baseUrl;

  VowelClassifier({String? baseUrl})
      : baseUrl =
            baseUrl ?? (kIsWeb ? 'http://localhost:8000' : 'http://10.0.2.2:8000');

  Future<bool> checkHealth() async {
    try {
      final uri = Uri.parse('$baseUrl/health');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['model_loaded'] == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<PredictionResult> predict(Uint8List imageBytes,
      {String filename = 'vowel.png'}) async {
    final uri = Uri.parse('$baseUrl/predict');
    final request = http.MultipartRequest('POST', uri)
      ..files.add(
        http.MultipartFile.fromBytes('file', imageBytes, filename: filename),
      );

    final streamedResponse =
        await request.send().timeout(const Duration(seconds: 15));
    final body = await streamedResponse.stream.bytesToString();

    if (streamedResponse.statusCode != 200) {
      throw Exception('Gagal prediksi (${streamedResponse.statusCode}): $body');
    }

    final data = jsonDecode(body) as Map<String, dynamic>;
    final found = data['found'] != false;
    if (!found) {
      return PredictionResult(
        found: false,
        label: '',
        confidence: 0.0,
        modelName: 'Classical ML',
        message: (data['message'] as String?) ??
            'Objek huruf tidak terdeteksi. Coba lagi ya!',
      );
    }

    return PredictionResult(
      found: true,
      label: (data['label'] as String).toUpperCase(),
      confidence: (data['confidence'] as num).toDouble(),
      modelName: (data['model_name'] as String?) ?? 'Classical ML',
    );
  }
}
