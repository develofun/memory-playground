import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/rewards.dart';
import '../../core/tts_service.dart';
import '../../data/repositories/mission_repository.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/sticker_repository.dart';
import '../../data/seed/items_seed.dart';
import '../../data/seed/missions_seed.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/parent_gate.dart';
import '../games/common/rewards_ui.dart';

/// 놀이 미션 카드: 아이가 뽑고, 앱 밖에서 함께 한 뒤, 부모가 곱셈 잠금으로 완료를 확인.
class MissionsScreen extends ConsumerStatefulWidget {
  const MissionsScreen({super.key});

  @override
  ConsumerState<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends ConsumerState<MissionsScreen> {
  late final TtsService _tts;
  bool _busy = false;

  /// 방금 완료한 미션 (완료 화면 표시용)과 받은 스티커.
  Mission? _completed;
  Item? _reward;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsServiceProvider);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  void _read(Mission m) => _tts.speak('${m.title}. ${m.description}');

  Future<void> _draw(String profileId) async {
    if (_busy) return;
    _busy = true;
    final m = await ref.read(missionRepositoryProvider).draw(profileId);
    _busy = false;
    if (!mounted) return;
    setState(() {
      _completed = null;
      _reward = null;
    });
    _read(m);
  }

  Future<void> _complete(String profileId, Mission m) async {
    if (_busy) return;
    if (!await showParentGate(context) || !mounted) return;
    _busy = true;
    final sticker = await ref
        .read(missionRepositoryProvider)
        .complete(profileId, m);
    _busy = false;
    ref.read(rewardsVersionProvider.notifier).bump();
    if (!mounted) return;
    setState(() {
      _completed = m;
      _reward = sticker;
    });
    _tts.speak(
      '미션 완료! 정말 잘했어요.'
      '${sticker == null ? '' : ' 새 스티커, ${sticker.name}!'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(rewardsVersionProvider);
    final profile = ref.watch(currentProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final repo = ref.read(missionRepositoryProvider);
    final current = repo.current(profile.id);
    final today = repo.doneToday(profile.id);
    final theme = Theme.of(context);

    Widget body;
    if (_completed != null) {
      body = _done(context, profile.id);
    } else if (current != null) {
      body = _card(context, profile.id, current);
    } else {
      body = _empty(context, profile.id);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('🃏 놀이 미션 카드')),
      body: PageFrame(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '오늘 한 미션 $today개 · 미션 스티커는 하루 '
                  '${StickerSource.mission.dailyLimit}장까지',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: KeyedSubtree(
                    key: ValueKey(
                      _completed != null ? 'done' : current?.id ?? 'empty',
                    ),
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bigButton(
    BuildContext context, {
    required String label,
    required Widget icon,
    required VoidCallback onPressed,
  }) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(240, 64),
        textStyle: Theme.of(context).textTheme.titleLarge,
      ),
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
    );
  }

  Widget _empty(BuildContext context, String profileId) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🃏', style: TextStyle(fontSize: 96)),
        Text('엄마 아빠랑 함께 하는 미션', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          '카드를 뽑고, 미션을 하고 나면\n부모님이 완료를 눌러 줘요',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 24),
        _bigButton(
          context,
          label: '카드 뽑기',
          icon: const Icon(Icons.style_rounded),
          onPressed: () => _draw(profileId),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, String profileId, Mission m) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '미션 카드 ${m.title}',
          child: ExcludeSemantics(
            child: Container(
              width: 340,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: theme.colorScheme.secondary,
                  width: 3,
                ),
              ),
              child: Column(
                children: [
                  Text(m.emoji, style: const TextStyle(fontSize: 88)),
                  const SizedBox(height: 8),
                  Text(
                    m.title,
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    m.description,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => _read(m),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('다시 듣기'),
            ),
            TextButton.icon(
              onPressed: () => _draw(profileId),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('다른 카드'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _bigButton(
          context,
          label: '다 했어요!',
          icon: const Icon(Icons.check_circle_rounded),
          onPressed: () => _complete(profileId, m),
        ),
        const SizedBox(height: 6),
        Text('🔒 부모님이 확인해 줘요', style: theme.textTheme.bodyMedium),
      ],
    );
  }

  Widget _done(BuildContext context, String profileId) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_completed!.emoji, style: const TextStyle(fontSize: 72)),
        Text('미션 완료!', style: theme.textTheme.headlineMedium),
        Text(_completed!.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 20),
        if (_reward != null)
          StickerRewardBanner(sticker: _reward!)
        else
          Text(
            '오늘 미션 스티커는 다 받았어요.\n그래도 정말 멋져요! 👍',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        const SizedBox(height: 28),
        _bigButton(
          context,
          label: '카드 또 뽑기',
          icon: const Icon(Icons.style_rounded),
          onPressed: () => _draw(profileId),
        ),
      ],
    );
  }
}
