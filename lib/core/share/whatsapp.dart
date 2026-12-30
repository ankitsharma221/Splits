import 'package:url_launcher/url_launcher.dart';

/// The number WhatsApp expects: digits only, with India's 91 in front.
/// Returns null when [phone] is too short to be a mobile number.
String? whatsappNumber(String? phone) {
  final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.length < 10) return null;
  // Ten digits is a bare Indian number, even one that starts with 91.
  if (digits.length == 10) return '91$digits';
  if (digits.length == 11 && digits.startsWith('0')) {
    return '91${digits.substring(1)}';
  }
  return digits;
}

/// Opens a chat with [message] ready to send. The user presses send.
Future<bool> openWhatsApp(String number, String message) => launchUrl(
      Uri.parse('https://wa.me/$number?text=${Uri.encodeComponent(message)}'),
      mode: LaunchMode.externalApplication,
    );
