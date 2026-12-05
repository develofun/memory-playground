import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/adaptive_level.dart';
import '../../../core/game_session.dart';
import '../../../core/tts_service.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/game_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../shared/widgets/number_pad.dart';
import '../../../shared/widgets/page_frame.dart';
import '../common/game_widgets.dart';
import 'digit_logic.dart';

enum _Phase { intro, listening, input, feedback, switchToReal, result }

/// 숫자 거꾸로: 숫자를 듣고 거꾸로 누르는 작업기억 훈련.
class DigitBackwardScreen extends ConsumerStatefulWidget {
  const DigitBackwardScreen({super.key});

  @override
  ConsumerState<DigitBackwardScreen> createState() =>
      _DigitBackwardScreenState();
}

class _DigitBackwardScreenState extends ConsumerState<DigitBackwardScreen> {
  late final Profile _profile;
  late final GameRepository _repo;
  late final TtsService _tts;
  late GameSession _session;

  _Phase _phase = _Phase.intro;
  int _practiceLeft = 0;
  bool get _practice => _practiceLeft > 0;
  bool _needsPractice = false;
  bool _switchShown = false;

  List<int> _digits = const [];
  final List<int> _input = [];
  bool _replayed = false;
  int _spokenIndex = -1;

  bool _lastCorrect = false;
  String _message = '';
  String? _levelMessage;

  @override
  void initState() {
    super.initState();
    _profile = ref.read(currentProfileProvider)!;
    _repo = ref.read(gameRepositoryProvider);
    _tts = ref.read(ttsServiceProvider);
    if (!_repo.hasPlayed(_profile.id, DigitBackwardConfig.gameId)) {
      _needsPractice = true;
      _practiceLeft = DigitBackwardConfig.practiceTrials;
    }
    _session = GameSession(
      gameId: DigitBackwardConfig.gameId,
      adaptive: _repo.loadLevel(
        _profile.id,
        DigitBackwardConfig.gameId,
        min: DigitBackwardConfig.minDigits,
        max: DigitBackwardConfig.maxDigits,
      ),
    );
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  // ───────────────────────── 진행 ─────────────────────────

  void _startTrial() {
    final length = _practice
        ? DigitBackwardConfig.practiceDigits
        : _session.level;
    setState(() {
      _digits = generateDigits(length);
      _input.clear();
      _replayed = false;
      _phase = _Phase.listening;
    });
    _present();
  }

  Future<void> _present() async {
    setState(() => _spokenIndex = -1);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final finished = await _tts.speakSequence(
      [for (final d in _digits) '$d'],
      gap: const Duration(milliseconds: 700),
      onItem: (i) {
        if (mounted) setState(() => _spokenIndex = i);
      },
    );
    if (!mounted || !finished || _phase != _Phase.listening) return;
    setState(() => _phase = _Phase.input);
  }

  void _replay() {
    setState(() {
      _replayed = true;
      _input.clear();
      _phase = _Phase.listening;
    });
    _present();
  }

  void _onDigit(int d) {
    if (_phase != _Phase.input || _input.length >= _digits.length) return;
    setState(() => _input.add(d));
    if (_input.length == _digits.length) {
      Future<void>.delayed(const Duration(milliseconds: 300), _grade);
    }
  }

  void _onBackspace() {
    if (_phase != _Phase.input || _input.isEmpty) return;
    setState(() => _input.removeLast());
  }

  Future<void> _grade() async {
    if (!mounted || _phase != _Phase.input) return;
    final correct = isCorrect(_digits, _input, backward: !_practice);
    String? levelMessage;
    if (_practice) {
      _practiceLeft--;
    } else {
      final change = _session.record(correct: correct, replayed: _replayed);
      await _repo.saveLevel(
        _profile.id,
        DigitBackwardConfig.gameId,
        _session.adaptive,
      );
      levelMessage = switch (change) {
        LevelChange.up => '🚀 한 단계 올라가요! 다음엔 숫자 ${_session.level}개',
        LevelChange.down => '🌱 다음엔 숫자 ${_session.level}개로 연습해요',
        LevelChange.none => null,
      };
    }
    if (!mounted) return;
    final message = correct ? Cheers.correct() : Cheers.retry();
    setState(() {
      _lastCorrect = correct;
      _message = message;
      _levelMessage = levelMessage;
      _phase = _Phase.feedback;
    });
    _tts.speak(message);
  }

  /// 피드백의 '다음' 버튼. 연습 → 본게임 전환, 다음 문항, 결과 중 하나로 간다.
  void _next() {
    final practiceJustEnded =
        _needsPractice && !_switchShown && _practiceLeft == 0;
    if (practiceJustEnded) {
      _switchShown = true;
      setState(() => _phase = _Phase.switchToReal);
      _tts.speak('연습 끝! 이번엔 거꾸로 눌러 봐요.');
    } else if (_session.isFinished) {
      _finish();
    } else {
      _startTrial();
    }
  }

  Future<void> _finish() async {
    await _repo.saveSession(_profile.id, _session);
    if (!mounted) return;
    setState(() => _phase = _Phase.result);
    _tts.speak('별 ${_session.stars}개! ${_resultHeadline()}');
  }

  void _restart() {
    setState(() {
      _session = GameSession(
        gameId: DigitBackwardConfig.gameId,
        adaptive: _session.adaptive,
      );
    });
    _startTrial();
  }

  Future<void> _onExitRequested() async {
    if (!await confirmExitGame(context) || !mounted) return;
    if (_session.completed > 0 && !_session.isFinished) {
      await _repo.saveSession(_profile.id, _session);
    }
    await _tts.stop();
    if (mounted) context.pop();
  }

  String _resultHeadline() => switch (_session.stars) {
    3 => '정말 대단해!',
    2 => '잘했어!',
    _ => '끝까지 했구나, 멋져!',
  };

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inGame = _phase != _Phase.intro && _phase != _Phase.result;
    return PopScope(
      canPop: !inGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onExitRequested();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('🔢 숫자 거꾸로')),
        body: PageFrame(
          child: Column(
            children: [
              if (inGame) ...[
                const SizedBox(height: 8),
                if (_practice || _phase == _Phase.switchToReal)
                  _PracticeChip(
                    done: DigitBackwardConfig.practiceTrials - _practiceLeft,
                    total: DigitBackwardConfig.practiceTrials,
                  )
                else
                  ProgressDots(
                    total: _session.totalTrials,
                    trials: _session.trials,
                  ),
              ],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: _buildPhase(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhase(BuildContext context) {
    final theme = Theme.of(context);
    switch (_phase) {
      case _Phase.intro:
        return _Intro(
          practice: _practice,
          onListen: () => _tts.speak(
            _practice
                ? '숫자를 잘 듣고 눌러요. 처음에는 들은 순서대로 연습해요.'
                : '숫자를 잘 듣고, 거꾸로 눌러요. 삼, 오를 들으면 오, 삼을 누르면 돼요.',
          ),
          onStart: _startTrial,
        );

      case _Phase.listening:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('👂', style: TextStyle(fontSize: 80)),
            Text('잘 들어 보세요', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 24),
            // 숫자는 숨기고 '몇 개 나오는지'만 보여준다.
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _digits.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(6),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= _spokenIndex
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
              ],
            ),
          ],
        );

      case _Phase.input:
        final size = MediaQuery.sizeOf(context).height < 720 ? 60.0 : 76.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _practice ? '들은 순서대로 눌러요' : '거꾸로 눌러요! ⬅️',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            DigitSlots(count: _digits.length, values: _input),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _replay,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('다시 듣기'),
            ),
            const SizedBox(height: 8),
            NumberPad(
              onDigit: _onDigit,
              onBackspace: _onBackspace,
              showSubmit: false,
              buttonSize: size,
            ),
          ],
        );

      case _Phase.feedback:
        final expected = expectedAnswer(_digits, backward: !_practice);
        return FeedbackPanel(
          correct: _lastCorrect,
          message: _message,
          levelMessage: _levelMessage,
          answer: _lastCorrect
              ? DigitSlots(
                  count: _input.length,
                  values: _input,
                  color: const Color(0xFF3CB878),
                )
              : Column(
                  children: [
                    Text('정답은 이거였어요', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    DigitSlots(
                      count: expected.length,
                      values: expected,
                      color: const Color(0xFFF2994A),
                    ),
                  ],
                ),
          onNext: _next,
        );

      case _Phase.switchToReal:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔄', style: TextStyle(fontSize: 80)),
            Text('연습 끝! 이제 진짜예요', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            Text('이번엔 거꾸로 눌러요', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            const _Example(),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(200, 64)),
              onPressed: _startTrial,
              child: const Text('시작!'),
            ),
          ],
        );

      case _Phase.result:
        final best = _session.bestCorrectLevel;
        return GameResultView(
          stars: _session.stars,
          headline: _resultHeadline(),
          details: [
            '맞힌 문제: ${_session.correctCount} / ${_session.totalTrials}',
            best != null ? '숫자 $best개까지 거꾸로 기억했어요' : '다음엔 꼭 맞힐 수 있어요',
          ],
          onRetry: _restart,
          onHome: () => context.go('/home'),
        );
    }
  }
}

/// 입력한 숫자를 보여주는 칸.
class DigitSlots extends StatelessWidget {
  const DigitSlots({
    super.key,
    required this.count,
    required this.values,
    this.color,
  });

  final int count;
  final List<int> values;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: values.isEmpty ? '빈 칸 $count개' : values.join(', '),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.all(4),
                width: 52,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: i < values.length
                      ? (color ?? scheme.primaryContainer)
                      : scheme.surfaceContainerHighest,
                ),
                child: Text(
                  i < values.length ? '${values[i]}' : '',
                  style: TextStyle(
                    fontSize: 32,
                    color: color != null ? Colors.white : scheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.practice,
    required this.onListen,
    required this.onStart,
  });

  final bool practice;
  final VoidCallback onListen;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🔢', style: TextStyle(fontSize: 80)),
        Text('숫자 거꾸로', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Text(
          '숫자를 잘 듣고, 거꾸로 눌러요',
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        const _Example(),
        if (practice) ...[
          const SizedBox(height: 16),
          Text(
            '처음이니까 들은 순서대로 3번 연습해요',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: onListen,
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('설명 듣기'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: onStart,
              child: const Text('시작!'),
            ),
          ],
        ),
      ],
    );
  }
}

/// "3, 5 → 5, 3" 예시.
class _Example extends StatelessWidget {
  const _Example();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text('예) 👂 3, 5  →  👆 5, 3', style: theme.textTheme.titleLarge),
    );
  }
}

/// 연습 중 표시: "연습 2 / 3".
class _PracticeChip extends StatelessWidget {
  const _PracticeChip({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: const Text('✏️'),
      label: Text('연습 ${(done + 1).clamp(1, total)} / $total'),
    );
  }
}
