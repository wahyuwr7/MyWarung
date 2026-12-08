import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';

import '../../../../core/service_locator.dart';
import '../../../../core/services/file_share_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/invoice_text.dart';
import '../../../../core/utils/money.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/entities/sale.dart';

/// Opens the digital struk for [sale].
Future<void> openInvoice(BuildContext context, Shop shop, Sale sale) =>
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => InvoicePage(shop: shop, sale: sale)));

/// Struk Digital: a picture of the receipt that can be shared (WhatsApp,
/// Drive...) or saved, or the same receipt as text.
class InvoicePage extends StatefulWidget {
  const InvoicePage({super.key, required this.shop, required this.sale});

  final Shop shop;
  final Sale sale;

  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  final _boundaryKey = GlobalKey();
  var _busy = false;

  FileShareService get _files => sl<FileShareService>();
  String get _fileName => 'struk-${widget.sale.receiptNo}.png';

  Future<Uint8List> _capture() async {
    final boundary = _boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      if (done != null) {
        messenger.showSnackBar(
            SnackBar(content: Text(done), backgroundColor: Colors.green));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Gagal: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _shareImage() => _run(() async => _files.shareFile(await _capture(),
      fileName: _fileName,
      mimeType: 'image/png',
      subject: 'Struk ${widget.sale.receiptNo}'));

  void _shareText() => _run(() => _files.shareText(
      invoiceText(widget.shop, widget.sale),
      subject: 'Struk ${widget.sale.receiptNo}'));

  void _save() {
    var saved = false;
    _run(() async {
      saved = await _files.saveFile(await _capture(),
          fileName: _fileName, mimeType: 'image/png');
    }).then((_) {
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Struk tersimpan'), backgroundColor: Colors.green));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[200],
      appBar: AppBar(
        title: const Text('Struk Digital'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: InvoiceCard(shop: widget.shop, sale: widget.sale),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50)),
                    onPressed: _busy ? null : _shareImage,
                    icon: const Icon(Icons.share),
                    label: const Text('Bagikan Gambar'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(46)),
                          onPressed: _busy ? null : _shareText,
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('Kirim Teks'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(46)),
                          onPressed: _busy ? null : _save,
                          icon: const Icon(Icons.download),
                          label: const Text('Simpan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The receipt as a white card, the picture that gets shared.
class InvoiceCard extends StatelessWidget {
  const InvoiceCard({super.key, required this.shop, required this.sale});

  final Shop shop;
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 12, color: Color(0xFF64748B));
    final header = [shop.addressLine1, shop.addressLine2, shop.phoneNumber]
        .where((l) => l.trim().isNotEmpty);

    Widget row(String left, String right,
            {bool bold = false, Color? color, double size = 13}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: Text(left,
                      style: TextStyle(
                          fontSize: size,
                          fontWeight: bold ? FontWeight.bold : null))),
              const SizedBox(width: 12),
              Text(right,
                  style: TextStyle(
                      fontSize: size,
                      color: color,
                      fontWeight: bold ? FontWeight.bold : FontWeight.w500)),
            ],
          ),
        );

    return Container(
      width: 360,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFF0F172A)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(shop.name.trim().isEmpty ? 'Struk' : shop.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold)),
            for (final l in header)
              Text(l, textAlign: TextAlign.center, style: muted),
            const _Dashed(),
            row('No', sale.receiptNo, size: 12),
            row(
                'Tanggal',
                DateFormat('d MMM yyyy, HH:mm', 'id_ID')
                    .format(sale.createdAt),
                size: 12),
            if (sale.customerName != null)
              row('Pelanggan', sale.customerName!, size: 12),
            const _Dashed(),
            for (final line in sale.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.productName,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    row('${line.quantity} x ${formatRupiah(line.unitPrice)}',
                        formatRupiah(line.total),
                        size: 12),
                  ],
                ),
              ),
            const _Dashed(),
            row('TOTAL', formatRupiah(sale.total), bold: true, size: 17),
            const SizedBox(height: 4),
            ...switch (sale.paymentMethod) {
              PaymentMethod.cash => [
                  row('Tunai', formatRupiah(sale.amountPaid)),
                  row('Kembali', formatRupiah(sale.change)),
                ],
              PaymentMethod.qris => [
                  row('Pembayaran', PaymentMethod.qris.label)
                ],
              PaymentMethod.kasbon => [
                  row('Pembayaran', 'Kasbon (belum lunas)',
                      color: Colors.orange[800], bold: true)
                ],
            },
            if (shop.footerText.trim().isNotEmpty) ...[
              const _Dashed(),
              Text(shop.footerText,
                  textAlign: TextAlign.center, style: muted),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, c) {
          final count = (c.maxWidth / 8).floor();
          return Row(
            children: List.generate(
                count,
                (_) => Expanded(
                      child: Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: const Color(0xFFCBD5E1),
                      ),
                    )),
          );
        },
      ),
    );
  }
}
