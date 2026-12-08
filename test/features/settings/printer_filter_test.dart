import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/features/settings/domain/entities/printer_filter.dart';

void main() {
  test('recognises common thermal printer names', () {
    for (final name in [
      'RPP02N',
      'RPP300',
      'MPT-II',
      'PT-210',
      'POS-58',
      'POS80',
      'ZJ-5802',
      'XP-P300',
      'BlueTooth Printer',
      'Printer001',
      'Gprinter GP-5890',
      'P58C',
      'EPSON TM-P20',
      'T58_D8F1',
    ]) {
      expect(isLikelyPrinter(name), isTrue, reason: name);
    }
  });

  test('hides headphones, watches, cars and phones', () {
    for (final name in [
      'AirPods Pro',
      'Galaxy Buds2',
      'JBL Flip 5',
      'Mi Smart Band 6',
      'Redmi Buds 4',
      'Toyota Avanza',
      'Xiaomi 13T',
      'TWS-i12',
      'Car Kit',
      '',
    ]) {
      expect(isLikelyPrinter(name), isFalse, reason: name);
    }
  });
}
