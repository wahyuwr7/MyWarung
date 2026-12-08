import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../entities/restock.dart';

abstract class RestockRepository {
  /// In one transaction: adds the stock, updates the product's average cost,
  /// saves the restock and, if paid from an account, a "Belanja Stok" cash
  /// book entry.
  Future<Either<Failure, Restock>> restock(NewRestock restock,
      {required DateTime at});

  /// Newest first.
  Future<Either<Failure, List<Restock>>> getRestocks(DateRange range);
}
