import 'package:drift/drift.dart';

/// Products sold in the shop.
@DataClassName('ProductRow')
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Scanned at the cashier, so it must identify exactly one product.
  TextColumn get barcode => text().unique()();
  RealColumn get price => real()();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Shop details printed on receipts. Holds a single row with [id] = 1.
@DataClassName('ShopProfileRow')
class ShopProfiles extends Table {
  // drift reads this at build time to generate CHECK (id = 1); the getter
  // is never called at runtime, so the recursion warning doesn't apply.
  // ignore: recursive_getters
  IntColumn get id => integer().check(id.equals(1))();
  TextColumn get name => text()();
  TextColumn get addressLine1 => text()();
  TextColumn get addressLine2 => text()();
  TextColumn get phoneNumber => text()();
  TextColumn get upiId => text()();
  TextColumn get footerText => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Simple key-value settings, e.g. the saved printer.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
