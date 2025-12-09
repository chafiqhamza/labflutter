import 'dart:math';

/// Simple stock price predictor using statistical methods
/// Implements moving averages and trend analysis
class StockPredictor {
  /// Calculate Simple Moving Average
  static List<double> calculateSMA(List<double> prices, int period) {
    List<double> sma = [];
    
    for (int i = 0; i < prices.length; i++) {
      if (i < period - 1) {
        sma.add(prices[i]); // Not enough data yet
      } else {
        double sum = 0;
        for (int j = 0; j < period; j++) {
          sum += prices[i - j];
        }
        sma.add(sum / period);
      }
    }
    
    return sma;
  }

  /// Calculate Exponential Moving Average
  static List<double> calculateEMA(List<double> prices, int period) {
    List<double> ema = [];
    double multiplier = 2.0 / (period + 1);
    
    // First EMA is SMA
    double sum = 0;
    for (int i = 0; i < period && i < prices.length; i++) {
      sum += prices[i];
    }
    ema.add(sum / min(period, prices.length));
    
    // Calculate EMA for remaining prices
    for (int i = 1; i < prices.length; i++) {
      double newEMA = (prices[i] - ema[i - 1]) * multiplier + ema[i - 1];
      ema.add(newEMA);
    }
    
    return ema;
  }

  /// Simple linear regression for trend prediction
  static Map<String, double> linearRegression(List<double> prices) {
    int n = prices.length;
    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;
    
    for (int i = 0; i < n; i++) {
      sumX += i;
      sumY += prices[i];
      sumXY += i * prices[i];
      sumX2 += i * i;
    }
    
    double slope = (n * sumXY - sumX * sumY) / (n * sumX2 - sumX * sumX);
    double intercept = (sumY - slope * sumX) / n;
    
    return {'slope': slope, 'intercept': intercept};
  }

  /// Predict future prices using trend and moving averages
  static List<double> predictFuturePrices({
    required List<double> historicalPrices,
    required int daysToPredict,
    int smaPeriod = 20,
    int emaPeriod = 12,
  }) {
    if (historicalPrices.length < 10) {
      throw Exception('Need at least 10 historical prices');
    }
    
    // Calculate trend
    var regression = linearRegression(historicalPrices);
    double slope = regression['slope']!;
    double intercept = regression['intercept']!;
    
    // Get recent moving averages
    var sma = calculateSMA(historicalPrices, smaPeriod);
    var ema = calculateEMA(historicalPrices, emaPeriod);
    
    double lastPrice = historicalPrices.last;
    double lastSMA = sma.last;
    double lastEMA = ema.last;
    
    // Calculate momentum
    double momentum = (lastPrice - historicalPrices[historicalPrices.length - 10]) / 10;
    
    List<double> predictions = [];
    int baseIndex = historicalPrices.length;
    
    for (int i = 0; i < daysToPredict; i++) {
      // Weighted prediction combining:
      // 1. Linear trend (40%)
      // 2. EMA continuation (30%)
      // 3. Momentum (20%)
      // 4. Mean reversion to SMA (10%)
      
      double trendPrediction = slope * (baseIndex + i) + intercept;
      double emaPrediction = lastEMA + (lastEMA - lastSMA) * (i + 1) * 0.1;
      double momentumPrediction = lastPrice + momentum * (i + 1);
      double meanReversionPrediction = lastSMA + (lastPrice - lastSMA) * 0.9;
      
      double prediction = 
          trendPrediction * 0.4 +
          emaPrediction * 0.3 +
          momentumPrediction * 0.2 +
          meanReversionPrediction * 0.1;
      
      predictions.add(prediction);
      
      // Update for next iteration
      lastPrice = prediction;
    }
    
    return predictions;
  }

  /// Calculate prediction confidence based on price volatility
  static double calculateConfidence(List<double> prices) {
    if (prices.length < 2) return 0.5;
    
    // Calculate standard deviation
    double mean = prices.reduce((a, b) => a + b) / prices.length;
    double variance = prices.map((p) => pow(p - mean, 2)).reduce((a, b) => a + b) / prices.length;
    double stdDev = sqrt(variance);
    
    // Lower volatility = higher confidence
    double volatility = stdDev / mean;
    double confidence = max(0.3, min(0.95, 1 - volatility * 2));
    
    return confidence;
  }

  /// Detect trend direction
  static String detectTrend(List<double> prices) {
    if (prices.length < 10) return 'INSUFFICIENT_DATA';
    
    var regression = linearRegression(prices.sublist(prices.length - 20));
    double slope = regression['slope']!;
    
    if (slope > 0.5) return 'STRONG_UPTREND';
    if (slope > 0.1) return 'UPTREND';
    if (slope < -0.5) return 'STRONG_DOWNTREND';
    if (slope < -0.1) return 'DOWNTREND';
    return 'SIDEWAYS';
  }

  /// Calculate support and resistance levels
  static Map<String, double> calculateLevels(List<double> prices) {
    if (prices.length < 20) {
      return {'support': prices.reduce(min), 'resistance': prices.reduce(max)};
    }
    
    var recent = prices.sublist(prices.length - 50);
    recent.sort();
    
    // Support = 25th percentile, Resistance = 75th percentile
    int supportIndex = (recent.length * 0.25).floor();
    int resistanceIndex = (recent.length * 0.75).floor();
    
    return {
      'support': recent[supportIndex],
      'resistance': recent[resistanceIndex],
    };
  }
}
