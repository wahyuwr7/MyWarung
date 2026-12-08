import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:my_warung/core/utils/invoice_text.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/shop/domain/entities/shop.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  const shop = Shop(
      name: 'Warung Bu Sri',
      addressLine1: 'Jl. Melati 1',
      phoneNumber: '0812',
      footerText: 'Terima kasih');

  Sale sale(PaymentMethod method) => Sale(
        id: 's1',
        receiptNo: 'TRX-261208-0001',
        createdAt: DateTime(2026, 12, 8, 9, 5),
        total: 10500,
        totalCost: 9000,
        paymentMethod: method,
        amountPaid: method == PaymentMethod.cash ? 20000 : 0,
        change: method == PaymentMethod.cash ? 9500 : 0,
        customerId: null,
        customerName: null,
        note: '',
        lines: const [
          SaleLine(
              productId: 'p1',
              productName: 'Indomie',
              unitPrice: 3500,
              unitCost: 3000,
              quantity: 3),
        ],
      );

  test('cash struk as a chat message', () {
    expect(invoiceText(shop, sale(PaymentMethod.cash)), '''
*Warung Bu Sri*
Jl. Melati 1
0812

Struk TRX-261208-0001
8 Desember 2026, 09:05

Indomie
  3 x Rp3.500 = Rp10.500

*Total: Rp10.500*
Tunai: Rp20.000
Kembali: Rp9.500

Terima kasih''');
  });

  test('QRIS/bank transfer struk', () {
    expect(invoiceText(shop, sale(PaymentMethod.qris)),
        contains('Dibayar via QRIS/Bank Transfer'));
  });
}
