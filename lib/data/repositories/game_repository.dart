import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:uuid/uuid.dart';

import '../../core/adaptive_level.dart';
import '../../core/game_session.dart';
import '../../core/storage.dart';

/// 게임별 현재 난이도와 게임 기록 저장소.
/// - levels box: `'<profileId>:<gameId>'` → AdaptiveLevel
/// - sessions box: uuid → GameSession 결과 (부모 기록 화면용)
class GameRepository {
  Box get _levels => Hive.box(Boxes.levels);
  Box get _sessions => Hive.box(Boxes.sessions);

  String _key(String profileId, String gameId) => '$profileId:$gameId';

  /// 이 게임을 해본 적이 있는지 (첫 연습 문항을 보여줄지 결정).
  bool hasPlayed(String profileId, String gameId) =>
      _levels.containsKey(_key(profileId, gameId));

  AdaptiveLevel loadLevel(
    String profileId,
    String gameId, {
    required int min,
    required int max,
    int? start,
  }) {
    final raw = _levels.get(_key(profileId, gameId));
    if (raw == null) return AdaptiveLevel(min: min, max: max, level: start);
    return AdaptiveLevel.fromMap(asStringMap(raw), min: min, max: max);
  }

  Future<void> saveLevel(
    String profileId,
    String gameId,
    AdaptiveLevel level,
  ) => _levels.put(_key(profileId, gameId), level.toMap());

  Future<void> saveSession(String profileId, GameSession session) =>
      saveRecord(session.toMap(profileId: profileId));

  /// 문항형이 아닌 게임(시장에 가면 등)의 기록 저장.
  /// 공통 키: profileId, gameId, startedAt, endedAt, correctCount, bestCorrectLevel, stars
  Future<void> saveRecord(Map<String, dynamic> record) {
    assert(record['profileId'] is String && record['gameId'] is String);
    return _sessions.put(const Uuid().v4(), record);
  }

  List<Map<String, dynamic>> sessionsFor(String profileId, {String? gameId}) =>
      _sessions.values
          .map(asStringMap)
          .where(
            (s) =>
                s['profileId'] == profileId &&
                (gameId == null || s['gameId'] == gameId),
          )
          .toList()
        ..sort(
          (a, b) =>
              (a['startedAt'] as String).compareTo(b['startedAt'] as String),
        );

  /// 프로필 삭제 시 그 아이의 난이도·기록을 모두 지운다.
  Future<void> deleteProfileData(String profileId) async {
    final levelKeys = _levels.keys.where(
      (k) => k.toString().startsWith('$profileId:'),
    );
    await _levels.deleteAll(levelKeys.toList());
    final sessionKeys = _sessions.keys.where(
      (k) => asStringMap(_sessions.get(k))['profileId'] == profileId,
    );
    await _sessions.deleteAll(sessionKeys.toList());
  }
}

final gameRepositoryProvider = Provider<GameRepository>(
  (_) => GameRepository(),
);
