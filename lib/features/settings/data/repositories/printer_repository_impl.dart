import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/printer_helper.dart';
import '../../../../core/utils/receipt_formatter.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/repositories/printer_repository.dart';

class PrinterRepositoryImpl implements PrinterRepository {
  PrinterRepositoryImpl(this._db, {PrinterHelper? printerHelper})
      : _printerHelper = printerHelper ?? PrinterHelper();

  static const macKey = 'printer_mac';
  static const nameKey = 'printer_name';

  final AppDatabase _db;
  final PrinterHelper _printerHelper;
  final _formatter = ReceiptFormatter();

  @override
  bool get isConnected => _printerHelper.isConnected;

  @override
  Future<bool> checkConnection() => _printerHelper.refreshStatus();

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
  Future<String?> ensureConnected() async {
    if (isConnected) return null;
    final savedMac = await getSavedPrinterMac();
    if (savedMac == null) {
      return 'Printer belum diatur. Hubungkan printer di Pengaturan.';
    }
    final connected = await connect(savedMac);
    return connected ? null : 'Gagal terhubung ke printer';
  }

  @override
  Future<String?> printSale(Shop shop, Sale sale) async {
    final error = await ensureConnected();
    if (error != null) return error;
    try {
      await _printerHelper.printReceipt(_formatter.format(shop, sale));
      return null;
    } catch (e) {
      return 'Gagal mencetak: $e';
    }
  }
}
