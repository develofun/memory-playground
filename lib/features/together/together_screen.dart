import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/page_frame.dart';

/// 함께하기: 부모(가족)와 같이 하는 놀이 모음.
class TogetherScreen extends StatelessWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('👨‍👧 함께하기')),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            _BigCard(
              emoji: '🛒🤝',
              title: '번갈아 시장에 가면',
              subtitle: '기기를 주고받으며 물건 줄을 이어 가요\n협동 또는 대결',
              route: '/together/market',
            ),
            SizedBox(height: 16),
            _BigCard(
              emoji: '🃏',
              title: '놀이 미션 카드',
              subtitle: '카드를 뽑아 집이나 밖에서 함께 해요\n다 하면 스티커!',
              route: '/together/missions',
            ),
          ],
        ),
      ),
    );
  }
}

class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final String route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: const Color(0xFFE85D75).withValues(alpha: 0.15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(route),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 52)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: theme.textTheme.titleMedium),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 40),
            ],
          ),
        ),
      ),
    );
  }
}
