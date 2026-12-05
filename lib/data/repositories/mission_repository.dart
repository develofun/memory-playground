import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';

import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../seed/items_seed.dart';
import '../seed/missions_seed.dart';
import 'game_repository.dart';
import 'sticker_repository.dart';

const missionGameId = 'mission';

class MissionLog {
  const MissionLog(this.mission, this.completedAt);
  final Mission mission;
  final DateTime completedAt;
}

/// 놀이 미션 카드: 지금 뽑아 둔 카드와 완료 기록.
/// - 뽑아 둔 카드: levels box `'<profileId>:mission_current'` (프로필 삭제 시 함께 지워짐)
/// - 완료 기록: sessions box에 gameId 'mission'
class MissionRepository {
  MissionRepository(this._games, this._stickers);

  final GameRepository _games;
  final StickerRepository _stickers;
  Box get _box => Hive.box(Boxes.levels);

  String _key(String profileId) => '$profileId:mission_current';

  Mission? current(String profileId) {
    final raw = _box.get(_key(profileId));
    if (raw == null) return null;
    return missionById(asStringMap(raw)['missionId'] as String);
  }

  /// 새 카드를 뽑는다. 지금 카드와 최근 7일 안에 한 카드는 되도록 피한다.
  Future<Mission> draw(
    String profileId, {
    DateTime? now,
    Random? random,
  }) async {
    final at = now ?? DateTime.now();
    final cur = current(profileId);
    final weekAgo = dateOnly(at).subtract(const Duration(days: 6));
    final recent = {
      for (final l in logFor(profileId))
        if (!l.completedAt.isBefore(weekAgo)) l.mission.id,
    };
    var pool = missions
        .where((m) => m.id != cur?.id && !recent.contains(m.id))
        .toList();
    if (pool.isEmpty) pool = missions.where((m) => m.id != cur?.id).toList();
    final pick = pool[(random ?? Random()).nextInt(pool.length)];
    await _box.put(_key(profileId), {
      'missionId': pick.id,
      'drawnAt': at.toIso8601String(),
    });
    return pick;
  }

  /// 부모가 완료를 확인. 기록하고 카드를 내려놓은 뒤, 하루 한도 안이면 스티커를 준다.
  Future<Item?> complete(
    String profileId,
    Mission mission, {
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    await _games.saveRecord({
      'profileId': profileId,
      'gameId': missionGameId,
      'missionId': mission.id,
      'startedAt': at.toIso8601String(),
      'endedAt': at.toIso8601String(),
      'correctCount': 1,
      'bestCorrectLevel': null,
      'stars': null,
    });
    await _box.delete(_key(profileId));
    return _stickers.award(profileId, StickerSource.mission, now: at);
  }

  /// 완료 기록 (오래된 것부터).
  List<MissionLog> logFor(String profileId) => [
    for (final r in _games.sessionsFor(profileId, gameId: missionGameId))
      if (missionById(r['missionId'] as String) case final m?)
        MissionLog(m, DateTime.parse(r['startedAt'] as String)),
  ];

  int doneToday(String profileId, [DateTime? now]) {
    final today = dateOnly(now ?? DateTime.now());
    return logFor(
      profileId,
    ).where((l) => dateOnly(l.completedAt) == today).length;
  }
}

final missionRepositoryProvider = Provider<MissionRepository>(
  (ref) => MissionRepository(
    ref.read(gameRepositoryProvider),
    ref.read(stickerRepositoryProvider),
  ),
);
