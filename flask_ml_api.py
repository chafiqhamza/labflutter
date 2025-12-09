from flask import Flask, request, jsonify
from flask_cors import CORS
import tensorflow as tf
from tensorflow import keras
import numpy as np
import yfinance as yf
from sklearn.preprocessing import MinMaxScaler
import json
from datetime import datetime, timedelta

app = Flask(__name__)
CORS(app)  # Permet les requêtes depuis Flutter web

print("🚀 Flask ML API Starting...")
print(f"📦 TensorFlow version: {tf.__version__}")

def download_stock_data(symbol, period='3y'):
    """Télécharge les données historiques d'une action"""
    try:
        stock = yf.Ticker(symbol)
        df = stock.history(period=period)
        if df.empty:
            return None
        return df['Close'].values
    except Exception as e:
        print(f"❌ Error downloading {symbol}: {e}")
        return None

def create_sequences(data, seq_len=60):
    """Crée les séquences pour l'entraînement"""
    X, y = [], []
    for i in range(len(data) - seq_len):
        X.append(data[i:i+seq_len])
        y.append(data[i+seq_len])
    return np.array(X), np.array(y)

def build_lstm_model(seq_len=60):
    """Construit un modèle LSTM"""
    model = keras.Sequential([
        keras.layers.LSTM(50, return_sequences=True, input_shape=(seq_len, 1)),
        keras.layers.Dropout(0.2),
        keras.layers.LSTM(50, return_sequences=False),
        keras.layers.Dropout(0.2),
        keras.layers.Dense(25),
        keras.layers.Dense(1)
    ])
    model.compile(optimizer='adam', loss='mean_squared_error')
    return model

def build_rnn_model(seq_len=60):
    """Construit un modèle RNN simple"""
    model = keras.Sequential([
        keras.layers.SimpleRNN(50, return_sequences=True, input_shape=(seq_len, 1)),
        keras.layers.Dropout(0.2),
        keras.layers.SimpleRNN(50, return_sequences=True),
        keras.layers.Dropout(0.2),
        keras.layers.SimpleRNN(50, return_sequences=False),
        keras.layers.Dropout(0.2),
        keras.layers.Dense(25),
        keras.layers.Dense(1)
    ])
    model.compile(optimizer='adam', loss='mean_squared_error')
    return model

@app.route('/health', methods=['GET'])
def health_check():
    """Vérifie que l'API est en ligne"""
    return jsonify({
        'status': 'online',
        'tensorflow_version': tf.__version__,
        'timestamp': datetime.now().isoformat()
    })

@app.route('/predict', methods=['POST'])
def train_and_predict():
    """Entraîne un modèle et génère des prédictions"""
    try:
        data = request.get_json()
        
        # Paramètres
        symbol = data.get('symbol', 'AAPL')
        model_type = data.get('model_type', 'lstm')  # 'lstm' ou 'rnn'
        epochs = int(data.get('epochs', 10))
        sequence_length = int(data.get('sequence_length', 60))
        prediction_days = int(data.get('prediction_days', 30))
        train_test_split = float(data.get('train_test_split', 0.8))
        
        print(f"\n{'='*60}")
        print(f"📊 Training Request: {symbol} | Model: {model_type.upper()}")
        print(f"⚙️  Config: {epochs} epochs, seq_len={sequence_length}, split={train_test_split}")
        
        # Télécharger les données
        print(f"📥 Downloading {symbol} data...")
        prices = download_stock_data(symbol, period='3y')
        if prices is None or len(prices) < sequence_length + 30:
            return jsonify({'error': f'Insufficient data for {symbol}'}), 400
        
        print(f"✅ Downloaded {len(prices)} data points")
        
        # Normalisation
        scaler = MinMaxScaler(feature_range=(0, 1))
        scaled_data = scaler.fit_transform(prices.reshape(-1, 1))
        
        # Séparation train/test
        train_size = int(len(scaled_data) * train_test_split)
        train_data = scaled_data[:train_size]
        test_data = scaled_data[train_size - sequence_length:]
        
        # Créer les séquences
        X_train, y_train = create_sequences(train_data, sequence_length)
        X_test, y_test = create_sequences(test_data, sequence_length)
        
        X_train = X_train.reshape(X_train.shape[0], X_train.shape[1], 1)
        X_test = X_test.reshape(X_test.shape[0], X_test.shape[1], 1)
        
        print(f"📦 Training set: {X_train.shape[0]} samples")
        print(f"📦 Test set: {X_test.shape[0]} samples")
        
        # Construire le modèle
        print(f"🏗️  Building {model_type.upper()} model...")
        if model_type.lower() == 'lstm':
            model = build_lstm_model(sequence_length)
        else:
            model = build_rnn_model(sequence_length)
        
        # Entraîner
        print(f"🔥 Training for {epochs} epochs...")
        history = model.fit(
            X_train, y_train,
            epochs=epochs,
            batch_size=32,
            validation_data=(X_test, y_test),
            verbose=0
        )
        
        final_loss = float(history.history['loss'][-1])
        final_val_loss = float(history.history['val_loss'][-1])
        print(f"✅ Training complete! Loss: {final_loss:.6f}, Val Loss: {final_val_loss:.6f}")
        
        # Prédictions sur les données de test
        test_predictions = model.predict(X_test, verbose=0)
        test_predictions = scaler.inverse_transform(test_predictions)
        
        # Prédictions futures
        print(f"🔮 Generating {prediction_days} days forecast...")
        last_sequence = scaled_data[-sequence_length:].reshape(1, sequence_length, 1)
        future_predictions = []
        
        for _ in range(prediction_days):
            pred = model.predict(last_sequence, verbose=0)
            future_predictions.append(pred[0, 0])
            last_sequence = np.append(last_sequence[:, 1:, :], pred.reshape(1, 1, 1), axis=1)
        
        future_predictions = scaler.inverse_transform(np.array(future_predictions).reshape(-1, 1))
        
        # Préparer la réponse
        response = {
            'success': True,
            'symbol': symbol,
            'model_type': model_type,
            'current_price': float(prices[-1]),
            'predicted_prices': [float(p[0]) for p in future_predictions],
            'test_predictions': [float(p[0]) for p in test_predictions[-30:]],  # Dernières 30 prédictions test
            'actual_prices': [float(prices[i]) for i in range(max(0, len(prices)-30), len(prices))],
            'training_info': {
                'epochs_run': epochs,
                'final_loss': final_loss,
                'final_val_loss': final_val_loss,
                'training_samples': int(X_train.shape[0]),
                'test_samples': int(X_test.shape[0]),
                'sequence_length': sequence_length,
                'train_test_split': train_test_split
            },
            'timestamp': datetime.now().isoformat()
        }
        
        print(f"✨ Predictions generated successfully!")
        print(f"📈 Current: ${prices[-1]:.2f} → Predicted (30d): ${future_predictions[-1][0]:.2f}")
        print(f"{'='*60}\n")
        
        return jsonify(response)
        
    except Exception as e:
        print(f"❌ Error: {str(e)}")
        import traceback
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500

@app.route('/models/available', methods=['GET'])
def get_available_models():
    """Liste les types de modèles disponibles"""
    return jsonify({
        'models': ['lstm', 'rnn'],
        'default': 'lstm',
        'descriptions': {
            'lstm': 'Long Short-Term Memory - Better for long-term patterns',
            'rnn': 'Simple Recurrent Neural Network - Faster training'
        }
    })

@app.route('/stocks/popular', methods=['GET'])
def get_popular_stocks():
    """Liste des actions populaires"""
    return jsonify({
        'categories': {
            'Tech Giants': ['AAPL', 'MSFT', 'GOOGL', 'AMZN', 'META', 'NVDA', 'TSLA'],
            'Finance': ['JPM', 'BAC', 'GS', 'V', 'MA'],
            'Healthcare': ['JNJ', 'UNH', 'PFE', 'ABBV', 'TMO'],
            'Energy': ['XOM', 'CVX', 'COP', 'SLB'],
            'Consumer': ['WMT', 'KO', 'PEP', 'NKE', 'MCD'],
            'Crypto': ['BTC-USD', 'ETH-USD'],
            'Indices': ['^GSPC', '^DJI', '^IXIC']
        }
    })

if __name__ == '__main__':
    print("\n" + "="*60)
    print("🚀 Flask ML API Server")
    print("="*60)
    print("📡 Endpoints:")
    print("   GET  /health           - Health check")
    print("   POST /predict          - Train model & predict")
    print("   GET  /models/available - List available models")
    print("   GET  /stocks/popular   - List popular stocks")
    print("="*60 + "\n")
    
    app.run(host='0.0.0.0', port=5000, debug=True)
