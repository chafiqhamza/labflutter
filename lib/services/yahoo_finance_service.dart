import 'dart:convert';
import 'package:http/http.dart' as http;

/// Service to fetch stock data from Yahoo Finance (via proxy or alternative API)
/// Using a free API alternative: Alpha Vantage or Yahoo Finance CSV endpoint
class YahooFinanceService {
  // For demo, using a mock service - replace with actual API
  static const String baseUrl = 'https://query1.finance.yahoo.com/v8/finance/chart';

  /// Fetch historical stock data
  static Future<List<Map<String, dynamic>>> fetchHistoricalData({
    required String symbol,
    String interval = '1d',
    String range = '1y',
  }) async {
    try {
      final url = '$baseUrl/$symbol?interval=$interval&range=$range';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['chart']['result'][0];
        final timestamps = List<int>.from(result['timestamp']);
        final quotes = result['indicators']['quote'][0];
        final closes = List<double>.from(
          quotes['close'].map((v) => v?.toDouble() ?? 0.0)
        );

        List<Map<String, dynamic>> historicalData = [];
        for (int i = 0; i < timestamps.length; i++) {
          historicalData.add({
            'date': DateTime.fromMillisecondsSinceEpoch(timestamps[i] * 1000),
            'close': closes[i],
          });
        }

        return historicalData;
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      // Return mock data if API fails
      return _generateMockData(symbol);
    }
  }

  /// Generate mock data for demonstration
  static List<Map<String, dynamic>> _generateMockData(String symbol) {
    final random = DateTime.now().millisecondsSinceEpoch % 100;
    double basePrice = 150.0 + random;
    List<Map<String, dynamic>> mockData = [];
    
    final now = DateTime.now();
    for (int i = 365; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      // Simulate some price movement
      basePrice += (DateTime.now().millisecondsSinceEpoch % 3 - 1) * 2;
      basePrice = basePrice.clamp(50.0, 500.0);
      
      mockData.add({
        'date': date,
        'close': basePrice,
      });
    }
    
    return mockData;
  }

  /// Get latest price
  static Future<double> getCurrentPrice(String symbol) async {
    try {
      final data = await fetchHistoricalData(
        symbol: symbol,
        interval: '1d',
        range: '1d',
      );
      return data.isNotEmpty ? data.last['close'] : 0.0;
    } catch (e) {
      return 0.0;
    }
  }
}
