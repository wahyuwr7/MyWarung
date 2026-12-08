import 'package:equatable/equatable.dart';

import '../../../finance/domain/entities/cash_enums.dart';

class Customer extends Equatable {
  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.note = '',
  });

  final String id;
  final String name;
  final String phone;
  final String note;

  Customer copyWith({String? name, String? phone, String? note}) => Customer(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        note: note ?? this.note,
      );

  @override
  List<Object?> get props => [id, name, phone, note];
}

/// A customer with their kasbon totals.
class CustomerBalance extends Equatable {
  const CustomerBalance({
    required this.customer,
    required this.totalKasbon,
    required this.totalPaid,
    this.lastActivity,
  });

  final Customer customer;

  /// Sum of all kasbon sales.
  final int totalKasbon;

  /// Sum of all payments made towards kasbon.
  final int totalPaid;
  final DateTime? lastActivity;

  /// What the customer still owes.
  int get outstanding => totalKasbon - totalPaid;

  @override
  List<Object?> get props => [customer, totalKasbon, totalPaid, lastActivity];
}

enum KasbonEntryType { sale, payment }

/// One line in a customer's kasbon history.
class KasbonEntry extends Equatable {
  const KasbonEntry({
    required this.type,
    required this.date,
    required this.amount,
    this.receiptNo,
    this.saleId,
    this.account,
    this.note = '',
  });

  final KasbonEntryType type;
  final DateTime date;
  final int amount;

  /// For sales.
  final String? receiptNo;
  final String? saleId;

  /// For payments: where the money went.
  final CashAccount? account;
  final String note;

  @override
  List<Object?> get props =>
      [type, date, amount, receiptNo, saleId, account, note];
}
