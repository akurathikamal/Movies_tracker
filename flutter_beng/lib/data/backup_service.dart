import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'local_database.dart';

/// Handles personal JSON backup export & import compatible with the web version.
class BackupService {
  BackupService(this._db);

  final LocalDatabase _db;

  Future<File> createBackupFile() async {
    final json = await _db.exportWebCompatibleJson();
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final file = File(p.join(dir.path, 'flutter-beng-backup-$stamp.json'));
    await file.writeAsString(json);
    return file;
  }

  Future<void> exportAndShareBackup() async {
    final file = await createBackupFile();
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'flutter beng cinema backup',
      text: 'My Bengaluru theatres, screens & movie watch diary backup.',
    );
  }

  Future<bool> pickAndImportBackup() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.isEmpty) return false;
    final path = result.files.single.path;
    if (path == null) return false;

    final raw = await File(path).readAsString();
    await _db.importWebCompatibleJson(raw, enqueueSync: true);
    return true;
  }
}
