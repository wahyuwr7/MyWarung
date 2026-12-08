import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../error/failure.dart';
import '../utils/date_range.dart';

enum LoadStatus { initial, loading, loaded, failure }

/// Data loaded from a repository. Old [data] is kept while reloading so the
/// screen doesn't flash empty.
class DataState<T> extends Equatable {
  const DataState({this.status = LoadStatus.initial, this.data, this.error});

  final LoadStatus status;
  final T? data;
  final String? error;

  bool get isLoading => status == LoadStatus.loading;

  DataState<T> toLoading() => DataState(status: LoadStatus.loading, data: data);
  DataState<T> toLoaded(T data) =>
      DataState(status: LoadStatus.loaded, data: data);
  DataState<T> toFailure(String error) =>
      DataState(status: LoadStatus.failure, data: data, error: error);

  @override
  List<Object?> get props => [status, data, error];
}

/// Loads data once (or again on [load]).
abstract class DataCubit<T> extends Cubit<DataState<T>> {
  DataCubit() : super(DataState<T>());

  Future<Either<Failure, T>> fetch();

  Future<void> load() async {
    emit(state.toLoading());
    final result = await fetch();
    if (isClosed) return;
    emit(result.fold((f) => state.toFailure(f.message), state.toLoaded));
  }
}

/// A report over a chosen period, e.g. today or this month.
class PeriodState<T> extends Equatable {
  // Not `this.data = const DataState()`: a const default would be a
  // DataState<Never>, and storing loaded data in it fails at runtime.
  PeriodState({required this.range, DataState<T>? data})
      : data = data ?? DataState<T>();

  final DateRange range;
  final DataState<T> data;

  PeriodState<T> copyWith({DateRange? range, DataState<T>? data}) =>
      PeriodState(range: range ?? this.range, data: data ?? this.data);

  @override
  List<Object?> get props => [range, data];
}

abstract class PeriodCubit<T> extends Cubit<PeriodState<T>> {
  PeriodCubit(DateRange range) : super(PeriodState<T>(range: range));

  Future<Either<Failure, T>> fetch(DateRange range);

  Future<void> load() async {
    final range = state.range;
    emit(state.copyWith(data: state.data.toLoading()));
    final result = await fetch(range);
    // Ignore a slow answer for a period that is no longer selected.
    if (isClosed || state.range != range) return;
    emit(state.copyWith(
        data: result.fold(
            (f) => state.data.toFailure(f.message), state.data.toLoaded)));
  }

  Future<void> setRange(DateRange range) {
    emit(state.copyWith(range: range));
    return load();
  }
}
