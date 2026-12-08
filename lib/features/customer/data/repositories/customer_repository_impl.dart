import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../../sales/domain/entities/payment_method.dart';
import '../../domain/entities/customer.dart';
import '../../domain/repositories/customer_repository.dart';

class CustomerRepositoryImpl implements CustomerRepository {
  CustomerRepositoryImpl(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  // Per-customer totals, computed by SQLite in one query.
  static const _balancesSql = '''
SELECT c.*,
  COALESCE((SELECT SUM(s.total) FROM sales s
            WHERE s.customer_id = c.id AND s.payment_method = 'kasbon'), 0)
    AS total_kasbon,
  COALESCE((SELECT SUM(e.amount) FROM cash_entries e
            WHERE e.customer_id = c.id AND e.category = 'debtPayment'), 0)
    AS total_paid,
  (SELECT MAX(t) FROM (
     SELECT MAX(s.created_at) AS t FROM sales s
       WHERE s.customer_id = c.id AND s.payment_method = 'kasbon'
     UNION ALL
     SELECT MAX(e.date) FROM cash_entries e
       WHERE e.customer_id = c.id AND e.category = 'debtPayment'))
    AS last_activity
FROM customers c
''';

  @override
  Future<Either<Failure, List<CustomerBalance>>> getCustomerBalances() =>
      _guard(() async {
        final rows =
            await _db.customSelect(_balancesSql, readsFrom: _reads).get();
        final balances = rows.map(_toBalance).toList()
          ..sort((a, b) {
            final byDebt = b.outstanding.compareTo(a.outstanding);
            return byDebt != 0
                ? byDebt
                : a.customer.name
                    .toLowerCase()
                    .compareTo(b.customer.name.toLowerCase());
          });
        return balances;
      });

  @override
  Future<Either<Failure, CustomerBalance>> getCustomerBalance(String id) async {
    final result = await _guard(() => _db
        .customSelect('$_balancesSql WHERE c.id = ?',
            variables: [Variable.withString(id)], readsFrom: _reads)
        .getSingleOrNull());
    return result.flatMap((row) => row == null
        ? Left(NotFoundFailure('Customer not found: $id'))
        : Right(_toBalance(row)));
  }

  @override
  Future<Either<Failure, Customer>> addCustomer({
    required String name,
    String phone = '',
    String note = '',
  }) =>
      _guard(() async {
        final customer = Customer(
            id: _uuid.v4(), name: name.trim(), phone: phone, note: note);
        await _db.into(_db.customers).insert(CustomersCompanion.insert(
              id: customer.id,
              name: customer.name,
              phone: Value(customer.phone),
              note: Value(customer.note),
            ));
        return customer;
      });

  @override
  Future<Either<Failure, void>> updateCustomer(Customer customer) async {
    final result = await _guard(() => (_db.update(_db.customers)
              ..where((c) => c.id.equals(customer.id)))
            .write(CustomersCompanion(
          name: Value(customer.name.trim()),
          phone: Value(customer.phone),
          note: Value(customer.note),
        )));
    return result.flatMap((changed) => changed == 0
        ? Left(NotFoundFailure('Customer not found: ${customer.id}'))
        : const Right(null));
  }

  @override
  Future<Either<Failure, List<KasbonEntry>>> getKasbonHistory(String id) =>
      _guard(() async {
        final sales = await (_db.select(_db.sales)
              ..where((s) =>
                  s.customerId.equals(id) &
                  s.paymentMethod.equalsValue(PaymentMethod.kasbon)))
            .get();
        final payments = await (_db.select(_db.cashEntries)
              ..where((e) =>
                  e.customerId.equals(id) &
                  e.category.equalsValue(CashCategory.debtPayment)))
            .get();
        return [
          for (final s in sales)
            KasbonEntry(
              type: KasbonEntryType.sale,
              date: s.createdAt,
              amount: s.total,
              receiptNo: s.receiptNo,
              saleId: s.id,
              note: s.note,
            ),
          for (final p in payments)
            KasbonEntry(
              type: KasbonEntryType.payment,
              date: p.date,
              amount: p.amount,
              account: p.account,
              note: p.note,
            ),
        ]..sort((a, b) => b.date.compareTo(a.date));
      });

  @override
  Future<Either<Failure, void>> recordPayment({
    required String customerId,
    required int amount,
    required CashAccount account,
    required DateTime date,
    String note = '',
  }) =>
      _guard(() => _db.into(_db.cashEntries).insert(CashEntriesCompanion.insert(
            id: _uuid.v4(),
            date: date,
            account: account,
            direction: CashDirection.inflow,
            category: CashCategory.debtPayment,
            amount: amount,
            customerId: Value(customerId),
            note: Value(note),
          )));

  Set<ResultSetImplementation> get _reads =>
      {_db.customers, _db.sales, _db.cashEntries};

  CustomerBalance _toBalance(QueryRow row) {
    final c = _db.customers.map(row.data);
    return CustomerBalance(
      customer: Customer(id: c.id, name: c.name, phone: c.phone, note: c.note),
      totalKasbon: row.read<int>('total_kasbon'),
      totalPaid: row.read<int>('total_paid'),
      // Parsed by drift's own DateTime mapping (stored as ISO text).
      lastActivity: row.read<DateTime?>('last_activity')?.toLocal(),
    );
  }

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
