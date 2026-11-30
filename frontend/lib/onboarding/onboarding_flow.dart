import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app_state.dart';
import '../state/models.dart';
import '../theme/colors.dart';
import '../theme/palette.dart';
import '../utils/money.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/lager_mark.dart';
import '../widgets/option_card.dart';
import '../widgets/progress_track.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/stat_tile.dart';
import 'confetti.dart';

enum _Step {
  welcome,
  intro,
  business,
  role,
  workspace,
  currency,
  accent,
  finale,
}

class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key});

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow> {
  _Step _step = _Step.welcome;
  bool _forward = true;
  bool _otherCurrency = false;
  late final TextEditingController _nameController;
  late final TextEditingController _currencyController;
  late final List<Currency> _suggested = Currency.suggested();

  @override
  void initState() {
    super.initState();
    final draft = ref.read(appStateProvider).draft;
    _nameController = TextEditingController(text: draft.workspaceName);
    final currency = draft.currency;
    _otherCurrency =
        currency != null && !_suggested.any((c) => c.code == currency);
    _currencyController = TextEditingController(
      text: _otherCurrency ? currency : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  AppController get _app => ref.read(appStateProvider.notifier);

  OnboardingDraft get _draft => ref.read(appStateProvider).draft;

  void _update({
    BusinessType? businessType,
    Role? role,
    String? workspaceName,
    String? currency,
  }) {
    final draft = _draft;
    _app.updateDraft(
      OnboardingDraft(
        businessType: businessType ?? draft.businessType,
        role: role ?? draft.role,
        workspaceName: workspaceName ?? draft.workspaceName,
        currency: currency ?? draft.currency,
      ),
    );
  }

  double get _progress {
    const first = 1;
    final last = _Step.finale.index - 1;
    return ((_step.index - first) / (last - first)).clamp(0.0, 1.0);
  }

  void _go(_Step step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _forward = step.index > _step.index;
      _step = step;
    });
  }

  void _next() => _go(_Step.values[_step.index + 1]);

  void _back() {
    if (_step.index > 0) _go(_Step.values[_step.index - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    ref.watch(appStateProvider.select((s) => s.draft));
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemBackground,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(_step);
          final dx = (incoming == _forward) ? 0.18 : -0.18;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: Offset(dx, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            _Step.welcome => _welcome(accent),
            _Step.finale => _finale(accent),
            _ => _lesson(accent),
          },
        ),
      ),
    );
  }

  Widget _centered(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: child,
    ),
  );

  Widget _welcome(LagerAccent accent) {
    return SafeArea(
      child: _centered(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              LagerMark(color: accent.color, size: 150, bounce: true),
              const SizedBox(height: 28),
              Text(
                'Lager',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Alles im Griff.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  height: 1.35,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
              const Spacer(flex: 4),
              ChunkyButton(label: 'Set up Lager', onPressed: _next),
              const SizedBox(height: 12),
              ChunkyButton(
                label: 'I already have a workspace',
                style: ChunkyStyle.outline,
                onPressed: () => _app.finishOnboarding(AuthMode.signIn),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lesson(LagerAccent accent) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: _centered(
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 4),
              child: Row(
                children: [
                  CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    onPressed: _back,
                    child: Icon(
                      CupertinoIcons.chevron_back,
                      color: CupertinoColors.systemGrey.resolveFrom(context),
                      size: 26,
                      semanticLabel: 'Back',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: ProgressTrack(value: _progress)),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: _centered(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _coach(accent),
                  const SizedBox(height: 28),
                  ..._body(accent),
                ],
              ),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: LagerColors.cardBorder.resolveFrom(context),
                width: 2,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            16 + (bottomInset > 0 ? 0 : MediaQuery.paddingOf(context).bottom),
          ),
          child: _centered(_primaryAction()),
        ),
      ],
    );
  }

  Widget _coach(LagerAccent accent) {
    final line = switch (_step) {
      _Step.intro => "I'll get your inventory running in under two minutes.",
      _Step.business => 'What kind of business are we stocking?',
      _Step.role => "And what's your role there?",
      _Step.workspace => 'What should we call your workspace?',
      _Step.currency => 'Which currency do you count in?',
      _Step.accent => 'Pick a color. Lager will wear it.',
      _ => '',
    };

    if (_step == _Step.intro) {
      return Column(
        children: [
          const SizedBox(height: 24),
          LagerMark(color: accent.color, size: 160, face: true),
          const SizedBox(height: 28),
          SpeechBubble(text: line),
        ],
      );
    }

    return Row(
      children: [
        LagerMark(color: accent.color, size: 84, face: true),
        const SizedBox(width: 8),
        Expanded(child: SpeechBubble(text: line)),
      ],
    );
  }

  List<Widget> _body(LagerAccent accent) {
    return switch (_step) {
      _Step.intro => [_introFacts()],
      _Step.business => _businessOptions(),
      _Step.role => _roleOptions(accent),
      _Step.workspace => [_workspaceField()],
      _Step.currency => _currencyOptions(accent),
      _Step.accent => [_accentGrid()],
      _ => const [],
    };
  }

  Widget _introFacts() {
    Widget fact(IconData icon, Color color, String title, String body) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OptionGlyph(icon: icon, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CupertinoColors.label.resolveFrom(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        color: CupertinoColors.secondaryLabel.resolveFrom(
                          context,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    return Column(
      children: [
        fact(
          CupertinoIcons.cube_box_fill,
          LagerColors.orange,
          'Real-time stock',
          'Every scan and sale updates counts instantly.',
        ),
        fact(
          CupertinoIcons.barcode,
          LagerColors.blue,
          'Any device',
          'Phone, tablet, desktop — one workspace, everywhere.',
        ),
        fact(
          CupertinoIcons.lock_fill,
          LagerColors.green,
          'Your data',
          'Self-host or use our cloud. You decide.',
        ),
      ],
    );
  }

  Widget _emoji(String emoji) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: CupertinoColors.systemGrey5.resolveFrom(context),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(emoji, style: const TextStyle(fontSize: 22)),
  );

  List<Widget> _businessOptions() {
    final selected = _draft.businessType;
    return [
      for (final type in BusinessType.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OptionCard(
            title: type.label,
            leading: _emoji(type.emoji),
            selected: selected == type,
            onTap: () => _update(businessType: type),
          ),
        ),
    ];
  }

  List<Widget> _roleOptions(LagerAccent accent) {
    const options = [
      (
        Role.owner,
        CupertinoIcons.star_fill,
        LagerColors.orange,
        'Runs the business',
      ),
      (
        Role.manager,
        CupertinoIcons.person_2_fill,
        LagerColors.blue,
        'Keeps the team and stock in line',
      ),
      (
        Role.staff,
        CupertinoIcons.cube_box_fill,
        LagerColors.green,
        'Picks, packs and counts',
      ),
      (
        Role.developer,
        CupertinoIcons.chevron_left_slash_chevron_right,
        LagerColors.purple,
        'Setting up for someone else',
      ),
    ];
    final selected = _draft.role;
    return [
      for (final (role, icon, color, subtitle) in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OptionCard(
            title: role == Role.developer
                ? 'Developer (setting up for someone else)'
                : role.label,
            subtitle: role == Role.developer ? null : subtitle,
            leading: OptionGlyph(icon: icon, color: color),
            selected: selected == role,
            onTap: () => _update(role: role),
          ),
        ),
    ];
  }

  Widget _workspaceField() {
    return LagerField(
      controller: _nameController,
      autofocus: true,
      placeholder: 'Acme Logistics',
      textInputAction: TextInputAction.done,
      onChanged: (value) => _update(workspaceName: value),
      onSubmitted: (value) {
        if (value.trim().isNotEmpty) _next();
      },
    );
  }

  List<Widget> _currencyOptions(LagerAccent accent) {
    final selected = _draft.currency;
    Widget symbol(String text) => Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            text,
            style: TextStyle(
              color: accent.color,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
    return [
      for (final currency in _suggested)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OptionCard(
            title: currency.name,
            subtitle: '${currency.code} · ${currency.format(123456)}',
            leading: symbol(currency.symbol),
            selected: !_otherCurrency && selected == currency.code,
            onTap: () {
              setState(() => _otherCurrency = false);
              _update(currency: currency.code);
            },
          ),
        ),
      OptionCard(
        title: 'Other',
        subtitle: 'Enter a three-letter currency code',
        leading: OptionGlyph(
          icon: CupertinoIcons.globe,
          color: LagerColors.purple,
        ),
        selected: _otherCurrency,
        onTap: () {
          setState(() => _otherCurrency = true);
          final code = _currencyController.text.trim().toUpperCase();
          _app.updateDraft(
            OnboardingDraft(
              businessType: _draft.businessType,
              role: _draft.role,
              workspaceName: _draft.workspaceName,
              currency: code.length == 3 ? code : null,
            ),
          );
        },
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: _otherCurrency
            ? Padding(
                padding: const EdgeInsets.only(top: 16),
                child: LagerField(
                  controller: _currencyController,
                  autofocus: true,
                  placeholder: 'NZD',
                  mono: true,
                  onChanged: (value) {
                    final code = value.trim().toUpperCase();
                    _app.updateDraft(
                      OnboardingDraft(
                        businessType: _draft.businessType,
                        role: _draft.role,
                        workspaceName: _draft.workspaceName,
                        currency: RegExp(r'^[A-Z]{3}$').hasMatch(code)
                            ? code
                            : null,
                      ),
                    );
                  },
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
    ];
  }

  Widget _accentGrid() {
    final current = ref.watch(appStateProvider.select((s) => s.accent));
    return AccentGrid(
      current: current,
      onPick: (accent) => _app.setAccent(accent.name),
    );
  }

  Widget _primaryAction() {
    final draft = _draft;
    return switch (_step) {
      _Step.business => ChunkyButton(
        label: 'Continue',
        onPressed: draft.businessType == null ? null : _next,
      ),
      _Step.role => ChunkyButton(
        label: 'Continue',
        onPressed: draft.role == null ? null : _next,
      ),
      _Step.workspace => ChunkyButton(
        label: 'Continue',
        onPressed: draft.workspaceName.trim().isEmpty ? null : _next,
      ),
      _Step.currency => ChunkyButton(
        label: 'Continue',
        onPressed: draft.currency == null ? null : _next,
      ),
      _Step.accent => ChunkyButton(label: 'Looks great', onPressed: _next),
      _ => ChunkyButton(label: 'Continue', onPressed: _next),
    };
  }

  Widget _finale(LagerAccent accent) {
    final draft = _draft;
    return Stack(
      children: [
        SafeArea(
          child: _centered(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  LagerMark(
                    color: accent.color,
                    size: 140,
                    face: true,
                    bounce: true,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "You're all set!",
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: accent.color,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${draft.workspaceName.trim()} is ready to stock up.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: 'Business',
                          value:
                              draft.businessType?.label.split(' /').first ?? '',
                          icon: CupertinoIcons.building_2_fill,
                          color: LagerColors.orange,
                          delay: 0,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatTile(
                          label: 'Role',
                          value: draft.role?.label.split(' /').first ?? '',
                          icon: CupertinoIcons.person_fill,
                          color: LagerColors.blue,
                          delay: 120,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatTile(
                          label: 'Color',
                          value: accent.name,
                          icon: CupertinoIcons.paintbrush_fill,
                          color: accent.color,
                          delay: 240,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 3),
                  ChunkyButton(
                    label: 'Open Lager',
                    onPressed: () => _app.finishOnboarding(AuthMode.signUp),
                  ),
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'I have an account',
                    style: ChunkyStyle.outline,
                    onPressed: () => _app.finishOnboarding(AuthMode.signIn),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
        const Positioned.fill(child: ConfettiBurst()),
      ],
    );
  }
}
