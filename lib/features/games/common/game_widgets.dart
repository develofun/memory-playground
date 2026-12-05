import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/game_session.dart';
import '../../../shared/widgets/page_frame.dart';

/// 맞혔을 때/아쉬울 때 들려줄 말. 다그치지 않고 부드럽게 (Gemini 답변의 '불안 낮추기' 원칙).
class Cheers {
  static const _correct = ['딩동댕!', '잘했어!', '최고야!', '기억력 짱!', '와, 정확해!'];
  // 모든 게임에 어울리는 말만 (특정 게임 전용 표현은 넣지 않는다)
  static const _retry = ['괜찮아, 다시 해 보자!', '기억이 잠깐 숨었네!', '아깝다! 다음엔 잡을 수 있어!'];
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
/// [next]가 있으면(오늘의 코스 중) [홈으로]/[한 번 더] 대신 그 버튼 하나만 보여준다.
class GameResultView extends StatelessWidget {
  const GameResultView({
    super.key,
    required this.stars,
    required this.headline,
    required this.details,
    required this.onRetry,
    required this.onHome,
    this.reward,
    this.next,
  });

  final int stars;
  final String headline;
  final List<String> details;
  final VoidCallback onRetry;
  final VoidCallback onHome;

  /// 이번 판에서 받은 스티커 등 보상 표시.
  final Widget? reward;
  final VoidCallback? next;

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
        if (reward != null) ...[const SizedBox(height: 20), reward!],
        const SizedBox(height: 32),
        if (next != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(220, 64),
              textStyle: theme.textTheme.titleLarge,
            ),
            onPressed: next,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('다음 놀이'),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(160, 60),
                ),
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

/// 모든 게임 화면의 틀: 게임 중 뒤로 가기 확인, 제목, 위쪽 진행 표시, 가운데 정렬 본문.
class GameScaffold extends StatelessWidget {
  const GameScaffold({
    super.key,
    required this.title,
    required this.inGame,
    required this.onExitRequested,
    required this.child,
    this.top,
  });

  final String title;

  /// true면 뒤로 가기 시 [onExitRequested]로 확인을 받는다.
  final bool inGame;
  final VoidCallback onExitRequested;
  final Widget? top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !inGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onExitRequested();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: PageFrame(
          child: Column(
            children: [
              if (top != null) ...[const SizedBox(height: 8), top!],
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 게임 시작 전 설명 화면: 그림, 제목, 설명, 예시, 안내, [설명 듣기] [시작!].
class GameIntro extends StatelessWidget {
  const GameIntro({
    super.key,
    required this.emoji,
    required this.title,
    required this.description,
    required this.onListen,
    required this.onStart,
    this.example,
    this.note,
  });

  final String emoji;
  final String title;
  final String description;
  final Widget? example;
  final String? note;
  final VoidCallback onListen;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 80)),
        Text(title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Text(
          description,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (example != null) ...[const SizedBox(height: 16), example!],
        if (note != null) ...[
          const SizedBox(height: 16),
          Text(
            note!,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: onListen,
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('설명 듣기'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 64)),
              onPressed: onStart,
              child: const Text('시작!'),
            ),
          ],
        ),
      ],
    );
  }
}

/// 예시 상자 (예: "👂 3, 5 → 👆 5, 3").
class ExampleBox extends StatelessWidget {
  const ExampleBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: theme.textTheme.titleLarge,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// 듣는 동안 보여주는 화면: 내용은 숨기고 '몇 개 나오는지'만 점으로.
class ListeningView extends StatelessWidget {
  const ListeningView({super.key, required this.count, required this.spoken});

  final int count;

  /// 지금까지 읽은 항목 순번 (-1이면 아직 시작 전).
  final int spoken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('👂', style: TextStyle(fontSize: 80)),
        Text('잘 들어 보세요', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.all(6),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= spoken
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerHighest,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// 그림 버튼 칸: 둥근 상자 + 탭. 화면 낭독기·자동 테스트에는 [label]인 버튼 하나로 보인다.
class TapTile extends StatelessWidget {
  const TapTile({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.color,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: color ?? Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(child: child),
          ),
        ),
      ),
    );
  }
}
