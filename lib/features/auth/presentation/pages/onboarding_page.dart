import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingSlide {
  final IconData icon;
  final String title;
  final String description;

  const _OnboardingSlide(
      {required this.icon, required this.title, required this.description});
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;

  final List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      icon: Icons.temple_hindu,
      title: tr('Authentic Pooja Samagri'),
      description: tr('Wide range of authentic and high quality puja items.'),
    ),
    _OnboardingSlide(
      icon: Icons.local_shipping_outlined,
      title: tr('Fast & Reliable Delivery'),
      description:
          tr('Get your pooja essentials delivered right on time, every time.'),
    ),
    _OnboardingSlide(
      icon: Icons.volunteer_activism_outlined,
      title: tr('Trusted by Devotees'),
      description: tr(
          'Thousands of happy customers trust us for their rituals and festivals.'),
    ),
  ];

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seen_onboarding', true);
    if (!mounted) return;
    context.go(RouteNames.login);
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _finishOnboarding();
    } else {
      _controller.nextPage(
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(languageProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Language first: many shoppers will want Nepali from the very
            // first screen, and shouldn't have to hunt for it in Profile.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
              child: Row(
                children: [
                  for (final option in AppLanguage.values) ...[
                    ChoiceChip(
                      key: ValueKey('onboarding-language-${option.name}'),
                      label: Text(option.nativeName),
                      selected: option == language,
                      onSelected: (_) =>
                          ref.read(languageProvider.notifier).set(option),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: Text(tr('Skip'),
                        style: TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [AppColors.card, AppColors.accentLight],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(slide.icon,
                              size: 90, color: AppColors.primary),
                        ),
                        const SizedBox(height: 32),
                        Text(slide.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary)),
                        const SizedBox(height: 12),
                        Text(slide.description,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 15, color: AppColors.muted)),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 8,
                  width: _index == i ? 22 : 8,
                  decoration: BoxDecoration(
                    color: _index == i ? AppColors.accent : AppColors.border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _next,
                  child: Text(_index == _slides.length - 1
                      ? tr('Get Started')
                      : tr('Next')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
