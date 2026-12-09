import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Shown in place of the camera when it can't start: says why in plain
/// words and offers a retry (and the app settings for a denied permission).
class ScannerErrorView extends StatelessWidget {
  const ScannerErrorView({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    final (title, hint) = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => (
          'Izin kamera ditolak',
          'Izinkan akses kamera untuk MyWarung di pengaturan aplikasi, '
              'lalu coba lagi.'
        ),
      MobileScannerErrorCode.unsupported => (
          'Kamera tidak didukung',
          'HP ini tidak bisa memindai barcode dengan kamera.'
        ),
      _ => (
          'Kamera gagal dibuka',
          'Tutup aplikasi lain yang memakai kamera, lalu coba lagi.'
        ),
    };
    final details = error.errorDetails?.message;

    return ColoredBox(
      color: const Color(0xFF1E293B),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(denied ? Icons.no_photography : Icons.videocam_off,
                  color: Colors.white, size: 40),
              const SizedBox(height: 12),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const SizedBox(height: 6),
              Text(hint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (!denied && details != null && details.isNotEmpty) ...[
                const SizedBox(height: 6),
                // The technical reason, useful when reporting a problem.
                Text(details,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Colors.white38, fontSize: 10)),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (denied)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54)),
                      onPressed: () => AppSettings.openAppSettings(),
                      child: const Text('Buka Pengaturan'),
                    ),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
