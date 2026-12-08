import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _rupiah =
    NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
final _thousands = NumberFormat.decimalPattern('id_ID');

/// 15000 -> "Rp15.000", -2500 -> "-Rp2.500".
String formatRupiah(int amount) => _rupiah.format(amount);

/// 15000 -> "15.000" (no symbol), for text fields and receipts.
String formatThousands(int amount) => _thousands.format(amount);

/// "15.000", "Rp 15.000" or "15000" -> 15000. Returns null if no digits.
int? parseRupiah(String? text) {
  if (text == null) return null;
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}

/// Formats a money field as the user types: "15000" shows as "15.000".
class RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final value = parseRupiah(newValue.text);
    if (value == null) return const TextEditingValue(text: '');
    final text = formatThousands(value);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
