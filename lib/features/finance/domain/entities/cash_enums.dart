// Stored in the database by enum name: renaming a value breaks saved data.

/// Where money is kept.
enum CashAccount {
  /// Physical cash in the drawer.
  cash('Kas Tunai'),

  /// Money received by QRIS or bank transfer, sitting in the bank/e-wallet.
  qris('Saldo QRIS/Bank Transfer');

  const CashAccount(this.label);
  final String label;
}

/// Whether money came in or went out.
enum CashDirection { inflow, outflow }

/// What a cash book entry is for. Decides how it shows in Laba Rugi.
enum CashCategory {
  // --- Money in ---
  /// Cash or QRIS sale. Created automatically at checkout.
  sale('Penjualan', CashDirection.inflow, CashReportGroup.sales),

  /// A customer paying off kasbon. Not income again: the sale was counted
  /// when it was made.
  debtPayment('Pembayaran Kasbon', CashDirection.inflow, CashReportGroup.none),

  /// Owner puts money into the shop, e.g. the opening balance.
  capital('Modal Masuk', CashDirection.inflow, CashReportGroup.none),

  /// Income that isn't from selling goods, e.g. a supplier bonus.
  otherIncome(
      'Pendapatan Lain', CashDirection.inflow, CashReportGroup.otherIncome),

  // --- Money out ---
  /// Buying goods to resell. Becomes stock, so it is not an expense in
  /// Laba Rugi: the cost is counted as HPP when the goods are sold.
  stockPurchase('Belanja Stok', CashDirection.outflow, CashReportGroup.none),

  utilities('Listrik & Air', CashDirection.outflow, CashReportGroup.expense),
  rent('Sewa Tempat', CashDirection.outflow, CashReportGroup.expense),
  salary('Gaji Karyawan', CashDirection.outflow, CashReportGroup.expense),
  transport('Transport', CashDirection.outflow, CashReportGroup.expense),
  otherExpense('Beban Lain', CashDirection.outflow, CashReportGroup.expense),

  /// Owner takes money for personal use (prive). Not a shop expense.
  ownerWithdrawal(
      'Ambil Pribadi (Prive)', CashDirection.outflow, CashReportGroup.none),

  // --- Either way ---
  /// Fixing the balance or moving money between accounts. Not in Laba Rugi.
  adjustment('Koreksi / Pindah Saldo', null, CashReportGroup.none);

  const CashCategory(this.label, this.direction, this.reportGroup);

  final String label;

  /// Fixed direction, or null if the entry can go either way.
  final CashDirection? direction;
  final CashReportGroup reportGroup;

  /// Categories the owner can pick when adding an entry by hand. Sales and
  /// kasbon payments are created by their own screens.
  static List<CashCategory> manual(CashDirection direction) => values
      .where((c) =>
          c != sale &&
          c != debtPayment &&
          (c.direction == null || c.direction == direction))
      .toList();
}

/// Where an entry lands in Laba Rugi.
enum CashReportGroup {
  /// Counted through the sales table instead.
  sales,
  otherIncome,
  expense,

  /// Not part of profit (capital, prive, stock purchases, kasbon payments).
  none,
}
