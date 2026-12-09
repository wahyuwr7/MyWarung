import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';

import 'receipt_formatter.dart';

class EscPos {
  static const List<int> init = [0x1B, 0x40];
  static const List<int> alignCenter = [0x1B, 0x61, 0x01];
  static const List<int> alignLeft = [0x1B, 0x61, 0x00];
  static const List<int> alignRight = [0x1B, 0x61, 0x02];
  static const List<int> boldOn = [0x1B, 0x45, 0x01];
  static const List<int> boldOff = [0x1B, 0x45, 0x00];
  static const List<int> textNormal = [0x1D, 0x21, 0x00];
  static const List<int> textLarge = [0x1D, 0x21, 0x11];
  static const List<int> lineFeed = [0x0A];
}

class PrinterHelper {
  // Singleton
  static final PrinterHelper _instance = PrinterHelper._internal();
  factory PrinterHelper() => _instance;
  PrinterHelper._internal();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Future<bool> checkPermission() async {
    // Request Bluetooth and Location permissions
    // Android 12+ needs BLUETOOTH_SCAN, BLUETOOTH_CONNECT
    // Older Android needs BLUETOOTH, BLUETOOTH_ADMIN, ACCESS_FINE_LOCATION

    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    return statuses.values.every((status) => status.isGranted);
  }

  Future<List<BluetoothInfo>> getBondedDevices() async {
    try {
      final List<BluetoothInfo> list =
          await PrintBluetoothThermal.pairedBluetooths;
      return list;
    } catch (e) {
      return [];
    }
  }

  Future<bool> connect(String macAddress) async {
    try {
      final bool result =
          await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
      _isConnected = result;
      return result;
    } catch (e) {
      _isConnected = false;
      return false;
    }
  }

  /// Asks the plugin whether the printer link is still up (it drops when
  /// the printer is switched off).
  Future<bool> refreshStatus() async {
    try {
      _isConnected = await PrintBluetoothThermal.connectionStatus;
    } catch (e) {
      _isConnected = false;
    }
    return _isConnected;
  }

  Future<bool> disconnect() async {
    try {
      final bool result = await PrintBluetoothThermal.disconnect;
      _isConnected =
          !result; // If disconnected successfully, isConnected is false
      return result;
    } catch (e) {
      return false;
    }
  }

  Future<void> printText(String text) async {
    if (!_isConnected) return;

    final bool connectionStatus = await PrintBluetoothThermal.connectionStatus;
    if (connectionStatus) {
      // Plain ASCII; most thermal printers accept it without setup.
      List<int> bytes = text.codeUnits;
      await PrintBluetoothThermal.writeBytes(bytes);
    }
  }

  /// Prints a formatted receipt. Does nothing if not connected.
  Future<void> printReceipt(ReceiptText receipt) async {
    if (!_isConnected) return;

    List<int> bytes = [];
    bytes += EscPos.init;

    // Shop name (center, bold, large)
    bytes += EscPos.alignCenter;
    bytes += EscPos.boldOn;
    bytes += EscPos.textLarge;
    bytes += _textToBytes(receipt.title);
    bytes += EscPos.lineFeed;
    bytes += EscPos.textNormal;
    bytes += EscPos.boldOff;

    for (final line in receipt.header) {
      bytes += _textToBytes(line);
      bytes += EscPos.lineFeed;
    }

    bytes += EscPos.alignLeft;
    for (final line in receipt.body) {
      bytes += _textToBytes(line);
      bytes += EscPos.lineFeed;
    }

    bytes += EscPos.alignCenter;
    if (receipt.footer.isNotEmpty) {
      bytes += _textToBytes(receipt.footer);
      bytes += EscPos.lineFeed;
    }
    // Feed so the paper can be torn off below the text.
    bytes += EscPos.lineFeed;
    bytes += EscPos.lineFeed;
    bytes += EscPos.lineFeed;

    await PrintBluetoothThermal.writeBytes(bytes);
  }

  /// Thermal printers expect single-byte text; characters outside
  /// Latin-1 (e.g. emoji) are replaced with '?'.
  List<int> _textToBytes(String text) =>
      text.codeUnits.map((c) => c > 0xFF ? 0x3F : c).toList();
}
