import 'package:equatable/equatable.dart';

import 'payment_method.dart';

/// One line of a sale, with prices as they were when sold.
class SaleLine extends Equatable {
  const SaleLine({
    this.productId,
    required this.productName,
    required this.unitPrice,
    required this.unitCost,
    required this.quantity,
  });

  /// Null if the product was deleted later.
  final String? productId;
  final String productName;
  final int unitPrice;
  final int unitCost;
  final int quantity;

  int get total => unitPrice * quantity;
  int get totalCost => unitCost * quantity;

  @override
  List<Object?> get props =>
      [productId, productName, unitPrice, unitCost, quantity];
}

/// A completed checkout.
class Sale extends Equatable {
  const Sale({
    required this.id,
    required this.receiptNo,
    required this.createdAt,
    required this.total,
    required this.totalCost,
    required this.paymentMethod,
    required this.amountPaid,
    required this.change,
    this.customerId,
    this.customerName,
    this.note = '',
    this.lines = const [],
  });

  final String id;
  final String receiptNo;
  final DateTime createdAt;
  final int total;

  /// HPP: what the sold goods cost.
  final int totalCost;
  final PaymentMethod paymentMethod;
  final int amountPaid;
  final int change;
  final String? customerId;
  final String? customerName;
  final String note;

  /// Empty in lists; filled when a single sale is loaded.
  final List<SaleLine> lines;

  int get grossProfit => total - totalCost;
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);

  @override
  List<Object?> get props => [
        id,
        receiptNo,
        createdAt,
        total,
        totalCost,
        paymentMethod,
        amountPaid,
        change,
        customerId,
        customerName,
        note,
        lines,
      ];
}

/// What the cashier submits at checkout.
class NewSale extends Equatable {
  const NewSale({
    required this.lines,
    required this.paymentMethod,
    this.amountPaid = 0,
    this.customerId,
    this.note = '',
  });

  final List<SaleLine> lines;
  final PaymentMethod paymentMethod;

  /// Cash handed over. Only used for cash payments.
  final int amountPaid;

  /// Required for kasbon.
  final String? customerId;
  final String note;

  int get total => lines.fold(0, (sum, l) => sum + l.total);
  int get totalCost => lines.fold(0, (sum, l) => sum + l.totalCost);

  @override
  List<Object?> get props =>
      [lines, paymentMethod, amountPaid, customerId, note];
}
