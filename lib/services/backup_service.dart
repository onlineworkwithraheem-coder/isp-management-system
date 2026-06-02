import 'dart:io';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'package:url_launcher/url_launcher.dart';
import '../db/database_helper.dart';

class BackupService {
  static Future<Directory> _getExportDirectory() async {
    try {
      final directories = await getExternalStorageDirectories(
        type: StorageDirectory.downloads,
      );
      if (directories != null && directories.isNotEmpty) {
        final visibleDir = directories.first;
        if (!await visibleDir.exists()) {
          await visibleDir.create(recursive: true);
        }
        return visibleDir;
      }
    } catch (_) {
      // Fall back to app documents folder if external storage is unavailable.
    }
    return await getApplicationDocumentsDirectory();
  }

  /// Export and email JSON backup file
  static Future<void> exportBackup() async {
    final db = await DatabaseHelper.instance.database;

    final customers = await db.query('customers');
    final packages = await db.query('packages');

    final backupData = {'customers': customers, 'packages': packages};

    final jsonString = jsonEncode(backupData);

    final directory = await _getExportDirectory();
    final filePath = join(
      directory.path,
      'isp_backup_${DateTime.now().millisecondsSinceEpoch}.txt',
    );
    final file = File(filePath);
    await file.writeAsString(jsonString);

    // ✅ Step 1: Create mailto link
    final subject = Uri.encodeComponent('A . INTERNET SERVICE Backup');
    final body = Uri.encodeComponent(
      'Attached is the latest backup from A . INTERNET SERVICE Admin App.',
    );
    final email = Uri.encodeComponent(
      'rafiqinternetbackup@gmail.com',
    ); // 🟡 Change this to your Gmail address

    final mailtoUrl = Uri.parse('mailto:$email?subject=$subject&body=$body');

    // ✅ Step 2: Try opening Gmail first, else share file manually
    if (await canLaunchUrl(mailtoUrl)) {
      await launchUrl(mailtoUrl);
      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'Backup File from A . INTERNET SERVICE');
    } else {
      await Share.shareXFiles([
        XFile(file.path),
      ], text: 'A . INTERNET SERVICE Backup File');
    }
  }

  /// Import backup from JSON file
  static Future<void> importBackup(File file) async {
    final db = await DatabaseHelper.instance.database;
    final content = await file.readAsString();
    final data = jsonDecode(content);

    final customers = List<Map<String, dynamic>>.from(data['customers']);
    final packages = List<Map<String, dynamic>>.from(data['packages']);

    await db.transaction((txn) async {
      await txn.delete('customers');
      await txn.delete('packages');

      for (var pkg in packages) {
        await txn.insert('packages', pkg);
      }

      for (var cust in customers) {
        await txn.insert('customers', cust);
      }
    });
  }
}
