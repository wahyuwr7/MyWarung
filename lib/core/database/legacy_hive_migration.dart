import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app_database.dart';

/// Copies data from the old Hive storage into SQLite, once per install.
///
/// Versions before the SQLite switch kept products, shop details and the
/// saved printer in Hive boxes. On first launch after upgrading this reads
/// them and inserts them into [AppDatabase], then records that it ran.
///
/// The Hive files are left on disk untouched as a fallback. A later release
/// can delete them and drop the `hive` dependencies together with this file.
class LegacyHiveMigration {
  LegacyHiveMigration(this.db, {Future<void> Function()? initHive})
      : _initHive = initHive ?? Hive.initFlutter;

  final AppDatabase db;
  final Future<void> Function() _initHive;

  static const doneKey = 'legacy_hive_migrated_at';
  static const productBoxName = 'products';
  static const shopBoxName = 'shop';
  static const settingsBoxName = 'settings';
  static const shopKey = 'shop_details';

  /// Never throws: a failed import must not stop the app from opening.
  /// If it fails it is retried on the next launch.
  Future<void> run() async {
    try {
      if (await db.getSetting(doneKey) != null) return;
      await _initHive();
      await _import();
      await db.putSetting(doneKey, DateTime.now().toIso8601String());
    } catch (e, st) {
      debugPrint('Legacy Hive migration failed, will retry: $e\n$st');
    }
  }

  Future<void> _import() async {
    final hasProducts = await Hive.boxExists(productBoxName);
    final hasShop = await Hive.boxExists(shopBoxName);
    final hasSettings = await Hive.boxExists(settingsBoxName);
    if (!hasProducts && !hasShop && !hasSettings) return; // Fresh install.

    if (!Hive.isAdapterRegistered(LegacyProductAdapter.id)) {
      Hive.registerAdapter(LegacyProductAdapter());
    }
    if (!Hive.isAdapterRegistered(LegacyShopAdapter.id)) {
      Hive.registerAdapter(LegacyShopAdapter());
    }

    final products = hasProducts
        ? (await Hive.openBox<LegacyProduct>(productBoxName)).values.toList()
        : <LegacyProduct>[];
    final shop = hasShop
        ? (await Hive.openBox<LegacyShop>(shopBoxName)).get(shopKey)
        : null;
    final settings = <String, String>{};
    if (hasSettings) {
      final box = await Hive.openBox(settingsBoxName);
      for (final key in box.keys) {
        final value = box.get(key);
        if (key is String && value is String) settings[key] = value;
      }
    }

    await db.transaction(() async {
      await db.batch((b) {
        // insertOrIgnore: skip rows whose id or barcode already exists.
        b.insertAll(
          db.products,
          products.map((p) => ProductsCompanion.insert(
                id: p.id,
                name: p.name,
                barcode: p.barcode,
                price: p.price,
                stock: Value(p.stock),
              )),
          mode: InsertMode.insertOrIgnore,
        );
        if (shop != null) {
          b.insert(
            db.shopProfiles,
            ShopProfilesCompanion.insert(
              id: const Value(1),
              name: shop.name,
              addressLine1: shop.addressLine1,
              addressLine2: shop.addressLine2,
              phoneNumber: shop.phoneNumber,
              upiId: shop.upiId,
              footerText: shop.footerText,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
        b.insertAll(
          db.appSettings,
          settings.entries.map(
              (e) => AppSettingsCompanion.insert(key: e.key, value: e.value)),
          mode: InsertMode.insertOrIgnore,
        );
      });
    });

    await Hive.close();
  }
}

// -----------------------------------------------------------------------------
// Old Hive records. Field numbers and type ids must match what earlier
// versions wrote (formerly ProductModel typeId 0 and ShopModel typeId 1).
// -----------------------------------------------------------------------------

class LegacyProduct {
  const LegacyProduct({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    required this.stock,
  });

  final String id;
  final String name;
  final String barcode;
  final double price;
  final int stock;
}

class LegacyProductAdapter extends TypeAdapter<LegacyProduct> {
  static const id = 0;

  @override
  int get typeId => id;

  @override
  LegacyProduct read(BinaryReader reader) {
    final count = reader.readByte();
    final f = {
      for (var i = 0; i < count; i++) reader.readByte(): reader.read()
    };
    return LegacyProduct(
      id: f[0] as String,
      name: f[1] as String,
      barcode: f[2] as String,
      price: (f[3] as num).toDouble(),
      stock: (f[4] as int?) ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, LegacyProduct obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.barcode)
      ..writeByte(3)
      ..write(obj.price)
      ..writeByte(4)
      ..write(obj.stock);
  }
}

class LegacyShop {
  const LegacyShop({
    required this.name,
    required this.addressLine1,
    required this.addressLine2,
    required this.phoneNumber,
    required this.upiId,
    required this.footerText,
  });

  final String name;
  final String addressLine1;
  final String addressLine2;
  final String phoneNumber;
  final String upiId;
  final String footerText;
}

class LegacyShopAdapter extends TypeAdapter<LegacyShop> {
  static const id = 1;

  @override
  int get typeId => id;

  @override
  LegacyShop read(BinaryReader reader) {
    final count = reader.readByte();
    final f = {
      for (var i = 0; i < count; i++) reader.readByte(): reader.read()
    };
    return LegacyShop(
      name: (f[0] as String?) ?? '',
      addressLine1: (f[1] as String?) ?? '',
      addressLine2: (f[2] as String?) ?? '',
      phoneNumber: (f[3] as String?) ?? '',
      upiId: (f[4] as String?) ?? '',
      footerText: (f[5] as String?) ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, LegacyShop obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.addressLine1)
      ..writeByte(2)
      ..write(obj.addressLine2)
      ..writeByte(3)
      ..write(obj.phoneNumber)
      ..writeByte(4)
      ..write(obj.upiId)
      ..writeByte(5)
      ..write(obj.footerText);
  }
}
