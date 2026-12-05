import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/rewards.dart';
import '../../core/tts_service.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/sticker_repository.dart';
import '../../data/seed/items_seed.dart';
import '../../shared/widgets/page_frame.dart';

/// 스티커북: 오늘의 코스 달력 도장 + 모은 스티커 도감.
class StickersScreen extends ConsumerStatefulWidget {
  const StickersScreen({super.key});

  @override
  ConsumerState<StickersScreen> createState() => _StickersScreenState();
}

class _StickersScreenState extends ConsumerState<StickersScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    ref.watch(rewardsVersionProvider);
    final profile = ref.watch(currentProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final repo = ref.read(stickerRepositoryProvider);
    final days = repo.courseDays(profile.id);
    final awards = repo.awardsFor(profile.id);
    final counts = <String, int>{};
    for (final a in awards) {
      counts[a.emoji] = (counts[a.emoji] ?? 0) + 1;
    }
    final streak = currentStreak(days, DateTime.now());
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('⭐ ${profile.name}의 스티커북')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      streak > 0 ? '🔥 연속 $streak일째!' : '오늘의 코스를 하면 도장을 받아요',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    _MonthCalendar(
                      month: _month,
                      stamped: days,
                      onPrev: () => setState(
                        () => _month = DateTime(_month.year, _month.month - 1),
                      ),
                      onNext: () => setState(
                        () => _month = DateTime(_month.year, _month.month + 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '🎒 내 스티커 ${counts.length} / ${stickerCatalog.length}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final s in stickerCatalog)
                  _StickerCell(sticker: s, count: counts[s.emoji] ?? 0),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StickerCell extends ConsumerWidget {
  const _StickerCell({required this.sticker, required this.count});
  final Item sticker;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final owned = count > 0;
    return MergeSemantics(
      child: Semantics(
        button: owned,
        label: owned ? sticker.name : '아직 없는 스티커',
        child: Material(
          color: owned
              ? scheme.tertiaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: !owned
                ? null
                : () {
                    ref.read(ttsServiceProvider).speak(sticker.name);
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              sticker.emoji,
                              style: const TextStyle(fontSize: 120),
                            ),
                            Text(
                              sticker.name,
                              style: Theme.of(ctx).textTheme.headlineMedium,
                            ),
                            if (count > 1) Text('$count장 모았어요'),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('닫기'),
                          ),
                        ],
                      ),
                    );
                  },
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      owned ? sticker.emoji : '❔',
                      style: TextStyle(
                        fontSize: 34,
                        color: owned ? null : scheme.outline,
                      ),
                    ),
                  ),
                  if (count > 1)
                    Positioned(
                      right: 4,
                      bottom: 2,
                      child: Text(
                        '×$count',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 한 달 달력. 코스를 끝낸 날에 ⭐ 도장.
class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.stamped,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final Set<DateTime> stamped;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = dateOnly(DateTime.now());
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = DateTime(month.year, month.month, 1).weekday % 7; // 일요일=0
    final stampCount = stamped
        .where((d) => d.year == month.year && d.month == month.month)
        .length;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: '지난달',
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              '${month.year}년 ${month.month}월 · 도장 $stampCount개',
              style: theme.textTheme.titleMedium,
            ),
            IconButton(
              tooltip: '다음 달',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: [
            for (final w in ['일', '월', '화', '수', '목', '금', '토'])
              Center(child: Text(w, style: theme.textTheme.labelLarge)),
            for (var i = 0; i < leading; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysInMonth; d++)
              _dayCell(theme, DateTime(month.year, month.month, d), today),
          ],
        ),
      ],
    );
  }

  Widget _dayCell(ThemeData theme, DateTime day, DateTime today) {
    final done = stamped.contains(day);
    return Semantics(
      label: '${day.month}월 ${day.day}일${done ? ' 도장' : ''}',
      child: ExcludeSemantics(
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: day == today
                ? Border.all(color: theme.colorScheme.primary, width: 2)
                : null,
          ),
          child: Center(
            child: done
                ? const Text('⭐', style: TextStyle(fontSize: 22))
                : Text('${day.day}', style: theme.textTheme.bodyMedium),
          ),
        ),
      ),
    );
  }
}
