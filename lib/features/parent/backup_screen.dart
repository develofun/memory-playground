import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/backup.dart';
import '../../core/reminder.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/sticker_repository.dart';
import '../../data/repositories/word_repository.dart';
import '../../shared/widgets/page_frame.dart';

String formatBackupDate(DateTime t) => '${t.year}년 ${t.month}월 ${t.day}일';

/// 부모 메뉴 > 백업과 복원: 백업 파일 만들기 / 불러오기.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final saved = await FilePicker.saveFile(
        fileName: BackupService.fileName(now),
        bytes: utf8.encode(BackupService.exportJson(now: now)),
        mimeType: 'application/json',
        dialogTitle: '백업 파일 저장',
      );
      // 웹은 바로 다운로드되고 결과를 알려 주지 않아 항상 null. 앱에서 null이면 저장 창에서 취소.
      if (saved == null && !kIsWeb) return;
      await BackupService.markBackedUp(now);
      if (mounted) _toast(kIsWeb ? '백업 파일을 내려받았어요' : '백업 파일을 저장했어요');
    } on PlatformException catch (e) {
      if (mounted) _toast('저장하지 못했어요 (${e.message ?? e.code})');
    } catch (e) {
      if (mounted) _toast('저장하지 못했어요 ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(dialogTitle: '백업 파일 고르기');
      if (files.isEmpty || !mounted) return;
      final BackupData data;
      try {
        data = BackupService.parse(
          utf8.decode(await files.first.readAsBytes()),
        );
      } on BackupException catch (e) {
        if (mounted) _toast(e.message);
        return;
      } on FormatException {
        if (mounted) _toast('백업 파일이 아니에요 (내용을 읽을 수 없어요)');
        return;
      }
      if (!mounted || !await _confirm(data)) return;
      await BackupService.restore(data);
      ref.read(reminderServiceProvider).refresh();
      ref.invalidate(profilesProvider);
      ref.invalidate(currentProfileIdProvider);
      ref.invalidate(wordsProvider);
      ref.invalidate(speechRateProvider);
      ref.invalidate(newWordsPerDayProvider);
      ref.read(rewardsVersionProvider.notifier).bump();
      if (!mounted) return;
      _toast('백업을 불러왔어요');
      context.go('/home');
    } on PlatformException catch (e) {
      if (mounted) _toast('불러오지 못했어요 (${e.message ?? e.code})');
    } catch (e) {
      if (mounted) _toast('불러오지 못했어요 ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(BackupData data) async {
    final names = data.profileNames;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('이 백업을 불러올까요?'),
            content: Text(
              '${formatBackupDate(data.exportedAt)}에 만든 백업\n'
              '아이: ${names.isEmpty ? '없음' : names.join(', ')}\n'
              '놀이 기록 ${data.sessionCount}개\n\n'
              '지금 이 기기의 프로필과 기록은 모두 지워지고 백업 내용으로 바뀌어요.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('불러오기'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = BackupService.lastBackupAt();
    final reminder = backupReminder(
      lastBackupAt: last,
      hasRecords: BackupService.hasRecords(),
      now: DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('백업과 복원')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '기록은 이 기기 안에만 있어서 앱을 지우거나 폰을 바꾸면 사라져요. '
              '가끔 백업 파일을 만들어 기기 밖에 저장해 두세요.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: Icon(
                  reminder == null
                      ? Icons.cloud_done_outlined
                      : Icons.warning_amber_rounded,
                  color: reminder == null ? null : theme.colorScheme.error,
                ),
                title: Text(
                  last == null
                      ? '마지막 백업: 없음'
                      : '마지막 백업: ${formatBackupDate(last)}',
                ),
                subtitle: reminder == null ? null : Text(reminder),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.save_alt),
              label: const Text('백업 파일 만들기'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _load,
              icon: const Icon(Icons.restore),
              label: const Text('백업 불러오기'),
            ),
            const SizedBox(height: 24),
            Text('알아 두세요', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              '· 저장 창에서 Google 드라이브나 다운로드 폴더를 고르면 폰을 바꿔도 옮길 수 있어요.\n'
              '· 앱을 지워도 백업 파일은 남아요. 다시 설치한 뒤 [백업 불러오기]로 되돌려요.\n'
              '· 불러오면 지금 기기의 기록은 백업 내용으로 통째로 바뀌어요.\n'
              '· 옛 백업 파일은 \'내 파일\' 앱이나 드라이브에서 \'기억력놀이터-백업\'을 찾아 지우면 돼요.',
            ),
          ],
        ),
      ),
    );
  }
}
