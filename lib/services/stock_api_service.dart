import 'dart:convert';
import 'package:http/http.dart' as http;

class StockApiService {
  // Change this to your API server URL
  static const String baseUrl = 'http://localhost:5000/api';

  /// Check if API server is running
  static Future<bool> healthCheck() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/health'));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Download stock data from Yahoo Finance
  static Future<Map<String, dynamic>> downloadData({
    required String symbol,
    required String startDate,
    String? endDate,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/download-data'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'symbol': symbol,
          'start_date': startDate,
          'end_date': endDate,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to download data: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// Train the model
  static Future<Map<String, dynamic>> trainModel({
    required String symbol,
    required String modelType,
    required String startDate,
    String? endDate,
    required int epochs,
    required int batchSize,
    required int seqLen,
    required double learningRate,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/train'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'symbol': symbol,
          'model_type': modelType,
          'start_date': startDate,
          'end_date': endDate,
          'epochs': epochs,
          'batch_size': batchSize,
          'seq_len': seqLen,
          'learning_rate': learningRate,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Training failed: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// Get predictions
  static Future<Map<String, dynamic>> predict({
    required String symbol,
    required String modelType,
    required String startDate,
    String? endDate,
    required int predictionDays,
    required int seqLen,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/predict'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'symbol': symbol,
          'model_type': modelType,
          'start_date': startDate,
          'end_date': endDate,
          'prediction_days': predictionDays,
          'seq_len': seqLen,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Prediction failed: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  /// List available trained models
  static Future<List<Map<String, dynamic>>> listModels() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/models'));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['models']);
      } else {
        throw Exception('Failed to list models: ${response.body}');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }
}
