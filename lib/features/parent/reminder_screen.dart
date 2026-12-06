import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reminder.dart';
import '../../shared/widgets/page_frame.dart';

/// 부모님 메뉴 → 놀이 알림: 켜고 끄기, 시간 바꾸기.
class ReminderScreen extends ConsumerStatefulWidget {
  const ReminderScreen({super.key});

  @override
  ConsumerState<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends ConsumerState<ReminderScreen>
    with WidgetsBindingObserver {
  bool? _allowed;

  ReminderService get _service => ref.read(reminderServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAllowed();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // 폰 설정에서 허락하고 돌아오면 다시 확인
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAllowed();
  }

  Future<void> _checkAllowed() async {
    final allowed = await _service.isAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _setEnabled(bool v) async {
    await ReminderSettings.setEnabled(v);
    setState(() {});
    if (v && _allowed == false) await _request();
    await _service.refresh();
  }

  Future<void> _request() async {
    final ok = await _service.requestPermission();
    if (!mounted) return;
    setState(() => _allowed = ok);
    if (ok) await _service.refresh();
  }

  Future<void> _pickTime() async {
    final m = ReminderSettings.minutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      helpText: '알림 시간',
    );
    if (picked == null) return;
    await ReminderSettings.setMinutes(picked.hour * 60 + picked.minute);
    setState(() {});
    await _service.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supported = _service.supported;
    final enabled = ReminderSettings.enabled;

    return Scaffold(
      appBar: AppBar(title: const Text('놀이 알림')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            if (!supported)
              const Card(
                margin: EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('알림은 안드로이드 앱에서만 받을 수 있어요'),
                ),
              ),
            if (supported && enabled && _allowed == false)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                color: theme.colorScheme.errorContainer,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.notifications_off_outlined,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                      title: Text(
                        '알림이 허락되지 않았어요',
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      subtitle: Text(
                        '허락 창이 안 뜨면 폰 설정에서 켜 주세요',
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _service.openSettings,
                          child: const Text('폰 설정 열기'),
                        ),
                        FilledButton(
                          onPressed: _request,
                          child: const Text('허락하기'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('놀이 알림 받기'),
              subtitle: const Text('오늘의 코스를 아직 안 한 날에만 알려 줘요'),
              value: enabled,
              onChanged: supported ? _setEnabled : null,
            ),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('알림 시간'),
              enabled: supported && enabled,
              trailing: Text(
                formatReminderTime(ReminderSettings.minutes),
                style: theme.textTheme.titleMedium,
              ),
              onTap: _pickTime,
            ),
            const Divider(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('이런 알림이 와요', style: theme.textTheme.titleMedium),
            ),
            const ListTile(
              leading: Text('🔥', style: TextStyle(fontSize: 28)),
              title: Text('연속 기록이 끊기기 전에!'),
              subtitle: Text('하늘 3일 연속 중이에요. 오늘의 코스로 4일째를 채워요!'),
            ),
            const ListTile(
              leading: Text('🧠', style: TextStyle(fontSize: 28)),
              title: Text('기억력 놀이 시간이에요'),
              subtitle: Text('하늘, 오늘의 코스 하러 가요! (10분)'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Text(
                '알림은 인터넷 없이 휴대폰 안에서만 예약돼요. '
                '아무 정보도 밖으로 보내지 않아요.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
