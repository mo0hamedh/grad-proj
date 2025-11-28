
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BluetoothService extends ChangeNotifier {

  Stream<bool> get isScanning => FlutterBluePlus.isScanning;
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Future<void> startScan({Duration? timeout}) async {
    await FlutterBluePlus.startScan(timeout: timeout);
    notifyListeners();
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
    notifyListeners();
  }

  Stream<BluetoothConnectionState> connectionState(BluetoothDevice device) {
    return device.connectionState;
  }

  Future<void> connect(BluetoothDevice device) async {
    await device.connect();
    notifyListeners();
  }

  Future<void> disconnect(BluetoothDevice device) async {
    await device.disconnect();
    notifyListeners();
  }
}
