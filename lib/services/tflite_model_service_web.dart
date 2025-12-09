// Stub for web platform - TFLite not supported on web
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
}

class TFLiteModelService {
  bool get isLoaded => false;

  Future<void> loadModel(String symbol, {String modelType = 'lstm'}) async {
    throw UnsupportedError('TFLite is not supported on web');
  }

  Future<List<double>> predict(List<double> historicalPrices, {String modelType = 'lstm', int futureDays = 30}) async {
    throw UnsupportedError('TFLite is not supported on web');
  }

  ModelMetadata? get metadata => null;
  String? get currentSymbol => null;

  void dispose() {}
}
