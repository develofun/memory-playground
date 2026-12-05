import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/tts_service.dart';
import '../../data/models/profile.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/seed/items_seed.dart';
import '../games/common/game_widgets.dart';
import '../games/market/market_screen.dart' show ItemGrid, ItemStrip;
import 'turn_market_logic.dart';

enum _Phase { setup, handoff, add, listening, recall, miss, result }

/// 함께하기: 한 기기를 번갈아 넘겨받으며 하는 '시장에 가면'.
class TurnMarketScreen extends ConsumerStatefulWidget {
  const TurnMarketScreen({super.key});

  @override
  ConsumerState<TurnMarketScreen> createState() => _TurnMarketScreenState();
}

class _TurnMarketScreenState extends ConsumerState<TurnMarketScreen> {
  late final Profile _profile;
  late final GameRepository _repo;
  late final TtsService _tts;

  // 설정
  TurnMode _mode = TurnMode.coop;
  TurnPlayer _partner = partnerChoices.first;
  int _first = 0; // 0: 아이 먼저, 1: 상대 먼저

  TurnMarketSession? _session;
  _Phase _phase = _Phase.setup;
  final List<Item> _input = [];
  int _spokenIndex = -1;
  bool _justRecalled = false; // 방금 맞게 기억해서 물건을 고르는 중
  int _missedBy = 0;
  List<Item> _missedChain = const [];
  int _previousBest = 0;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _profile = ref.read(currentProfileProvider)!;
    _repo = ref.read(gameRepositoryProvider);
    _tts = ref.read(ttsServiceProvider);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  TurnPlayer get _child => TurnPlayer(_profile.name, _profile.avatar);
  TurnMarketSession get _s => _session!;

  /// 협동 모드 최고 기록 (이 상대와 상관없이).
  int _coopBest() {
    var best = 0;
    for (final r in _repo.sessionsFor(
      _profile.id,
      gameId: TurnMarketConfig.gameId,
    )) {
      if (r['mode'] != TurnMode.coop.name) continue;
      final b = r['bestCorrectLevel'];
      if (b is int && b > best) best = b;
    }
    return best;
  }

  // ───────────────────────── 진행 ─────────────────────────

  void _start() {
    setState(() {
      _session = TurnMarketSession(
        mode: _mode,
        players: [_child, _partner],
        firstPlayer: _first,
      );
      _previousBest = _coopBest();
      _saved = false;
    });
    _showHandoff();
  }

  void _showHandoff() {
    setState(() {
      _input.clear();
      _phase = _Phase.handoff;
    });
    final name = _s.currentPlayer.name;
    _tts.speak(
      _s.chain.isEmpty
          ? '$name 먼저! 물건을 하나 골라요.'
          : '$name 차례! 물건 ${_s.chain.length}개를 기억해요.',
    );
  }

  void _ready() {
    setState(() {
      _justRecalled = false;
      _phase = _s.stage == TurnStage.add ? _Phase.add : _Phase.recall;
    });
  }

  void _onRecallTap(Item item) {
    if (_phase != _Phase.recall ||
        _input.contains(item) ||
        _input.length >= _s.chain.length) {
      return;
    }
    setState(() => _input.add(item));
    if (_input.length == _s.chain.length) {
      Future<void>.delayed(const Duration(milliseconds: 300), _grade);
    }
  }

  void _undo() {
    if (_phase != _Phase.recall || _input.isEmpty) return;
    setState(() => _input.removeLast());
  }

  void _grade() {
    if (!mounted || _phase != _Phase.recall) return;
    final correct = _s.isCorrect(_input);
    final chain = List.of(_s.chain);
    final who = _s.current;
    _s.recordRecall(correct);
    if (correct) {
      if (_s.isOver) {
        _finish();
        return;
      }
      setState(() {
        _justRecalled = true;
        _phase = _Phase.add;
      });
      _tts.speak('${Cheers.correct()} 이제 새 물건을 하나 골라요.');
      return;
    }
    setState(() {
      _missedBy = who;
      _missedChain = chain;
      _phase = _Phase.miss;
    });
    _tts.speak(_missMessage());
  }

  String _missMessage() {
    final name = _s.players[_missedBy].name;
    if (_s.mode == TurnMode.duel) return '아깝다! $name, 기억이 잠깐 숨었네.';
    if (_s.isOver) return '하트를 다 썼어요. 그래도 정말 잘했어요!';
    return '괜찮아요! 하트가 ${_s.hearts}개 남았어요. 이제 ${_s.currentPlayer.name} 차례!';
  }

  Future<void> _onAdd(Item item) async {
    if (_phase != _Phase.add || _s.chain.contains(item)) return;
    _s.addItem(item);
    await _announce();
  }

  /// 고른 사람이 말하듯 지금까지의 줄을 모두 읽어 준다 → 다음 사람이 듣고 기억.
  Future<void> _announce() async {
    setState(() {
      _spokenIndex = -1;
      _phase = _Phase.listening;
    });
    final finished = await _tts.speakSequence(
      _s.speechParts,
      gap: const Duration(milliseconds: 350),
      onItem: (i) {
        if (mounted) setState(() => _spokenIndex = i - 1);
      },
    );
    if (!mounted || !finished || _phase != _Phase.listening) return;
    _showHandoff();
  }

  Future<void> _save() async {
    if (_saved || _session == null || _s.best == 0) return;
    _saved = true;
    await _repo.saveRecord(_s.toRecord(profileId: _profile.id));
  }

  Future<void> _finish() async {
    await _save();
    if (!mounted) return;
    setState(() => _phase = _Phase.result);
    _tts.speak(_resultHeadline());
  }

  void _missNext() => _s.isOver ? _finish() : _showHandoff();

  Future<void> _onExitRequested() async {
    await _tts.stop(); // 확인 창 뒤에서 계속 말하지 않게
    if (!mounted) return;
    if (!await confirmExitGame(context)) {
      // 계속하기: 듣던 중이었다면 처음부터 다시 들려준다 (다시 듣기 감점 없음)
      if (mounted && _phase == _Phase.listening) _announce();
      return;
    }
    if (!mounted) return;
    await _save();
    await _tts.stop();
    if (mounted) context.pop();
  }

  String _resultHeadline() {
    final s = _s;
    if (s.mode == TurnMode.coop) {
      if (s.completed) return '그림판 물건을 모두 기억했어요! 최고의 팀!';
      if (s.best > _previousBest && _previousBest > 0) {
        return '새 기록! 둘이 합쳐 ${s.best}개까지 이어 갔어요!';
      }
      return s.best > 0 ? '둘이 합쳐 ${s.best}개까지 이어 갔어요!' : '다음엔 더 길게 이어 가 봐요!';
    }
    if (s.winner == null) return '둘 다 모두 기억했어요! 무승부!';
    final winner = s.players[s.winner!];
    return s.winner == 0
        ? '${winner.name} 승리! 기억력 대장!'
        : '${winner.name} 승리! ${_child.name}, 다음 판에 다시 도전해요!';
  }

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inGame = _phase != _Phase.setup && _phase != _Phase.result;
    return GameScaffold(
      title: '🤝 번갈아 시장에 가면',
      inGame: inGame,
      onExitRequested: _onExitRequested,
      top: inGame ? _PlayersBar(session: _s) : null,
      child: _buildPhase(context),
    );
  }

  Widget _buildPhase(BuildContext context) {
    final theme = Theme.of(context);
    switch (_phase) {
      case _Phase.setup:
        return _setup(context);

      case _Phase.handoff:
        final p = _s.currentPlayer;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(p.emoji, style: const TextStyle(fontSize: 96)),
            Text('${p.name} 차례!', style: theme.textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text(
              _s.chain.isEmpty
                  ? '기기를 받고, 물건을 하나 골라요'
                  : '기기를 받고, 물건 ${_s.chain.length}개를 순서대로 눌러요',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(220, 64),
                textStyle: theme.textTheme.titleLarge,
              ),
              onPressed: _ready,
              icon: const Icon(Icons.pan_tool_alt_rounded),
              label: const Text('준비됐어요'),
            ),
          ],
        );

      case _Phase.recall:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_s.currentPlayer.name}, 들은 순서대로 눌러요',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ItemStrip(count: _s.chain.length, items: _input),
            TextButton.icon(
              onPressed: _input.isEmpty ? null : _undo,
              icon: const Icon(Icons.undo_rounded),
              label: const Text('하나 지우기'),
            ),
            const SizedBox(height: 4),
            ItemGrid(items: _s.grid, selected: _input, onTap: _onRecallTap),
          ],
        );

      case _Phase.add:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_justRecalled)
              Text('🎉 맞았어요!', style: theme.textTheme.headlineSmall),
            Text(
              '${_s.currentPlayer.name}, 새 물건을 하나 골라요',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text('고른 물건은 다음 사람이 기억해야 해요', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            ItemGrid(items: _s.grid, selected: _s.chain, onTap: _onAdd),
          ],
        );

      case _Phase.listening:
        return ListeningView(count: _s.chain.length, spoken: _spokenIndex);

      case _Phase.miss:
        return FeedbackPanel(
          correct: false,
          message: _missMessage(),
          answer: Column(
            children: [
              Text('정답은 이거였어요', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              ItemStrip(count: _missedChain.length, items: _missedChain),
            ],
          ),
          nextLabel: _s.isOver ? '결과 보기' : '다음',
          onNext: _missNext,
        );

      case _Phase.result:
        return _result(context);
    }
  }

  Widget _setup(BuildContext context) {
    final theme = Theme.of(context);
    Widget section(String text) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: theme.textTheme.titleLarge),
    );
    final best = _coopBest();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🛒🤝', style: TextStyle(fontSize: 64)),
        Text('번갈아 시장에 가면', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          '지금까지 나온 물건을 순서대로 누르고,\n새 물건을 하나 더해서 기기를 넘겨요',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        section('누구랑 할까요?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final p in partnerChoices)
              ChoiceChip(
                label: Text('${p.emoji} ${p.name}'),
                selected: _partner == p,
                onSelected: (_) => setState(() => _partner = p),
              ),
          ],
        ),
        section('어떻게 할까요?'),
        SegmentedButton<TurnMode>(
          segments: const [
            ButtonSegment(value: TurnMode.coop, label: Text('🤝 협동')),
            ButtonSegment(value: TurnMode.duel, label: Text('⚔️ 대결')),
          ],
          selected: {_mode},
          onSelectionChanged: (v) => setState(() => _mode = v.first),
        ),
        const SizedBox(height: 8),
        Text(
          _mode == TurnMode.coop
              ? '하트 ${TurnMarketConfig.coopHearts}개를 같이 써요. 둘이 합쳐 얼마나 길게 갈까요?'
                    '${best > 0 ? '\n🏅 최고 기록: $best개' : ''}'
              : '먼저 틀리는 사람이 져요!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        section('누가 먼저?'),
        SegmentedButton<int>(
          segments: [
            ButtonSegment(
              value: 0,
              label: Text('${_child.emoji} ${_child.name}'),
            ),
            ButtonSegment(
              value: 1,
              label: Text('${_partner.emoji} ${_partner.name}'),
            ),
          ],
          selected: {_first},
          onSelectionChanged: (v) => setState(() => _first = v.first),
        ),
        const SizedBox(height: 28),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(220, 64),
            textStyle: theme.textTheme.titleLarge,
          ),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('시작!'),
        ),
      ],
    );
  }

  Widget _result(BuildContext context) {
    final theme = Theme.of(context);
    final s = _s;
    final emoji = s.mode == TurnMode.coop
        ? (s.completed ? '🎊' : '🤝')
        : (s.winner == null ? '🤝' : '🏆');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 88)),
        if (s.winner != null)
          Text(
            s.players[s.winner!].emoji,
            style: const TextStyle(fontSize: 56),
          ),
        Text(
          _resultHeadline(),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        if (s.best > 0)
          Text('가장 길게 기억한 줄: ${s.best}개', style: theme.textTheme.titleMedium),
        for (var i = 0; i < 2; i++)
          Text(
            '${s.players[i].emoji} ${s.players[i].name}: '
            '${s.recalls[i]}번 기억 성공',
            style: theme.textTheme.titleMedium,
          ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(150, 60)),
              onPressed: () => setState(() => _phase = _Phase.setup),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('방식 바꾸기'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(150, 60)),
              onPressed: _start,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('한 번 더'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => context.go('/home'),
          icon: const Icon(Icons.home_rounded),
          label: const Text('홈으로'),
        ),
      ],
    );
  }
}

/// 두 사람(지금 차례 강조) + 협동 하트 + 줄 길이.
class _PlayersBar extends StatelessWidget {
  const _PlayersBar({required this.session});
  final TurnMarketSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = session;
    Widget player(int i) {
      final p = s.players[i];
      final active = i == s.current && !s.isOver;
      return Semantics(
        label: '${p.name}${active ? ' 차례' : ''}',
        child: ExcludeSemantics(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: active
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
              border: active
                  ? Border.all(color: theme.colorScheme.primary, width: 2)
                  : null,
            ),
            child: Text(
              '${p.emoji} ${p.name}',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            player(0),
            const SizedBox(width: 8),
            const Text('↔️', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            player(1),
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          label: s.mode == TurnMode.coop
              ? '하트 ${s.hearts}개, 줄 ${s.chain.length}개'
              : '줄 ${s.chain.length}개',
          child: ExcludeSemantics(
            child: Text(
              '${s.mode == TurnMode.coop ? '${'❤️' * s.hearts}${'🤍' * (TurnMarketConfig.coopHearts - s.hearts)}   ' : ''}'
              '🛒 ${s.chain.length}개',
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
      ],
    );
  }
}
