import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/theme_mode_provider.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';

String themeModeLabel(ThemeMode mode) => switch (mode) {
      ThemeMode.system => tr('System'),
      ThemeMode.light => tr('Light'),
      ThemeMode.dark => tr('Dark'),
    };

/// Lets anyone pick light, dark, or follow-the-phone.
Future<void> showAppearanceSheet(BuildContext context, WidgetRef ref) {
  final current = ref.read(themeModeProvider);
  final language = ref.read(languageProvider);
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colors = AppColors.of(sheetContext);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Appearance'),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colors.text)),
              const SizedBox(height: 12),
              for (final (mode, icon) in const [
                (ThemeMode.system, Icons.brightness_auto_outlined),
                (ThemeMode.light, Icons.light_mode_outlined),
                (ThemeMode.dark, Icons.dark_mode_outlined),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(themeModeLabel(mode)),
                  subtitle: mode == ThemeMode.system
                      ? Text(tr('Match your phone'))
                      : null,
                  trailing: Icon(
                    mode == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: mode == current ? colors.accent : colors.muted,
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ref.read(themeModeProvider.notifier).set(mode);
                  },
                ),
              const Divider(),
              Text(S.of(sheetContext).languageTitle,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colors.text)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final option in AppLanguage.values)
                    ChoiceChip(
                      key: ValueKey('language-${option.name}'),
                      label: Text(option.nativeName),
                      selected: option == language,
                      onSelected: (_) {
                        Navigator.pop(sheetContext);
                        ref.read(languageProvider.notifier).set(option);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// App-bar button that opens [showAppearanceSheet] (seller and admin
/// screens, which have no profile page).
class AppearanceButton extends ConsumerWidget {
  const AppearanceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: tr('Appearance'),
      icon: Icon(isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
      onPressed: () => showAppearanceSheet(context, ref),
    );
  }
}
