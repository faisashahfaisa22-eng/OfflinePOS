import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const _email = 'faisalsafi273@gmail.com';
const _phone = '+93773582350';

Future<void> showPosAbout(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      content: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/qamvio.png', width: 66, height: 66),
            const SizedBox(height: 6),
            Text('QAMVIO POS', style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.primary, fontWeight: FontWeight.w800,
            )),
            Text(posText('Version 16.0.6')),
            const SizedBox(height: 20),
            const CircleAvatar(
              radius: 50,
              backgroundImage: AssetImage('assets/shah_faisal_safi.webp'),
            ),
            const SizedBox(height: 12),
            Text(posText('Owner of the application is'), textAlign: TextAlign.center),
            Text(posText('Shah Faisal Safi'), textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(posText('Founder & Developer'), textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall),
            const Divider(height: 28),
            _contact(context, Icons.mail_outline, posText('Email'), _email,
                Uri(scheme: 'mailto', path: _email)),
            _contact(context, Icons.chat_outlined, posText('WhatsApp'), _phone,
                Uri.https('wa.me', '/${_phone.substring(1)}')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).closeButtonLabel),
        ),
      ],
    );
  },
);

Widget _contact(BuildContext context, IconData icon, String label,
    String value, Uri uri) {
  return TextButton.icon(
    icon: Icon(icon),
    label: Text('$label\n$value', textAlign: TextAlign.center),
    onPressed: () async {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } on Exception {
        // A device may have no mail client or browser installed.
      }
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(posText('Copy @0', [label])),
          content: SelectableText(value, textDirection: TextDirection.ltr),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (dialog.mounted) Navigator.pop(dialog);
              },
              child: Text(posText('Copy')),
            ),
          ],
        ),
      );
    },
  );
}
