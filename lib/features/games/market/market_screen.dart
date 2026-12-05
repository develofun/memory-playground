import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/adaptive_level.dart';
import '../../../core/tts_service.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/game_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/seed/items_seed.dart';
import '../common/game_widgets.dart';
import '../common/rewards_ui.dart';
import 'market_logic.dart';

enum _Phase { intro, listening, input, feedback, result }

/// 시장에 가면: 하나씩 늘어나는 물건 줄을 순서대로 기억하기.
class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key, this.course});

  /// 오늘의 코스 안에서 실행될 때만 있음.
  final CourseHooks? course;

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  Item? _reward; // 이번 판에서 받은 스티커
  late final Profile _profile;
  late final GameRepository _repo;
  late final TtsService _tts;
  late MarketSession _session;

  _Phase _phase = _Phase.intro;
  final List<Item> _input = [];
  int _spokenIndex = -1;

  // 피드백용: 채점한 줄(채점 후 세션의 줄은 다음 라운드용으로 바뀜)
  List<Item> _gradedChain = const [];
  bool _lastCorrect = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _profile = ref.read(currentProfileProvider)!;
    _repo = ref.read(gameRepositoryProvider);
    _tts = ref.read(ttsServiceProvider);
    _session = _newSession();
  }

  MarketSession _newSession() => MarketSession(
    maxRounds: widget.course == null ? null : MarketConfig.courseMaxRounds,
    startLength: _repo
        .loadLevel(
          _profile.id,
          MarketConfig.gameId,
          min: MarketConfig.minStart,
          max: MarketConfig.maxStart,
        )
        .level,
  );

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  // ───────────────────────── 진행 ─────────────────────────

  Future<void> _startRound() async {
    setState(() {
      _input.clear();
      _spokenIndex = -1;
      _phase = _Phase.listening;
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final finished = await _tts.speakSequence(
      _session.speechParts,
      gap: const Duration(milliseconds: 350),
      onItem: (i) {
        if (mounted) setState(() => _spokenIndex = i - 1); // 0번은 "시장에 가면"
      },
    );
    if (!mounted || !finished || _phase != _Phase.listening) return;
    setState(() => _phase = _Phase.input);
  }

  void _onTap(Item item) {
    if (_phase != _Phase.input ||
        _input.contains(item) ||
        _input.length >= _session.chain.length) {
      return;
    }
    setState(() => _input.add(item));
    if (_input.length == _session.chain.length) {
      Future<void>.delayed(const Duration(milliseconds: 300), _grade);
    }
  }

  void _undo() {
    if (_phase != _Phase.input || _input.isEmpty) return;
    setState(() => _input.removeLast());
  }

  void _grade() {
    if (!mounted || _phase != _Phase.input) return;
    final correct = _session.isCorrect(_input);
    final graded = List.of(_session.chain);
    _session.record(correct);
    final message = correct
        ? '${Cheers.correct()} ${graded.length}개 기억했어요'
        : Cheers.retry();
    setState(() {
      _gradedChain = graded;
      _lastCorrect = correct;
      _message = message;
      _phase = _Phase.feedback;
    });
    _tts.speak(message);
  }

  void _next() => _session.isOver ? _finish() : _startRound();

  Future<void> _save() async {
    await _repo.saveRecord(_session.toRecord(profileId: _profile.id));
    await _repo.saveLevel(
      _profile.id,
      MarketConfig.gameId,
      AdaptiveLevel(
        min: MarketConfig.minStart,
        max: MarketConfig.maxStart,
        level: _session.nextStartLength,
      ),
    );
  }

  Future<void> _finish() async {
    await _save();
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
    setState(() => _session = _newSession());
    _startRound();
  }

  Future<void> _onExitRequested() async {
    await _tts.stop(); // 확인 창 뒤에서 계속 말하지 않게
    if (!mounted) return;
    if (!await confirmExitGame(context)) {
      // 계속하기: 듣던 중이었다면 처음부터 다시 들려준다 (다시 듣기 감점 없음)
      if (mounted && _phase == _Phase.listening) _startRound();
      return;
    }
    if (!mounted) return;
    if (_session.roundsCleared > 0) await _save();
    await _tts.stop();
    if (mounted) context.pop();
  }

  String _headline() => switch (_session.stars) {
    3 => '기억력 대장이야!',
    2 => '잘했어!',
    _ => '끝까지 했구나, 멋져!',
  };

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inGame = _phase != _Phase.intro && _phase != _Phase.result;
    return GameScaffold(
      title: widget.course?.title('🛒 시장에 가면') ?? '🛒 시장에 가면',
      inGame: inGame || widget.course != null, // 코스 중엔 설명 화면에서도 나가기 확인
      onExitRequested: _onExitRequested,
      top: inGame
          ? _Lives(left: _session.livesLeft, total: _session.lives)
          : null,
      child: _buildPhase(context),
    );
  }

  Widget _buildPhase(BuildContext context) {
    final theme = Theme.of(context);
    switch (_phase) {
      case _Phase.intro:
        return GameIntro(
          emoji: '🛒',
          title: '시장에 가면',
          description: '물건이 하나씩 늘어나요.\n들은 순서대로 그림을 눌러요',
          example: const ExampleBox('👂 사과, 우유  →  👆 🍎 🥛'),
          note: '틀려도 괜찮아요. 기회가 ${MarketConfig.lives}번 있어요',
          onListen: () => _tts.speak(
            '시장에 가면 물건이 하나씩 늘어나요. 들은 순서대로 그림을 눌러요. '
            '틀려도 기회가 두 번 있어요.',
          ),
          onStart: _startRound,
        );

      case _Phase.listening:
        return ListeningView(
          count: _session.chain.length,
          spoken: _spokenIndex,
        );

      case _Phase.input:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('들은 순서대로 눌러요', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            ItemStrip(count: _session.chain.length, items: _input),
            TextButton.icon(
              onPressed: _input.isEmpty ? null : _undo,
              icon: const Icon(Icons.undo_rounded),
              label: const Text('하나 지우기'),
            ),
            const SizedBox(height: 4),
            ItemGrid(items: _session.grid, selected: _input, onTap: _onTap),
          ],
        );

      case _Phase.feedback:
        final over = _session.isOver;
        return FeedbackPanel(
          correct: _lastCorrect,
          message: _message,
          answer: Column(
            children: [
              if (!_lastCorrect) ...[
                Text('정답은 이거였어요', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
              ],
              ItemStrip(count: _gradedChain.length, items: _gradedChain),
            ],
          ),
          levelMessage: over
              ? null
              : _lastCorrect
              ? '🛍️ 다음엔 하나 더 늘어나요!'
              : '❤️ 기회가 ${_session.livesLeft}번 남았어요. 다시 해 봐요!',
          nextLabel: over ? '결과 보기' : '다음',
          onNext: _next,
        );

      case _Phase.result:
        final best = _session.best;
        return GameResultView(
          stars: _session.stars,
          headline: _headline(),
          details: [
            best > 0 ? '물건 $best개까지 기억했어요' : '다음엔 꼭 기억할 수 있어요',
            '성공한 라운드: ${_session.roundsCleared}번',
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

/// 남은 기회 ❤️.
class _Lives extends StatelessWidget {
  const _Lives({required this.left, required this.total});
  final int left;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '기회 $left번 남음',
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < total; i++)
              Opacity(
                opacity: i < left ? 1 : 0.2,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text('❤️', style: TextStyle(fontSize: 28)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 누른(또는 정답) 물건 줄. 빈 자리는 회색 칸.
class ItemStrip extends StatelessWidget {
  const ItemStrip({super.key, required this.count, required this.items});
  final int count;
  final List<Item> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: items.isEmpty
          ? '빈 칸 $count개'
          : items.map((i) => i.name).join(', '),
      child: ExcludeSemantics(
        child: Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.all(3),
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: i < items.length
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest,
                ),
                child: Text(
                  i < items.length ? items[i].emoji : '',
                  style: const TextStyle(fontSize: 28),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 물건 그림판 (4열). 이미 누른 물건은 흐리게.
class ItemGrid extends StatelessWidget {
  const ItemGrid({
    super.key,
    required this.items,
    required this.selected,
    required this.onTap,
  });

  final List<Item> items;
  final List<Item> selected;
  final ValueChanged<Item> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.95,
      children: [
        for (final item in items)
          Opacity(
            opacity: selected.contains(item) ? 0.35 : 1,
            child: TapTile(
              label: item.name,
              color: theme.colorScheme.surfaceContainerHighest,
              onTap: () => onTap(item),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(item.emoji, style: const TextStyle(fontSize: 40)),
                  Text(item.name, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
