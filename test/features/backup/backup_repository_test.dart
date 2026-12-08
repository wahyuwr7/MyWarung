import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/features/backup/data/backup_repository.dart';
import 'package:my_warung/features/customer/data/repositories/customer_repository_impl.dart';
import 'package:my_warung/features/finance/domain/entities/cash_enums.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/product/data/repositories/restock_repository_impl.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/product/domain/entities/restock.dart';
import 'package:my_warung/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/sales/domain/usecases/sale_usecases.dart';

void main() {
  late Directory docs;
  late AppDatabase source;
  late AppDatabase target;

  BackupRepository repo(AppDatabase db) =>
      BackupRepository(db, documentsDir: () async => docs);

  setUp(() async {
    docs = await Directory.systemTemp.createTemp('backup_test');
    source = AppDatabase(NativeDatabase.memory());
    target = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await source.close();
    await target.close();
    await docs.delete(recursive: true);
  });

  /// A shop with a bit of everything.
  Future<void> fill(AppDatabase db) async {
    final at = DateTime(2026, 12, 8, 9, 30);
    await db.into(db.shopProfiles).insert(ShopProfilesCompanion.insert(
        id: const Value(1),
        name: 'Warung Bu Sri',
        addressLine1: 'Jl. Melati 1',
        addressLine2: 'Bandung',
        phoneNumber: '0812',
        footerText: 'Terima kasih'));
    await db.putSetting('printer_mac', 'AA:BB');
    await ProductRepositoryImpl(db).addProduct(const Product(
        id: 'p1',
        name: 'Indomie',
        barcode: '111',
        price: 3500,
        costPrice: 3000,
        stock: 10));
    final budi = (await CustomerRepositoryImpl(db).addCustomer(name: 'Budi'))
        .getOrElse((f) => throw f);
    final sales = CompleteSaleUseCase(SaleRepositoryImpl(db), clock: () => at);
    const line = SaleLine(
        productId: 'p1',
        productName: 'Indomie',
        unitPrice: 3500,
        unitCost: 3000,
        quantity: 2);
    await sales(const NewSale(
        lines: [line], paymentMethod: PaymentMethod.cash, amountPaid: 10000));
    await sales(NewSale(
        lines: const [line],
        paymentMethod: PaymentMethod.kasbon,
        customerId: budi.id));
    await RestockRepositoryImpl(db).restock(
        const NewRestock(
            productId: 'p1',
            quantity: 6,
            unitCost: 3100,
            account: CashAccount.qris),
        at: at);
  }

  Future<Map<String, List<Map<String, dynamic>>>> dump(AppDatabase db) async {
    final data = await repo(db).export(at: DateTime(2026));
    return (data['tables'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, List<Map<String, dynamic>>.from(v as List)));
  }

  test('a backup restores to exactly the same data', () async {
    await fill(source);
    final bytes = await repo(source).exportBytes();

    final summary = repo(target).inspect(bytes);
    expect(summary.shopName, 'Warung Bu Sri');
    expect(summary.count('products'), 1);
    expect(summary.count('sales'), 2);
    expect(summary.count('saleItems'), 2);
    expect(summary.count('customers'), 1);
    expect(summary.count('restocks'), 1);
    expect(summary.count('cashEntries'), 2); // cash sale + restock payment

    await repo(target).restore(bytes);
    expect(await dump(target), await dump(source));
  });

  test('restoring replaces what was there and keeps device settings',
      () async {
    await fill(source);
    final bytes = await repo(source).exportBytes();

    await ProductRepositoryImpl(target).addProduct(const Product(
        id: 'old', name: 'Lama', barcode: '999', price: 1000));
    await target.putSetting('printer_mac', 'CC:DD');

    await repo(target).restore(bytes);

    final products = await target.select(target.products).get();
    expect(products.map((p) => p.id), ['p1']);
    // The printer belongs to the phone, not the backup.
    expect(await target.getSetting('printer_mac'), 'CC:DD');

    // The old data was kept aside before it was replaced.
    final copies = Directory('${docs.path}/backups').listSync();
    expect(copies, hasLength(1));
    final copy = jsonDecode(File(copies.single.path).readAsStringSync());
    expect((copy['tables']['products'] as List).single['id'], 'old');
  });

  test('remembers when the last backup was made', () async {
    expect(await repo(source).lastBackupAt(), isNull);
    await repo(source).exportBytes(at: DateTime(2026, 12, 8, 21));
    expect(await repo(source).lastBackupAt(), DateTime(2026, 12, 8, 21));
  });

  test('refuses files that are not a MyWarung backup', () {
    final r = repo(target);
    for (final bytes in [
      Uint8List.fromList(utf8.encode('hello')),
      Uint8List.fromList(utf8.encode('{"tables": {}}')),
      Uint8List.fromList(utf8.encode(jsonEncode({
        'format': BackupRepository.format,
        'schemaVersion': 99,
        'tables': <String, dynamic>{},
      }))),
    ]) {
      expect(() => r.inspect(bytes), throwsA(isA<BackupException>()));
    }
  });

  test('a broken file leaves the data untouched', () async {
    await fill(target);
    final before = await dump(target);
    final broken = Uint8List.fromList(utf8.encode(jsonEncode({
      'format': BackupRepository.format,
      'schemaVersion': 3,
      'tables': {
        'products': [
          {'id': 'x'} // missing required fields
        ],
      },
    })));
    await expectLater(
        repo(target).restore(broken), throwsA(isA<BackupException>()));
    expect(await dump(target), before);
  });
}
