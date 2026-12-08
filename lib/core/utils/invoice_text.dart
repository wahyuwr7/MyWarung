import 'package:intl/intl.dart';

import '../../features/sales/domain/entities/payment_method.dart';
import '../../features/sales/domain/entities/sale.dart';
import '../../features/shop/domain/entities/shop.dart';
import 'money.dart';

/// A struk as a chat message (WhatsApp formatting: *bold*).
String invoiceText(Shop shop, Sale sale) {
  final lines = <String>[
    if (shop.name.trim().isNotEmpty) '*${shop.name.trim()}*',
    for (final l in [shop.addressLine1, shop.addressLine2, shop.phoneNumber])
      if (l.trim().isNotEmpty) l.trim(),
    '',
    'Struk ${sale.receiptNo}',
    DateFormat('d MMMM yyyy, HH:mm', 'id_ID').format(sale.createdAt),
    if (sale.customerName != null) 'Pelanggan: ${sale.customerName}',
    '',
    for (final line in sale.lines)
      '${line.productName}\n'
          '  ${line.quantity} x ${formatRupiah(line.unitPrice)} = '
          '${formatRupiah(line.total)}',
    '',
    '*Total: ${formatRupiah(sale.total)}*',
    ...switch (sale.paymentMethod) {
      PaymentMethod.cash => [
          'Tunai: ${formatRupiah(sale.amountPaid)}',
          'Kembali: ${formatRupiah(sale.change)}',
        ],
      PaymentMethod.qris => ['Dibayar via ${PaymentMethod.qris.label}'],
      PaymentMethod.kasbon => ['Kasbon (belum lunas)'],
    },
    if (shop.footerText.trim().isNotEmpty) ...['', shop.footerText.trim()],
  ];
  return lines.join('\n');
}
