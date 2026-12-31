import 'package:material_ui/material_ui.dart';
import 'app_strings.dart';
import 'language_controller.dart';

class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final controller = LanguageController.instance;
    return PopupMenuButton<AppLanguage>(
      tooltip: controller.strings.t('language'),
      initialValue: controller.language,
      onSelected: controller.setLanguage,
      itemBuilder: (_) => const [
        PopupMenuItem(value: AppLanguage.pashto, child: Text('پښتو')),
        PopupMenuItem(value: AppLanguage.english, child: Text('English')),
        PopupMenuItem(value: AppLanguage.dari, child: Text('دری')),
        PopupMenuItem(value: AppLanguage.urdu, child: Text('اردو')),
      ],
      child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.language_rounded),
            if (!compact) ...[
              const SizedBox(width: 6),
              const Text('پښتو / English')
            ],
          ])),
    );
  }
}
