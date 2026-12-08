/// How a sale was paid.
///
/// Stored in the database by [name]: renaming a value breaks saved data.
enum PaymentMethod {
  /// Paid in cash; the money goes into the cash drawer.
  cash('Tunai'),

  /// Paid by QRIS or bank transfer; the money goes to the QRIS/bank balance.
  /// Named `qris` for history: stored values must not change.
  qris('QRIS/Bank Transfer'),

  /// Not paid yet; the customer owes it (kasbon / hutang pelanggan).
  kasbon('Kasbon');

  const PaymentMethod(this.label);
  final String label;
}
