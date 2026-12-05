import 'dart:math';

import '../data/seed/items_seed.dart';

/// 스티커를 받는 경로와 하루 최대 개수.
enum StickerSource {
  /// 오늘의 코스 완료 (하루 1장)
  course(1),

  /// 자유 놀이에서 별 3개 (하루 3장)
  stars(3),

  /// 놀이 미션 카드 완료 (하루 3장)
  mission(3);

  const StickerSource(this.dailyLimit);
  final int dailyLimit;
}

/// 모으는 스티커 40종.
const stickerCatalog = [
  Item('유니콘', '🦄'),
  Item('공룡', '🦖'),
  Item('문어', '🐙'),
  Item('고래', '🐳'),
  Item('펭귄', '🐧'),
  Item('판다', '🐼'),
  Item('여우', '🦊'),
  Item('부엉이', '🦉'),
  Item('나비', '🦋'),
  Item('무당벌레', '🐞'),
  Item('거북이', '🐢'),
  Item('돌고래', '🐬'),
  Item('사자', '🦁'),
  Item('코알라', '🐨'),
  Item('햄스터', '🐹'),
  Item('병아리', '🐥'),
  Item('로켓', '🚀'),
  Item('비행기', '✈️'),
  Item('기차', '🚂'),
  Item('소방차', '🚒'),
  Item('무지개', '🌈'),
  Item('해바라기', '🌻'),
  Item('선인장', '🌵'),
  Item('버섯', '🍄'),
  Item('풍선', '🎈'),
  Item('선물', '🎁'),
  Item('왕관', '👑'),
  Item('보석', '💎'),
  Item('트로피', '🏆'),
  Item('메달', '🏅'),
  Item('축구공', '⚽'),
  Item('농구공', '🏀'),
  Item('기타', '🎸'),
  Item('드럼', '🥁'),
  Item('물감', '🎨'),
  Item('마술 모자', '🎩'),
  Item('아이스크림', '🍦'),
  Item('도넛', '🍩'),
  Item('수박', '🍉'),
  Item('케이크', '🎂'),
];

Item? stickerByEmoji(String emoji) {
  for (final s in stickerCatalog) {
    if (s.emoji == emoji) return s;
  }
  return null;
}

/// 아직 없는 스티커 중 하나를 고른다. 다 모았으면 아무거나 (중복).
Item pickSticker(Set<String> ownedEmojis, [Random? random]) {
  final r = random ?? Random();
  final missing = stickerCatalog
      .where((s) => !ownedEmojis.contains(s.emoji))
      .toList();
  final pool = missing.isEmpty ? stickerCatalog : missing;
  return pool[r.nextInt(pool.length)];
}

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// 연속 며칠째인지: 오늘(또는 아직 오늘 안 했으면 어제)부터 거꾸로 이어진 날 수.
int currentStreak(Set<DateTime> days, DateTime now) {
  final set = days.map(dateOnly).toSet();
  var day = dateOnly(now);
  if (!set.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
  var streak = 0;
  while (set.contains(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return streak;
}
