import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/word.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/word_repository.dart';
import '../../shared/widgets/page_frame.dart';

/// 부모용 영어 단어 관리: 하루 새 단어 수, 직접 추가한 단어, 기본 단어 사용 여부.
class WordsScreen extends ConsumerWidget {
  const WordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(wordsProvider);
    final notifier = ref.read(wordsProvider.notifier);
    final perDay = ref.watch(newWordsPerDayProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('영어 단어 관리')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('단어 추가'),
        onPressed: () async {
          final draft = await showWordEditor(context, library: library);
          if (draft != null) {
            await notifier.add(
              english: draft.english,
              korean: draft.korean,
              emoji: draft.emoji,
              example: draft.example,
            );
          }
        },
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('하루에 새로 배울 단어', style: theme.textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<int>(
                segments: [
                  for (var n = 1; n <= 5; n++)
                    ButtonSegment(value: n, label: Text('$n개')),
                ],
                selected: {perDay},
                showSelectedIcon: false,
                onSelectionChanged: (s) =>
                    ref.read(newWordsPerDayProvider.notifier).set(s.first),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text('복습할 단어는 이와 별도로 나와요.'),
            ),
            const Divider(height: 32),
            _SectionTitle(
              '직접 추가한 단어 ${library.custom.length}개',
              subtitle: '학원·학교에서 배우는 단어를 넣으면 기본 단어보다 먼저 배워요',
            ),
            if (library.custom.isEmpty)
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('아직 없어요. 오른쪽 아래 [단어 추가]를 눌러 보세요.'),
              ),
            for (final w in library.custom)
              ListTile(
                leading: Text(w.emoji, style: const TextStyle(fontSize: 32)),
                title: Text('${w.english}  ·  ${w.korean}'),
                subtitle: w.example == null ? null : Text(w.example!),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: '${w.english} 고치기',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final draft = await showWordEditor(
                          context,
                          library: library,
                          initial: w,
                        );
                        if (draft != null) {
                          await notifier.save(
                            w.copyWith(
                              english: draft.english,
                              korean: draft.korean,
                              emoji: draft.emoji,
                              example: draft.example ?? '',
                            ),
                          );
                        }
                      },
                    ),
                    IconButton(
                      tooltip: '${w.english} 삭제',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('"${w.english}"를 삭제할까요?'),
                            content: const Text('아이들의 이 단어 복습 기록도 함께 사라져요.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('취소'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('삭제'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) await notifier.remove(w.id);
                      },
                    ),
                  ],
                ),
              ),
            const Divider(height: 32),
            _SectionTitle(
              '기본 단어 ${library.builtin.length - library.hidden.length} / ${library.builtin.length}개 사용',
              subtitle: '이미 아는 단어는 꺼 두면 나오지 않아요',
            ),
            for (final w in library.builtin)
              SwitchListTile(
                secondary: Text(w.emoji, style: const TextStyle(fontSize: 28)),
                title: Text('${w.english}  ·  ${w.korean}'),
                value: !library.hidden.contains(w.id),
                onChanged: (on) => notifier.setHidden(w.id, !on),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (subtitle != null)
            Text(subtitle!, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class WordDraft {
  const WordDraft(this.english, this.korean, this.emoji, this.example);
  final String english;
  final String korean;
  final String emoji;
  final String? example;
}

/// 단어 추가/고치기 창. 취소하면 null.
Future<WordDraft?> showWordEditor(
  BuildContext context, {
  required WordLibrary library,
  WordItem? initial,
}) {
  return showDialog<WordDraft>(
    context: context,
    builder: (_) => _WordEditorDialog(library: library, initial: initial),
  );
}

class _WordEditorDialog extends StatefulWidget {
  const _WordEditorDialog({required this.library, this.initial});
  final WordLibrary library;
  final WordItem? initial;

  @override
  State<_WordEditorDialog> createState() => _WordEditorDialogState();
}

class _WordEditorDialogState extends State<_WordEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _english = TextEditingController(text: widget.initial?.english);
  late final _korean = TextEditingController(text: widget.initial?.korean);
  late final _emoji = TextEditingController(text: widget.initial?.emoji);
  late final _example = TextEditingController(text: widget.initial?.example);

  static final _englishPattern = RegExp(r"^[A-Za-z][A-Za-z '\-]*$");

  @override
  void dispose() {
    _english.dispose();
    _korean.dispose();
    _emoji.dispose();
    _example.dispose();
    super.dispose();
  }

  String? _validateEnglish(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return '영어 단어를 입력해 주세요';
    if (!_englishPattern.hasMatch(text)) return '영어 알파벳으로 입력해 주세요';
    final duplicate = widget.library.active.any(
      (w) =>
          w.id != widget.initial?.id &&
          w.english.toLowerCase() == text.toLowerCase(),
    );
    if (duplicate) return '이미 있는 단어예요';
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final example = _example.text.trim();
    Navigator.of(context).pop(
      WordDraft(
        _english.text.trim(),
        _korean.text.trim(),
        _emoji.text.trim(),
        example.isEmpty ? null : example,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '단어 추가' : '단어 고치기'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _english,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: '영어 단어',
                    hintText: 'rocket',
                    border: OutlineInputBorder(),
                  ),
                  validator: _validateEnglish,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _korean,
                  decoration: const InputDecoration(
                    labelText: '뜻',
                    hintText: '로켓',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? '뜻을 입력해 주세요' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emoji,
                  decoration: const InputDecoration(
                    labelText: '그림 (이모지 1개)',
                    hintText: '🚀',
                    helperText: '휴대폰 키보드의 😀 버튼, 맥은 Ctrl + Cmd + Space',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return '그림으로 쓸 이모지를 넣어 주세요';
                    if (text.characters.length > 1) return '이모지는 1개만 넣어 주세요';
                    if (RegExp(r'[A-Za-z0-9가-힣]').hasMatch(text)) {
                      return '글자 말고 이모지를 넣어 주세요';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _example,
                  decoration: const InputDecoration(
                    labelText: '예문 (선택)',
                    hintText: 'The rocket is fast.',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        FilledButton(onPressed: _submit, child: const Text('저장')),
      ],
    );
  }
}
