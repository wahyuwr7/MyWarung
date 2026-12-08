import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/printer_helper.dart';
import '../../domain/repositories/printer_repository.dart';

class PrinterRepositoryImpl implements PrinterRepository {
  PrinterRepositoryImpl(this._db, {PrinterHelper? printerHelper})
      : _printerHelper = printerHelper ?? PrinterHelper();

  static const macKey = 'printer_mac';
  static const nameKey = 'printer_name';

  final AppDatabase _db;
  final PrinterHelper _printerHelper;

  @override
  bool get isConnected => _printerHelper.isConnected;

  @override
  Future<List<BluetoothInfo>> scanDevices() async {
    if (await _printerHelper.checkPermission()) {
      return await _printerHelper.getBondedDevices();
    }
    throw Exception('Bluetooth permission denied');
  }

  @override
  Future<bool> connect(String macAddress) => _printerHelper.connect(macAddress);

  @override
  Future<bool> disconnect() => _printerHelper.disconnect();

  @override
  Future<String?> getSavedPrinterMac() => _db.getSetting(macKey);

  @override
  Future<String?> getSavedPrinterName() => _db.getSetting(nameKey);

  @override
  Future<void> savePrinterData(String mac, String name) async {
    await _db.transaction(() async {
      await _db.putSetting(macKey, mac);
      await _db.putSetting(nameKey, name);
    });
  }

  @override
  Future<void> clearPrinterData() async {
    await _db.transaction(() async {
      await _db.removeSetting(macKey);
      await _db.removeSetting(nameKey);
    });
  }

  @override
  Future<void> testPrint(String shopName) => _printerHelper
      .printText("Test Print\n\n$shopName\n\n----------------\n\n");

  @override
  Future<void> printReceipt({
    required String shopName,
    required String address1,
    required String address2,
    required String phone,
    required List<Map<String, dynamic>> items,
    required double total,
    required String footer,
  }) =>
      _printerHelper.printReceipt(
        shopName: shopName,
        address1: address1,
        address2: address2,
        phone: phone,
        items: items,
        total: total,
        footer: footer,
      );
}
