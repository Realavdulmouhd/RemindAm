import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'book_file.dart';

/// The two platform actions backup needs. Kept small so widget tests can
/// replace it without the file picker and share sheet plugins.
abstract interface class BackupPlatform {
  /// Writes [files] (name -> contents) to a private temporary folder and
  /// opens the system share sheet. Returns false if the owner closed the
  /// sheet without choosing anything, when the platform reports it.
  Future<bool> shareFiles(
    Map<String, String> files, {
    required String subject,
    Rect? origin,
  });

  /// Lets the owner pick a file. Returns its bytes, or null if cancelled.
  /// Throws [BookFileException] if the file is too large.
  Future<List<int>?> pickBookFile();
}

class DeviceBackupPlatform implements BackupPlatform {
  const DeviceBackupPlatform();

  @override
  Future<bool> shareFiles(
    Map<String, String> files, {
    required String subject,
    Rect? origin,
  }) async {
    // Exports hold customer data. Each export clears the previous one so
    // copies do not pile up in the app's temporary folder.
    final dir = Directory('${(await getTemporaryDirectory()).path}/exports');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final xfiles = <XFile>[];
    for (final MapEntry(:key, :value) in files.entries) {
      final f = File('${dir.path}/$key');
      await f.writeAsString(value, flush: true);
      xfiles.add(
        XFile(
          f.path,
          mimeType: key.endsWith('.csv') ? 'text/csv' : 'application/json',
        ),
      );
    }
    final result = await SharePlus.instance.share(
      ShareParams(files: xfiles, subject: subject, sharePositionOrigin: origin),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  @override
  Future<List<int>?> pickBookFile() async {
    const group = XTypeGroup(
      label: 'RemindAm book',
      extensions: ['json'],
      mimeTypes: ['application/json', 'application/octet-stream'],
      uniformTypeIdentifiers: ['public.json'],
    );
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file == null) return null;
    if (await file.length() > maxBookFileBytes) {
      throw const BookFileException(
        'The file is too large to be a RemindAm book.',
      );
    }
    return file.readAsBytes();
  }
}
