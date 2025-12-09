import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class ModelMetadata {
  final String symbol;
  final int seqLen;
  final int trainingSamples;
  final int dataPoints;
  final double lstmFinalLoss;
  final double rnnFinalLoss;
  final double latestPrice;
  final String trainedDate;

  ModelMetadata({
    required this.symbol,
    required this.seqLen,
    required this.trainingSamples,
    required this.dataPoints,
    required this.lstmFinalLoss,
    required this.rnnFinalLoss,
    required this.latestPrice,
    required this.trainedDate,
  });

  factory ModelMetadata.fromJson(Map<String, dynamic> json) {
    return ModelMetadata(
      symbol: json['symbol'],
      seqLen: json['seq_len'],
      trainingSamples: json['training_samples'],
      dataPoints: json['data_points'],
      lstmFinalLoss: json['lstm_final_loss'],
      rnnFinalLoss: json['rnn_final_loss'],
      latestPrice: json['latest_price'],
      trainedDate: json['trained_date'],
    );
  }
}

class ScalerParams {
  final List<double> min;
  final List<double> scale;
  final List<double> dataMin;
  final List<double> dataMax;

  ScalerParams({
    required this.min,
    required this.scale,
    required this.dataMin,
    required this.dataMax,
  });

  factory ScalerParams.fromJson(Map<String, dynamic> json) {
    return ScalerParams(
      min: List<double>.from(json['min']),
      scale: List<double>.from(json['scale']),
      dataMin: List<double>.from(json['data_min']),
      dataMax: List<double>.from(json['data_max']),
    );
  }

  List<double> transform(List<double> data) {
    // MinMaxScaler transform: (x - data_min) / (data_max - data_min)
    return data.map((x) {
      return (x - dataMin[0]) / (dataMax[0] - dataMin[0]);
    }).toList();
  }

  List<double> inverseTransform(List<double> scaledData) {
    // Inverse transform: x * (data_max - data_min) + data_min
    return scaledData.map((x) {
      return x * (dataMax[0] - dataMin[0]) + dataMin[0];
    }).toList();
  }
}

class TFLiteModelService {
  Interpreter? _lstmInterpreter;
  Interpreter? _rnnInterpreter;
  ScalerParams? _scaler;
  ModelMetadata? _metadata;
  String? _currentSymbol;

  bool get isLoaded => _lstmInterpreter != null && _rnnInterpreter != null;

  Future<void> loadModel(String symbol, {String modelType = 'lstm'}) async {
    try {
      final symbolLower = symbol.toLowerCase();
      
      // Load scaler
      final scalerJson = await rootBundle.loadString('assets/models/${symbolLower}_scaler.json');
      _scaler = ScalerParams.fromJson(json.decode(scalerJson));

      // Load metadata
      final metadataJson = await rootBundle.loadString('assets/models/${symbolLower}_metadata.json');
      _metadata = ModelMetadata.fromJson(json.decode(metadataJson));

      // Load LSTM model
      _lstmInterpreter = await Interpreter.fromAsset('assets/models/${symbolLower}_lstm_model.tflite');
      print('✅ LSTM model loaded for $symbol');

      // Load RNN model
      _rnnInterpreter = await Interpreter.fromAsset('assets/models/${symbolLower}_rnn_model.tflite');
      print('✅ RNN model loaded for $symbol');

      _currentSymbol = symbol;
    } catch (e) {
      print('❌ Error loading model: $e');
      rethrow;
    }
  }

  Future<List<double>> predict(List<double> historicalPrices, {String modelType = 'lstm', int futureDays = 30}) async {
    if (!isLoaded) {
      throw Exception('Model not loaded. Call loadModel() first.');
    }

    if (historicalPrices.length < 60) {
      throw Exception('Need at least 60 historical prices for prediction');
    }

    final interpreter = modelType.toLowerCase() == 'lstm' ? _lstmInterpreter : _rnnInterpreter;
    if (interpreter == null) {
      throw Exception('$modelType interpreter not loaded');
    }

    // Take last 60 prices
    final last60Prices = historicalPrices.sublist(historicalPrices.length - 60);

    // Scale the input data
    final scaledInput = _scaler!.transform(last60Prices);

    // Prepare input tensor [1, 60, 1]
    final input = List.generate(1, (_) => 
      List.generate(60, (i) => 
        [scaledInput[i]]
      )
    );

    // Prepare output tensor [1, 1]
    final output = List.generate(1, (_) => List.filled(1, 0.0));

    // Run inference
    interpreter.run(input, output);

    // Get the predicted scaled value
    final predictedScaled = output[0][0];

    // Inverse transform to get actual price
    final predictedPrice = _scaler!.inverseTransform([predictedScaled])[0];

    // Generate future predictions iteratively
    final predictions = <double>[predictedPrice];
    var currentSequence = List<double>.from(scaledInput);

    for (int i = 1; i < futureDays; i++) {
      // Prepare next input
      final nextInput = List.generate(1, (_) => 
        List.generate(60, (j) => 
          [currentSequence[j]]
        )
      );

      // Run inference
      final nextOutput = List.generate(1, (_) => List.filled(1, 0.0));
      interpreter.run(nextInput, nextOutput);

      final nextPredictedScaled = nextOutput[0][0];
      final nextPredictedPrice = _scaler!.inverseTransform([nextPredictedScaled])[0];

      predictions.add(nextPredictedPrice);

      // Update sequence: remove first, add new prediction
      currentSequence = currentSequence.sublist(1) + [nextPredictedScaled];
    }

    return predictions;
  }

  ModelMetadata? get metadata => _metadata;
  String? get currentSymbol => _currentSymbol;

  void dispose() {
    _lstmInterpreter?.close();
    _rnnInterpreter?.close();
    _lstmInterpreter = null;
    _rnnInterpreter = null;
    _scaler = null;
    _metadata = null;
    _currentSymbol = null;
  }
}
