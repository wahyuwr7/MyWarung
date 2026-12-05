import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';

void main() {
  const product = Product(
    id: 'p1',
    name: 'Indomie',
    barcode: '089686010947',
    price: 3500,
    stock: 24,
  );

  group('Product.copyWith', () {
    test('keeps stock when only name and price change', () {
      final edited = product.copyWith(name: 'Indomie Goreng', price: 4000);

      expect(edited.stock, 24);
      expect(edited.id, 'p1');
      expect(edited.barcode, '089686010947');
      expect(edited.name, 'Indomie Goreng');
      expect(edited.price, 4000);
    });

    test('returns an equal product when nothing changes', () {
      expect(product.copyWith(), product);
    });
  });
}
