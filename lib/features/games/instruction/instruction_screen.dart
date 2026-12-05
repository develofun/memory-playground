import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/adaptive_level.dart';
import '../../../core/game_session.dart';
import '../../../core/tts_service.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/game_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/seed/items_seed.dart';
import '../common/game_widgets.dart';
import '../common/rewards_ui.dart';
import 'instruction_logic.dart';

enum _Phase { intro, listening, input, feedback, result }

/// 지시 따르기: 여러 단계 지시를 듣고, 색깔 상자 속 물건을 순서대로 누르기.
class InstructionScreen extends ConsumerStatefulWidget {
  const InstructionScreen({super.key, this.course});

  /// 오늘의 코스 안에서 실행될 때만 있음.
  final CourseHooks? course;

  @override
  ConsumerState<InstructionScreen> createState() => _InstructionScreenState();
}

class _InstructionScreenState extends ConsumerState<InstructionScreen> {
  Item? _reward; // 이번 판에서 받은 스티커
  late final Profile _profile;
  late final GameRepository _repo;
  late final TtsService _tts;
  late GameSession _session;

  _Phase _phase = _Phase.intro;
  late InstructionTrial _trial;
  final List<int> _taps = [];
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
    _session = GameSession(
      gameId: InstructionConfig.gameId,
      adaptive: _repo.loadLevel(
        _profile.id,
        InstructionConfig.gameId,
        min: InstructionConfig.minSteps,
        max: InstructionConfig.maxSteps,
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
    setState(() {
      _trial = generateInstructionTrial(_session.level);
      _taps.clear();
      _replayed = false;
    });
    _present();
  }

  Future<void> _present() async {
    setState(() {
      _spokenIndex = -1;
      _phase = _Phase.listening;
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final finished = await _tts.speakSequence(
      _trial.speechParts,
      gap: const Duration(milliseconds: 500),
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
      _taps.clear();
    });
    _present();
  }

  void _onTap(int index) {
    if (_phase != _Phase.input ||
        _taps.contains(index) ||
        _taps.length >= _trial.targets.length) {
      return;
    }
    setState(() => _taps.add(index));
    if (_taps.length == _trial.targets.length) {
      Future<void>.delayed(const Duration(milliseconds: 300), _grade);
    }
  }

  Future<void> _grade() async {
    if (!mounted || _phase != _Phase.input) return;
    final correct = _trial.isCorrect(_taps);
    final change = _session.record(correct: correct, replayed: _replayed);
    await _repo.saveLevel(
      _profile.id,
      InstructionConfig.gameId,
      _session.adaptive,
    );
    if (!mounted) return;
    final message = correct ? Cheers.correct() : Cheers.retry();
    setState(() {
      _lastCorrect = correct;
      _message = message;
      _levelMessage = switch (change) {
        LevelChange.up => '🚀 한 단계 올라가요! 다음엔 지시 ${_session.level}개',
        LevelChange.down => '🌱 다음엔 지시 ${_session.level}개로 연습해요',
        LevelChange.none => null,
      };
      _phase = _Phase.feedback;
    });
    _tts.speak(message);
  }

  void _next() => _session.isFinished ? _finish() : _startTrial();

  Future<void> _finish() async {
    await _repo.saveSession(_profile.id, _session);
    _reward = await awardStarsSticker(
      ref,
      profileId: _profile.id,
      stars: _session.stars,
      course: widget.course,
    );
    if (!mounted) return;
    setState(() => _phase = _Phase.result);
    _tts.speak(
      '별 ${_session.stars}개! ${_headline()}'
      '${_reward == null ? '' : ' 새 스티커, ${_reward!.name}!'}',
    );
  }

  void _restart() {
    setState(() {
      _session = GameSession(
        gameId: InstructionConfig.gameId,
        adaptive: _session.adaptive,
      );
    });
    _startTrial();
  }

  Future<void> _onExitRequested() async {
    await _tts.stop(); // 확인 창 뒤에서 계속 말하지 않게
    if (!mounted) return;
    if (!await confirmExitGame(context)) {
      // 계속하기: 듣던 중이었다면 처음부터 다시 들려준다 (다시 듣기 감점 없음)
      if (mounted && _phase == _Phase.listening) _present();
      return;
    }
    if (!mounted) return;
    if (_session.completed > 0 && !_session.isFinished) {
      await _repo.saveSession(_profile.id, _session);
    }
    await _tts.stop();
    if (mounted) context.pop();
  }

  String _headline() => switch (_session.stars) {
    3 => '귀가 정말 밝구나!',
    2 => '잘했어!',
    _ => '끝까지 했구나, 멋져!',
  };

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inGame = _phase != _Phase.intro && _phase != _Phase.result;
    return GameScaffold(
      title: widget.course?.title('📋 지시 따르기') ?? '📋 지시 따르기',
      inGame: inGame || widget.course != null, // 코스 중엔 설명 화면에서도 나가기 확인
      onExitRequested: _onExitRequested,
      top: inGame
          ? ProgressDots(total: _session.totalTrials, trials: _session.trials)
          : null,
      child: _buildPhase(context),
    );
  }

  Widget _buildPhase(BuildContext context) {
    final theme = Theme.of(context);
    switch (_phase) {
      case _Phase.intro:
        return GameIntro(
          emoji: '📋',
          title: '지시 따르기',
          description: '지시를 끝까지 잘 듣고,\n말한 순서대로 눌러요',
          example: const ExampleBox('👂 "사과를 누르고, 그다음 별을 눌러요"\n👆 🍎 → ⭐'),
          note: '듣는 동안에는 그림이 숨어 있어요',
          onListen: () =>
              _tts.speak('지시를 끝까지 잘 듣고, 말한 순서대로 눌러요. 듣는 동안에는 그림이 숨어 있어요.'),
          onStart: _startTrial,
        );

      case _Phase.listening:
        return ListeningView(
          count: _trial.targets.length,
          spoken: _spokenIndex,
        );

      case _Phase.input:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('말한 순서대로 눌러요', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              '${_taps.length} / ${_trial.targets.length}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _Board(
              trial: _trial,
              order: {for (var i = 0; i < _taps.length; i++) _taps[i]: i + 1},
              onTap: _onTap,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _replay,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('다시 듣기'),
                ),
                TextButton.icon(
                  onPressed: _taps.isEmpty
                      ? null
                      : () => setState(() => _taps.clear()),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('처음부터'),
                ),
              ],
            ),
          ],
        );

      case _Phase.feedback:
        return FeedbackPanel(
          correct: _lastCorrect,
          message: _message,
          levelMessage: _levelMessage,
          answer: Column(
            children: [
              // 지시 문장을 글로도 보여줘서 무엇을 놓쳤는지 확인
              Text(
                _trial.speechParts.join(' '),
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              _Board(
                trial: _trial,
                order: {
                  for (var i = 0; i < _trial.targets.length; i++)
                    _trial.targets[i]: i + 1,
                },
                compact: true,
              ),
            ],
          ),
          onNext: _next,
        );

      case _Phase.result:
        final best = _session.bestCorrectLevel;
        return GameResultView(
          stars: _session.stars,
          headline: _headline(),
          details: [
            '맞힌 문제: ${_session.correctCount} / ${_session.totalTrials}',
            best != null ? '지시 $best개까지 기억했어요' : '다음엔 꼭 맞힐 수 있어요',
          ],
          onRetry: _restart,
          onHome: () => context.go('/home'),
          reward: _reward == null
              ? null
              : StickerRewardBanner(sticker: _reward!),
          next: widget.course?.onNext,
        );
    }
  }
}

/// 색깔 상자 그림판 (3열). [order]의 칸에는 누른 순서(또는 정답 순서) 번호를 표시.
class _Board extends StatelessWidget {
  const _Board({
    required this.trial,
    required this.order,
    this.onTap,
    this.compact = false,
  });

  final InstructionTrial trial;
  final Map<int, int> order;
  final ValueChanged<int>? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compact ? 300 : 420),
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (var i = 0; i < trial.board.length; i++) _cell(context, i),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int i) {
    final cell = trial.board[i];
    final number = order[i];
    final content = Stack(
      children: [
        Center(
          child: Text(
            cell.item.emoji,
            style: TextStyle(fontSize: compact ? 34 : 52),
          ),
        ),
        if (number != null)
          Positioned(
            top: 6,
            left: 6,
            child: CircleAvatar(
              radius: compact ? 12 : 16,
              backgroundColor: Colors.white,
              child: Text(
                '$number',
                style: TextStyle(
                  fontSize: compact ? 14 : 18,
                  color: Colors.black87,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
    if (onTap == null) {
      return Container(
        decoration: BoxDecoration(
          color: cell.color.color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: content,
      );
    }
    return TapTile(
      label: cell.label,
      color: cell.color.color,
      onTap: () => onTap!(i),
      child: content,
    );
  }
}
