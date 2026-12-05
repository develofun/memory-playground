import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/rewards.dart';
import '../../../data/repositories/sticker_repository.dart';
import '../../../data/seed/items_seed.dart';

/// 게임이 '오늘의 코스' 안에서 실행될 때 받는 정보.
/// 결과 화면의 [홈으로]/[한 번 더] 대신 [다음 놀이] 버튼을 보여주고, 별 스티커는 주지 않는다
/// (코스는 끝까지 마치면 따로 스티커를 준다).
class CourseHooks {
  const CourseHooks({
    required this.step,
    required this.total,
    required this.onNext,
  });

  final int step;
  final int total;
  final VoidCallback onNext;

  String title(String gameTitle) => '$gameTitle ($step/$total)';
}

/// 자유 놀이에서 별 3개면 스티커 (하루 3장까지). 코스 중이면 주지 않음.
Future<Item?> awardStarsSticker(
  WidgetRef ref, {
  required String profileId,
  required int stars,
  required CourseHooks? course,
}) async {
  if (course != null || stars < 3) return null;
  final sticker = await ref
      .read(stickerRepositoryProvider)
      .award(profileId, StickerSource.stars);
  if (sticker != null) ref.read(rewardsVersionProvider.notifier).bump();
  return sticker;
}

/// "새 스티커를 받았어요!" + 색종이 효과.
class StickerRewardBanner extends StatefulWidget {
  const StickerRewardBanner({super.key, required this.sticker});
  final Item sticker;

  @override
  State<StickerRewardBanner> createState() => _StickerRewardBannerState();
}

class _StickerRewardBannerState extends State<StickerRewardBanner> {
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  )..play();

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Semantics(
          label: '새 스티커 ${widget.sticker.name}',
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.sticker.emoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('🎁 새 스티커!', style: theme.textTheme.titleMedium),
                      Text(
                        widget.sticker.name,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 24,
          shouldLoop: false,
        ),
      ],
    );
  }
}
