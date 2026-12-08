import 'package:equatable/equatable.dart';

class Product extends Equatable {
  final String id;
  final String name;
  final String barcode;

  /// Selling price in whole rupiah.
  final int price;

  /// Purchase cost per unit in whole rupiah (harga modal).
  final int costPrice;

  /// Units on hand. Never below zero: the cart and checkout refuse to sell
  /// more than this.
  final int stock;

  const Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    this.costPrice = 0,
    this.stock = 0,
  });

  /// Profit per unit at current prices.
  int get margin => price - costPrice;

  Product copyWith({
    String? id,
    String? name,
    String? barcode,
    int? price,
    int? costPrice,
    int? stock,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      stock: stock ?? this.stock,
    );
  }

  @override
  List<Object?> get props => [id, name, barcode, price, costPrice, stock];
}
