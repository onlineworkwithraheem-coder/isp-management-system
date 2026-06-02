import 'dart:convert';
import 'dart:io';

import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';

import '../db/database_helper.dart';
import '../models/agent_report.dart';
import '../services/auth_service.dart';

class AgentReportService {
  static const _reportType = 'agent_daily_report';
  static const _reportVersion = 1;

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

  static Future<File> exportAgentDailyReport() async {
    final db = await DatabaseHelper.instance.database;
    final today = DateTime.now();
    final dateString =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';

    final paidCustomers = await db.query(
      'customers',
      where: 'status = ? AND date(lastPaymentDate) = ?',
      whereArgs: ['Paid', dateString],
      orderBy: 'name ASC',
    );

    final agent = AuthService.currentUser;
    final reportPayload = {
      'type': _reportType,
      'version': _reportVersion,
      'agent': {
        'id': agent?.id ?? 0,
        'username': agent?.username ?? 'unknown',
        'fullName': agent?.fullName ?? 'Unknown Agent',
      },
      'reportDate': dateString,
      'generatedAt': DateTime.now().toIso8601String(),
      'customers': paidCustomers,
    };

    final reportJson = jsonEncode(reportPayload);
    final directory = await _getExportDirectory();
    final fileName =
        'agent_report_${agent?.username ?? 'agent'}_$dateString.txt';
    final filePath = join(directory.path, fileName);
    final file = File(filePath);
    await file.writeAsString(reportJson);

    await Share.shareXFiles([
      XFile(file.path),
    ], text: 'Agent daily collection report for $dateString');

    return file;
  }

  static Future<AgentReport> importAgentDailyReport(File file) async {
    final content = await file.readAsString();
    final data = jsonDecode(content) as Map<String, dynamic>;

    if (data['type'] != _reportType) {
      throw Exception('Invalid agent report file type.');
    }

    final agent = data['agent'] as Map<String, dynamic>?;
    final reportDate = data['reportDate'] as String? ?? '';
    final customers = data['customers'] as List<dynamic>? ?? [];

    final report = AgentReport(
      reportDate: reportDate,
      agentId: agent?['id'] as int? ?? 0,
      agentName: agent?['fullName'] as String? ?? 'Unknown Agent',
      fileName: file.uri.pathSegments.last,
      totalRecords: customers.length,
      payload: jsonEncode(customers),
      createdAt: DateTime.now().toIso8601String(),
    );

    await DatabaseHelper.instance.insertAgentReportObject(report);

    // Apply payments to local customers when possible
    for (final raw in customers) {
      try {
        final map = Map<String, dynamic>.from(raw as Map);
        final custId = map['customerId'] as String?;
        final lastPayment = map['lastPaymentDate'] as String? ?? reportDate;
        if (custId == null) continue;

        final local = await DatabaseHelper.instance.readCustomerByCustomerId(
          custId,
        );
        if (local != null) {
          final updated = local.copyWith(
            lastPaymentDate: DateTime.parse(lastPayment),
            status: 'Paid',
          );
          await DatabaseHelper.instance.updateCustomer(updated);
        }
      } catch (_) {
        // ignore malformed entry
        continue;
      }
    }

    return report;
  }

  static Future<List<AgentReport>> readAllImportedReports() async {
    return DatabaseHelper.instance.readAllAgentReports();
  }
}
