import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object> get props => [message];
}

/// A read or write against the local database failed.
class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message);
}

/// The requested record does not exist.
class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

/// The write would break a uniqueness rule, e.g. a duplicate barcode.
class DuplicateFailure extends Failure {
  const DuplicateFailure(super.message);
}

/// The input breaks a business rule, e.g. paying less than the total.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}
