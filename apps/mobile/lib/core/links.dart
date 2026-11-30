import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'i18n.dart';

/// The address when it is a web page, else null: links typed by other people
/// must not open other kinds of addresses (files, phone, app links).
Uri? webLink(String text) {
  final uri = Uri.tryParse(text.trim());
  return uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty
      ? uri
      : null;
}

/// A WhatsApp message ready to send, as a web address (no app check needed).
Uri whatsAppLink(String message) => Uri.https('wa.me', '/', {'text': message});

/// Opens a web page outside the app; copies the address when that fails.
Future<void> openLink(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: '$uri'));
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        tx(
          'Açılamadı, bağlantı kopyalandı.',
          'Could not open it; the link was copied.',
          'Konnte nicht geöffnet werden; der Link wurde kopiert.',
        ),
      ),
    ),
  );
}
