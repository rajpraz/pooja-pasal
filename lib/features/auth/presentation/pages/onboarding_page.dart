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
  final String image;
  final String title;
  final String description;
  final List<IconData> extras;
  final List<Color> colors;

  const _OnboardingSlide(
      {required this.image,
      required this.title,
      required this.description,
      required this.extras,
      required this.colors});
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;

  final List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      image: 'assests/onboarding/puja.jpg',
      title: tr('Authentic Pooja Samagri'),
      description: tr('Wide range of authentic and high quality puja items.'),
      extras: const [Icons.local_florist, Icons.local_fire_department],
      colors: const [Color(0xFF9A2A2A), Color(0xFF5C1414)],
    ),
    _OnboardingSlide(
      image: 'assests/onboarding/delivery.jpg',
      title: tr('Fast & Reliable Delivery'),
      description:
          tr('Get your pooja essentials delivered right on time, every time.'),
      extras: const [Icons.schedule, Icons.inventory_2_outlined],
      colors: const [Color(0xFFB5541A), Color(0xFF7A2E0E)],
    ),
    _OnboardingSlide(
      image: 'assests/onboarding/devotees.jpg',
      title: tr('Trusted by Devotees'),
      description: tr(
          'Thousands of happy customers trust us for their rituals and festivals.'),
      extras: const [Icons.star_rounded, Icons.favorite],
      colors: const [Color(0xFF6B2A5A), Color(0xFF3A1230)],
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
    final slide = _slides[_index];
    const gold = Color(0xFFE0A030);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Top: colour changes with each slide, language + skip on it.
          Expanded(
            flex: 11,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: slide.colors,
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Wrap(spacing: 8, children: [
                              for (final option in AppLanguage.values)
                                ChoiceChip(
                                  key: ValueKey(
                                      'onboarding-language-${option.name}'),
                                  label: Text(option.nativeName),
                                  selected: option == language,
                                  showCheckmark: false,
                                  backgroundColor: Colors.transparent,
                                  selectedColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                  labelStyle: TextStyle(
                                      color: option == language
                                          ? const Color(0xFF5C1414)
                                          : Colors.white),
                                  onSelected: (_) => ref
                                      .read(languageProvider.notifier)
                                      .set(option),
                                ),
                            ]),
                          ),
                          TextButton(
                            onPressed: _finishOnboarding,
                            child: Text(tr('Skip'),
                                style: const TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: _slides.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) =>
                            Center(child: _Hero(slide: _slides[i])),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom: white sheet with the words and the button.
          Expanded(
            flex: 9,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 0),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(slide.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 26,
                                  height: 1.2,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary)),
                          const SizedBox(height: 12),
                          Text(slide.description,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 16,
                                  height: 1.4,
                                  color: AppColors.muted)),
                        ],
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
                          width: _index == i ? 26 : 8,
                          decoration: BoxDecoration(
                            color: _index == i ? gold : AppColors.border,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _next,
                        child: Text(_index == _slides.length - 1
                            ? tr('Get Started')
                            : tr('Next')),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The picture for a slide: a temple-style arch holding the main icon, with
/// two smaller ones floating beside it and a gold glow behind.
class _Hero extends StatelessWidget {
  final _OnboardingSlide slide;
  const _Hero({required this.slide});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE0A030);
    return ExcludeSemantics(
      child: SizedBox(
        width: 290,
        height: 290,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 270,
              height: 270,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  gold.withValues(alpha: 0.35),
                  gold.withValues(alpha: 0),
                ]),
              ),
            ),
            // The photo, in the arch of the logo's doorway.
            Container(
              width: 190,
              height: 250,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6E8),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(95)),
                border: Border.all(color: gold, width: 3),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 24,
                      offset: Offset(0, 10)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(slide.image, fit: BoxFit.cover),
            ),
            Positioned(left: 0, top: 50, child: _Bubble(slide.extras[0])),
            Positioned(right: 0, bottom: 40, child: _Bubble(slide.extras[1])),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final IconData icon;
  const _Bubble(this.icon);

  @override
  Widget build(BuildContext context) => Container(
        width: 58,
        height: 58,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFE0A030),
          boxShadow: [
            BoxShadow(
                color: Color(0x44000000), blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
        child: Icon(icon, size: 28, color: const Color(0xFF3F0D0D)),
      );
}
