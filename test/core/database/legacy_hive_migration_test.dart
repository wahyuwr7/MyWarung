import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/database/legacy_hive_migration.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/settings/data/repositories/printer_repository_impl.dart';
import 'package:my_warung/features/shop/data/repositories/shop_repository_impl.dart';

void main() {
  late Directory hiveDir;
  late AppDatabase db;

  LegacyHiveMigration migration() =>
      LegacyHiveMigration(db, initHive: () async => Hive.init(hiveDir.path));

  /// Writes boxes the way the old Hive-based app did.
  Future<void> seedOldHiveData() async {
    Hive.init(hiveDir.path);
    if (!Hive.isAdapterRegistered(LegacyProductAdapter.id)) {
      Hive.registerAdapter(LegacyProductAdapter());
    }
    if (!Hive.isAdapterRegistered(LegacyShopAdapter.id)) {
      Hive.registerAdapter(LegacyShopAdapter());
    }

    final products = await Hive.openBox<LegacyProduct>('products');
    await products.put(
        'p1',
        const LegacyProduct(
            id: 'p1', name: 'Indomie', barcode: '111', price: 3500, stock: 24));
    await products.put(
        'p2',
        const LegacyProduct(
            id: 'p2', name: 'Aqua', barcode: '222', price: 4000, stock: 0));

    final shop = await Hive.openBox<LegacyShop>('shop');
    await shop.put(
        'shop_details',
        const LegacyShop(
            name: 'Warung Bu Sri',
            addressLine1: 'Jl. Melati 1',
            addressLine2: 'Bandung',
            phoneNumber: '0812',
            upiId: '',
            footerText: 'Matur nuwun'));

    final settings = await Hive.openBox('settings');
    await settings.put('printer_mac', 'AA:BB:CC:DD:EE:FF');
    await settings.put('printer_name', 'RPP02N');

    await Hive.close();
  }

  setUp(() async {
    hiveDir = await Directory.systemTemp.createTemp('hive_migration_test');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await Hive.close();
    await db.close();
    await hiveDir.delete(recursive: true);
  });

  test('copies products, shop and printer from Hive into SQLite', () async {
    await seedOldHiveData();

    await migration().run();

    final products =
        (await ProductRepositoryImpl(db).getProducts()).getOrElse((_) => []);
    expect(products.map((p) => (p.name, p.barcode, p.price, p.stock)), [
      ('Aqua', '222', 4000.0, 0),
      ('Indomie', '111', 3500.0, 24),
    ]);

    final shop =
        (await ShopRepositoryImpl(db).getShop()).getRight().toNullable();
    expect(shop?.name, 'Warung Bu Sri');
    expect(shop?.footerText, 'Matur nuwun');

    final printer = PrinterRepositoryImpl(db);
    expect(await printer.getSavedPrinterMac(), 'AA:BB:CC:DD:EE:FF');
    expect(await printer.getSavedPrinterName(), 'RPP02N');

    expect(await db.getSetting(LegacyHiveMigration.doneKey), isNotNull);
  });

  test('runs only once, so later edits are not overwritten', () async {
    await seedOldHiveData();
    await migration().run();

    await ProductRepositoryImpl(db).deleteProduct('p1');
    await migration().run();

    final products =
        (await ProductRepositoryImpl(db).getProducts()).getOrElse((_) => []);
    expect(products.map((p) => p.id), ['p2']);
  });

  test('fresh install: nothing to copy, marked as done', () async {
    await migration().run();

    expect(await db.select(db.products).get(), isEmpty);
    expect(await db.getSetting(LegacyHiveMigration.doneKey), isNotNull);
  });
}
