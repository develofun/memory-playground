import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:uuid/uuid.dart';

import '../../core/spaced_repetition.dart';
import '../../core/storage.dart';
import '../models/word.dart';
import '../seed/words_seed.dart';

/// 단어장: 부모가 추가한 단어 + 기본 단어(숨긴 것 제외). 형제자매가 함께 쓴다.
class WordLibrary {
  const WordLibrary({required this.custom, required this.hidden});

  final List<WordItem> custom;
  final Set<String> hidden;

  List<WordItem> get builtin => builtinWords;

  /// 공부에 쓰는 단어. 부모가 추가한 단어(지금 학원에서 배우는 단어)를 먼저 가르친다.
  List<WordItem> get active => [
    ...custom,
    ...builtinWords.where((w) => !hidden.contains(w.id)),
  ];

  WordItem? byId(String id) {
    for (final w in [...custom, ...builtinWords]) {
      if (w.id == id) return w;
    }
    return null;
  }
}

class WordsNotifier extends Notifier<WordLibrary> {
  Box get _words => Hive.box(Boxes.words);
  Box get _settings => Hive.box(Boxes.settings);

  @override
  WordLibrary build() => _load();

  WordLibrary _load() => WordLibrary(
    custom: [
      for (final key in _words.keys)
        WordItem.fromMap(asStringMap(_words.get(key))),
    ],
    hidden: {
      ...((_settings.get(SettingKeys.hiddenWords) as List?) ?? const [])
          .cast<String>(),
    },
  );

  Future<WordItem> add({
    required String english,
    required String korean,
    required String emoji,
    String? example,
  }) async {
    final word = WordItem(
      id: 'c_${const Uuid().v4()}',
      english: english.trim(),
      korean: korean.trim(),
      emoji: emoji.trim(),
      example: (example?.trim().isEmpty ?? true) ? null : example!.trim(),
    );
    await _words.put(word.id, word.toMap());
    state = _load();
    return word;
  }

  Future<void> save(WordItem word) async {
    await _words.put(word.id, word.toMap());
    state = _load();
  }

  /// 부모 추가 단어 삭제 (모든 아이의 이 단어 진도도 함께 삭제).
  Future<void> remove(String id) async {
    await _words.delete(id);
    await ref.read(wordProgressRepositoryProvider).deleteWord(id);
    state = _load();
  }

  Future<void> setHidden(String builtinId, bool hidden) async {
    final next = {...state.hidden};
    hidden ? next.add(builtinId) : next.remove(builtinId);
    await _settings.put(SettingKeys.hiddenWords, next.toList());
    state = _load();
  }
}

final wordsProvider = NotifierProvider<WordsNotifier, WordLibrary>(
  WordsNotifier.new,
);

/// 아이별 단어 진도. key: `'<profileId>:<wordId>'`
class WordProgressRepository {
  Box get _box => Hive.box(Boxes.wordProgress);

  String _key(String profileId, String wordId) => '$profileId:$wordId';

  Map<String, WordProgress> allFor(String profileId) => {
    for (final key in _box.keys)
      if (key.toString().startsWith('$profileId:'))
        key.toString().substring(profileId.length + 1): WordProgress.fromMap(
          asStringMap(_box.get(key)),
        ),
  };

  Future<void> save(String profileId, WordProgress p) =>
      _box.put(_key(profileId, p.wordId), p.toMap());

  Future<void> deleteWord(String wordId) => _box.deleteAll(
    _box.keys.where((k) => k.toString().endsWith(':$wordId')).toList(),
  );

  Future<void> deleteProfile(String profileId) => _box.deleteAll(
    _box.keys.where((k) => k.toString().startsWith('$profileId:')).toList(),
  );
}

final wordProgressRepositoryProvider = Provider<WordProgressRepository>(
  (_) => WordProgressRepository(),
);
