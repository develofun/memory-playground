import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/mission_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/seed/missions_seed.dart';
import '../../shared/widgets/page_frame.dart';

/// 부모 메뉴 > 놀이 미션 카드: 지금 아이의 완료 기록과 전체 카드 목록.
class MissionsLogScreen extends ConsumerWidget {
  const MissionsLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final theme = Theme.of(context);
    if (profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('놀이 미션 카드')),
        body: const Center(child: Text('아이 프로필을 먼저 골라 주세요')),
      );
    }
    final repo = ref.read(missionRepositoryProvider);
    final log = repo.logFor(profile.id).reversed.toList();
    final counts = <String, int>{};
    for (final l in log) {
      counts[l.mission.id] = (counts[l.mission.id] ?? 0) + 1;
    }
    final current = repo.current(profile.id);
    String date(DateTime t) => '${t.month}/${t.day}';

    return Scaffold(
      appBar: AppBar(title: Text('${profile.name}의 놀이 미션')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            ListTile(
              title: Text(
                '완료한 미션 ${log.length}번',
                style: theme.textTheme.titleLarge,
              ),
              subtitle: Text(
                current == null
                    ? '아이 화면: 함께하기 > 놀이 미션 카드에서 카드를 뽑아요. '
                          '미션을 마치면 [다 했어요!]를 눌러 곱셈 잠금을 풀어 주세요.'
                    : '지금 뽑아 둔 카드: ${current.emoji} ${current.title}',
              ),
            ),
            if (log.isNotEmpty) ...[
              const Divider(),
              const ListTile(title: Text('최근 기록')),
              for (final l in log.take(20))
                ListTile(
                  dense: true,
                  leading: Text(
                    l.mission.emoji,
                    style: const TextStyle(fontSize: 24),
                  ),
                  title: Text(l.mission.title),
                  trailing: Text(date(l.completedAt)),
                ),
            ],
            const Divider(),
            ListTile(title: Text('전체 카드 ${missions.length}장')),
            for (final m in missions)
              ListTile(
                leading: Text(m.emoji, style: const TextStyle(fontSize: 28)),
                title: Text(m.title),
                subtitle: Text(m.description),
                trailing: counts[m.id] == null
                    ? null
                    : Text('${counts[m.id]}번'),
              ),
          ],
        ),
      ),
    );
  }
}
