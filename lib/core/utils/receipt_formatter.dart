import 'package:intl/intl.dart';

import '../../features/sales/domain/entities/payment_method.dart';
import '../../features/sales/domain/entities/sale.dart';
import '../../features/shop/domain/entities/shop.dart';
import 'money.dart';

/// The text of a printed receipt, laid out for a 58 mm printer
/// (32 characters per line).
class ReceiptText {
  const ReceiptText({
    required this.title,
    required this.header,
    required this.body,
    required this.footer,
  });

  /// Shop name, printed large and centred.
  final String title;

  /// Centred lines under the title (address, phone).
  final List<String> header;

  /// Left-aligned lines.
  final List<String> body;
  final String footer;
}

class ReceiptFormatter {
  ReceiptFormatter({this.width = 32});

  final int width;

  String get divider => '-' * width;

  ReceiptText format(Shop shop, Sale sale) {
    final body = <String>[
      divider,
      _row('No', sale.receiptNo),
      _row('Tanggal', DateFormat('dd-MM-yyyy HH:mm').format(sale.createdAt)),
      if (sale.customerName != null) _row('Pelanggan', sale.customerName!),
      divider,
      for (final line in sale.lines) ...[
        _clip(line.productName),
        _row('  ${line.quantity} x ${formatThousands(line.unitPrice)}',
            formatThousands(line.total)),
      ],
      divider,
      _row('TOTAL', formatThousands(sale.total)),
      ..._payment(sale),
      divider,
    ];
    return ReceiptText(
      title: shop.name,
      header: [
        shop.addressLine1,
        shop.addressLine2,
        shop.phoneNumber,
      ].where((l) => l.trim().isNotEmpty).toList(),
      body: body,
      footer: shop.footerText,
    );
  }

  List<String> _payment(Sale sale) => switch (sale.paymentMethod) {
        PaymentMethod.cash => [
            _row('Tunai', formatThousands(sale.amountPaid)),
            _row('Kembali', formatThousands(sale.change)),
          ],
        PaymentMethod.qris => [_row('Bayar', PaymentMethod.qris.label)],
        PaymentMethod.kasbon => [_row('Bayar', 'KASBON (BELUM LUNAS)')],
      };

  /// Left text and right text on one line, right text kept whole.
  String _row(String left, String right) {
    final room = width - right.length - 1;
    if (room <= 0) return _clip(right);
    final l = left.length > room ? left.substring(0, room) : left;
    return '${l.padRight(room)} $right';
  }

  String _clip(String text) =>
      text.length > width ? text.substring(0, width) : text;
}
