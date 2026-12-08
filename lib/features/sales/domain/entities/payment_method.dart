/// How a sale was paid.
///
/// Stored in the database by [name]: renaming a value breaks saved data.
enum PaymentMethod {
  /// Paid in cash; the money goes into the cash drawer.
  cash('Tunai'),

  /// Paid by QRIS; the money goes to the QRIS/bank balance.
  qris('QRIS'),

  /// Not paid yet; the customer owes it (kasbon / hutang pelanggan).
  kasbon('Kasbon');

  const PaymentMethod(this.label);
  final String label;
}
