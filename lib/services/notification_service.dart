import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';
import 'package:url_launcher/url_launcher.dart';
import '../db/database_helper.dart';
import '../models/customer.dart';
import '../models/user.dart';

class NotificationService {
  static final Telephony _telephony = Telephony.instance;
  static const String _defaultAdminPhone = '03102353756';

  static Future<bool> requestSmsPermission() async {
    try {
      final status = await Permission.sms.status;
      if (status.isGranted) {
        return true;
      }

      final result = await Permission.sms.request();
      if (result.isGranted) {
        return true;
      }

      if (result.isPermanentlyDenied) {
        debugPrint(
          'SMS permission permanently denied. Open app settings to enable it.',
        );
      } else {
        debugPrint('SMS permission denied: $result');
      }
      return false;
    } catch (e) {
      debugPrint('SMS permission request failed: $e');
      return false;
    }
  }

  static Future<User?> _getAdminUser() async {
    final data = await DatabaseHelper.instance.readUserByRole('admin');
    return data != null ? User.fromMap(data) : null;
  }

  static Future<String> _getAdminPhone() async {
    final admin = await _getAdminUser();
    final phone = admin?.phone ?? '';
    if (_isInvalidPhone(phone)) {
      return _defaultAdminPhone;
    }
    return _normalizePhone(phone);
  }

  static bool _isInvalidPhone(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return cleaned.isEmpty ||
        cleaned == '0000000000' ||
        cleaned == '1111111111';
  }

  static String _normalizePhone(String phone) {
    return phone.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static String _customerPaymentMessage(
    Customer customer,
    String packageName,
    double amountPaid,
    String agentName,
    String adminPhone,
  ) {
    final remaining = customer.remainingBalance > 0
        ? customer.remainingBalance
        : 0.0;
    final dueMessage = remaining > 0
        ? ' Remaining due: PKR ${remaining.toStringAsFixed(0)}.'
        : '';
    return 'Payment received! ${customer.name}, PKR ${amountPaid.toStringAsFixed(0)} for INTERNET SERVICE recorded. Expiry: ${customer.expiryDate.day}/${customer.expiryDate.month}/${customer.expiryDate.year}.$dueMessage Admin: $adminPhone. Thank you!';
  }

  static String _adminPaymentMessage(
    Customer customer,
    String packageName,
    double amountPaid,
    String agentName,
  ) {
    final remaining = customer.remainingBalance > 0
        ? customer.remainingBalance
        : 0.0;
    final dueMessage = remaining > 0
        ? ' Remaining due: PKR ${remaining.toStringAsFixed(0)}.'
        : '';
    return 'Payment: ${customer.name} (${customer.customerId}) PKR ${amountPaid.toStringAsFixed(0)} for $packageName. Expiry: ${customer.expiryDate.day}/${customer.expiryDate.month}.$dueMessage Agent: $agentName';
  }

  static Future<void> sendPaymentSmsNotifications(
    Customer customer,
    String packageName,
    double amountPaid,
    String agentName,
  ) async {
    final hasSmsPermission = await requestSmsPermission();
    final adminPhone = await _getAdminPhone();
    final customerMessage = _customerPaymentMessage(
      customer,
      packageName,
      amountPaid,
      agentName,
      adminPhone,
    );
    final adminMessage = _adminPaymentMessage(
      customer,
      packageName,
      amountPaid,
      agentName,
    );

    if (hasSmsPermission) {
      try {
        await _telephony.sendSms(to: customer.phone, message: customerMessage);
        debugPrint('✅ Customer SMS sent to ${customer.phone}');
      } catch (e) {
        debugPrint('❌ Failed to send customer SMS to ${customer.phone}: $e');
        await _launchSmsComposer(customer.phone, customerMessage);
      }

      if (adminPhone.isNotEmpty && adminPhone != customer.phone) {
        try {
          await _telephony.sendSms(to: adminPhone, message: adminMessage);
          debugPrint('✅ Admin SMS sent to $adminPhone');
        } catch (e) {
          debugPrint('❌ Failed to send admin SMS to $adminPhone: $e');
          await _launchSmsComposer(adminPhone, adminMessage);
          debugPrint('Admin SMS fallback opened composer for $adminPhone');
        }
      }
    } else {
      debugPrint('SMS permission not granted; opening composer fallback');
      await _launchSmsComposer(customer.phone, customerMessage);
      if (adminPhone.isNotEmpty && adminPhone != customer.phone) {
        await _launchSmsComposer(adminPhone, adminMessage);
      }
    }
  }

  static Future<void> sendPaymentWhatsappNotifications(
    Customer customer,
    String packageName,
    double amountPaid,
    String agentName,
  ) async {
    final adminPhone = await _getAdminPhone();
    final customerMessage = _customerPaymentMessage(
      customer,
      packageName,
      amountPaid,
      agentName,
      adminPhone,
    );
    final adminMessage = _adminPaymentMessage(
      customer,
      packageName,
      amountPaid,
      agentName,
    );

    await _launchWhatsapp(customer.phone, customerMessage);
    if (adminPhone.isNotEmpty && adminPhone != customer.phone) {
      await _launchWhatsapp(adminPhone, adminMessage);
    }
  }

  static Future<void> _launchWhatsapp(String phone, String message) async {
    final whatsappPhone = _formatWhatsappNumber(phone);
    if (whatsappPhone.isEmpty) return;

    final whatsappUri = Uri(
      scheme: 'whatsapp',
      host: 'send',
      queryParameters: {'phone': whatsappPhone, 'text': message},
    );
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      return;
    }

    final apiUri = Uri(
      scheme: 'https',
      host: 'api.whatsapp.com',
      path: '/send',
      queryParameters: {'phone': whatsappPhone, 'text': message},
    );
    if (await canLaunchUrl(apiUri)) {
      await launchUrl(apiUri, mode: LaunchMode.externalApplication);
      return;
    }

    final webUri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: '/$whatsappPhone',
      queryParameters: {'text': message},
    );
    if (await canLaunchUrl(webUri)) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
      return;
    }

    debugPrint('Unable to launch WhatsApp for $whatsappPhone');
  }

  static Future<void> _launchSmsComposer(String phone, String message) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;

    final uris = [
      Uri(scheme: 'smsto', path: cleaned, queryParameters: {'body': message}),
      Uri(scheme: 'sms', path: cleaned, queryParameters: {'body': message}),
    ];

    for (final uri in uris) {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    debugPrint('Unable to launch SMS composer for $cleaned');
  }

  static String _formatWhatsappNumber(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return '';

    if (cleaned.startsWith('0')) {
      // Convert local Pakistani mobile number to international format.
      cleaned = '92${cleaned.substring(1)}';
    } else if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1);
    }

    return cleaned;
  }
}
