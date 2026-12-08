// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // v1 -> v2 rewrites the products and shop_profiles tables, so check that
  // existing rows survive and prices are rounded to whole rupiah.
  test('migration from v1 to v2 does not corrupt data', () async {
    const created = '2026-12-01T08:00:00.000';
    final oldProductsData = <v1.ProductsData>[
      const v1.ProductsData(
          id: 'p1',
          name: 'Indomie',
          barcode: '111',
          price: 3500,
          stock: 24,
          createdAt: created,
          updatedAt: created),
      const v1.ProductsData(
          id: 'p2',
          name: 'Kerupuk',
          barcode: '222',
          price: 1499.6,
          stock: 0,
          createdAt: created,
          updatedAt: created),
    ];
    final expectedNewProductsData = <v2.ProductsData>[
      const v2.ProductsData(
          id: 'p1',
          name: 'Indomie',
          barcode: '111',
          price: 3500,
          costPrice: 0,
          stock: 24,
          createdAt: created,
          updatedAt: created),
      const v2.ProductsData(
          id: 'p2',
          name: 'Kerupuk',
          barcode: '222',
          price: 1500,
          costPrice: 0,
          stock: 0,
          createdAt: created,
          updatedAt: created),
    ];

    final oldShopProfilesData = <v1.ShopProfilesData>[
      const v1.ShopProfilesData(
          id: 1,
          name: 'Warung Bu Sri',
          addressLine1: 'Jl. Melati 1',
          addressLine2: 'Bandung',
          phoneNumber: '0812',
          upiId: 'old@upi',
          footerText: 'Matur nuwun'),
    ];
    final expectedNewShopProfilesData = <v2.ShopProfilesData>[
      const v2.ShopProfilesData(
          id: 1,
          name: 'Warung Bu Sri',
          addressLine1: 'Jl. Melati 1',
          addressLine2: 'Bandung',
          phoneNumber: '0812',
          footerText: 'Matur nuwun'),
    ];

    final oldAppSettingsData = <v1.AppSettingsData>[
      const v1.AppSettingsData(key: 'printer_mac', value: 'AA:BB'),
    ];
    final expectedNewAppSettingsData = <v2.AppSettingsData>[
      const v2.AppSettingsData(key: 'printer_mac', value: 'AA:BB'),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.products, oldProductsData);
        batch.insertAll(oldDb.shopProfiles, oldShopProfilesData);
        batch.insertAll(oldDb.appSettings, oldAppSettingsData);
      },
      validateItems: (newDb) async {
        expect(
            expectedNewProductsData, await newDb.select(newDb.products).get());
        expect(expectedNewShopProfilesData,
            await newDb.select(newDb.shopProfiles).get());
        expect(expectedNewAppSettingsData,
            await newDb.select(newDb.appSettings).get());
      },
    );
  });

  // v2 -> v3 adds a column to cash_entries: existing entries must keep their
  // values and get no restock.
  test('migration from v2 to v3 keeps cash entries', () async {
    const at = '2026-12-07T09:00:00.000';
    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
            oldDb.cashEntries,
            const v2.CashEntriesData(
                id: 'c1',
                date: at,
                account: 'cash',
                direction: 'inflow',
                category: 'capital',
                amount: 500000,
                note: 'Modal awal',
                createdAt: at));
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.cashEntries).get(), [
          const v3.CashEntriesData(
              id: 'c1',
              date: at,
              account: 'cash',
              direction: 'inflow',
              category: 'capital',
              amount: 500000,
              note: 'Modal awal',
              createdAt: at,
              restockId: null),
        ]);
        expect(await newDb.select(newDb.restocks).get(), isEmpty);
      },
    );
  });
}
