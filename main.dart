import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:excel/excel.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

void main() {
  runApp(MyApp());
}

// ---------------- Load Excel Data ----------------
Future<List<Map<String, dynamic>>> readExcelData() async {
  try {
    final data = await rootBundle.load('assets/sensor_data/power_data.xlsx');
    final bytes = data.buffer.asUint8List();
    final excel = Excel.decodeBytes(bytes);

    List<Map<String, dynamic>> sensorData = [];

    for (var table in excel.tables.keys) {
      var sheet = excel.tables[table]!;
      for (var row in sheet.rows.skip(1)) {
        sensorData.add({
          'voltage': double.tryParse(row[0]?.value.toString() ?? '0') ?? 0,
          'current': double.tryParse(row[1]?.value.toString() ?? '0') ?? 0,
          'footsteps': double.tryParse(row[2]?.value.toString() ?? '0') ?? 0,
        });
      }
    }
    return sensorData;
  } catch (e) {
    print("Error loading Excel: $e");
    return [];
  }
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FootGen AI',
      theme: ThemeData(primarySwatch: Colors.pink),
      home: SplashScreen(),
    );
  }
}

// ---------------- Splash Screen ----------------
class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: 2),
    );

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, 1),
      end: Offset(0, 0),
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();

    Timer(Duration(seconds: 3), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => HomeScreen()),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SlideTransition(
          position: _slideAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo.png', height: 120),
              SizedBox(height: 20),
              Text(
                'FootGen AI',
                style: TextStyle(
                  color: Colors.pinkAccent,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Home Screen ----------------
class HomeScreen extends StatelessWidget {
  final double footstep = 75;
  final double current = 60;
  final double voltage = 85;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("System Performance"),
        backgroundColor: Colors.pinkAccent,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text("System Performance",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                buildProgress("Footstep", footstep, Colors.blue),
                buildProgress("Current", current, Colors.orange),
                buildProgress("Voltage", voltage, Colors.green),
              ],
            ),
            SizedBox(height: 40),

            Text("Overall Performance",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: LineChart(LineChartData(
                gridData: FlGridData(show: false),
                titlesData: FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      FlSpot(0, 1),
                      FlSpot(1, 1.5),
                      FlSpot(2, 1.4),
                      FlSpot(3, 3.4),
                      FlSpot(4, 2),
                      FlSpot(5, 2.2),
                      FlSpot(6, 1.8),
                    ],
                    isCurved: true,
                    color: Colors.pink,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.pink.withOpacity(0.3),
                    ),
                  ),
                ],
              )),
            ),
            SizedBox(height: 40),

            ElevatedButton.icon(
              icon: Icon(Icons.analytics),
              label: Text("AI Prediction"),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                textStyle: TextStyle(fontSize: 18),
                backgroundColor: Colors.pinkAccent,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => PredictionScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget buildProgress(String label, double value, Color color) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 90,
              width: 90,
              child: CircularProgressIndicator(
                value: value / 100,
                strokeWidth: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            Text("${value.toInt()}%",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        SizedBox(height: 8),
        Text(label, style: TextStyle(fontSize: 16)),
      ],
    );
  }
}

// ---------------- Prediction Screen ----------------
class PredictionScreen extends StatefulWidget {
  @override
  _PredictionScreenState createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  List<Map<String, dynamic>> sensorData = [];
  int currentIndex = 0;
  String prediction = "Waiting...";
  double predictedPower = 0.0;
  final AudioPlayer _player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    loadExcelData();
  }

  Future<void> loadExcelData() async {
    sensorData = await readExcelData();
    if (sensorData.isNotEmpty) {
      Timer.periodic(Duration(seconds: 3), (timer) async {
        if (currentIndex < sensorData.length) {
          double voltage = sensorData[currentIndex]['voltage'];
          double current = sensorData[currentIndex]['current'];
          double footsteps = sensorData[currentIndex]['footsteps'];
          await getPrediction(voltage, current, footsteps, "Center");
          currentIndex++;
        } else {
          timer.cancel();
        }
      });
    }
  }

  // ---------------- Connect to Flask API ----------------
  Future<void> getPrediction(
    double voltage, double current, double footsteps, String location) async {
  try {
    // Use your Flask server IP (same WiFi)
    var url = Uri.parse("http://192.168.100.217:5000/predict");

    var response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "voltage": voltage,
        "current": current,
        "footsteps": footsteps,
        "location": location
      }),
    );

    if (response.statusCode == 200) {
      var result = json.decode(response.body);
      setState(() {
        predictedPower = result["predicted_power"];

        // Smart message categories
        if (predictedPower >= 3.5) {
          prediction = "🔥 Critical Power Load! System Overheating";
        } else if (predictedPower >= 2.5) {
          prediction = "⚠️ High Power Detected – Check Footsteps Load";
        } else {
          prediction = "⚡ Power Level: Normal";
        }
      });

      // Play sound if critical or high
      if (prediction.contains("⚠️") || prediction.contains("🔥")) {
        await _player.play(AssetSource('sound/alarm.mp3'));
      }
    } else {
      setState(() => prediction = "❌ Server Error (${response.statusCode})");
    }
  } catch (e) {
    print("API Error: $e");
    setState(() => prediction = "🌐 Connection Error: Check Wi-Fi & Server");
  }
}


  Widget _buildCircleIndicator(
      String label, double value, double maxValue, Color color) {
    return CircularPercentIndicator(
      radius: 80,
      lineWidth: 10,
      percent: (value / maxValue).clamp(0.0, 1.0),
      center: Text("${value.toStringAsFixed(1)}",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      progressColor: color,
      backgroundColor: Colors.grey[300]!,
      circularStrokeCap: CircularStrokeCap.round,
      footer: Padding(
        padding: const EdgeInsets.only(top: 8.0),
        child: Text(label,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double voltage =
        currentIndex < sensorData.length ? sensorData[currentIndex]['voltage'] : 0;
    double current =
        currentIndex < sensorData.length ? sensorData[currentIndex]['current'] : 0;
    double footsteps =
        currentIndex < sensorData.length ? sensorData[currentIndex]['footsteps'] : 0;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text("AI Prediction"),
        centerTitle: true,
        backgroundColor: Colors.pinkAccent,
        elevation: 5,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text("System Performance",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildCircleIndicator("Voltage", voltage, 300, Colors.orange),
                _buildCircleIndicator("Current", current, 50, Colors.blue),
                _buildCircleIndicator("Footsteps", footsteps, 100, Colors.green),
              ],
            ),
            SizedBox(height: 30),

            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              elevation: 5,
              color: prediction.contains("High")
                  ? Colors.red[100]
                  : Colors.green[100],
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text("AI Predicted Power",
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    SizedBox(height: 10),
                    Text("${predictedPower.toStringAsFixed(3)} W",
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.pinkAccent)),
                    SizedBox(height: 10),
                    Text(prediction,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: prediction.contains("High")
                                ? Colors.red
                                : Colors.green)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
