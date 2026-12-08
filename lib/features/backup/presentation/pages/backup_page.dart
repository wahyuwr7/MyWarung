import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/service_locator.dart';
import '../../../../core/services/file_share_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../data/backup_repository.dart';

/// Cadangkan & Pulihkan: save all shop data to a JSON file (on the phone or
/// Google Drive) and load it back, e.g. on a new phone.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final _repo = sl<BackupRepository>();
  final _files = sl<FileShareService>();
  DateTime? _lastBackup;
  var _busy = false;

  static final _dateFormat = DateFormat('d MMMM yyyy, HH:mm', 'id_ID');

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  Future<void> _loadLastBackup() async {
    final at = await _repo.lastBackupAt();
    if (mounted) setState(() => _lastBackup = at);
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? Colors.red : Colors.green));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on BackupException catch (e) {
      if (mounted) _snack(e.message, error: true);
    } catch (e) {
      if (mounted) _snack('Gagal: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _loadLastBackup();
  }

  Future<void> _saveToPhone() => _run(() async {
        final now = DateTime.now();
        final saved = await _files.saveFile(await _repo.exportBytes(at: now),
            fileName: _repo.fileName(now), mimeType: 'application/json');
        if (saved && mounted) _snack('Cadangan tersimpan');
      });

  Future<void> _share() => _run(() async {
        final now = DateTime.now();
        await _files.shareFile(await _repo.exportBytes(at: now),
            fileName: _repo.fileName(now),
            mimeType: 'application/json',
            subject: 'Cadangan MyWarung ${_dateFormat.format(now)}');
      });

  Future<void> _restore() => _run(() async {
        final bytes = await _files.pickFile();
        if (bytes == null || !mounted) return;
        final summary = _repo.inspect(bytes);
        final confirmed = await _confirmRestore(summary);
        if (confirmed != true || !mounted) return;
        await _repo.restore(bytes);
        if (!mounted) return;
        context.read<ProductBloc>().add(LoadProducts());
        context.read<ShopBloc>().add(LoadShopEvent());
        _snack('Data berhasil dipulihkan');
      });

  Future<bool?> _confirmRestore(BackupSummary s) => showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pulihkan data?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.shopName != null)
                Text(s.shopName!,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('Dicadangkan ${_dateFormat.format(s.exportedAt)}'),
              const SizedBox(height: 12),
              AmountRow('Produk', '${s.count('products')}'),
              AmountRow('Transaksi', '${s.count('sales')}'),
              AmountRow('Pelanggan', '${s.count('customers')}'),
              AmountRow('Catatan kas', '${s.count('cashEntries')}'),
              AmountRow('Restok', '${s.count('restocks')}'),
              const SizedBox(height: 12),
              const Text(
                'Semua data di HP ini akan diganti dengan isi cadangan. '
                'Salinan data sekarang disimpan otomatis sebelum dipulihkan.',
                style: TextStyle(color: Colors.red),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ya, Pulihkan'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadangkan & Pulihkan'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            if (_busy) const LinearProgressIndicator(),
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Icon(Icons.cloud_upload_outlined,
                        color: AppTheme.primaryColor),
                    SizedBox(width: 12),
                    Text('Cadangkan Data',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    'Produk, transaksi, kasbon, buku kas, restok dan detail '
                    'toko disimpan dalam satu file .json.',
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _lastBackup == null
                        ? 'Belum pernah dicadangkan'
                        : 'Terakhir: ${_dateFormat.format(_lastBackup!)}',
                    style: TextStyle(
                        fontSize: 12,
                        color: _lastBackup == null
                            ? Colors.orange[800]
                            : Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    onPressed: _share,
                    icon: const Icon(Icons.add_to_drive),
                    label: const Text('Simpan ke Google Drive'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pilih "Drive" di menu bagikan. Bisa juga dikirim lewat '
                    'WhatsApp atau email.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48)),
                    onPressed: _saveToPhone,
                    icon: const Icon(Icons.save_alt),
                    label: const Text('Simpan ke HP'),
                  ),
                ],
              ),
            ),
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(children: [
                    Icon(Icons.settings_backup_restore,
                        color: AppTheme.primaryColor),
                    SizedBox(width: 12),
                    Text('Pulihkan Data',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    'Pilih file cadangan dari HP atau Google Drive (buka menu '
                    'samping pemilih file, lalu pilih Drive). Data di HP ini '
                    'akan diganti.',
                    style: TextStyle(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: Colors.red),
                    onPressed: _restore,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Pilih File Cadangan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
