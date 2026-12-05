import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:uuid/uuid.dart';

import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../seed/items_seed.dart';
import 'game_repository.dart';

class StickerAward {
  const StickerAward({
    required this.profileId,
    required this.emoji,
    required this.source,
    required this.earnedAt,
  });

  final String profileId;
  final String emoji;
  final StickerSource source;
  final DateTime earnedAt;

  Map<String, dynamic> toMap() => {
    'profileId': profileId,
    'emoji': emoji,
    'source': source.name,
    'earnedAt': earnedAt.toIso8601String(),
  };

  factory StickerAward.fromMap(Map<String, dynamic> m) => StickerAward(
    profileId: m['profileId'] as String,
    emoji: m['emoji'] as String,
    source: StickerSource.values.byName(m['source'] as String),
    earnedAt: DateTime.parse(m['earnedAt'] as String),
  );
}

/// 아이별 스티커와 코스 완료 날짜(달력 도장).
class StickerRepository {
  StickerRepository(this._games);

  final GameRepository _games;
  Box get _box => Hive.box(Boxes.stickers);

  List<StickerAward> awardsFor(String profileId) => [
    for (final raw in _box.values)
      if (asStringMap(raw)['profileId'] == profileId)
        StickerAward.fromMap(asStringMap(raw)),
  ]..sort((a, b) => a.earnedAt.compareTo(b.earnedAt));

  Set<String> ownedEmojis(String profileId) => {
    for (final a in awardsFor(profileId)) a.emoji,
  };

  int countToday(String profileId, StickerSource source, DateTime now) {
    final today = dateOnly(now);
    return awardsFor(
      profileId,
    ).where((a) => a.source == source && dateOnly(a.earnedAt) == today).length;
  }

  /// 하루 한도 안이면 새 스티커를 주고 돌려준다. 한도를 넘었으면 null.
  Future<Item?> award(
    String profileId,
    StickerSource source, {
    DateTime? now,
    Random? random,
  }) async {
    final at = now ?? DateTime.now();
    if (countToday(profileId, source, at) >= source.dailyLimit) return null;
    final sticker = pickSticker(ownedEmojis(profileId), random);
    await _box.put(
      const Uuid().v4(),
      StickerAward(
        profileId: profileId,
        emoji: sticker.emoji,
        source: source,
        earnedAt: at,
      ).toMap(),
    );
    return sticker;
  }

  /// 오늘의 코스를 끝낸 날짜들 (달력 도장).
  Set<DateTime> courseDays(String profileId) => {
    for (final r in _games.sessionsFor(profileId, gameId: courseGameId))
      dateOnly(DateTime.parse(r['startedAt'] as String)),
  };

  bool courseDoneToday(String profileId, [DateTime? now]) =>
      courseDays(profileId).contains(dateOnly(now ?? DateTime.now()));

  Future<void> deleteProfile(String profileId) => _box.deleteAll(
    _box.keys
        .where((k) => asStringMap(_box.get(k))['profileId'] == profileId)
        .toList(),
  );
}

const courseGameId = 'course';

final stickerRepositoryProvider = Provider<StickerRepository>(
  (ref) => StickerRepository(ref.read(gameRepositoryProvider)),
);

/// 스티커·코스 기록이 바뀔 때 홈·스티커북을 새로 그리기 위한 신호.
class RewardsVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final rewardsVersionProvider = NotifierProvider<RewardsVersion, int>(
  RewardsVersion.new,
);
