import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../entities/payment_method.dart';
import '../entities/sale.dart';

abstract class SaleRepository {
  /// Saves the sale in one transaction: the sale and its lines, the stock
  /// decrease, and a cash book entry for cash/QRIS payments.
  Future<Either<Failure, Sale>> createSale({
    required NewSale sale,
    required int amountPaid,
    required int change,
    required DateTime at,
  });

  /// Sales in [range], newest first, without lines.
  Future<Either<Failure, List<Sale>>> getSales(DateRange range,
      {PaymentMethod? method});

  /// One sale with its lines.
  Future<Either<Failure, Sale>> getSale(String id);
}
