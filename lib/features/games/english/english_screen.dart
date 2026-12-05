import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/spaced_repetition.dart';
import '../../../core/tts_service.dart';
import '../../../data/models/profile.dart';
import '../../../data/models/word.dart';
import '../../../data/repositories/game_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/word_repository.dart';
import '../../../data/seed/items_seed.dart';
import '../common/game_widgets.dart';
import '../common/rewards_ui.dart';
import 'english_logic.dart';

enum _Phase { intro, learn, quiz, result }

/// 영어 단어: 새 단어 카드로 익히고, 소리를 듣고 그림을 고르는 퀴즈로 복습.
class EnglishScreen extends ConsumerStatefulWidget {
  const EnglishScreen({super.key, this.course});

  /// 오늘의 코스 안에서 실행될 때만 있음.
  final CourseHooks? course;

  @override
  ConsumerState<EnglishScreen> createState() => _EnglishScreenState();
}

class _EnglishScreenState extends ConsumerState<EnglishScreen> {
  Item? _reward; // 이번 판에서 받은 스티커
  late final Profile _profile;
  late final GameRepository _repo;
  late final WordProgressRepository _progressRepo;
  late final TtsService _tts;
  late WordLibrary _library;
  late StudyPlan _plan;
  EnglishSession? _session;

  _Phase _phase = _Phase.intro;
  int _cardIndex = 0;
  int _speechToken = 0;

  // 퀴즈 문항 상태
  List<WordItem> _choices = const [];
  WordItem? _picked;

  @override
  void initState() {
    super.initState();
    _profile = ref.read(currentProfileProvider)!;
    _repo = ref.read(gameRepositoryProvider);
    _progressRepo = ref.read(wordProgressRepositoryProvider);
    _tts = ref.read(ttsServiceProvider);
    _refreshPlan();
  }

  void _refreshPlan() {
    _library = ref.read(wordsProvider);
    _plan = SpacedRepetition.plan(
      orderedWordIds: [for (final w in _library.active) w.id],
      progress: _progressRepo.allFor(_profile.id),
      now: DateTime.now(),
      newPerDay: ref.read(newWordsPerDayProvider),
    );
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  List<WordItem> _words(List<String> ids) => [
    for (final id in ids) ?_library.byId(id),
  ];

  // ───────────────────────── 진행 ─────────────────────────

  void _start({bool practice = false}) {
    final List<WordItem> newWords;
    final List<WordItem> reviews;
    if (practice) {
      // 이미 배운 단어 중에서 무작위로 (진도에는 반영 안 함)
      final learned = _words(_progressRepo.allFor(_profile.id).keys.toList())
        ..shuffle(Random());
      newWords = const [];
      reviews = learned.take(EnglishConfig.practiceWords).toList();
    } else {
      newWords = _words(_plan.newWordIds);
      reviews = _words(_plan.reviewWordIds);
    }
    _session = EnglishSession(
      newWords: newWords,
      reviews: reviews,
      pool: _library.active,
      practice: practice,
    );
    if (newWords.isNotEmpty) {
      setState(() {
        _cardIndex = 0;
        _phase = _Phase.learn;
      });
      _showCard();
    } else {
      _startQuiz();
    }
  }

  /// 익히기 카드: 진도에 '처음 본 날'을 저장하고 단어 → 뜻 → 예문을 읽어 준다.
  Future<void> _showCard() async {
    final word = _session!.newWords[_cardIndex];
    if (!_session!.practice) {
      await _progressRepo.save(
        _profile.id,
        SpacedRepetition.introduce(word.id, DateTime.now()),
      );
    }
    await _speakCard(word);
  }

  Future<void> _speakCard(WordItem word) async {
    final token = ++_speechToken;
    await _tts.speak(word.english, lang: TtsLang.en);
    if (!mounted || token != _speechToken) return;
    await _tts.speak(word.korean);
    if (!mounted || token != _speechToken || word.example == null) return;
    await _tts.speak(word.example!, lang: TtsLang.en);
  }

  void _nextCard() {
    _speechToken++;
    if (_cardIndex + 1 < _session!.newWords.length) {
      setState(() => _cardIndex++);
      _showCard();
    } else {
      _startQuiz();
    }
  }

  void _startQuiz() {
    if (_session!.isFinished) {
      _finish();
      return;
    }
    final word = _session!.current.word;
    setState(() {
      _choices = _session!.choicesFor(word);
      _picked = null;
      _phase = _Phase.quiz;
    });
    _speakQuestion();
  }

  Future<void> _speakQuestion() async {
    _speechToken++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted || _picked != null) return;
    await _tts.speak(_session!.current.word.english, lang: TtsLang.en);
  }

  Future<void> _pick(WordItem choice) async {
    if (_picked != null) return;
    final session = _session!;
    final word = session.current.word;
    final correct = choice.id == word.id;
    setState(() => _picked = choice);

    final isFirst = session.answer(correct);
    if (isFirst && !session.practice) {
      final all = _progressRepo.allFor(_profile.id);
      final before =
          all[word.id] ?? SpacedRepetition.introduce(word.id, DateTime.now());
      await _progressRepo.save(
        _profile.id,
        SpacedRepetition.review(before, correct, DateTime.now()),
      );
    }
    final token = ++_speechToken;
    if (correct) {
      await _tts.speak(Cheers.correct());
    } else {
      await _tts.speak('정답은');
    }
    if (!mounted || token != _speechToken) return;
    await _tts.speak(word.english, lang: TtsLang.en);
    if (!mounted || token != _speechToken) return;
    await _tts.speak(word.korean);
  }

  Future<void> _finish() async {
    final session = _session!;
    await _repo.saveRecord(session.toRecord(profileId: _profile.id));
    _reward = await awardStarsSticker(
      ref,
      profileId: _profile.id,
      stars: session.stars,
      course: widget.course,
    );
    if (!mounted) return;
    setState(() => _phase = _Phase.result);
    _tts.speak(
      '별 ${session.stars}개! ${_headline()}'
      '${_reward == null ? '' : ' 새 스티커, ${_reward!.name}!'}',
    );
  }

  void _backToIntro() {
    setState(() {
      _refreshPlan();
      _session = null;
      _phase = _Phase.intro;
    });
  }

  Future<void> _onExitRequested() async {
    await _tts.stop(); // 확인 창 뒤에서 계속 말하지 않게
    if (!mounted || !await confirmExitGame(context) || !mounted) return;
    final session = _session;
    if (session != null && session.wordCount > 0 && !session.isFinished) {
      await _repo.saveRecord(session.toRecord(profileId: _profile.id));
    }
    await _tts.stop();
    if (mounted) context.pop();
  }

  String _headline() => switch (_session?.stars ?? 1) {
    3 => 'Great job! 정말 잘했어!',
    2 => 'Good job! 잘했어!',
    _ => '끝까지 했구나, 멋져!',
  };

  // ───────────────────────── 화면 ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final inGame = _phase == _Phase.learn || _phase == _Phase.quiz;
    final session = _session;
    Widget? top;
    if (session != null && _phase == _Phase.learn) {
      top = Chip(
        avatar: const Text('📖'),
        label: Text('새 단어 ${_cardIndex + 1} / ${session.newWords.length}'),
      );
    } else if (session != null && _phase == _Phase.quiz) {
      top = Chip(
        avatar: const Text('🎧'),
        label: Text(
          '퀴즈 ${min(session.index + (_picked == null ? 1 : 0), session.queue.length)} / ${session.queue.length}',
        ),
      );
    }
    return GameScaffold(
      title: widget.course?.title('🔤 영어 단어') ?? '🔤 영어 단어',
      inGame: inGame || widget.course != null, // 코스 중엔 설명 화면에서도 나가기 확인
      onExitRequested: _onExitRequested,
      top: top,
      child: _buildPhase(context),
    );
  }

  Widget _buildPhase(BuildContext context) {
    switch (_phase) {
      case _Phase.intro:
        return _plan.isEmpty ? _doneForToday(context) : _intro();
      case _Phase.learn:
        return _learnCard(context, _session!.newWords[_cardIndex]);
      case _Phase.quiz:
        return _quiz(context);
      case _Phase.result:
        return _result();
    }
  }

  Widget _intro() {
    final parts = [
      if (_plan.newWordIds.isNotEmpty) '새 단어 ${_plan.newWordIds.length}개',
      if (_plan.reviewWordIds.isNotEmpty) '복습 ${_plan.reviewWordIds.length}개',
    ];
    return GameIntro(
      emoji: '🔤',
      title: '오늘의 영어',
      description: parts.join(' · '),
      example: const ExampleBox('👂 "apple"  →  👆 🍎'),
      note: '소리를 잘 듣고 그림을 골라요',
      onListen: () =>
          _tts.speak('새 단어는 그림 카드로 먼저 익혀요. 그다음 영어 소리를 듣고 맞는 그림을 골라요.'),
      onStart: _start,
    );
  }

  Widget _doneForToday(BuildContext context) {
    final theme = Theme.of(context);
    final hasLearned = _progressRepo.allFor(_profile.id).isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🎉', style: TextStyle(fontSize: 80)),
        Text('오늘 영어 공부 끝!', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          '내일 또 복습하면 오래 기억할 수 있어요',
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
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
            if (hasLearned)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(160, 60)),
                onPressed: () => _start(practice: true),
                icon: const Icon(Icons.fitness_center_rounded),
                label: const Text('더 연습하기'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _learnCard(BuildContext context, WordItem word) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(word.emoji, style: const TextStyle(fontSize: 110)),
        Text(
          word.english,
          style: theme.textTheme.displayMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        Text(word.korean, style: theme.textTheme.headlineSmall),
        if (word.example != null) ...[
          const SizedBox(height: 16),
          ExampleBox('💬 ${word.example}'),
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: () => _speakCard(word),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('다시 듣기'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: _nextCard,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('다음'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quiz(BuildContext context) {
    final theme = Theme.of(context);
    final session = _session!;
    final answered = _picked != null;
    // 답한 뒤에는 세션 index가 이미 넘어갔으므로 정답은 고른 문항 기준으로 찾는다.
    final word = answered
        ? session.queue[session.index - 1].word
        : session.current.word;
    final correct = answered && _picked!.id == word.id;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!answered) ...[
          IconButton.filledTonal(
            iconSize: 56,
            tooltip: '다시 듣기',
            onPressed: _speakQuestion,
            icon: const Icon(Icons.volume_up_rounded),
          ),
          const SizedBox(height: 8),
          Text('무슨 그림일까요?', style: theme.textTheme.headlineSmall),
        ] else ...[
          Text(correct ? '🎉' : '🤗', style: const TextStyle(fontSize: 56)),
          Text(
            '${word.emoji} ${word.english}',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          Text(word.korean, style: theme.textTheme.titleLarge),
        ],
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              for (final c in _choices)
                TapTile(
                  label: c.english,
                  color: !answered
                      ? null
                      : c.id == word.id
                      ? const Color(0xFF3CB878).withValues(alpha: 0.35)
                      : c.id == _picked!.id
                      ? const Color(0xFFF2994A).withValues(alpha: 0.35)
                      : null,
                  onTap: () => _pick(c),
                  child: Center(
                    child: Text(c.emoji, style: const TextStyle(fontSize: 64)),
                  ),
                ),
            ],
          ),
        ),
        if (answered) ...[
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(200, 64),
              textStyle: theme.textTheme.titleLarge,
            ),
            onPressed: _startQuiz,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(session.isFinished ? '결과 보기' : '다음'),
          ),
        ],
      ],
    );
  }

  Widget _result() {
    final session = _session!;
    return GameResultView(
      stars: session.stars,
      headline: _headline(),
      details: [
        '처음에 맞힌 단어: ${session.firstTryCorrect} / ${session.wordCount}',
        if (session.newWords.isNotEmpty)
          '새로 배운 단어: ${session.newWords.map((w) => w.english).join(', ')}',
        if (session.practice) '(연습이라 복습 일정은 그대로예요)',
      ],
      onRetry: _backToIntro,
      onHome: () => context.go('/home'),
      reward: _reward == null ? null : StickerRewardBanner(sticker: _reward!),
      next: widget.course?.onNext,
    );
  }
}
