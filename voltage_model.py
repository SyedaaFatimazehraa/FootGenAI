import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestRegressor
from sklearn.model_selection import train_test_split
from tensorflow import keras
import tensorflow as tf

# Generate sample data
time = np.arange(0, 100, 1).reshape(-1, 1)
voltage = np.sin(time / 10) + np.random.normal(0, 0.1, 100)

# Split data
X_train, X_test, y_train, y_test = train_test_split(time, voltage, test_size=0.2)

# Step 1: Train Random Forest
rf = RandomForestRegressor(n_estimators=50)
rf.fit(X_train, y_train)

# Step 2: Generate Predictions from Random Forest
y_pred_train = rf.predict(X_train)

# Step 3: Train a small Neural Network on RF predictions
model = keras.Sequential([
    keras.layers.Dense(16, activation='relu', input_shape=(1,)),
    keras.layers.Dense(8, activation='relu'),
    keras.layers.Dense(1)
])
model.compile(optimizer='adam', loss='mse')
model.fit(X_train, y_pred_train, epochs=50, verbose=0)

# Step 4: Convert to TFLite
converter = tf.lite.TFLiteConverter.from_keras_model(model)
tflite_model = converter.convert()

# Save TFLite model
with open("voltage_predictor.tflite", "wb") as f:
    f.write(tflite_model)

print("✅ TFLite model saved as voltage_predictor.tflite")
