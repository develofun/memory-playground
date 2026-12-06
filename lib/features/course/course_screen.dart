import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reminder.dart';
import '../../core/rewards.dart';
import '../../core/spaced_repetition.dart';
import '../../core/tts_service.dart';
import '../../data/models/profile.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/sticker_repository.dart';
import '../../data/repositories/word_repository.dart';
import '../../data/seed/items_seed.dart';
import '../../shared/widgets/page_frame.dart';
import '../games/common/game_widgets.dart';
import '../games/common/rewards_ui.dart';
import '../games/digit_backward/digit_backward_screen.dart';
import '../games/english/english_screen.dart';
import '../games/instruction/instruction_screen.dart';
import '../games/market/market_screen.dart';

class _CourseStep {
  const _CourseStep(this.emoji, this.title, this.build);
  final String emoji;
  final String title;
  final Widget Function(CourseHooks hooks) build;
}

enum _Phase { intro, between, playing, done }

/// 오늘의 코스: 영어 복습 → 숫자 거꾸로 → 시장에 가면 → 지시 따르기 (약 10분).
/// 영어는 오늘 분량이 남아 있을 때만 넣는다. 끝까지 하면 달력 도장 + 스티커(하루 1장).
class CourseScreen extends ConsumerStatefulWidget {
  const CourseScreen({super.key});

  @override
  ConsumerState<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends ConsumerState<CourseScreen> {
  late final Profile _profile;
  late final TtsService _tts;
  late final StickerRepository _stickers;
  late final List<_CourseStep> _steps;
  late final bool _doneBefore;
  final DateTime _startedAt = DateTime.now();

  _Phase _phase = _Phase.intro;
  int _index = 0;
  Item? _sticker;
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    _profile = ref.read(currentProfileProvider)!;
    _tts = ref.read(ttsServiceProvider);
    _stickers = ref.read(stickerRepositoryProvider);
    _doneBefore = _stickers.courseDoneToday(_profile.id);

    final library = ref.read(wordsProvider);
    final englishPlan = SpacedRepetition.plan(
      orderedWordIds: [for (final w in library.active) w.id],
      progress: ref.read(wordProgressRepositoryProvider).allFor(_profile.id),
      now: DateTime.now(),
      newPerDay: ref.read(newWordsPerDayProvider),
    );
    _steps = [
      if (!englishPlan.isEmpty)
        _CourseStep('🔤', '영어 단어', (h) => EnglishScreen(course: h)),
      _CourseStep('🔢', '숫자 거꾸로', (h) => DigitBackwardScreen(course: h)),
      _CourseStep('🛒', '시장에 가면', (h) => MarketScreen(course: h)),
      _CourseStep('📋', '지시 따르기', (h) => InstructionScreen(course: h)),
    ];
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  void _showBetween(int index) {
    setState(() {
      _index = index;
      _phase = _Phase.between;
    });
    final step = _steps[index];
    _tts.speak(index == 0 ? '첫 번째는 ${step.title}!' : '다음은 ${step.title}!');
  }

  void _next() {
    if (_index + 1 < _steps.length) {
      _showBetween(_index + 1);
    } else {
      _complete();
    }
  }

  Future<void> _complete() async {
    await ref.read(gameRepositoryProvider).saveRecord({
      'profileId': _profile.id,
      'gameId': courseGameId,
      'startedAt': _startedAt.toIso8601String(),
      'endedAt': DateTime.now().toIso8601String(),
      'games': [for (final s in _steps) s.title],
      'correctCount': _steps.length,
      'bestCorrectLevel': null,
      'stars': null,
    });
    final sticker = await _stickers.award(_profile.id, StickerSource.course);
    ref.read(rewardsVersionProvider.notifier).bump();
    ref.read(reminderServiceProvider).refresh(); // 오늘 알림은 이제 안 보냄
    if (!mounted) return;
    setState(() {
      _sticker = sticker;
      _streak = currentStreak(
        _stickers.courseDays(_profile.id),
        DateTime.now(),
      );
      _phase = _Phase.done;
    });
    _tts.speak(
      '오늘의 코스 완료! 연속 $_streak일째야.'
      '${sticker == null ? '' : ' 새 스티커, ${sticker.name}!'}',
    );
  }

  Future<void> _confirmExit() async {
    await _tts.stop();
    if (!mounted) return;
    if (await confirmExitGame(context) && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.playing) {
      // 게임 화면이 자기 Scaffold·나가기 확인을 가진다. 단계마다 새로 만든다.
      return KeyedSubtree(
        key: ValueKey(_index),
        child: _steps[_index].build(
          CourseHooks(step: _index + 1, total: _steps.length, onNext: _next),
        ),
      );
    }
    return PopScope(
      canPop: _phase == _Phase.intro || _phase == _Phase.done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('🚀 오늘의 코스')),
        body: PageFrame(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: switch (_phase) {
                _Phase.intro => _intro(context),
                _Phase.between => _between(context),
                _Phase.done => _done(context),
                _Phase.playing => const SizedBox.shrink(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepList(BuildContext context, {int? current}) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            width: 320,
            decoration: BoxDecoration(
              color: i == current
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Text(
                  current != null && i < current ? '✅' : '${i + 1}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(width: 12),
                Text(_steps[i].emoji, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Text(_steps[i].title, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
      ],
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🚀', style: TextStyle(fontSize: 80)),
        Text('오늘의 코스', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          '${_steps.length}가지 놀이를 차례로 해요 (약 10분)',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        _stepList(context),
        const SizedBox(height: 16),
        Text(
          _doneBefore
              ? '오늘은 이미 완료했어요! 다시 해도 좋아요 (스티커는 하루 1장)'
              : '끝까지 하면 달력 도장과 스티커를 받아요 🎁',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(220, 64),
            textStyle: theme.textTheme.titleLarge,
          ),
          onPressed: () => _showBetween(0),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('시작!'),
        ),
      ],
    );
  }

  Widget _between(BuildContext context) {
    final theme = Theme.of(context);
    final step = _steps[_index];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_index + 1} / ${_steps.length}',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(step.emoji, style: const TextStyle(fontSize: 96)),
        Text(_index == 0 ? '첫 번째는' : '다음은', style: theme.textTheme.titleLarge),
        Text('${step.title}!', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 16),
        _stepList(context, current: _index),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(220, 64),
            textStyle: theme.textTheme.titleLarge,
          ),
          onPressed: () => setState(() => _phase = _Phase.playing),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('출발!'),
        ),
      ],
    );
  }

  Widget _done(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🏁', style: TextStyle(fontSize: 80)),
        Text('오늘의 코스 완료!', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text('🔥 연속 $_streak일째!', style: theme.textTheme.titleLarge),
        const SizedBox(height: 20),
        if (_sticker != null)
          StickerRewardBanner(sticker: _sticker!)
        else
          Text(
            '오늘 코스 스티커는 이미 받았어요. 내일 또 만나요!',
            style: theme.textTheme.titleMedium,
          ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 60)),
              onPressed: () => context.go('/home'),
              icon: const Icon(Icons.home_rounded),
              label: const Text('홈으로'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 60)),
              // 코스 화면을 스티커북으로 바꿔서, 뒤로 가면 홈으로 돌아가게
              onPressed: () => context.pushReplacement('/stickers'),
              icon: const Text('⭐'),
              label: const Text('스티커북'),
            ),
          ],
        ),
      ],
    );
  }
}
