import 'package:equatable/equatable.dart';

import '../../../finance/domain/entities/cash_enums.dart';

/// A restock the owner is about to record.
class NewRestock extends Equatable {
  const NewRestock({
    required this.productId,
    required this.quantity,
    required this.unitCost,
    this.account,
    this.note = '',
  });

  final String productId;
  final int quantity;

  /// Purchase price per unit for this delivery.
  final int unitCost;

  /// Paid from this account (adds a "Belanja Stok" cash book entry), or null
  /// to leave the cash book alone.
  final CashAccount? account;
  final String note;

  int get totalCost => unitCost * quantity;

  @override
  List<Object?> get props => [productId, quantity, unitCost, account, note];
}

/// A saved restock.
class Restock extends Equatable {
  const Restock({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
    required this.totalCost,
    required this.stockBefore,
    required this.costBefore,
    required this.costAfter,
    required this.account,
    required this.note,
    required this.createdAt,
  });

  final String id;

  /// Null if the product was deleted later.
  final String? productId;
  final String productName;
  final int quantity;
  final int unitCost;
  final int totalCost;
  final int stockBefore;
  final int costBefore;
  final int costAfter;
  final CashAccount? account;
  final String note;
  final DateTime createdAt;

  int get stockAfter => stockBefore + quantity;

  @override
  List<Object?> get props => [
        id,
        productId,
        productName,
        quantity,
        unitCost,
        totalCost,
        stockBefore,
        costBefore,
        costAfter,
        account,
        note,
        createdAt,
      ];
}

/// Weighted average cost after adding [quantity] units at [unitCost] to
/// [stock] units at [cost], rounded to whole rupiah.
///
/// Keeps HPP honest when the purchase price changes: units already on the
/// shelf keep the price they were bought at.
int averageCost({
  required int stock,
  required int cost,
  required int quantity,
  required int unitCost,
}) {
  if (stock <= 0) return unitCost;
  final total = stock * cost + quantity * unitCost;
  return (total / (stock + quantity)).round();
}
