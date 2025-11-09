import serial
import json
import paho.mqtt.client as mqtt
import pickle
import numpy as np
import time

# ========== LOAD TRAINED MODEL ==========
with open("ml_model/power_prediction_model.pkl", "rb") as f:
    model = pickle.load(f)

with open("ml_model/location_encoder.pkl", "rb") as f:
    encoder = pickle.load(f)

# ========== ARDUINO SERIAL SETUP ==========
ser = serial.Serial("COM4", 9600)
time.sleep(2)

# ========== MQTT SETUP ==========
broker = "test.mosquitto.org"
topic = "footgen/data"

client = mqtt.Client()
client.connect(broker, 1883, 60)
print("✅ Connected to MQTT broker... Publishing with ML predictions.\n")

# ========== LOOP ==========
while True:
    try:
        # Read data from Arduino
        line = ser.readline().decode("utf-8").strip()

        # Sometimes data arrives incomplete — skip those
        if not line.startswith("{") or not line.endswith("}"):
            continue

        data = json.loads(line)

        voltage = float(data["voltage"])
        current = float(data["current"])
        footsteps = int(data["footsteps"])

        # Example: assuming your ML model predicts power (voltage × current)
        # Prepare input for model (adjust shape as per your model)
        input_data = np.array([[voltage, current, footsteps]])
        predicted_power = model.predict(input_data)[0]

        # Combine prediction with actual readings
        data["predicted_power"] = round(float(predicted_power), 2)

        # Publish to MQTT
        client.publish(topic, json.dumps(data))
        print(f"Publishing: {data}")

    except Exception as e:
        print("⚠️ Error:", e)
        continue
