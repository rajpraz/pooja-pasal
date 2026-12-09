import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';

/// Space to leave under the last row of a list that has a floating action
/// button, so the button never covers that row's controls.
const double fabClearance = 96;

/// The colour an order status is shown in, everywhere in the admin.
Color orderStatusColor(String status) {
  switch (status) {
    case 'confirmed':
      return AppColors.khaltiPurple;
    case 'processing':
      return AppColors.festivalSlate;
    case 'shipped':
      return AppColors.fonepayBlue;
    case 'delivered':
      return AppColors.success;
    case 'cancelled':
    case 'returned':
    case 'refunded':
      return AppColors.error;
    default:
      return AppColors.accent;
  }
}

/// A small rounded label: status, role, "Live"/"Hidden".
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusPill(
      {super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 10.5,
                  letterSpacing: 0.3)),
        ],
      ),
    );
  }
}

/// A circle with the first letter of [name] on a colour picked from the
/// name, so rows of people or things are told apart at a glance.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double size;
  final String? imageUrl;

  const InitialAvatar(
      {super.key, required this.name, this.size = 42, this.imageUrl});

  static List<Color> get _palette => [
        AppColors.accent,
        AppColors.primary,
        AppColors.khaltiPurple,
        AppColors.fonepayBlue,
        AppColors.success,
        AppColors.festivalRose,
        AppColors.festivalSlate,
      ];

  static Color colorFor(String name) {
    final key = name.trim().toLowerCase();
    var hash = 0;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _palette[hash % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(name);
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed.characters.first;
    final url = imageUrl ?? '';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        image: url.isEmpty
            ? null
            : DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
      ),
      child: url.isEmpty
          ? Text(letter.toUpperCase(),
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.42))
          : null,
    );
  }
}

/// A bold section title with an optional trailing action ("See all").
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader(
      {super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text)),
          ),
          if (actionLabel != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(actionLabel!,
                    style: TextStyle(
                        color: AppColors.accentStrong,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            ),
        ],
      ),
    );
  }
}

/// The admin's card: surface colour, soft border, ink ripple on tap.
class AdminCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  const AdminCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: AppColors.border),
    );
    return Padding(
      padding: margin,
      child: Material(
        color: AppColors.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// The search box at the top of an admin list.
class AdminSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const AdminSearchField(
      {super.key, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search),
          isDense: true,
        ),
      ),
    );
  }
}

/// A horizontally scrolling row of filter chips with counts. The list
/// fades out at the right edge so it reads as scrollable.
class AdminFilterChips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final int Function(T) count;
  final ValueChanged<T> onSelected;

  const AdminFilterChips({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.count,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.9, 1],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 6, 32, 6),
          scrollDirection: Axis.horizontal,
          itemCount: values.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final value = values[index];
            final isSelected = value == selected;
            final n = count(value);
            return ChoiceChip(
              showCheckmark: false,
              label: Text(n > 0 || isSelected
                  ? '${label(value)}  ${_digits(n)}'
                  : label(value)),
              selected: isSelected,
              onSelected: (_) => onSelected(value),
              selectedColor: AppColors.accent,
              backgroundColor: AppColors.surface,
              side: BorderSide(
                  color: isSelected ? AppColors.accent : AppColors.border),
              labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.text,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 12.5),
            );
          },
        ),
      ),
    );
  }

  static String _digits(int n) => formatCount(n);
}
