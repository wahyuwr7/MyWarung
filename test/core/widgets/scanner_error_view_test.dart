import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:my_warung/core/widgets/scanner_error_view.dart';

void main() {
  Future<void> show(WidgetTester tester, MobileScannerErrorCode code,
      VoidCallback onRetry) {
    return tester.pumpWidget(MaterialApp(
      home: SizedBox(
        height: 330, // the scanner area on the cashier screen
        child: ScannerErrorView(
          error: MobileScannerException(
            errorCode: code,
            errorDetails: const MobileScannerErrorDetails(
                message: 'CameraX failed'),
          ),
          onRetry: onRetry,
        ),
      ),
    ));
  }

  testWidgets('denied permission offers the app settings', (tester) async {
    await show(tester, MobileScannerErrorCode.permissionDenied, () {});
    expect(find.text('Izin kamera ditolak'), findsOneWidget);
    expect(find.text('Buka Pengaturan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('other errors say why and retry', (tester) async {
    var retried = 0;
    await show(tester, MobileScannerErrorCode.genericError, () => retried++);
    expect(find.text('Kamera gagal dibuka'), findsOneWidget);
    expect(find.text('CameraX failed'), findsOneWidget);
    expect(find.text('Buka Pengaturan'), findsNothing);
    await tester.tap(find.text('Coba Lagi'));
    expect(retried, 1);
  });
}
