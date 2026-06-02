import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';
import '../db/database_helper.dart';
import '../models/customer.dart';
import 'dart:developer' as developer;

class SmsService {
  static final Telephony telephony = Telephony.instance;
  static const String _adminPhone = '03102353756';

  /// Request permission to send SMS
  static Future<bool> requestPermission() async {
    try {
      final status = await Permission.sms.status;
      if (status.isGranted) {
        developer.log('SMS permission already granted', name: 'SmsService');
        return true;
      }

      final result = await Permission.sms.request();
      if (result.isGranted) {
        developer.log('SMS permission granted', name: 'SmsService');
        return true;
      }

      if (result.isPermanentlyDenied) {
        developer.log(
          'SMS permission permanently denied. Open app settings to enable it.',
          name: 'SmsService',
        );
      } else {
        developer.log('SMS permission denied: $result', name: 'SmsService');
      }
      return false;
    } catch (e) {
      developer.log(
        'Failed to request SMS permissions: $e',
        name: 'SmsService',
      );
      return false;
    }
  }

  /// Send reminder SMS for customers expiring in 1 day
  static Future<void> sendReminders() async {
    try {
      final permissionGranted = await requestPermission();
      if (!permissionGranted) {
        developer.log(
          'SMS permission not granted; skipping reminder send.',
          name: 'SmsService',
        );
        return;
      }

      final db = await DatabaseHelper.instance.database;
      final List<Map<String, dynamic>> result = await db.query('customers');

      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      int sentCount = 0;

      for (var map in result) {
        final customer = Customer.fromMap(map);
        final dueDate = customer.collectionDate;
        final amountDue = customer.remainingBalance > 0
            ? customer.remainingBalance
            : customer.monthlyRate;

        final isDueToday =
            dueDate.year == now.year &&
            dueDate.month == now.month &&
            dueDate.day == now.day;
        final isDueTomorrow =
            dueDate.year == tomorrow.year &&
            dueDate.month == tomorrow.month &&
            dueDate.day == tomorrow.day;

        if ((isDueToday || isDueTomorrow) && customer.dynamicStatus != 'Paid') {
          final dueLabel = isDueToday ? 'today' : 'tomorrow';
          final message =
              'Dear ${customer.name}, your INTERNET SERVICE payment is due $dueLabel (${dueDate.day}/${dueDate.month}). Amount due: PKR ${amountDue.toStringAsFixed(0)}. Please pay on time. EasyPaisa: 03153596832 (Rukh Ali). Admin: $_adminPhone';

          try {
            await telephony.sendSms(to: customer.phone, message: message);
            developer.log(
              '✅ Reminder sent to ${customer.phone}',
              name: 'SmsService',
            );
            sentCount++;
          } catch (e) {
            developer.log(
              '❌ Failed to send reminder to ${customer.phone}: $e',
              name: 'SmsService',
            );
          }
        }
      }
      developer.log(
        'Reminder cycle: $sentCount reminders sent',
        name: 'SmsService',
      );
    } catch (e) {
      developer.log('sendReminders error: $e', name: 'SmsService');
    }
  }
}
