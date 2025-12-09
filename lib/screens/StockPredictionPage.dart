import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:fl_chart/fl_chart.dart';
import '../services/yahoo_finance_service.dart';
import '../services/stock_predictor.dart';
import '../services/ml_api_service.dart';
import '../services/tflite_model_service_io.dart' 
  if (dart.library.html) '../services/tflite_model_service_web.dart';

class StockPredictionPage extends StatefulWidget {
  const StockPredictionPage({super.key});

  @override
  State<StockPredictionPage> createState() => _StockPredictionPageState();
}

class _StockPredictionPageState extends State<StockPredictionPage> {
  final TextEditingController _symbolController = TextEditingController(text: 'AAPL');
  final _formKey = GlobalKey<FormState>();
  final TFLiteModelService _modelService = TFLiteModelService();
  
  int _predictionDays = 30;
  String _selectedModel = 'LSTM';
  bool _isLoading = false;
  
  // Stock categories
  final Map<String, List<String>> _stockCategories = {
    'Tech Giants': ['AAPL', 'MSFT', 'GOOGL', 'META', 'AMZN', 'NVDA', 'TSLA'],
    'Finance': ['JPM', 'BAC', 'GS', 'WFC', 'C', 'V', 'MA'],
    'Healthcare': ['JNJ', 'UNH', 'PFE', 'ABBV', 'TMO', 'MRK'],
    'Energy': ['XOM', 'CVX', 'COP', 'SLB', 'EOG'],
    'Consumer': ['WMT', 'HD', 'MCD', 'NKE', 'SBUX', 'DIS'],
    'Crypto': ['BTC-USD', 'ETH-USD', 'BNB-USD'],
    'Indices': ['^GSPC', '^DJI', '^IXIC', '^FTSE', '^N225'],
  };
  
  String _selectedCategory = 'Tech Giants';
  bool _useCustomSymbol = false;
  
  // Training options
  String _trainingMode = 'ml_api'; // 'ml_api', 'pretrained', or 'statistical'
  int _epochs = 20;
  int _sequenceLength = 60;
  double _trainTestSplit = 0.8;
  bool _isApiAvailable = false;
  
  List<double>? _historicalPrices;
  List<double>? _predictions;
  ModelMetadata? _modelMetadata;
  String? _trainingStatus;
  MLTrainingInfo? _mlTrainingInfo;
  
  @override
  void initState() {
    super.initState();
    _checkApiAvailability();
  }
  
  Future<void> _checkApiAvailability() async {
    final isHealthy = await MLApiService.isApiHealthy();
    setState(() {
      _isApiAvailable = isHealthy;
      if (isHealthy) {
        _trainingMode = 'ml_api'; // Default to ML API if available
      } else {
        _trainingMode = 'statistical'; // Fallback to statistical
      }
    });
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Price Prediction'),
        centerTitle: true,
        backgroundColor: Colors.teal,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Card
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      Icon(
                        Icons.trending_up,
                        size: 60,
                        color: Colors.teal,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'LSTM/RNN Stock Prediction',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Train models and predict stock prices using deep learning',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Configuration Section
              const Text(
                'Configuration',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              
              // Stock Symbol Selection
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Stock Symbol',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Switch(
                            value: _useCustomSymbol,
                            onChanged: (value) {
                              setState(() {
                                _useCustomSymbol = value;
                              });
                            },
                          ),
                        ],
                      ),
                      Text(
                        _useCustomSymbol ? 'Custom Symbol' : 'Choose from list',
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 15),
                      
                      if (!_useCustomSymbol) ...[
                        // Category Dropdown
                        DropdownButtonFormField<String>(
                          value: _selectedCategory,
                          decoration: InputDecoration(
                            labelText: 'Category',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.category),
                          ),
                          items: _stockCategories.keys.map((category) {
                            return DropdownMenuItem(
                              value: category,
                              child: Text(category),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedCategory = value!;
                              _symbolController.text = _stockCategories[_selectedCategory]![0];
                            });
                          },
                        ),
                        const SizedBox(height: 15),
                        
                        // Symbol Dropdown
                        DropdownButtonFormField<String>(
                          value: _stockCategories[_selectedCategory]!.contains(_symbolController.text)
                              ? _symbolController.text
                              : _stockCategories[_selectedCategory]![0],
                          decoration: InputDecoration(
                            labelText: 'Symbol',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.show_chart),
                          ),
                          items: _stockCategories[_selectedCategory]!.map((symbol) {
                            return DropdownMenuItem(
                              value: symbol,
                              child: Text(symbol),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _symbolController.text = value!;
                            });
                          },
                        ),
                      ] else ...[
                        // Custom Symbol Input
                        TextFormField(
                          controller: _symbolController,
                          decoration: InputDecoration(
                            labelText: 'Custom Stock Symbol',
                            hintText: 'e.g., AAPL, TSLA, GOOGL',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.edit),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a stock symbol';
                            }
                            return null;
                          },
                        ),
                      ],
                      
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.teal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, size: 16, color: Colors.teal),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Selected: ${_symbolController.text}',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 15),
              
              // Model Selection
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Model Type:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'LSTM', label: Text('LSTM'), icon: Icon(Icons.model_training)),
                          ButtonSegment(value: 'RNN', label: Text('RNN'), icon: Icon(Icons.analytics)),
                        ],
                        selected: {_selectedModel},
                        onSelectionChanged: (Set<String> selected) {
                          setState(() {
                            _selectedModel = selected.first;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 15),
              
              // Training Mode Selection
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Training Mode:', style: TextStyle(fontWeight: FontWeight.bold)),
                          if (_isApiAvailable)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: const [
                                  Icon(Icons.check_circle, size: 14, color: Colors.green),
                                  SizedBox(width: 4),
                                  Text('ML API Online', style: TextStyle(fontSize: 11, color: Colors.green)),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      
                      if (_isApiAvailable)
                        RadioListTile<String>(
                          title: const Text('ML API (Real RNN/LSTM)'),
                          subtitle: const Text('Train real neural network models with Python backend'),
                          value: 'ml_api',
                          groupValue: _trainingMode,
                          onChanged: (value) {
                            setState(() {
                              _trainingMode = value!;
                            });
                          },
                        ),
                      
                      if (!kIsWeb)
                        RadioListTile<String>(
                          title: const Text('Pre-trained TFLite Model'),
                          subtitle: const Text('Fast prediction with existing model (AAPL/GOOGL/MSFT only)'),
                          value: 'pretrained',
                          groupValue: _trainingMode,
                          onChanged: (value) {
                            setState(() {
                              _trainingMode = value!;
                            });
                          },
                        ),
                      
                      RadioListTile<String>(
                        title: const Text('Statistical Algorithms'),
                        subtitle: const Text('Fast predictions using moving averages (no ML)'),
                        value: 'statistical',
                        groupValue: _trainingMode,
                        onChanged: (value) {
                          setState(() {
                            _trainingMode = value!;
                          });
                        },
                      ),
                      
                      if (_trainingMode == 'ml_api') ...[
                        const Divider(),
                        const SizedBox(height: 10),
                        const Text('Training Configuration:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 15),
                        
                        // Epochs
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Epochs:', style: TextStyle(fontSize: 13)),
                                  Slider(
                                    value: _epochs.toDouble(),
                                    min: 5,
                                    max: 100,
                                    divisions: 19,
                                    label: _epochs.toString(),
                                    onChanged: (value) {
                                      setState(() {
                                        _epochs = value.toInt();
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: Text(
                                '$_epochs',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                        
                        // Sequence Length
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Sequence Length:', style: TextStyle(fontSize: 13)),
                                  Slider(
                                    value: _sequenceLength.toDouble(),
                                    min: 30,
                                    max: 120,
                                    divisions: 9,
                                    label: _sequenceLength.toString(),
                                    onChanged: (value) {
                                      setState(() {
                                        _sequenceLength = value.toInt();
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: Text(
                                '$_sequenceLength',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                        
                        // Train/Test Split
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Train/Test Split:', style: TextStyle(fontSize: 13)),
                                  Slider(
                                    value: _trainTestSplit,
                                    min: 0.6,
                                    max: 0.9,
                                    divisions: 6,
                                    label: '${(_trainTestSplit * 100).toInt()}%',
                                    onChanged: (value) {
                                      setState(() {
                                        _trainTestSplit = value;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: Text(
                                '${(_trainTestSplit * 100).toInt()}%',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                        
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Training may take several minutes',
                                  style: TextStyle(fontSize: 12, color: Colors.orange),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 15),
              
              // Prediction Days Slider
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Prediction Days:'),
                          Text(
                            '$_predictionDays',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Slider(
                        value: _predictionDays.toDouble(),
                        min: 1,
                        max: 90,
                        divisions: 89,
                        label: _predictionDays.toString(),
                        onChanged: (double value) {
                          setState(() {
                            _predictionDays = value.toInt();
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Action Button
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _analyzeAndPredict,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.analytics),
                label: Text(_isLoading ? 'Analyzing...' : 'Analyze & Predict'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: Colors.teal,
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Training Status
              if (_trainingStatus != null) ...[
                Card(
                  elevation: 2,
                  color: Colors.blue.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Row(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Training in Progress',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _trainingStatus!,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              
              // Analysis Results
              if (_historicalPrices != null && _predictions != null) ...[
                Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Analysis',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Divider(),
                        _buildResultRow('Training Mode', 
                          _trainingMode == 'ml_api' ? 'Real ML (Python API)' :
                          _trainingMode == 'pretrained' ? 'Pre-trained TFLite' : 
                          'Statistical Algorithms'),
                        _buildResultRow('Algorithm', _trainingMode == 'statistical' ? 'Moving Averages + Trend' : _selectedModel),
                        
                        if (_mlTrainingInfo != null) ...[
                          const Divider(),
                          const Text('ML Training Info:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 8),
                          _buildResultRow('Epochs Run', _mlTrainingInfo!.epochsRun.toString()),
                          _buildResultRow('Final Loss', _mlTrainingInfo!.finalLoss.toStringAsFixed(6)),
                          _buildResultRow('Training Samples', _mlTrainingInfo!.trainingSamples.toString()),
                          _buildResultRow('Sequence Length', _mlTrainingInfo!.sequenceLength.toString()),
                          _buildResultRow('Train Split', '${(_mlTrainingInfo!.trainSplit * 100).toInt()}%'),
                          _buildResultRow('Total Data Points', _mlTrainingInfo!.totalDataPoints.toString()),
                        ],
                        
                        if (_modelMetadata != null) ...[
                          const Divider(),
                          _buildResultRow('Training Loss', _selectedModel == 'LSTM' 
                              ? _modelMetadata!.lstmFinalLoss.toStringAsFixed(6)
                              : _modelMetadata!.rnnFinalLoss.toStringAsFixed(6)),
                          _buildResultRow('Training Samples', _modelMetadata!.trainingSamples.toString()),
                        ],
                        const Divider(),
                        _buildResultRow('Current Price', '\$${_historicalPrices!.last.toStringAsFixed(2)}'),
                        _buildResultRow('Predicted (${_predictionDays}d)', '\$${_predictions!.last.toStringAsFixed(2)}'),
                        _buildResultRow('Change', '${((_predictions!.last - _historicalPrices!.last) / _historicalPrices!.last * 100).toStringAsFixed(2)}%'),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 20),
                
                Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Price Chart',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 250,
                          child: _buildPriceChart(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildPriceChart() {
    if (_historicalPrices == null || _predictions == null) {
      return const Center(child: Text('No data'));
    }

    // Take last 30 days of historical + predictions
    final recentHistory = _historicalPrices!.length > 30
        ? _historicalPrices!.sublist(_historicalPrices!.length - 30)
        : _historicalPrices!;

    final historicalSpots = List.generate(
      recentHistory.length,
      (i) => FlSpot(i.toDouble(), recentHistory[i]),
    );

    final predictionSpots = List.generate(
      _predictions!.length,
      (i) => FlSpot(
        (recentHistory.length + i).toDouble(),
        _predictions![i],
      ),
    );

    return LineChart(
      LineChartData(
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 50),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 30),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: historicalSpots,
            isCurved: true,
            color: Colors.blue,
            dotData: FlDotData(show: false),
            belowBarData: BarAreaData(show: false),
          ),
          LineChartBarData(
            spots: predictionSpots,
            isCurved: true,
            color: Colors.orange,
            dotData: FlDotData(show: true),
            belowBarData: BarAreaData(show: false),
            dashArray: [5, 5], // Dashed line for predictions
          ),
        ],
      ),
    );
  }

  void _analyzeAndPredict() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _historicalPrices = null;
      _predictions = null;
      _modelMetadata = null;
      _mlTrainingInfo = null;
      _trainingStatus = null;
    });

    try {
      // Get symbol
      final symbol = _symbolController.text.toUpperCase();
      
      late List<double> predictions;
      late List<double> prices;
      
      // Route based on training mode
      if (_trainingMode == 'ml_api') {
        // Use Python ML API for real training
        if (!_isApiAvailable) {
          throw Exception('ML API is not available. Please start flask_ml_api.py');
        }
        
        setState(() {
          _trainingStatus = 'Connecting to ML API server...';
        });
        
        final result = await MLApiService.trainAndPredict(
          symbol: symbol,
          modelType: _selectedModel,
          epochs: _epochs,
          sequenceLength: _sequenceLength,
          trainSplit: _trainTestSplit,
          predictionDays: _predictionDays,
          onStatusUpdate: (status) {
            setState(() {
              _trainingStatus = status;
            });
          },
        );
        
        setState(() {
          _historicalPrices = result.historicalPrices;
          _predictions = result.predictions;
          _mlTrainingInfo = result.trainingInfo;
          _trainingStatus = null;
          _isLoading = false;
        });
        return;
        
      } else if (_trainingMode == 'statistical') {
        // Fetch historical data for statistical methods
        setState(() {
          _trainingStatus = 'Fetching historical data...';
        });
        
        final data = await YahooFinanceService.fetchHistoricalData(
          symbol: symbol,
          range: '1y',
        );

        if (data.isEmpty) {
          throw Exception('No data received');
        }

        prices = data.map((d) => d['close'] as double).toList();
        
        // Use statistical algorithms
        predictions = StockPredictor.predictFuturePrices(
          historicalPrices: prices,
          daysToPredict: _predictionDays,
        );
      } else if (_trainingMode == 'pretrained') {
          // Use pre-trained model
          // Fetch historical data for pretrained models
          setState(() {
            _trainingStatus = 'Fetching historical data...';
          });
          
          final data = await YahooFinanceService.fetchHistoricalData(
            symbol: symbol,
            range: '1y',
          );

          if (data.isEmpty) {
            throw Exception('No data received');
          }

          prices = data.map((d) => d['close'] as double).toList();
          
          final supportedSymbols = ['AAPL', 'GOOGL', 'MSFT'];
          if (!supportedSymbols.contains(symbol)) {
            // Fallback to statistical for unsupported symbols
            predictions = StockPredictor.predictFuturePrices(
              historicalPrices: prices,
              daysToPredict: _predictionDays,
            );
          } else {
            if (prices.length < 60) {
              throw Exception('Not enough historical data (need at least 60 days)');
            }
            
            // Load and use TFLite model
            await _modelService.loadModel(symbol);
            predictions = await _modelService.predict(
              prices,
              modelType: _selectedModel.toLowerCase(),
              futureDays: _predictionDays,
            );
          }
        } else {
          throw Exception('Unknown training mode');
        }

        setState(() {
          _historicalPrices = prices;
          _predictions = predictions;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Analysis complete for ${symbol}!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _symbolController.dispose();
    super.dispose();
  }
}
