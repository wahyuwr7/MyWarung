import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/utils/receipt_formatter.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/shop/domain/entities/shop.dart';

void main() {
  const shop = Shop(
    name: 'Warung Bu Sri',
    addressLine1: 'Jl. Melati 1',
    addressLine2: '',
    phoneNumber: '0812',
    footerText: 'Terima kasih',
  );

  Sale sale(PaymentMethod method,
          {int paid = 10000, int change = 1000, String? customer}) =>
      Sale(
        id: 's1',
        receiptNo: 'TRX-261208-0001',
        createdAt: DateTime(2026, 12, 8, 10, 5),
        total: 9000,
        totalCost: 7200,
        paymentMethod: method,
        amountPaid: paid,
        change: change,
        customerName: customer,
        lines: const [
          SaleLine(
              productName: 'Indomie Goreng Rasa Rendang Spesial Pedas',
              unitPrice: 3500,
              unitCost: 3000,
              quantity: 2),
          SaleLine(
              productName: 'Kopi',
              unitPrice: 2000,
              unitCost: 1200,
              quantity: 1),
        ],
      );

  final formatter = ReceiptFormatter();

  test('cash receipt layout', () {
    final r = formatter.format(shop, sale(PaymentMethod.cash));

    expect(r.title, 'Warung Bu Sri');
    expect(r.header, ['Jl. Melati 1', '0812'], reason: 'empty lines skipped');
    expect(r.footer, 'Terima kasih');
    expect(r.body, [
      '--------------------------------',
      'No               TRX-261208-0001',
      'Tanggal         08-12-2026 10:05',
      '--------------------------------',
      'Indomie Goreng Rasa Rendang Spes',
      '  2 x 3.500                7.000',
      'Kopi',
      '  1 x 2.000                2.000',
      '--------------------------------',
      'TOTAL                      9.000',
      'Tunai                     10.000',
      'Kembali                    1.000',
      '--------------------------------',
    ]);
  });

  test('every line fits 32 characters', () {
    for (final method in PaymentMethod.values) {
      final r = formatter.format(
          shop, sale(method, customer: 'Pelanggan Dengan Nama Sangat Panjang'));
      for (final line in r.body) {
        expect(line.length, lessThanOrEqualTo(32), reason: line);
      }
    }
  });

  test('kasbon receipt names the customer and says unpaid', () {
    final r = formatter.format(
        shop, sale(PaymentMethod.kasbon, paid: 0, change: 0, customer: 'Budi'));

    expect(r.body, contains('Pelanggan                   Budi'));
    expect(r.body, contains('Bayar       KASBON (BELUM LUNAS)'));
    expect(r.body.any((l) => l.startsWith('Kembali')), isFalse);
  });

  test('QRIS receipt', () {
    final r = formatter.format(shop, sale(PaymentMethod.qris));
    expect(r.body, contains('Bayar                       QRIS'));
  });
}
