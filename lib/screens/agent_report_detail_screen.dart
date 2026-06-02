import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/agent_report.dart';

class AgentReportDetailScreen extends StatelessWidget {
  final AgentReport report;
  const AgentReportDetailScreen({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final parsed = <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(report.payload) as List<dynamic>;
      for (final item in decoded) {
        if (item is Map) parsed.add(Map<String, dynamic>.from(item));
      }
    } catch (_) {
      // ignore parse errors
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${report.agentName} — ${report.reportDate}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              Share.share(
                report.payload,
                subject: 'Agent report: ${report.agentName}',
              );
            },
            tooltip: 'Share JSON',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.fileName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Report date: ${report.reportDate}'),
                  const SizedBox(height: 4),
                  Text('Records: ${report.totalRecords}'),
                  const SizedBox(height: 4),
                  Text(
                    'Imported at: ${DateFormat('MMM d, yyyy hh:mm a').format(DateTime.parse(report.createdAt))}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Customers', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...parsed.map((c) {
            final name =
                c['name']?.toString() ??
                c['customerId']?.toString() ??
                'Unknown';
            final id = c['customerId']?.toString() ?? '';
            final rate = c['monthlyRate'] != null
                ? c['monthlyRate'].toString()
                : '';
            final last = c['lastPaymentDate']?.toString() ?? '';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(name),
                subtitle: Text('$id · Last: ${last.isEmpty ? 'N/A' : last}'),
                trailing: rate.isNotEmpty ? Text(rate) : null,
              ),
            );
          }),
          if (parsed.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: Text('No customer data available in this report.'),
              ),
            ),
        ],
      ),
    );
  }
}
