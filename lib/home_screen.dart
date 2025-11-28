
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' hide BluetoothService;
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

import 'bluetooth_service.dart';
import 'main.dart'; // To access ThemeProvider

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Data for ECG and EMG charts
  final List<FlSpot> _ecgData = [];
  final List<FlSpot> _emgData = [];
  double _ecgXValue = 0;
  double _emgXValue = 0;
  final Random _random = Random();

  late BluetoothService _bluetoothService;
  StreamSubscription<List<ScanResult>>? _scanResultsSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;

  BluetoothDevice? _connectedDevice;
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _bluetoothService = Provider.of<BluetoothService>(context, listen: false);
    // Listen to scan results
    _scanResultsSubscription = _bluetoothService.scanResults.listen((results) {
      if (mounted) {
        setState(() {}); // Rebuild to show new devices
      }
    });
    // Start generating dummy data for charts
    _generateEcgData();
    _generateEmgData();
  }

  @override
  void dispose() {
    _scanResultsSubscription?.cancel();
    _connectionStateSubscription?.cancel();
    _stopScan();
    super.dispose();
  }

  // Generates dummy ECG data
  void _generateEcgData() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      if (mounted) {
        setState(() {
          _ecgXValue += 0.1;
          _ecgData.add(FlSpot(_ecgXValue, _random.nextDouble() * 2 - 1));
          if (_ecgData.length > 50) {
            _ecgData.removeAt(0);
          }
        });
      }
      return mounted;
    });
  }

  // Generates dummy EMG data
  void _generateEmgData() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 50));
      if (mounted) {
        setState(() {
          _emgXValue += 0.1;
          _emgData.add(FlSpot(_emgXValue, _random.nextDouble() * 4 - 2));
          if (_emgData.length > 100) {
            _emgData.removeAt(0);
          }
        });
      }
      return mounted;
    });
  }


  Future<void> _startScan() async {
    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      return;
    }
    _bluetoothService.startScan(timeout: const Duration(seconds: 15));
  }

  Future<void> _stopScan() async {
    _bluetoothService.stopScan();
  }

  void _connectToDevice(BluetoothDevice device) {
    setState(() {
      _isConnecting = true;
    });
    _connectionStateSubscription?.cancel(); // Cancel any previous subscription
    _connectionStateSubscription = _bluetoothService.connectionState(device).listen((state) {
      if (mounted) {
        setState(() {
          if (state == BluetoothConnectionState.connected) {
            _connectedDevice = device;
            _isConnecting = false;
            _stopScan(); // Stop scanning once connected
          } else if (state == BluetoothConnectionState.disconnected) {
            _connectedDevice = null;
            _isConnecting = false;
          }
        });
      }
    });
    _bluetoothService.connect(device).catchError((error) {
      if(mounted) {
        setState(() {
          _isConnecting = false;
        });
      }
    });
  }

  void _disconnectFromDevice(BluetoothDevice device) {
    _bluetoothService.disconnect(device);
  }


  void _showBluetoothDevicesDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Bluetooth Devices'),
          content: StreamBuilder<bool>(
            stream: _bluetoothService.isScanning,
            initialData: false,
            builder: (context, snapshot) {
              final isScanning = snapshot.data ?? false;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    onPressed: isScanning ? _stopScan : _startScan,
                    child: Text(isScanning ? 'Stop Scan' : 'Start Scan'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 300,
                    width: 300,
                    child: StreamBuilder<List<ScanResult>>(
                      stream: _bluetoothService.scanResults,
                      initialData: const [],
                      builder: (context, snapshot) {
                        final results = snapshot.data ?? [];
                        return ListView.builder(
                          itemCount: results.length,
                          itemBuilder: (context, index) {
                            final result = results[index];
                            final device = result.device;
                            return ListTile(
                              title: Text(device.platformName.isNotEmpty ? device.platformName : 'Unknown Device'),
                              subtitle: Text(device.remoteId.toString()),
                              onTap: () {
                                if (_connectedDevice?.remoteId == device.remoteId) {
                                  _disconnectFromDevice(device);
                                } else {
                                  _connectToDevice(device);
                                }
                                Navigator.of(context).pop();
                              },
                              trailing: _connectedDevice?.remoteId == device.remoteId
                                ? const Icon(Icons.bluetooth_connected, color: Colors.blue)
                                : null,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isConnected = _connectedDevice != null;

    String tooltipText = 'Connect to Device';
    if (_isConnecting) {
      tooltipText = 'Connecting...';
    } else if (isConnected) {
      tooltipText = 'Connected to ${_connectedDevice!.platformName}';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medical Monitor'),
        actions: [
          IconButton(
            icon: Icon(themeProvider.themeMode == ThemeMode.dark
                ? Icons.light_mode
                : Icons.dark_mode),
            onPressed: () => themeProvider.toggleTheme(),
            tooltip: 'Toggle Theme',
          ),
          IconButton(
            icon: Icon(isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled, color: isConnected ? Colors.blue : null),
            onPressed: _showBluetoothDevicesDialog,
            tooltip: tooltipText,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildConnectionStatusCard(context),
            const SizedBox(height: 16),
            _buildVitalSignCard(context, 'Blood Pressure', '120/80', 'mmHg', Icons.favorite_border),
            const SizedBox(height: 16),
            _buildVitalSignCard(context, 'Oxygen Saturation', '98', '%', Icons.air),
            const SizedBox(height: 24),
            _buildEcgChartCard(context),
            const SizedBox(height: 24),
            _buildEmgChartCard(context), // Add the new EMG chart
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionStatusCard(BuildContext context) {
    Widget content;
    if (_isConnecting) {
      content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Text('Connecting...', style: Theme.of(context).textTheme.titleLarge),
        ],
      );
    } else if (_connectedDevice != null) {
      content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Connected to ${_connectedDevice!.platformName.isNotEmpty ? _connectedDevice!.platformName : 'Unknown Device'}',
              style: Theme.of(context).textTheme.titleLarge,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    } else {
      content = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cancel, color: Colors.red, size: 30),
          const SizedBox(width: 12),
          Text('Device Disconnected', style: Theme.of(context).textTheme.titleLarge),
        ],
      );
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: content,
      ),
    );
  }

  Widget _buildVitalSignCard(BuildContext context, String title, String value, String unit, IconData icon) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(value, style: Theme.of(context).textTheme.displayLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(width: 8),
                    Text(unit, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Chart for ECG
  Widget _buildEcgChartCard(BuildContext context) {
    return _buildChartCard(context, 'ECG - Heart Rate', _ecgData, -1.5, 1.5, Theme.of(context).colorScheme.primary);
  }

  // Chart for EMG
  Widget _buildEmgChartCard(BuildContext context) {
    return _buildChartCard(context, 'EMG - Muscle Activity', _emgData, -2.5, 2.5, Colors.green);
  }

  // Generic chart widget
  Widget _buildChartCard(BuildContext context, String title, List<FlSpot> data, double minY, double maxY, Color color) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(show: true),
                  minX: data.isNotEmpty ? data.first.x : 0,
                  maxX: data.isNotEmpty ? data.last.x : 1,
                  minY: minY,
                  maxY: maxY,
                  lineBarsData: [
                    LineChartBarData(
                      spots: data,
                      isCurved: true,
                      color: color,
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: false),
                    ),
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
