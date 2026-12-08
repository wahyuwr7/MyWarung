import 'money.dart';

class AppValidators {
  static String? Function(String?) required(String message) {
    return (String? value) {
      if (value == null || value.trim().isEmpty) {
        return message;
      }
      return null;
    };
  }

  /// Required whole-rupiah amount, zero allowed. Accepts "15.000".
  static String? price(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Masukkan harga';
    }
    if (parseRupiah(value) == null) {
      return 'Masukkan angka yang valid';
    }
    return null;
  }

  /// Required amount above zero.
  static String? positiveAmount(String? value) {
    final amount = parseRupiah(value);
    if (amount == null || amount <= 0) return 'Masukkan jumlah lebih dari 0';
    return null;
  }

  /// Required whole number, can be negative.
  static String? wholeNumber(String? value) {
    if (value == null || value.trim().isEmpty) return 'Masukkan jumlah';
    if (int.tryParse(value.trim()) == null) return 'Masukkan angka bulat';
    return null;
  }

  /// Required whole number, zero or more (e.g. stock).
  static String? stock(String? value) {
    final error = wholeNumber(value);
    if (error != null) return error;
    if (int.parse(value!.trim()) < 0) return 'Stok tidak boleh minus';
    return null;
  }

  /// Required whole number above zero (e.g. restock quantity).
  static String? positiveWholeNumber(String? value) {
    final error = wholeNumber(value);
    if (error != null) return error;
    if (int.parse(value!.trim()) <= 0) return 'Masukkan jumlah lebih dari 0';
    return null;
  }
}
