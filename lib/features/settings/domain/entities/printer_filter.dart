/// Guesses from its Bluetooth name whether a paired device is a receipt
/// printer, so headphones, watches and cars stay out of the printer list.
///
/// Covers the names cheap 58/80 mm thermal printers sold in Indonesia
/// usually have, e.g. RPP02N, MPT-II, PT-210, POS-58, ZJ-5802, XP-P300,
/// "BlueTooth Printer".
bool isLikelyPrinter(String name) {
  final n = name.toLowerCase();
  return _patterns.any((p) => p.hasMatch(n));
}

final _patterns = [
  r'print', // printer, BlueTooth Printer, Gprinter, PeriPage printer
  r'\bpos', // POS-58, POS80
  r'thermal',
  r'receipt',
  r'\brpp?[\s-]?\d', // RPP02N, RPP300, RP-80
  r'\bmpt', // MPT-II, MPT-3
  r'\bmtp',
  r'\bzj', // ZJ-5802, ZJiang
  r'\bxp[\s-]?[a-z]?\d', // XP-P300, XP-58
  r'\bgp[\s-]?\d', // GP-5890
  r'\bpt[\s-]?\d', // PT-210, PT-200
  r'\bp5[08]', // P58, P50
  r'\b[tm]58', // T58, M58
  r'\b(58|80)\s?mm',
  r'\bbp[\s-]?\d',
  r'\bqs[\s-]?\d',
  r'\bmht',
  r'\bepson',
  r'\btm-',
  r'\bbixolon',
  r'\bspp-',
  r'\bhoin',
  r'goojprt',
  r'munbyn',
  r'rongta',
  r'\bpanda',
  r'\bsunmi',
  r'\biware',
  r'\beppos',
  r'\bblueprint',
  r'\bcashino',
  r'peripage',
].map(RegExp.new).toList();
