import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/presentation/load_state.dart';
import '../../../../core/utils/date_range.dart';
import '../../domain/entities/cash_enums.dart';
import '../../domain/entities/finance.dart';
import '../../domain/repositories/finance_repository.dart';
import '../../domain/usecases/finance_usecases.dart';

/// Numbers for the finance home screen.
class FinanceSummaryCubit extends DataCubit<FinanceSummary> {
  FinanceSummaryCubit(this.repository);

  final FinanceRepository repository;

  @override
  Future<Either<Failure, FinanceSummary>> fetch() =>
      repository.getSummary(DateTime.now());
}

/// Laba Rugi for a period.
class ProfitLossCubit extends PeriodCubit<ProfitLossReport> {
  ProfitLossCubit(this.repository) : super(DateRange.thisMonth());

  final FinanceRepository repository;

  @override
  Future<Either<Failure, ProfitLossReport>> fetch(DateRange range) =>
      repository.getProfitLoss(range);
}

/// Buku Kas for a period and account.
class CashBookCubit extends PeriodCubit<CashBook> {
  CashBookCubit(this.repository, this.addCashEntry) : super(DateRange.today());

  final FinanceRepository repository;
  final AddCashEntryUseCase addCashEntry;

  /// Null shows both accounts.
  CashAccount? account;

  @override
  Future<Either<Failure, CashBook>> fetch(DateRange range) =>
      repository.getCashBook(range, account: account);

  Future<void> setAccount(CashAccount? value) {
    account = value;
    return load();
  }

  /// Returns an error message, or null on success.
  Future<String?> add(NewCashEntry entry) async {
    final result = await addCashEntry(entry);
    return result.fold((f) => f.message, (_) {
      load();
      return null;
    });
  }

  /// Returns an error message, or null on success.
  Future<String?> delete(String id) async {
    final result = await repository.deleteCashEntry(id);
    return result.fold((f) => f.message, (_) {
      load();
      return null;
    });
  }
}
