import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';

/// What a backup file holds, shown before restoring it.
class BackupSummary {
  const BackupSummary({
    required this.exportedAt,
    required this.shopName,
    required this.counts,
  });

  final DateTime exportedAt;
  final String? shopName;

  /// Rows per table, keyed by [BackupRepository.tableNames].
  final Map<String, int> counts;

  int count(String table) => counts[table] ?? 0;
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Writes the whole shop (products, sales, kasbon, cash book, restocks) to
/// one JSON file and reads it back.
///
/// Device settings (the paired printer) are left out: they belong to the
/// phone, not the shop.
class BackupRepository {
  BackupRepository(this._db, {Future<Directory> Function()? documentsDir})
      : _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  static const format = 'mywarung-backup';
  static const lastBackupKey = 'last_backup_at';

  /// Table keys in the file, parents before children.
  static const tableNames = [
    'products',
    'shopProfiles',
    'customers',
    'sales',
    'saleItems',
    'restocks',
    'cashEntries',
  ];

  final AppDatabase _db;
  final Future<Directory> Function() _documentsDir;

  String fileName(DateTime at) =>
      'mywarung-backup-${DateFormat('yyyyMMdd-HHmm').format(at)}.json';

  Future<Map<String, dynamic>> export({DateTime? at}) async {
    final exportedAt = at ?? DateTime.now();
    Future<List<Map<String, dynamic>>> rows<T extends Table, R>(
            TableInfo<T, R> table) async =>
        [for (final r in await _db.select(table).get()) (r as dynamic).toJson()];

    return _db.transaction(() async => {
          'format': format,
          'schemaVersion': _db.schemaVersion,
          'exportedAt': exportedAt.toIso8601String(),
          'tables': {
            'products': await rows(_db.products),
            'shopProfiles': await rows(_db.shopProfiles),
            'customers': await rows(_db.customers),
            'sales': await rows(_db.sales),
            'saleItems': await rows(_db.saleItems),
            'restocks': await rows(_db.restocks),
            'cashEntries': await rows(_db.cashEntries),
          },
        });
  }

  /// The backup as file bytes. Also remembers when it was made.
  Future<Uint8List> exportBytes({DateTime? at}) async {
    final data = await export(at: at);
    await _db.putSetting(lastBackupKey, data['exportedAt'] as String);
    return Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent(' ').convert(data)));
  }

  Future<DateTime?> lastBackupAt() async {
    final value = await _db.getSetting(lastBackupKey);
    return value == null ? null : DateTime.tryParse(value);
  }

  /// Checks [bytes] is a backup this app can restore and says what is in it.
  BackupSummary inspect(Uint8List bytes) {
    final data = _decode(bytes);
    final tables = data['tables'] as Map<String, dynamic>;
    final shops = tables['shopProfiles'] as List? ?? const [];
    return BackupSummary(
      exportedAt:
          DateTime.tryParse(data['exportedAt'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
      shopName: shops.isEmpty ? null : (shops.first as Map)['name'] as String?,
      counts: {
        for (final name in tableNames)
          name: (tables[name] as List?)?.length ?? 0,
      },
    );
  }

  /// Replaces all shop data with the backup in [bytes]. A copy of the data
  /// as it was is saved in the app's folder first.
  Future<void> restore(Uint8List bytes) async {
    final data = _decode(bytes);
    final tables = data['tables'] as Map<String, dynamic>;
    List<Map<String, dynamic>> rows(String name) => [
          for (final r in (tables[name] as List? ?? const []))
            Map<String, dynamic>.from(r as Map)
        ];

    late final List<ProductRow> products;
    late final List<ShopProfileRow> shops;
    late final List<CustomerRow> customers;
    late final List<SaleRow> sales;
    late final List<SaleItemRow> saleItems;
    late final List<RestockRow> restocks;
    late final List<CashEntryRow> cashEntries;
    try {
      products = rows('products').map(ProductRow.fromJson).toList();
      shops = rows('shopProfiles').map(ShopProfileRow.fromJson).toList();
      customers = rows('customers').map(CustomerRow.fromJson).toList();
      sales = rows('sales').map(SaleRow.fromJson).toList();
      saleItems = rows('saleItems').map(SaleItemRow.fromJson).toList();
      restocks = rows('restocks').map(RestockRow.fromJson).toList();
      cashEntries = rows('cashEntries').map(CashEntryRow.fromJson).toList();
    } catch (e) {
      throw BackupException('File cadangan rusak: $e');
    }

    await _saveSafetyCopy();

    await _db.transaction(() async {
      // Children first so foreign keys stay valid.
      for (final TableInfo table in [
        _db.cashEntries,
        _db.restocks,
        _db.saleItems,
        _db.sales,
        _db.customers,
        _db.shopProfiles,
        _db.products,
      ]) {
        await _db.delete(table).go();
      }
      await _db.batch((b) {
        b.insertAll(_db.products, products);
        b.insertAll(_db.shopProfiles, shops);
        b.insertAll(_db.customers, customers);
        b.insertAll(_db.sales, sales);
        b.insertAll(_db.saleItems, saleItems);
        b.insertAll(_db.restocks, restocks);
        b.insertAll(_db.cashEntries, cashEntries);
      });
    });
  }

  Map<String, dynamic> _decode(Uint8List bytes) {
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(bytes));
    } catch (_) {
      throw const BackupException('Bukan file cadangan MyWarung');
    }
    if (data is! Map<String, dynamic> ||
        data['format'] != format ||
        data['tables'] is! Map) {
      throw const BackupException('Bukan file cadangan MyWarung');
    }
    final version = data['schemaVersion'];
    if (version is! int || version > _db.schemaVersion) {
      throw const BackupException(
          'Cadangan dibuat oleh versi aplikasi yang lebih baru. '
          'Perbarui aplikasi dulu.');
    }
    return data;
  }

  /// Keeps the last 3 automatic copies made before a restore.
  Future<void> _saveSafetyCopy() async {
    final dir = Directory('${(await _documentsDir()).path}/backups');
    await dir.create(recursive: true);
    final data = await export();
    final file = File('${dir.path}/sebelum-pulihkan-'
        '${DateFormat('yyyyMMdd-HHmmss').format(DateTime.now())}.json');
    await file.writeAsString(jsonEncode(data), flush: true);

    final old = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('sebelum-pulihkan-'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final f in old.skip(3)) {
      await f.delete();
    }
  }
}
