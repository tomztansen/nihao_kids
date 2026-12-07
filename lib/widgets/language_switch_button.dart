import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import '../theme/app_theme.dart';

class LanguageSwitchButton extends StatelessWidget {
  final bool compact;

  const LanguageSwitchButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService();

    return ValueListenableBuilder<AppLanguage>(
      valueListenable: loc.languageNotifier,
      builder: (context, lang, _) {
        final english = lang == AppLanguage.en;
        return Tooltip(
          message: english ? 'Switch to Indonesian' : 'Ganti ke bahasa Inggris',
          child: TextButton(
            onPressed: loc.toggleLanguage,
            onLongPress: () async {
              await loc.resetToAutoDetect();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
                loc.isEnglish ? 'Following device language' : 'Mengikuti bahasa perangkat',
              )));
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.pandaBlack,
              minimumSize: Size(compact ? 44 : 52, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(english ? 'EN' : 'ID'),
          ),
        );
      },
    );
  }
}
