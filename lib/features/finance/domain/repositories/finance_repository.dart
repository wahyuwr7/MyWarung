import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../entities/cash_enums.dart';
import '../entities/finance.dart';

abstract class FinanceRepository {
  Future<Either<Failure, CashEntry>> addCashEntry(NewCashEntry entry);

  /// Only entries added by hand can be deleted.
  Future<Either<Failure, void>> deleteCashEntry(String id);

  /// [account] null means both accounts.
  Future<Either<Failure, CashBook>> getCashBook(DateRange range,
      {CashAccount? account});

  Future<Either<Failure, ProfitLossReport>> getProfitLoss(DateRange range);

  /// Balance of each account at [at].
  Future<Either<Failure, Map<CashAccount, int>>> getBalances(DateTime at);

  Future<Either<Failure, FinanceSummary>> getSummary(DateTime now);
}
