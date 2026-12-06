import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/rewards.dart';
import '../../data/models/profile.dart';
import '../../data/repositories/game_repository.dart';
import '../../data/repositories/mission_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/sticker_repository.dart';
import '../../data/repositories/word_repository.dart';
import '../../shared/widgets/page_frame.dart';
import '../games/game_catalog.dart';
import '../together/turn_market_logic.dart';
import 'stats_logic.dart';

/// 그래프를 그리는 게임과 단계 이름 (숫자 5개, 5단계 …).
const _chartGames = [
  ('digit_backward', '숫자 ', '개'),
  ('market', '물건 ', '개'),
  ('instruction', '', '단계'),
];

/// 부모 메뉴 > 기록 보기: 한 페이지에 요약, 게임별 그래프, 영어 단어, 미션·함께하기.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key, this.now});

  /// 테스트용 현재 시각.
  final DateTime? now;

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  String? _profileId;
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(profilesProvider);
    if (profiles.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('기록 보기')),
        body: const Center(child: Text('아이 프로필을 먼저 만들어 주세요')),
      );
    }
    final current = ref.watch(currentProfileIdProvider);
    final profile =
        profiles.where((p) => p.id == (_profileId ?? current)).firstOrNull ??
        profiles.first;

    return Scaffold(
      appBar: AppBar(title: Text('${profile.name}의 기록')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profiles.length > 1) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final p in profiles)
                    ChoiceChip(
                      label: Text('${p.avatar} ${p.name}'),
                      selected: p.id == profile.id,
                      onSelected: (_) => setState(() => _profileId = p.id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Align(
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 7, label: Text('최근 7일')),
                  ButtonSegment(value: 30, label: Text('최근 30일')),
                ],
                selected: {_days},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _days = s.first),
              ),
            ),
            const SizedBox(height: 12),
            ..._sections(context, profile),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, Profile profile) {
    final now = widget.now ?? DateTime.now();
    final stats = RecordStats(
      ref.read(gameRepositoryProvider).sessionsFor(profile.id),
      now: now,
      days: _days,
    );
    final streak = currentStreak(
      ref.read(stickerRepositoryProvider).courseDays(profile.id),
      now,
    );
    final words = ref.watch(wordsProvider);
    final progress = ref
        .read(wordProgressRepositoryProvider)
        .allFor(profile.id);
    final english = stats.game('english');
    final together = stats.togetherCounts(TurnMarketConfig.gameId);
    final theme = Theme.of(context);

    return [
      _Section(
        title: '요약',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              streak > 0 ? '🔥 오늘의 코스 연속 $streak일' : '🔥 오늘의 코스 연속 기록 없음',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text('최근 $_days일 중 ${stats.activeDays}일 놀았어요'),
            Text('오늘의 코스 완료 ${stats.count(courseGameId)}번'),
          ],
        ),
      ),
      for (final (id, prefix, suffix) in _chartGames)
        _GameCard(
          info: gameCatalog.firstWhere((g) => g.id == id),
          stats: stats.game(id),
          days: stats.dayList,
          unit: (n) => '$prefix$n$suffix',
        ),
      _Section(
        title: '🔤 영어 단어',
        trailing: _accuracyText(english),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '이 기간 ${english.plays}번 공부 · '
              '익힌 단어 ${progress.values.where((p) => p.mastered).length}개 · '
              '배우는 중 ${progress.values.where((p) => !p.mastered).length}개',
            ),
            const SizedBox(height: 8),
            Text('자주 틀리는 단어 (지금까지)', style: theme.textTheme.titleSmall),
            ...switch (frequentlyWrong(progress, words.byId)) {
              [] => [const Text('아직 틀린 단어가 없어요')],
              final list => [
                for (final w in list)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Text(
                      w.word.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text('${w.word.english} · ${w.word.korean}'),
                    trailing: Text(
                      '틀림 ${w.progress.wrongCount} · 맞힘 ${w.progress.correctCount}',
                    ),
                  ),
              ],
            },
          ],
        ),
      ),
      _Section(
        title: '🤝 미션 · 함께하기',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '놀이 미션 ${stats.count(missionGameId)}번 완료 '
              '(지금까지 ${ref.read(missionRepositoryProvider).logFor(profile.id).length}번)',
            ),
            Text('번갈아 시장에 가면: 협동 ${together.coop}판 · 대결 ${together.duel}판'),
            if (profile.id == ref.read(currentProfileIdProvider))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push('/parent/missions'),
                  child: const Text('미션 기록 자세히'),
                ),
              ),
          ],
        ),
      ),
    ];
  }
}

String? _accuracyText(GameStats s) => switch (s.accuracy) {
  null => null,
  final a => '정답률 ${(a * 100).round()}%',
};

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final String? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
                if (trailing != null)
                  Text(trailing!, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.info,
    required this.stats,
    required this.days,
    required this.unit,
  });

  final GameInfo info;
  final GameStats stats;
  final List<DateTime> days;
  final String Function(int) unit;

  @override
  Widget build(BuildContext context) {
    final best = stats.best;
    return _Section(
      title: '${info.emoji} ${info.title}',
      trailing: _accuracyText(stats),
      child: stats.plays == 0
          ? const Text('이 기간에는 기록이 없어요')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${stats.plays}판 · 최고 ${best == null ? '-' : unit(best)}'),
                const SizedBox(height: 8),
                if (stats.daily.isNotEmpty)
                  Semantics(
                    label:
                        '날짜별 최고 기록: ${[for (final d in stats.daily) '${d.day.month}/${d.day.day} ${unit(d.best)}'].join(', ')}',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: 160,
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _BestLinePainter(
                            days: days,
                            points: stats.daily,
                            color: info.color,
                            textStyle: Theme.of(context).textTheme.bodySmall!,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// 날짜별 최고 단계 꺾은선. 가로축은 기간의 모든 날, 점은 기록이 있는 날만.
class _BestLinePainter extends CustomPainter {
  _BestLinePainter({
    required this.days,
    required this.points,
    required this.color,
    required this.textStyle,
  });

  final List<DateTime> days;
  final List<DayBest> points;
  final Color color;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0, bottom = 28.0, top = 8.0, right = 12.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    final maxY = max(3, points.map((p) => p.best).reduce(max) + 1);
    final step = maxY <= 8 ? 1 : 2;

    double x(int i) =>
        left + (days.length == 1 ? w / 2 : w * i / (days.length - 1));
    double y(num v) => top + h * (1 - v / maxY);

    void label(String text, Offset at, {bool center = false}) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        at - Offset(center ? tp.width / 2 : tp.width, tp.height / 2),
      );
    }

    // 가로 눈금선과 세로축 숫자
    final grid = Paint()
      ..color = textStyle.color!.withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (var v = 0; v <= maxY; v += step) {
      canvas.drawLine(Offset(left, y(v)), Offset(left + w, y(v)), grid);
      label('$v', Offset(left - 6, y(v)));
    }

    // 날짜: 7일은 모두, 30일은 5일 간격 + 마지막 날
    final every = days.length <= 7 ? 1 : 5;
    for (var i = 0; i < days.length; i++) {
      final isLast = i == days.length - 1;
      if (i % every != 0 && !isLast) continue;
      if (!isLast && days.length - 1 - i < every && every > 1) continue;
      label(
        '${days[i].month}/${days[i].day}',
        Offset(x(i), size.height - bottom / 2),
        center: true,
      );
    }

    final index = {for (var i = 0; i < days.length; i++) days[i]: i};
    final offsets = [
      for (final p in points)
        if (index[p.day] case final i?) Offset(x(i), y(p.best)),
    ];
    if (offsets.length > 1) {
      canvas.drawPath(
        Path()..addPolygon(offsets, false),
        Paint()
          ..color = color
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }
    final dot = Paint()..color = color;
    for (final o in offsets) {
      canvas.drawCircle(o, 5, dot);
    }
  }

  @override
  bool shouldRepaint(_BestLinePainter old) =>
      old.days != days || old.points != points || old.color != color;
}
