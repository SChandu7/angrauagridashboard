// lib/main.dart
// ANGRAU Dashboard — full-page faint background, header, charts, pest table
// Put your background at assets/005-ANGRAU.webp and run flutter pub get

import 'dart:async';
import 'dart:convert';
// removed: import 'dart:html' as html; // web download (not available on Android)
import 'dart:io' as io;
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';

// mobile file + share packages
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  runApp(const AgroDashboardApp());
}

class AgroDashboardApp extends StatelessWidget {
  const AgroDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ANGRAU Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00A6FF)),
        textTheme: GoogleFonts.openSansTextTheme(),
        useMaterial3: true,
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // basic state
  final List<String> _nodes = ['LAM-CHL-F1', 'LAM-CHL-F2', 'LAM-CHL-F3'];
  String _selectedNode = 'LAM-CHL-F1';
  DateTime _lastUpdate = DateTime.now();

  // location editable
  String _village = 'Mangalagiri';
  String _district = 'Guntur';
  String _state = 'Andhra Pradesh';

  // sensors
  double _temp = 30.2, _hum = 41.9, _pres = 1.0138;
  double _microTemp = 28.9, _microHum = 43.6;

  final Random _rng = Random();
  Timer? _ticker;
  // ===== MACRO CLIMATE =====
double _lightIntensity = 0.0;
double _windSpeed = 0.0;
int _windDirection = 0;
double _rainfall = 0.0;

// ===== MICRO CLIMATE =====
double _microWindSpeed = 0.0;
double _microRainfall = 0.0;
int _microWindDirection = 0; // (future use if needed)


  // sample pest rows
  final List<Map<String, dynamic>> _pestRows = [
    {
      'sno': 1,
      'pest': 'శనగపుట్ల పురుగు',
      'conditions_met': '0 of 3',
      'probability': '0%',
      'advice': 'Apply fish oil + Teepol @ 3-3.5 litre + 500 ml/ha.',
      'alert': true,
    },
    {
      'sno': 2,
      'pest': 'తానా వ్యాధి (sample)',
      'conditions_met': '1 of 3',
      'probability': '12%',
      'advice': 'Monitor field, spray if necessary.',
      'alert': false,
    },
  ];

  // NEW: selected past range (30m, 60m, 1d, 3d)
  String _pastRange = '1d';

  @override
  void initState() {
    super.initState();
    // fixed: use _ticker and provide Timer param to the callback
    _ticker = Timer.periodic(const Duration(seconds: 4), (timer) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    setState(() {
      _temp = double.parse((_temp + (_rng.nextDouble() - 0.5) * 0.6).toStringAsFixed(2));
      _hum = double.parse((_hum + (_rng.nextDouble() - 0.5) * 0.8).toStringAsFixed(2));
      _pres = double.parse((_pres + (_rng.nextDouble() - 0.5) * 0.001).toStringAsFixed(4));
      _microTemp = double.parse((_microTemp + (_rng.nextDouble() - 0.5) * 0.3).toStringAsFixed(2));
      _microHum = double.parse((_microHum + (_rng.nextDouble() - 0.5) * 0.7).toStringAsFixed(2));
      _lastUpdate = DateTime.now();
    });
  }

  // simple spot generator
  List<FlSpot> _genSpots(double base, double amp) {
    return List.generate(24, (i) {
      final y = base + sin(i / 3) * amp + (i % 4) * 0.2;
      return FlSpot(i.toDouble(), double.parse(y.toStringAsFixed(3)));
    });
  }

  // CSV download (mobile-friendly)
  Future<void> _downloadCsv() async {
    final header = ['sensor', 'value', 'unit'];
    final rows = [
      ['temperature', _temp.toStringAsFixed(2), '°C'],
      ['humidity', _hum.toStringAsFixed(2), '%'],
      ['pressure', _pres.toStringAsFixed(4), 'bar'],
      ['micro_temp', _microTemp.toStringAsFixed(2), '°C'],
      ['micro_humidity', _microHum.toStringAsFixed(2), '%'],
    ];


    final sb = StringBuffer()..writeln(header.join(','));
    for (final r in rows) sb.writeln(r.map((e) => '"$e"').join(','));

    final csv = sb.toString();

    // If running on web unexpectedly, show message (we removed dart:html)
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV download not supported in this build.')));
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final fname = 'angrau_data_${DateTime.now().toIso8601String()}.csv';
      final file = io.File('${tempDir.path}/$fname');
      await file.writeAsString(csv);

      // Share the file using platform share sheet (user can save / email / upload)
      await Share.shareFiles([file.path], text: 'ANGRAU CSV data');

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('CSV saved to ${file.path} and share sheet opened.')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to create CSV: $e')));
    }
  }

  Future<void> _copySms() async {
    const message = 'ANGRAU Alert — check dashboard.';
    await Clipboard.setData(const ClipboardData(text: message));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('SMS text copied to clipboard.')));
  }

  Future<void> _editLocationDialog() async {
    final villageCtl = TextEditingController(text: _village);
    final districtCtl = TextEditingController(text: _district);
    final stateCtl = TextEditingController(text: _state);

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Edit Location', style: GoogleFonts.notoSans()),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: villageCtl, decoration: const InputDecoration(labelText: 'Village')),
              const SizedBox(height: 8),
              TextField(controller: districtCtl, decoration: const InputDecoration(labelText: 'District')),
              const SizedBox(height: 8),
              TextField(controller: stateCtl, decoration: const InputDecoration(labelText: 'State')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel', style: GoogleFonts.notoSans())),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _village = villageCtl.text.trim().isEmpty ? _village : villageCtl.text.trim();
                  _district = districtCtl.text.trim().isEmpty ? _district : districtCtl.text.trim();
                  _state = stateCtl.text.trim().isEmpty ? _state : stateCtl.text.trim();
                });
                Navigator.of(ctx).pop();
              },
              child: Text('Save', style: GoogleFonts.notoSans()),
            )
          ],
        );
      },
    );
  }

  Widget _header() {
    return Container(
      height: 96,
      color: const Color(0xFFDFF7B9),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        // small emblem left
        Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black12)),
          child: Image.asset(
            'assets/angrau_logo.png',
            fit: BoxFit.contain,
            errorBuilder: (ctx, e, s) => const Icon(Icons.account_balance, color: Colors.green),
          ),
        ),
        const SizedBox(width: 17),
        // title
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Acharya N.G.Ranga Agricultural University', style: GoogleFonts.notoSans(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.blue[900])),
            const SizedBox(height: 4),
            Text('ANGRAU Farm Station — APSARA', style: GoogleFonts.notoSans(fontSize: 12, fontWeight: FontWeight.w900)),
          ]),
        ),

        // node selector
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.black12)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedNode,
              items: _nodes.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
              onChanged: (v) => setState(() => _selectedNode = v ?? _selectedNode),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // location + edit
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Location:', style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black54)),
            const SizedBox(width: 6),
            Text('$_village, $_district, $_state', style: GoogleFonts.notoSans(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            IconButton(onPressed: _editLocationDialog, icon: const Icon(Icons.edit, size: 18)),
          ]),
          Text('Lat:16.12345678°N Lon:80.32456789°E', style: GoogleFonts.notoSans(fontSize: 11, color: Colors.black54)),
        ]),

        const SizedBox(width: 12),

        // last update
        Text('Last Update: ${_lastUpdate.toLocal().toString().split('.').first}', style: GoogleFonts.notoSans(fontSize: 12)),
        const SizedBox(width: 12),

        // drone icon
        Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black12)), child: const Icon(Icons.air, color: Colors.teal)),
        const SizedBox(width: 10),

        // download & sms & login
        ElevatedButton.icon(
          onPressed: _downloadCsv,
          icon: const Icon(Icons.download, size: 16),
          label: const Text('Download'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7CC95F), // light green (requested)
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(onPressed: _copySms, icon: const Icon(Icons.sms, size: 16), label: const Text('SMS'), style: ElevatedButton.styleFrom(backgroundColor: Colors.orange)),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: () => _showLoginDialog(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF7CC95F), // light green (requested)
          ),
          child: Text('Log in (ANGRAU)', style: GoogleFonts.notoSans()),
        ),
      ]),
    );
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ANGRAU Login', style: GoogleFonts.notoSans()),
        content: Text('Login placeholder — implement your authentication here', style: GoogleFonts.notoSans()),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Close', style: GoogleFonts.notoSans()))],
      ),
    );
  }

  // chart card includes header with min/max and date display
  Widget _chartCard(String title, List<FlSpot> spots) {
    final ys = spots.map((s) => s.y).toList();
    final minY = (ys.isNotEmpty) ? ys.reduce(min) : 0.0;
    final maxY = (ys.isNotEmpty) ? ys.reduce(max) : 0.0;
    final dateLabel = DateTime.now().toLocal().toString().split(' ').first;

    return Container(
      height: 220,
      margin: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black12)),
      child: Column(children: [
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: const BoxDecoration(color: Color(0xFF00A6FF), borderRadius: BorderRadius.only(topLeft: Radius.circular(10), topRight: Radius.circular(10))),
          child: Row(children: [
            Expanded(child: Text(title, style: GoogleFonts.notoSans(color: Colors.white, fontWeight: FontWeight.w700))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('Min: ${minY.toStringAsFixed(2)}  Max: ${maxY.toStringAsFixed(2)}', style: GoogleFonts.notoSans(color: Colors.white70, fontSize: 12)),
              Text(dateLabel, style: GoogleFonts.notoSans(color: Colors.white70, fontSize: 11)),
            ]),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: LineChart(LineChartData(
              minX: 0,
              maxX: 23,
              gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (v) => FlLine(color: Colors.black12, strokeWidth: 1)),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: Colors.teal,
                  barWidth: 2,
                  belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [Colors.teal.withOpacity(0.25), Colors.transparent], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                  dotData: FlDotData(show: false),
                )
              ],
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  tooltipPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  tooltipMargin: 8,
                  getTooltipItems: (touched) {
                    return touched.map((t) {
                      return LineTooltipItem('${t.y.toStringAsFixed(2)}', const TextStyle(color: Colors.white, backgroundColor: Colors.black87));
                    }).toList();
                  },
                ),
              ),
            )),
          ),
        )
      ]),
    );
  }

  // NEW: Top row live + past forecast (moved from left column)
  Widget _topForecastsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(child: _liveForecastCard()),
          const SizedBox(width: 12),
          Expanded(child: _pastForecastCardWithButtons()),
        ],
      ),
    );
  }

  Widget _liveForecastCard() {
    return Container(
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Live Forecast', style: GoogleFonts.notoSans(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('Temp: ${_temp.toStringAsFixed(2)} °C • Humidity: ${_hum.toStringAsFixed(2)} % • Pressure: ${_pres.toStringAsFixed(4)} bar', style: GoogleFonts.notoSans()),
      ]),
    );
  }

  // UPDATED: includes quick buttons for ranges (30m, 60m, 1d, 3d)
  Widget _pastForecastCardWithButtons() {
    return Container(
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Past Forecast (sample)', style: GoogleFonts.notoSans(fontSize: 16, fontWeight: FontWeight.w700))),
          // show selected range
          Text(_pastRangeLabel(), style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black54)),
        ]),
        const SizedBox(height: 8),

        // Quick range buttons
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _rangeButton('30m', '30m'),
            _rangeButton('60m', '60m'),
            _rangeButton('1d', '1d'),
            _rangeButton('3d', '3d'),
          ],
        ),

        const SizedBox(height: 10),
        // sample display that changes with selection (simple placeholder)
        Text(_pastRangeDisplayText(), style: GoogleFonts.notoSans()),
      ]),
    );
  }

  Widget _rangeButton(String label, String value) {
    final selected = _pastRange == value;
    return ElevatedButton(
      onPressed: () {
        setState(() {
          _pastRange = value;
        });
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: selected ? const Color(0xFF00A6FF) : Colors.grey[200],
        foregroundColor: selected ? Colors.white : Colors.black87,
      ),
      child: Text(label),
    );
  }

  String _pastRangeLabel() {
    switch (_pastRange) {
      case '30m':
        return 'Last 30 minutes';
      case '60m':
        return 'Last 60 minutes';
      case '1d':
        return 'Last 1 day';
      case '3d':
        return 'Last 3 days';
    }
    return '';
  }

  String _pastRangeDisplayText() {
    // placeholder sample text — replace with real data logic later
    switch (_pastRange) {
      case '30m':
        return 'Showing sample past-30-minute summary (temp + hum).';
      case '60m':
        return 'Showing sample past-60-minute summary (temp + hum).';
      case '1d':
        return 'Showing sample past-1-day summary (temp + hum).';
      case '3d':
        return 'Showing sample past-3-day summary (temp + hum).';
    }
    return '';
  }

 Widget _pestTableWidget() {
  return Container(
    margin: const EdgeInsets.all(6),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.black12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pest & Disease Forecast',
          style: GoogleFonts.notoSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),

        // 👇 RESPONSIVE TABLE
        LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: constraints.maxWidth,
                ),
                child: DataTable(
                  columnSpacing: 16,
                  headingRowColor:
                      MaterialStateProperty.all(Colors.grey[300]),
                  columns: [
                    DataColumn(
                        label: _headerText('S.No')),
                    DataColumn(
                        label: _headerText('Pest / Disease')),
                    DataColumn(
                        label: _headerText('Conditions Met')),
                    DataColumn(
                        label: _headerText('Probability')),
                    DataColumn(
                        label: _headerText('IPM Advice')),
                  ],
                  rows: _pestRows.map((r) {
                    final isAlert = r['alert'] == true;
                    return DataRow(
                      color: MaterialStateProperty.all(
                        isAlert ? Colors.red[100] : Colors.white,
                      ),
                      cells: [
                        DataCell(Text('${r['sno']}')),
                        DataCell(Text('${r['pest']}')),
                        DataCell(Text('${r['conditions_met']}')),
                        DataCell(Text('${r['probability']}')),

                        // 👇 WRAP LONG TEXT
                        DataCell(
                          SizedBox(
                            width: 280, // responsive width
                            child: Text(
                              '${r['advice']}',
                              softWrap: true,
                              overflow: TextOverflow.visible,
                              style: GoogleFonts.notoSans(),
                            ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            );
          },
        ),
      ],
    ),
  );
}

Widget _headerText(String text) {
  return Text(
    text,
    style: GoogleFonts.notoSans(fontWeight: FontWeight.w700),
  );
}



  @override
  Widget build(BuildContext context) {
    // Full-page stack with faint background image (watermark)
    return Scaffold(
      body: Stack(
        children: [
          // background watermark (faint)
          Positioned.fill(
            child: Opacity(
              opacity: 0.08, // adjust between 0.03 - 0.12 as preferred
              child: Image.asset(
                'assets/005-ANGRAU.webp',
                fit: BoxFit.cover,
                errorBuilder: (ctx, e, s) => const SizedBox.shrink(),
              ),
            ),
          ),

          // Foreground content
          Column(
            children: [
              _header(),
              // NEW: top small dashboard row (live + past with buttons)
             
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 12),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        // left column metrics (note: lRive/past moved to top, so removed here)
                     SizedBox(
  width: 450,
  height: MediaQuery.of(context).size.height * 0.64,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [

      // ===== MACRO HEADER =====
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF00A6FF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          'Ambient Weather (Macro Climate)',
          style: GoogleFonts.notoSans(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 8),

      // ===== MACRO GRID (NO SCROLL) =====
      GridView.count(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.95,
        shrinkWrap: true,                               // ✅ IMPORTANT
        physics: const NeverScrollableScrollPhysics(), // ✅ IMPORTANT
        children: [
          _miniMetricCard(icon: Icons.thermostat, label: 'Temp', value: '${_temp.toStringAsFixed(2)} °C'),
          _miniMetricCard(icon: Icons.opacity, label: 'Humidity', value: '${_hum.toStringAsFixed(2)} %'),
          _miniMetricCard(icon: Icons.speed, label: 'Pressure', value: '${_pres.toStringAsFixed(4)} bar'),
          _miniMetricCard(icon: Icons.wb_sunny, label: 'Light', value: '${_lightIntensity.toStringAsFixed(0)} lux'),
          _miniMetricCard(icon: Icons.air, label: 'Wind Spd', value: '${_windSpeed.toStringAsFixed(2)} m/s'),
          _miniMetricCard(icon: Icons.explore, label: 'Wind Dir', value: '$_windDirection°'),
          _miniMetricCard(icon: Icons.grain, label: 'Rain', value: '${_rainfall.toStringAsFixed(2)} mm'),
        ],
      ),

      const SizedBox(height: 12),

      // ===== MICRO HEADER =====
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF5AC475),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Micro Climate',
          style: GoogleFonts.notoSans(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 8),

      // ===== MICRO GRID (NO SCROLL) =====
      GridView.count(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.95,
        shrinkWrap: true,                               // ✅
        physics: const NeverScrollableScrollPhysics(), // ✅
        children: [
          _miniMetricCard(icon: Icons.thermostat, label: 'Micro Temp', value: '${_microTemp.toStringAsFixed(2)} °C'),
          _miniMetricCard(icon: Icons.opacity, label: 'Micro Hum', value: '${_microHum.toStringAsFixed(2)} %'),
          _miniMetricCard(icon: Icons.air, label: 'Micro Wind', value: '${_microWindSpeed.toStringAsFixed(2)} m/s'),
          _miniMetricCard(icon: Icons.grain, label: 'Micro Rain', value: '${_microRainfall.toStringAsFixed(2)} mm'),
        ],
      ),
    ],
  ),
),

                    
                                        
                                        
                                        
                        const SizedBox(width: 12),
                                        
                        // right charts area (flexible)
                        Expanded(
                          child: Column(children: [
                            Row(children: [
                              Expanded(child: _chartCard('Temperature (Macro)', _genSpots(32, 3.5))),
                              Expanded(child: _chartCard('Humidity (Macro)', _genSpots(45, 2))),
                              Expanded(child: _chartCard('Pressure (Macro)', _genSpots(1.01, 0.004))),
                            ]),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(child: _chartCard('Wind Speed (Macro)', _genSpots(5, 1.5))),
                              Expanded(child: _chartCard('Light Intensity (Macro)', _genSpots(8000, 200))),
                              Expanded(child: _chartCard('Rainfall (Macro)', _genSpots(2, 1.5))),
                            ]),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      // bottom: pest table
                      _pestTableWidget(),
                      const SizedBox(height: 24),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  
  
  Widget _miniMetricCard({
  required IconData icon,
  required String label,
  required String value,
}) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.blue),
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.notoSans(
            fontSize: 12,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.notoSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}


  // small helper to render metric card
  Widget _metricCard({required IconData icon, required String label, required String value, String? subtitle}) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.black12)),
      child: Row(children: [
        CircleAvatar(backgroundColor: Colors.blueAccent, child: Icon(icon, color: Colors.white)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: GoogleFonts.notoSans(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(value, style: GoogleFonts.notoSans(fontWeight: FontWeight.w800, color: Colors.teal)),
            if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle, style: GoogleFonts.notoSans(fontSize: 12, color: Colors.black54))],
          ]),
        )
      ]),
    );
  }
}