import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// First run: three photo slides, then sign up (or log in).
///
/// The photo fills the top of the screen edge to edge and drifts a little as
/// it is swiped (parallax); the words below change with a short fade. The
/// language can be switched right on the photo, before reading anything.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingSlide {
  final String image;
  final String title;
  final String description;

  const _OnboardingSlide(
      {required this.image, required this.title, required this.description});
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;

  List<_OnboardingSlide> get _slides => [
        _OnboardingSlide(
          image: 'assests/onboarding/puja.jpg',
          title: tr('Authentic Pooja Samagri'),
          description:
              tr('Wide range of authentic and high quality puja items.'),
        ),
        _OnboardingSlide(
          image: 'assests/onboarding/delivery.jpg',
          title: tr('Fast & Reliable Delivery'),
          description: tr(
              'Get your pooja essentials delivered right on time, every time.'),
        ),
        _OnboardingSlide(
          image: 'assests/onboarding/devotees.jpg',
          title: tr('Trusted by Devotees'),
          description: tr(
              'Thousands of happy customers trust us for their rituals and festivals.'),
        ),
      ];

  bool get _isLast => _index == 2;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Remembers onboarding was seen, then opens sign-up (a new user) or
  /// login ([login] true: Skip, "I already have an account").
  Future<void> _finish({bool login = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seen_onboarding', true);
    if (!mounted) return;
    context.go(login ? RouteNames.login : RouteNames.signup);
  }

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watched so the slides' words follow a language change at once.
    final language = ref.watch(languageProvider);
    final slides = _slides;
    final slide = slides[_index];
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // ---- Photo, edge to edge, with the language and Skip on it.
          Expanded(
            flex: 11,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.xxl)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    controller: _controller,
                    itemCount: slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => _ParallaxPhoto(
                        controller: _controller,
                        index: i,
                        image: slides[i].image),
                  ),
                  // A soft shade at the top so the controls read on any photo.
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment(0, -0.35),
                          colors: [Color(0x8C000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, AppSpace.sm, AppSpace.sm, 0),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Row(
                          children: [
                            // Shrinks (never overflows) beside Skip on a
                            // narrow phone.
                            Expanded(
                              // FittedBox, not Align: it sizes to the pills,
                              // so the row stays at the top of the photo.
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  children: [
                                    for (final option
                                        in AppLanguage.values) ...[
                                      _LanguagePill(
                                        key: ValueKey(
                                            'onboarding-language-${option.name}'),
                                        label: option.nativeName,
                                        selected: option == language,
                                        onTap: () => ref
                                            .read(languageProvider.notifier)
                                            .set(option),
                                      ),
                                      const SizedBox(width: AppSpace.sm),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: _isLast ? 0 : 1,
                              child: IgnorePointer(
                                ignoring: _isLast,
                                child: TextButton(
                                  onPressed: () => _finish(login: true),
                                  style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(56, 44)),
                                  child: Text(tr('Skip')),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---- Words, progress and the button.
          Expanded(
            flex: 9,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.xxl, AppSpace.xxl, AppSpace.xxl, AppSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Progress(count: slides.length, index: _index),
                    const SizedBox(height: AppSpace.xl),
                    // Scrolls only when a small phone can't fit the words.
                    Expanded(
                      child: SingleChildScrollView(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 280),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                      begin: const Offset(0, 0.06),
                                      end: Offset.zero)
                                  .animate(a),
                              child: child,
                            ),
                          ),
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.topLeft,
                            children: [
                              ...previous,
                              if (current != null) current,
                            ],
                          ),
                          child: Column(
                            key: ValueKey('slide-$_index-${language.name}'),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(slide.title,
                                  style: TextStyle(
                                      fontFamily: AppText.headingFamily,
                                      fontFamilyFallback:
                                          AppText.headingFallback,
                                      fontSize: AppText.display,
                                      height: 1.18,
                                      letterSpacing: -0.4,
                                      fontWeight: FontWeight.w700,
                                      color: colors.text)),
                              const SizedBox(height: AppSpace.md),
                              Text(slide.description,
                                  style: TextStyle(
                                      fontSize: AppText.subtitle,
                                      height: 1.45,
                                      color: colors.muted)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        key: const ValueKey('onboarding-next'),
                        onPressed: _next,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_isLast ? tr('Get Started') : tr('Next')),
                            const SizedBox(width: AppSpace.sm),
                            const Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                      ),
                    ),
                    // Always takes its room, so the button never jumps; only
                    // offered on the last slide.
                    SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _isLast ? 1 : 0,
                        child: IgnorePointer(
                          ignoring: !_isLast,
                          child: TextButton(
                            key: const ValueKey('onboarding-login'),
                            onPressed: () => _finish(login: true),
                            child: Text(tr('I already have an account')),
                          ),
                        ),
                      ),
                    ),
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

/// A slide's photo, drifting slower than the swipe so it feels deep.
class _ParallaxPhoto extends StatelessWidget {
  final PageController controller;
  final int index;
  final String image;

  const _ParallaxPhoto(
      {required this.controller, required this.index, required this.image});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page = controller.hasClients && controller.position.haveDimensions
            ? controller.page ?? 0
            : 0.0;
        final offset = (index - page).clamp(-1.0, 1.0);
        return ExcludeSemantics(
          child: Image.asset(
            image,
            fit: BoxFit.cover,
            alignment: Alignment(offset * 0.6, 0),
          ),
        );
      },
    );
  }
}

/// Where you are in the slides: the current one is a longer accent bar.
class _Progress extends StatelessWidget {
  final int count;
  final int index;

  const _Progress({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: tr('Step {0} of {1}', [index + 1, count]),
      child: Row(
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.only(right: AppSpace.sm),
              height: 6,
              width: i == index ? 28 : 6,
              decoration: BoxDecoration(
                color: i <= index ? colors.accentStrong : colors.border,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
            ),
        ],
      ),
    );
  }
}

/// A language choice on the photo: white when chosen, outlined otherwise.
/// Drawn by hand, not a ChoiceChip: the chip theme's fill made the unchosen
/// one pale with white text on it, so it couldn't be read.
class _LanguagePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LanguagePill(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        // Unchosen: a light dark tint, so the white label reads on a bright
        // photo too.
        color: selected ? Colors.white : const Color(0x33000000),
        shape: StadiumBorder(
            side: BorderSide(
                color: selected ? Colors.white : Colors.white70, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Center(
                widthFactor: 1,
                child: Text(label,
                    style: TextStyle(
                        fontSize: AppText.body,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? const Color(0xFF5C1414) : Colors.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
