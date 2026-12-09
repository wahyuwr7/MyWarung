import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../sales/domain/entities/sale.dart';
import '../../../shop/domain/entities/shop.dart';

abstract class PrinterRepository {
  bool get isConnected;

  /// Checks with the printer whether it is still connected.
  Future<bool> checkConnection();
  Future<List<BluetoothInfo>> scanDevices();
  Future<bool> connect(String macAddress);
  Future<bool> disconnect();
  Future<String?> getSavedPrinterMac();
  Future<String?> getSavedPrinterName();
  Future<void> savePrinterData(String mac, String name);
  Future<void> clearPrinterData();
  Future<void> testPrint(String shopName);

  /// Connects to the saved printer if not connected yet.
  /// Returns null on success, otherwise a message for the user.
  Future<String?> ensureConnected();

  /// Prints the receipt for [sale]. Connects to the saved printer first.
  /// Returns null on success, otherwise a message for the user.
  Future<String?> printSale(Shop shop, Sale sale);
}
