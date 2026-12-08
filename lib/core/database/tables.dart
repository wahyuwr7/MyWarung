import 'package:drift/drift.dart';

import '../../features/finance/domain/entities/cash_enums.dart';
import '../../features/sales/domain/entities/payment_method.dart';

// All money columns are whole rupiah (INTEGER).

/// Products sold in the shop.
@DataClassName('ProductRow')
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Scanned at the cashier, so it must identify exactly one product.
  TextColumn get barcode => text().unique()();

  /// Selling price.
  IntColumn get price => integer()();

  /// Purchase cost per unit (harga modal), used for HPP and profit.
  IntColumn get costPrice => integer().withDefault(const Constant(0))();

  /// Units on hand. The app never lets it go below zero.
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

/// Customers who can buy on credit (kasbon).
@DataClassName('CustomerRow')
class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// One completed checkout.
@DataClassName('SaleRow')
@TableIndex(name: 'sales_created_at', columns: {#createdAt})
@TableIndex(name: 'sales_customer', columns: {#customerId})
class Sales extends Table {
  TextColumn get id => text()();

  /// Printed on the receipt, e.g. TRX-261208-0001.
  TextColumn get receiptNo => text().unique()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get total => integer()();

  /// Sum of item costs at the time of sale (HPP).
  IntColumn get totalCost => integer()();
  TextColumn get paymentMethod => textEnum<PaymentMethod>()();

  /// Cash handed over by the customer (cash sales), otherwise equal to total
  /// for QRIS and 0 for kasbon.
  IntColumn get amountPaid => integer()();
  IntColumn get change => integer().withDefault(const Constant(0))();

  /// Required for kasbon sales.
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Lines of a sale. Name, price and cost are copied so later product edits
/// or deletions don't change past sales.
@DataClassName('SaleItemRow')
@TableIndex(name: 'sale_items_sale', columns: {#saleId})
class SaleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get saleId =>
      text().references(Sales, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text()
      .nullable()
      .references(Products, #id, onDelete: KeyAction.setNull)();
  TextColumn get productName => text()();
  IntColumn get unitPrice => integer()();
  IntColumn get unitCost => integer()();
  IntColumn get quantity => integer()();
}

/// The cash book (buku kas): every movement of money in or out.
/// Goods bought to resell: adds stock and updates the average cost.
@DataClassName('RestockRow')
@TableIndex(name: 'restocks_created_at', columns: {#createdAt})
class Restocks extends Table {
  TextColumn get id => text()();

  /// Null once the product is deleted; [productName] keeps the history.
  TextColumn get productId => text()
      .nullable()
      .references(Products, #id, onDelete: KeyAction.setNull)();
  TextColumn get productName => text()();

  // ignore: recursive_getters
  IntColumn get quantity => integer().check(quantity.isBiggerThanValue(0))();

  /// Purchase price per unit for this delivery.
  IntColumn get unitCost => integer()();
  IntColumn get totalCost => integer()();

  /// Product stock and average cost just before and after this restock.
  IntColumn get stockBefore => integer()();
  IntColumn get costBefore => integer()();
  IntColumn get costAfter => integer()();

  /// Where the money came from; null if it isn't in the cash book (e.g. paid
  /// from the owner's pocket or not paid yet).
  TextColumn get account => textEnum<CashAccount>().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CashEntryRow')
@TableIndex(name: 'cash_entries_date', columns: {#date})
@TableIndex(name: 'cash_entries_customer', columns: {#customerId})
class CashEntries extends Table {
  TextColumn get id => text()();

  /// When the money moved.
  DateTimeColumn get date => dateTime()();
  TextColumn get account => textEnum<CashAccount>()();
  TextColumn get direction => textEnum<CashDirection>()();
  TextColumn get category => textEnum<CashCategory>()();

  /// Always positive; [direction] says in or out.
  // ignore: recursive_getters
  IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// Set for entries created by a cash/QRIS sale.
  TextColumn get saleId =>
      text().nullable().references(Sales, #id, onDelete: KeyAction.cascade)();

  /// Set for kasbon payments.
  TextColumn get customerId => text().nullable().references(Customers, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Set for the payment of a restock.
  TextColumn get restockId => text()
      .nullable()
      .references(Restocks, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {id};
}
