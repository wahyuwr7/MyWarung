import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/finance/domain/entities/cash_enums.dart';
import '../../features/sales/domain/entities/payment_method.dart';
import 'app_database.steps.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// The app's single SQLite database.
///
/// After changing a table: bump [schemaVersion], run
/// `dart run drift_dev make-migrations`, then add the step to [migration].
@DriftDatabase(tables: [
  Products,
  ShopProfiles,
  AppSettings,
  Customers,
  Sales,
  SaleItems,
  Restocks,
  CashEntries,
])
class AppDatabase extends _$AppDatabase {
  /// Pass an [executor] in tests, e.g. `NativeDatabase.memory()`.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  static const databaseName = 'my_warung';

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: stepByStep(
          // v2: whole-rupiah money, cost price, sales, kasbon and cash book.
          from1To2: (m, schema) async {
            await m.alterTable(TableMigration(
              schema.products,
              columnTransformer: {
                schema.products.price: const CustomExpression<int>(
                    'CAST(ROUND(price) AS INTEGER)'),
              },
              newColumns: [schema.products.costPrice],
            ));
            // Recreating the table drops the unused upi_id column.
            await m.alterTable(TableMigration(schema.shopProfiles));
            await m.createTable(schema.customers);
            await m.createTable(schema.sales);
            await m.createTable(schema.saleItems);
            await m.createTable(schema.cashEntries);
            await m.createIndex(schema.salesCreatedAt);
            await m.createIndex(schema.salesCustomer);
            await m.createIndex(schema.saleItemsSale);
            await m.createIndex(schema.cashEntriesDate);
            await m.createIndex(schema.cashEntriesCustomer);
          },
          // v3: restocking.
          from2To3: (m, schema) async {
            await m.createTable(schema.restocks);
            await m.createIndex(schema.restocksCreatedAt);
            await m.addColumn(schema.cashEntries, schema.cashEntries.restockId);
          },
        ),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static QueryExecutor _openConnection() => driftDatabase(name: databaseName);

  // ---------------------------------------------------------------------------
  // Key-value settings
  // ---------------------------------------------------------------------------

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)..where((s) => s.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> putSetting(String key, String value) =>
      into(appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value));

  Future<void> removeSetting(String key) =>
      (delete(appSettings)..where((s) => s.key.equals(key))).go();
}
