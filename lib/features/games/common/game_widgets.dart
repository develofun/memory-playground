import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/game_session.dart';

/// 맞혔을 때/아쉬울 때 들려줄 말. 다그치지 않고 부드럽게 (Gemini 답변의 '불안 낮추기' 원칙).
class Cheers {
  static const _correct = ['딩동댕!', '잘했어!', '최고야!', '기억력 짱!', '와, 정확해!'];
  static const _retry = ['괜찮아, 다시 해 보자!', '숫자가 잠깐 도망갔네!', '아깝다! 다음엔 잡을 수 있어!'];
  static final _random = Random();

  static String correct() => _correct[_random.nextInt(_correct.length)];
  static String retry() => _retry[_random.nextInt(_retry.length)];
}

/// 문항 진행 표시: ● 맞힘(초록) ● 아쉬움(주황) ○ 남은 문항.
class ProgressDots extends StatelessWidget {
  const ProgressDots({super.key, required this.total, required this.trials});

  final int total;
  final List<TrialRecord> trials;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${trials.length} / $total 문제',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < trials.length
                    ? (trials[i].correct
                          ? const Color(0xFF3CB878)
                          : const Color(0xFFF2994A))
                    : scheme.surfaceContainerHighest,
                border: i == trials.length
                    ? Border.all(color: scheme.primary, width: 3)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// 문항 채점 후 보여주는 피드백. 아이가 '다음'을 눌러 스스로 넘어간다 (시간 압박 없음).
class FeedbackPanel extends StatelessWidget {
  const FeedbackPanel({
    super.key,
    required this.correct,
    required this.message,
    required this.onNext,
    this.answer,
    this.levelMessage,
    this.nextLabel = '다음',
  });

  final bool correct;
  final String message;
  final Widget? answer;
  final String? levelMessage;
  final VoidCallback onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(correct ? '🎉' : '🤗', style: const TextStyle(fontSize: 72)),
        const SizedBox(height: 8),
        Text(
          message,
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        if (answer != null) ...[const SizedBox(height: 16), answer!],
        if (levelMessage != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(levelMessage!, style: theme.textTheme.titleMedium),
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(200, 64),
            textStyle: theme.textTheme.titleLarge,
          ),
          onPressed: onNext,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(nextLabel),
        ),
      ],
    );
  }
}

/// 한 판이 끝났을 때 결과 화면.
class GameResultView extends StatelessWidget {
  const GameResultView({
    super.key,
    required this.stars,
    required this.headline,
    required this.details,
    required this.onRetry,
    required this.onHome,
  });

  final int stars;
  final String headline;
  final List<String> details;
  final VoidCallback onRetry;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '별 $stars개',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Opacity(
                    opacity: i < stars ? 1 : 0.2,
                    child: const Text('⭐', style: TextStyle(fontSize: 64)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          headline,
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        for (final d in details)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              d,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 60)),
              onPressed: onHome,
              icon: const Icon(Icons.home_rounded),
              label: const Text('홈으로'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 60)),
              onPressed: onRetry,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('한 번 더'),
            ),
          ],
        ),
      ],
    );
  }
}

/// 게임 도중 나가려 할 때 확인 (실수로 뒤로 가기 방지).
Future<bool> confirmExitGame(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('그만할까요?'),
      content: const Text('지금까지 한 건 저장돼요.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('계속하기'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('그만하기'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
