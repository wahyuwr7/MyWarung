import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Shares, saves and opens files through the phone's own share sheet and
/// file picker. Through those the user reaches WhatsApp, Google Drive,
/// Downloads and any other app they have installed.
class FileShareService {
  /// Opens the share sheet with a file, e.g. a struk image or a backup.
  Future<void> shareFile(
    Uint8List bytes, {
    required String fileName,
    required String mimeType,
    String? text,
    String? subject,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: mimeType, name: fileName)],
      text: text,
      subject: subject,
    ));
  }

  Future<void> shareText(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));

  /// Asks where to save the file. Returns false if the user cancelled.
  Future<bool> saveFile(
    Uint8List bytes, {
    required String fileName,
    required String mimeType,
  }) async {
    final uri = await FilePicker.saveFile(
        fileName: fileName, bytes: bytes, mimeType: mimeType);
    return uri != null;
  }

  /// Lets the user pick one file (from the phone or Google Drive). Returns
  /// its contents, or null if cancelled.
  Future<Uint8List?> pickFile() async {
    final file = await FilePicker.pickFile(type: FileType.any);
    return file?.readAsBytes();
  }
}
