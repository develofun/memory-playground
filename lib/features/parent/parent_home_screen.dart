import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/backup.dart';
import '../../core/reminder.dart';
import '../../shared/widgets/page_frame.dart';
import 'backup_screen.dart';

class ParentHomeScreen extends StatefulWidget {
  const ParentHomeScreen({super.key, this.now});

  /// 테스트용 현재 시각.
  final DateTime? now;

  @override
  State<ParentHomeScreen> createState() => _ParentHomeScreenState();
}

class _ParentHomeScreenState extends State<ParentHomeScreen> {
  Future<void> _openBackup() async {
    await context.push('/parent/backup');
    if (mounted) setState(() {}); // 백업 안내 다시 계산
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = BackupService.lastBackupAt();
    final reminder = backupReminder(
      lastBackupAt: last,
      hasRecords: BackupService.hasRecords(),
      now: widget.now ?? DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('부모님 메뉴')),
      body: PageFrame(
        child: ListView(
          children: [
            if (reminder != null)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                color: theme.colorScheme.errorContainer,
                child: ListTile(
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  title: Text(
                    reminder,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  subtitle: Text(
                    '앱을 지우거나 폰을 바꾸면 기록이 사라져요',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  trailing: FilledButton(
                    onPressed: _openBackup,
                    child: const Text('지금 백업'),
                  ),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('아이 프로필 관리'),
              subtitle: const Text('이름·아바타 고치기, 삭제'),
              onTap: () => context.push('/parent/profiles'),
            ),
            ListTile(
              leading: const Icon(Icons.record_voice_over_outlined),
              title: const Text('소리 설정'),
              subtitle: const Text('말하기 속도, 한국어·영어 음성 점검'),
              onTap: () => context.push('/parent/settings'),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('놀이 알림'),
              subtitle: Text(
                ReminderSettings.enabled
                    ? '켜짐 · ${formatReminderTime(ReminderSettings.minutes)}'
                    : '꺼짐',
              ),
              onTap: () async {
                await context.push('/parent/reminder');
                if (mounted) setState(() {});
              },
            ),
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('백업과 복원'),
              subtitle: Text(
                last == null
                    ? '백업 파일 만들기·불러오기'
                    : '마지막 백업: ${formatBackupDate(last)}',
              ),
              onTap: _openBackup,
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: const Text('기록 보기'),
              subtitle: const Text('게임별 기억력 그래프, 연속 일수, 자주 틀리는 단어'),
              onTap: () => context.push('/parent/stats'),
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: const Text('영어 단어 관리'),
              subtitle: const Text('하루 새 단어 수, 학원 단어 추가, 기본 단어 켜고 끄기'),
              onTap: () => context.push('/parent/words'),
            ),
            ListTile(
              leading: const Icon(Icons.style_outlined),
              title: const Text('놀이 미션 카드'),
              subtitle: const Text('완료 기록, 전체 카드 보기'),
              onTap: () => context.push('/parent/missions'),
            ),
          ],
        ),
      ),
    );
  }
}
