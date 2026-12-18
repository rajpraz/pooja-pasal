import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';

/// The usual steps of each planner occasion, in order. A general outline:
/// the page says customs differ and the family's way comes first.
Map<String, List<String>> get pujaGuideSteps => {
      'daily': [
        tr('Bathe, wear clean clothes and tidy the shrine.'),
        tr('Light the diyo and incense.'),
        tr('Offer water, flowers and tika to the deities.'),
        tr('Offer prasad, such as fruit or sweets.'),
        tr('Say your prayer or mantra, do aarati, then share the prasad.'),
      ],
      'satyanarayan': [
        tr('Fast from the morning and set a platform with a red or yellow cloth.'),
        tr('Place the kalash with water, mango leaves and a coconut, and the picture of Satyanarayan.'),
        tr('Begin with Ganesh puja, then the kalash and navagraha puja.'),
        tr('Offer flowers, tika, garland, fruit and panchamrit; light diyo and incense.'),
        tr('Listen to the Satyanarayan katha.'),
        tr('Do aarati and share the prasad with everyone.'),
      ],
      'griha-pravesh': [
        tr('Choose an auspicious day and time with your pandit.'),
        tr('Enter carrying a kalash of water, right foot first.'),
        tr('Do Ganesh puja and Vastu puja, and a havan if your family does.'),
        tr('Light a diyo in every room and boil milk in the new kitchen until it rises.'),
        tr('Offer prasad and feed guests or priests.'),
      ],
      'laxmi': [
        tr('Clean the house and make a rangoli at the entrance.'),
        tr('Draw small footprints from the door to the puja room.'),
        tr("Set Laxmi's picture with coins, a kalash and the family's valuables."),
        tr('Offer flowers, tika, sel roti and sweets; light diyo across the house.'),
        tr('Do aarati in the evening and keep a diyo burning through the night.'),
      ],
      'dashain': [
        tr('Sow jamara on Ghatasthapana and water it every day.'),
        tr('Worship Durga each day with flowers and incense.'),
        tr('On Tika day, mix rice, curd and vermilion for the tika.'),
        tr('Elders give tika and jamara with their blessings.'),
        tr('Share a meal with the family.'),
      ],
      'shivaratri': [
        tr('Fast through the day and bathe early.'),
        tr('Pour water and milk on the Shiva lingam.'),
        tr('Offer bel leaves, dhatura and flowers.'),
        tr('Light diyo and incense and chant Om Namah Shivaya.'),
        tr('Stay up at night with bhajan and break the fast next morning.'),
      ],
      'teej': [
        tr('Eat dar with family the night before.'),
        tr('Fast through the day, as your health allows.'),
        tr('Wear red and visit a Shiva temple.'),
        tr('Offer flowers, fruit and a diyo to Shiva and Parvati.'),
        tr('Sing and dance with other women, and break the fast after the puja.'),
      ],
      'shraddha': [
        tr('Do the shraddha on the tithi, with a pandit if you can.'),
        tr('Bathe, wear clean clothes and prepare the place.'),
        tr('Make pinda from rice, sesame, barley and ghee.'),
        tr('Offer the pinda, sesame water (tarpan) and kush to the ancestors.'),
        tr('Feed a priest or someone in need and give dakshina.'),
      ],
    };

/// Step-by-step guide for one occasion, with the items one tap away.
class PujaGuidePage extends StatefulWidget {
  final String occasionId;
  const PujaGuidePage({super.key, required this.occasionId});

  @override
  State<PujaGuidePage> createState() => _PujaGuidePageState();
}

class _PujaGuidePageState extends State<PujaGuidePage> {
  final _done = <int>{};

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final occasion =
        PujaOccasion.all.where((o) => o.id == widget.occasionId).firstOrNull;
    final steps = pujaGuideSteps[widget.occasionId];
    if (occasion == null || steps == null) {
      return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(tr('This guide is not available.'))));
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('{0}: how to', [occasion.name]))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Text(
                tr('A general outline. Customs differ between families and regions, so follow your family tradition or your pandit.'),
                style: TextStyle(color: colors.text, height: 1.4)),
          ),
          const SizedBox(height: AppSpace.md),
          for (final (i, step) in steps.indexed)
            CheckboxListTile(
              key: ValueKey('guide-step-$i'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _done.contains(i),
              onChanged: (on) =>
                  setState(() => on == true ? _done.add(i) : _done.remove(i)),
              title: Text(tr('Step {0}', [i + 1]),
                  style: TextStyle(
                      fontSize: AppText.small,
                      fontWeight: FontWeight.w700,
                      color: colors.primary)),
              subtitle: Text(step,
                  style: TextStyle(
                      color: colors.text,
                      height: 1.4,
                      decoration: _done.contains(i)
                          ? TextDecoration.lineThrough
                          : null)),
            ),
          const SizedBox(height: AppSpace.lg),
          Text(tr('You will need'),
              style: AppText.heading(16, color: colors.text)),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final item in occasion.items) Chip(label: Text(item.label)),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          FilledButton.icon(
            key: const ValueKey('guide-get-items'),
            onPressed: () => context.push(RouteNames.plannerPath(occasion.id)),
            icon: const Icon(Icons.shopping_basket_outlined),
            label: Text(tr('Get these items')),
          ),
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            key: const ValueKey('guide-book-pandit'),
            onPressed: () => context.push(RouteNames.panditsFor(occasion.id)),
            icon: const Icon(Icons.self_improvement_outlined),
            label: Text(tr('Book a pandit for this')),
          ),
        ],
      ),
    );
  }
}
