import 'dart:convert';
import 'package:http/http.dart' as http;

/// Service to communicate with Python Flask ML API
class MLApiService {
  // Change this to your computer's IP address when running on mobile
  // Use 'localhost' for web, use '10.0.2.2' for Android emulator, or your PC's IP for real device
  static const String baseUrl = 'http://localhost:5000';
  
  /// Health check to verify API is running
  static Future<bool> isApiHealthy() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      print('API health check failed: $e');
      return false;
    }
  }
  
  /// Train model and get predictions
  static Future<MLPredictionResult> trainAndPredict({
    required String symbol,
    required String modelType, // 'LSTM' or 'RNN'
    int epochs = 20,
    int sequenceLength = 60,
    double trainSplit = 0.8,
    int predictionDays = 30,
    Function(String)? onStatusUpdate,
  }) async {
    try {
      onStatusUpdate?.call('Connecting to ML server...');
      
      final requestBody = {
        'symbol': symbol,
        'model_type': modelType,
        'epochs': epochs,
        'sequence_length': sequenceLength,
        'train_split': trainSplit,
        'prediction_days': predictionDays,
      };
      
      onStatusUpdate?.call('Sending training request...');
      
      final response = await http.post(
        Uri.parse('$baseUrl/predict'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      ).timeout(
        const Duration(minutes: 5), // Training can take time
        onTimeout: () {
          throw Exception('Training timeout - try reducing epochs');
        },
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        onStatusUpdate?.call('Training complete! Processing results...');
        return MLPredictionResult.fromJson(data);
      } else {
        final error = json.decode(response.body);
        throw Exception(error['error'] ?? 'Prediction failed');
      }
    } catch (e) {
      print('ML API error: $e');
      rethrow;
    }
  }
  
  /// Get list of available models
  static Future<List<Map<String, dynamic>>> getAvailableModels() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/models/available'),
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['models']);
      }
      return [];
    } catch (e) {
      print('Error fetching models: $e');
      return [];
    }
  }
  
  /// Get popular stock symbols
  static Future<Map<String, List<String>>> getPopularStocks() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/stocks/popular'),
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final categories = data['categories'] as Map<String, dynamic>;
        return categories.map((key, value) => 
          MapEntry(key, List<String>.from(value))
        );
      }
      return {};
    } catch (e) {
      print('Error fetching stocks: $e');
      return {};
    }
  }
}

/// Result from ML prediction
class MLPredictionResult {
  final bool success;
  final String symbol;
  final String modelType;
  final double currentPrice;
  final double predictedPrice;
  final double priceChangePercent;
  final List<double> predictions;
  final List<double> historicalPrices;
  final MLTrainingInfo trainingInfo;
  final String timestamp;
  
  MLPredictionResult({
    required this.success,
    required this.symbol,
    required this.modelType,
    required this.currentPrice,
    required this.predictedPrice,
    required this.priceChangePercent,
    required this.predictions,
    required this.historicalPrices,
    required this.trainingInfo,
    required this.timestamp,
  });
  
  factory MLPredictionResult.fromJson(Map<String, dynamic> json) {
    return MLPredictionResult(
      success: json['success'] ?? false,
      symbol: json['symbol'] ?? '',
      modelType: json['model_type'] ?? '',
      currentPrice: (json['current_price'] ?? 0).toDouble(),
      predictedPrice: (json['predicted_price'] ?? 0).toDouble(),
      priceChangePercent: (json['price_change_percent'] ?? 0).toDouble(),
      predictions: List<double>.from(
        (json['predictions'] as List).map((x) => x.toDouble())
      ),
      historicalPrices: List<double>.from(
        (json['historical_prices'] as List).map((x) => x.toDouble())
      ),
      trainingInfo: MLTrainingInfo.fromJson(json['training_info']),
      timestamp: json['timestamp'] ?? '',
    );
  }
}

/// Training information
class MLTrainingInfo {
  final int epochsRun;
  final double finalLoss;
  final int trainingSamples;
  final int sequenceLength;
  final double trainSplit;
  final int totalDataPoints;
  
  MLTrainingInfo({
    required this.epochsRun,
    required this.finalLoss,
    required this.trainingSamples,
    required this.sequenceLength,
    required this.trainSplit,
    required this.totalDataPoints,
  });
  
  factory MLTrainingInfo.fromJson(Map<String, dynamic> json) {
    return MLTrainingInfo(
      epochsRun: json['epochs_run'] ?? 0,
      finalLoss: (json['final_loss'] ?? 0).toDouble(),
      trainingSamples: json['training_samples'] ?? 0,
      sequenceLength: json['sequence_length'] ?? 0,
      trainSplit: (json['train_split'] ?? 0).toDouble(),
      totalDataPoints: json['total_data_points'] ?? 0,
    );
  }
}
