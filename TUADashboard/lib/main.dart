import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';

void main() => runApp(const TUAApp());

class TUAApp extends StatelessWidget {
  const TUAApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Colors.black),
      home: const LunarDashboard(),
    );
  }
}

class LunarDashboard extends StatefulWidget {
  const LunarDashboard({super.key});

  @override
  State<LunarDashboard> createState() => _LunarDashboardState();
}

class _LunarDashboardState extends State<LunarDashboard> {
  List<List<PaintData>> peaksPerStep = [];
  List<List<PaintData>> pitsPerStep = [];
  List<Offset> routePoints = [];

  int currentStep = 0;
  Timer? movementTimer;
  bool isLoading = true;
  final double sensorRange = 80.0;

  @override
  void initState() {
    super.initState();
    _loadMissionData();
  }

  Future<void> _loadMissionData() async {
    try {
      String radarRes = '{"peaks":[], "pits":[]}';
      String pathRes = '{"path":[]}';

      try {
        radarRes = await rootBundle.loadString('assets/lunar_mission.json');
        pathRes = await rootBundle.loadString('assets/path_plan.json');
      } catch (e) {
        print("⚠️ JSON bulunamadı, FAKE veri ile devam ediliyor.");
      }

      final radarData = json.decode(radarRes);
      final pathData = json.decode(pathRes);

      final loadedPeaks = (radarData['peaks'] as List)
          .map((p) => Offset(p['x'].toDouble(), p['y'].toDouble()))
          .toList();

      final loadedPits = (radarData['pits'] as List)
          .map((p) => Offset(p['x'].toDouble(), p['y'].toDouble()))
          .toList();

      routePoints = (pathData['path'] as List)
          .map((p) => Offset(p['x'].toDouble(), p['y'].toDouble()))
          .toList();

      // 🔴 Eğer path boşsa FAKE path üret (debug için)
      if (routePoints.length < 2) {
        routePoints = List.generate(
          200,
          (i) => Offset(50 + i.toDouble(), 450 - i.toDouble()),
        );
      }

      // --- OPACITY PRE-CALC ---
      peaksPerStep = [];
      pitsPerStep = [];

      for (var roverPos in routePoints) {
        peaksPerStep.add(
          loadedPeaks.map((p) {
            double dist = (p - roverPos).distance;
            double opacity = dist < sensorRange
                ? 0.9 * (1.0 - (dist / sensorRange))
                : 0.1;
            return PaintData(p, opacity.clamp(0.1, 0.9));
          }).toList(),
        );

        pitsPerStep.add(
          loadedPits.map((p) {
            double dist = (p - roverPos).distance;
            double opacity = dist < sensorRange
                ? 0.9 * (1.0 - (dist / sensorRange))
                : 0.1;
            return PaintData(p, opacity.clamp(0.1, 0.9));
          }).toList(),
        );
      }

      setState(() {
        isLoading = false;
        currentStep = 0;
      });

      _startMovement();
    } catch (e) {
      print("HATA: $e");
    }
  }

  void _startMovement() {
    movementTimer?.cancel();

    movementTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;

      if (currentStep < routePoints.length - 1) {
        setState(() {
          currentStep++;
        });
      } else {
        t.cancel();
        print("✅ HEDEF TAMAMLANDI");
      }
    });
  }

  @override
  void dispose() {
    movementTimer?.cancel();
    super.dispose();
  }

  // --- DİNAMİK SİMÜLASYON VERİLERİ ---

  double get currentSpeed {
    if (currentStep == 0 || currentStep >= routePoints.length - 1) return 0.0;
    return 2.5 + (sin(currentStep * 0.5) * 0.2);
  }

  Map<String, double> get currentIMU {
    return {
      'Pitch': sin(currentStep * 0.1) * 3, // Eğilim
      'Roll': cos(currentStep * 0.1) * 2, // Yuvarlanma
    };
  }

  // Lidar bilgilerini artık daha detaylı bir harita (Map) olarak döndürüyoruz
  Map<String, dynamic> get closestObstacleInfo {
    if (peaksPerStep.isEmpty || pitsPerStep.isEmpty) {
      return {'distance': sensorRange, 'type': 'TEMİZ', 'z': 0.0};
    }

    double minD = sensorRange;
    String type = 'TEMİZ';
    double zValue = 0.0; // Yükseklik veya Derinlik

    // 1. TEPELERİ Kontrol Et
    for (var p in peaksPerStep[currentStep]) {
      if (p.opacity > 0.1) {
        double d = (p.pos - routePoints[currentStep]).distance;
        if (d < minD) {
          minD = d;
          type = 'TEPE';
          // Engelin x/y değerine göre sabit, gerçeğe yakın bir "Yükseklik" simüle ediyoruz
          zValue = 1.0 + (p.pos.dx % 4.5);
        }
      }
    }

    // 2. ÇUKURLARI Kontrol Et
    for (var p in pitsPerStep[currentStep]) {
      if (p.opacity > 0.1) {
        double d = (p.pos - routePoints[currentStep]).distance;
        if (d < minD) {
          minD = d;
          type = 'ÇUKUR';
          // Engelin x/y değerine göre sabit bir "Derinlik" simüle ediyoruz
          zValue = 1.0 + (p.pos.dy % 5.2);
        }
      }
    }

    return {'distance': minD, 'type': type, 'z': zValue};
  }

  // ---------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "TUA YER KONTROL",
          style: TextStyle(
            color: Colors.greenAccent,
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        backgroundColor: Colors.black,
        elevation: 1,
        shadowColor: Colors.greenAccent.withOpacity(0.5),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.greenAccent),
            onPressed: _loadMissionData,
          ),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.greenAccent),
            )
          : Column(
              children: [
                // ÜST TELEMETRİ BAR
                Container(
                  color: Colors.white.withOpacity(0.05),
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 25,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _infoTile("ADIM", "$currentStep"),
                      _infoTile(
                        "MESAFE",
                        "${routePoints.length - currentStep} m",
                      ),
                      _infoTile(
                        "STATÜ",
                        currentStep < routePoints.length - 1
                            ? "HAREKET HALİNDE"
                            : "GÖREV TAMAM",
                        isStatus: true,
                      ),
                    ],
                  ),
                ),

                // SOL PANEL + SAĞ RADAR
                Expanded(
                  child: Row(
                    children: [
                      // SOL PANEL
                      _buildLeftPanel(),

                      // DİKEY AYIRAÇ
                      Container(width: 1, color: Colors.white10),

                      // SAĞ RADAR
                      Expanded(
                        child: Center(
                          child: InteractiveViewer(
                            minScale: 0.5,
                            maxScale: 4,
                            child: Container(
                              width: 512,
                              height: 512,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                border: Border.all(
                                  color: Colors.greenAccent.withOpacity(0.3),
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.greenAccent.withOpacity(0.05),
                                    blurRadius: 20,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: CustomPaint(
                                painter: RadarPainter(
                                  peaks: peaksPerStep.isNotEmpty
                                      ? peaksPerStep[currentStep]
                                      : [],
                                  pits: pitsPerStep.isNotEmpty
                                      ? pitsPerStep[currentStep]
                                      : [],
                                  route: routePoints,
                                  index: currentStep,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  // SOL PANEL TASARIMI
  Widget _buildLeftPanel() {
    final obstacle = closestObstacleInfo;
    final bool hasObstacle = obstacle['type'] != 'TEMİZ';

    return Container(
      width: 260, // Sığması için genişliği biraz artırdık
      color: Colors.white.withOpacity(0.02),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelSectionTitle(Icons.speed, "MOTOR / HIZ"),
          _dataRow("Mevcut Hız", "${currentSpeed.toStringAsFixed(2)} km/s"),
          _dataRow(
            "Tahrik Sistemi",
            currentSpeed > 0 ? "AKTİF" : "BEKLEME",
            highlight: true,
          ),

          const Divider(color: Colors.white10, height: 30),

          _panelSectionTitle(Icons.radar, "LİDAR SENSÖRÜ"),
          _dataRow("Tarama Menzili", "${sensorRange.toInt()} m"),
          _dataRow(
            "Mesafe",
            hasObstacle
                ? "${obstacle['distance'].toStringAsFixed(1)} m"
                : "TEMİZ",
            highlight: hasObstacle,
          ),

          // Eğer engel varsa Türünü ve Derinlik/Yüksekliğini göster
          if (hasObstacle) ...[
            _dataRow(
              "Tespit Edilen",
              obstacle['type'],
              highlight: true,
              customColor: obstacle['type'] == 'ÇUKUR'
                  ? Colors.lightBlueAccent
                  : Colors.redAccent,
            ),
            _dataRow(
              obstacle['type'] == 'TEPE' ? "Yükseklik (Z)" : "Derinlik (Z)",
              "${obstacle['z'].toStringAsFixed(1)} m",
              highlight: true,
            ),
          ],

          const Divider(color: Colors.white10, height: 30),

          _panelSectionTitle(Icons.explore, "IMU VERİLERİ"),
          _dataRow("Pitch (X)", "${currentIMU['Pitch']!.toStringAsFixed(2)}°"),
          _dataRow("Roll (Y)", "${currentIMU['Roll']!.toStringAsFixed(2)}°"),

          const Spacer(),

          // Sistem Statüsü Uyarısı
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hasObstacle
                  ? Colors.redAccent.withOpacity(0.1)
                  : Colors.greenAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: hasObstacle
                    ? Colors.redAccent.withOpacity(0.5)
                    : Colors.greenAccent.withOpacity(0.5),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasObstacle
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle,
                  color: hasObstacle ? Colors.redAccent : Colors.greenAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  hasObstacle ? "DİKKAT: ENGEL" : "SİSTEMLER NORMAL",
                  style: TextStyle(
                    color: hasObstacle ? Colors.redAccent : Colors.greenAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelSectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey, size: 18),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dataRow(
    String label,
    String value, {
    bool highlight = false,
    Color? customColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              color:
                  customColor ?? (highlight ? Colors.redAccent : Colors.white),
              fontSize: 13,
              fontFamily: 'Courier',
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(String label, String value, {bool isStatus = false}) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 10,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isStatus
                ? (value == "GÖREV TAMAM"
                      ? Colors.blueAccent
                      : Colors.greenAccent)
                : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}

class PaintData {
  final Offset pos;
  final double opacity;
  PaintData(this.pos, this.opacity);
}

class RadarPainter extends CustomPainter {
  final List<PaintData> peaks, pits;
  final List<Offset> route;
  final int index;

  RadarPainter({
    required this.peaks,
    required this.pits,
    required this.route,
    required this.index,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()..color = Colors.greenAccent.withOpacity(0.05);

    for (double i = 0; i <= 512; i += 50) {
      canvas.drawLine(Offset(i, 0), Offset(i, 512), gridPaint);
      canvas.drawLine(Offset(0, i), Offset(512, i), gridPaint);
    }

    if (route.isNotEmpty) {
      final roverPos = route[index];
      canvas.drawLine(
        Offset(roverPos.dx, 0),
        Offset(roverPos.dx, 512),
        Paint()..color = Colors.greenAccent.withOpacity(0.05),
      );
      canvas.drawLine(
        Offset(0, roverPos.dy),
        Offset(512, roverPos.dy),
        Paint()..color = Colors.greenAccent.withOpacity(0.05),
      );
    }

    for (var p in peaks) {
      canvas.drawCircle(
        p.pos,
        2,
        Paint()..color = Colors.redAccent.withOpacity(p.opacity),
      );
    }

    for (var p in pits) {
      canvas.drawCircle(
        p.pos,
        2,
        Paint()..color = Colors.blueAccent.withOpacity(p.opacity),
      );
    }

    if (route.isNotEmpty) {
      final roverPos = route[index];

      final path = Path()..moveTo(route.first.dx, route.first.dy);
      for (var p in route) {
        path.lineTo(p.dx, p.dy);
      }

      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white12
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

      canvas.drawCircle(
        roverPos,
        12,
        Paint()..color = Colors.greenAccent.withOpacity(0.2),
      );

      canvas.drawCircle(roverPos, 4, Paint()..color = Colors.greenAccent);

      canvas.drawCircle(
        roverPos,
        80,
        Paint()
          ..color = Colors.greenAccent.withOpacity(0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );

      canvas.drawCircle(route.last, 6, Paint()..color = Colors.amberAccent);
      canvas.drawCircle(
        route.last,
        12,
        Paint()
          ..color = Colors.amberAccent.withOpacity(0.3)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) => true;
}
