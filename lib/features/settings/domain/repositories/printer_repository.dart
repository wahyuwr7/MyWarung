import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

abstract class PrinterRepository {
  bool get isConnected;
  Future<List<BluetoothInfo>> scanDevices();
  Future<bool> connect(String macAddress);
  Future<bool> disconnect();
  Future<String?> getSavedPrinterMac();
  Future<String?> getSavedPrinterName();
  Future<void> savePrinterData(String mac, String name);
  Future<void> clearPrinterData();
  Future<void> testPrint(String shopName);
  Future<void> printReceipt({
    required String shopName,
    required String address1,
    required String address2,
    required String phone,
    required List<Map<String, dynamic>> items,
    required double total,
    required String footer,
  });
}
