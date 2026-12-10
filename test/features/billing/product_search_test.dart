import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/features/billing/presentation/widgets/product_search_sheet.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';

void main() {
  const products = [
    Product(id: '1', name: 'Teh Botol', barcode: '8991001', price: 5000),
    Product(id: '2', name: 'Indomie Goreng', barcode: '0898', price: 3500),
    Product(id: '3', name: 'Mie Sedaap Goreng', barcode: '8998866', price: 3300),
    Product(id: '4', name: 'Gula Pasir 1kg', barcode: 'GULA-1', price: 15000),
  ];

  List<String> names(String q) =>
      searchProducts(products, q).map((p) => p.name).toList();

  test('empty query lists everything by name', () {
    expect(names(''), [
      'Gula Pasir 1kg',
      'Indomie Goreng',
      'Mie Sedaap Goreng',
      'Teh Botol',
    ]);
  });

  test('matches names ignoring case, every word must appear', () {
    expect(names('GORENG'), ['Indomie Goreng', 'Mie Sedaap Goreng']);
    expect(names('mie goreng'), ['Indomie Goreng', 'Mie Sedaap Goreng']);
    expect(names('sedaap indomie'), isEmpty);
  });

  test('names starting with the query come first', () {
    expect(names('mie'), ['Mie Sedaap Goreng', 'Indomie Goreng']);
  });

  test('matches barcodes, exact barcode first', () {
    expect(names('899'), ['Mie Sedaap Goreng', 'Teh Botol']);
    expect(names('gula-1'), ['Gula Pasir 1kg']);
    expect(names('0898').first, 'Indomie Goreng');
  });
}
