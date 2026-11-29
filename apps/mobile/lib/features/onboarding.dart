import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/onboarding.dart';
import '../core/theme.dart';
import '../core/theme_mode.dart';
import '../core/i18n.dart';
import 'onboarding_art.dart';

class _Intro {
  _Intro(this.colors, this.title, this.body);
  final List<Color> colors;
  final String title;
  final String body;
}

List<_Intro> get _intros => [
  _Intro(
    [Color(0xFF5B72EE), Color(0xFF2F42B5)],
    tx(
      'Paranın nereye gittiğini gör',
      'See where your money goes',
      'Sieh, wohin dein Geld geht',
    ),
    tx(
      'Gelir ve giderlerini birkaç dokunuşla kaydet. Fişini tara, tutarı biz dolduralım.',
      'Record income and expenses in a few taps. Scan a receipt and we fill in the amount.',
      'Erfasse Einnahmen und Ausgaben mit wenigen Tipps. Scanne den Beleg, wir tragen den Betrag ein.',
    ),
  ),
  _Intro(
    [Color(0xFF2FA585), Color(0xFF14604C)],
    tx(
      'Planla, biriktir, ulaş',
      'Plan, save, get there',
      'Planen, sparen, erreichen',
    ),
    tx(
      'Harcamalarına aylık sınır koy, hayalindeki şey için ne kadar yol aldığını adım adım izle.',
      'Set monthly limits for your spending and follow your progress towards what you dream of.',
      'Setze monatliche Grenzen und verfolge Schritt für Schritt, wie nah du deinem Wunsch bist.',
    ),
  ),
  _Intro(
    [Color(0xFFE88662), Color(0xFFB4453F)],
    tx(
      'Ailenle aynı sayfada',
      'On the same page as your family',
      'Gemeinsam mit der Familie',
    ),
    tx(
      'Alışveriş listesini birlikte tutun. Dileklerinizi ve hedeflerinizi istediğiniz kadar paylaşın.',
      'Keep one shopping list together. Share wishes and goals, as much as you like.',
      'Führt eine gemeinsame Einkaufsliste. Teilt Wünsche und Ziele, so viel ihr möchtet.',
    ),
  ),
  _Intro(
    [Color(0xFF8E7BEA), Color(0xFF4F3CB0)],
    tx(
      'Bilgilerin sana özel',
      'Your information stays private',
      'Deine Daten bleiben privat',
    ),
    tx(
      'Banka hesabını bağlamanı ya da kart bilgisi girmeni istemeyiz. Kayıtlarını yalnızca sen ve paylaştığın kişiler görür.',
      'We never ask for your bank login or card details. Only you and the people you share with see your records.',
      'Wir fragen nie nach Bankzugang oder Kartendaten. Nur du und die Menschen, mit denen du teilst, sehen deine Einträge.',
    ),
  ),
];

/// Welcome pages shown once before the first sign-in, ending with
/// language, currency and appearance.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  String _language = I18n.language.value;
  String _currency = 'TRY';

  int get _last => _intros.length;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() => _pages.nextPage(
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOut,
  );

  Future<void> _finish() async {
    await Onboarding.finish(language: _language, currency: _currency);
    if (mounted) context.go('/sign-in');
  }

  @override
  Widget build(BuildContext context) {
    final onPrefs = _page == _last;
    final still = MediaQuery.disableAnimationsOf(context);
    final overlay = onPrefs
        ? Theme.of(context).appBarTheme.systemOverlayStyle!
        : Theme.of(context).appBarTheme.systemOverlayStyle!.copyWith(
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [
                      for (final (index, intro) in _intros.indexed)
                        AnimatedBuilder(
                          animation: _pages,
                          builder: (context, _) => _introPage(
                            context,
                            intro,
                            index,
                            still || !_pages.position.haveDimensions
                                ? 0
                                : (index - _pages.page!)
                                      .clamp(-1, 1)
                                      .toDouble(),
                          ),
                        ),
                      _prefsPage(context),
                    ],
                  ),
                ),
                _bottomBar(context, onPrefs),
              ],
            ),
            if (!onPrefs)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 12, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'BudgetBuddy',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _pages.animateToPage(
                          _last,
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOut,
                        ),
                        child: Text(t('Atla')),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _introPage(
    BuildContext context,
    _Intro intro,
    int index,
    double shift,
  ) => Column(
    children: [
      Expanded(
        flex: 14,
        child: SizedBox(
          width: double.infinity,
          child: IntroArt(index: index, colors: intro.colors, shift: shift),
        ),
      ),
      Expanded(
        flex: 8,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 30, 28, 8),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  intro.title,
                  style: TextStyle(
                    fontSize: 29,
                    height: 1.15,
                    letterSpacing: -.5,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  intro.body,
                  style: TextStyle(
                    fontSize: 16.5,
                    height: 1.5,
                    color: context.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  /// Progress on the left, the main button on the right.
  Widget _bottomBar(BuildContext context, bool onPrefs) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 24, 20),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Semantics(
              label: '${_page + 1} / ${_last + 1}',
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    for (var i = 0; i <= _last; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _page ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? context.accent : context.line,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 56),
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  shape: const StadiumBorder(),
                ),
                onPressed: onPrefs ? _finish : _next,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      Text(onPrefs ? t('Başla') : t('İleri')),
                      Icon(
                        onPrefs
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 21,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _prefsPage(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 8),
      children: [
        Text(
          tx('Son bir adım', 'One last step', 'Ein letzter Schritt'),
          style: TextStyle(
            fontSize: 29,
            height: 1.15,
            letterSpacing: -.5,
            fontWeight: FontWeight.w800,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tx(
            'Dilini, para birimini ve görünümü seç. Hepsini sonra Ayarlar bölümünden değiştirebilirsin.',
            'Choose your language, currency and appearance. You can change them later in Settings.',
            'Wähle Sprache, Währung und Darstellung. Du kannst alles später in den Einstellungen ändern.',
          ),
          style: TextStyle(color: context.muted, fontSize: 16),
        ),
        const SizedBox(height: 24),
        _pref(context, Icons.language_rounded, t('Dil'), [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final entry in Onboarding.languages.entries)
                ButtonSegment(value: entry.key, label: Text(entry.value)),
            ],
            selected: {_language},
            onSelectionChanged: (value) {
              setState(() => _language = value.first);
              I18n.set(value.first);
            },
          ),
          Text(
            tx(
              'Web sitesi ve e-postalar da bu dilde olur.',
              'The website and e-mails use this language too.',
              'Auch Website und E-Mails nutzen diese Sprache.',
            ),
            style: TextStyle(color: context.muted, fontSize: 12.5),
          ),
        ]),
        _pref(context, Icons.payments_outlined, t('Para birimi'), [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final currency in Onboarding.currencies)
                ChoiceChip(
                  label: Text(currency),
                  selected: _currency == currency,
                  onSelected: (_) => setState(() => _currency = currency),
                ),
            ],
          ),
        ]),
        _pref(context, Icons.contrast_rounded, t('Görünüm'), [
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(t('Sistem'))),
              ButtonSegment(value: ThemeMode.light, label: Text(t('Açık'))),
              ButtonSegment(value: ThemeMode.dark, label: Text(t('Koyu'))),
            ],
            selected: {ref.watch(themeModeProvider)},
            onSelectionChanged: (value) =>
                ref.read(themeModeProvider.notifier).set(value.first),
          ),
        ]),
      ],
    ),
  );

  Widget _pref(
    BuildContext context,
    IconData icon,
    String title,
    List<Widget> children,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 10,
              children: [
                Icon(icon, color: context.accent, size: 22),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                  ),
                ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}
