/// 자동 난이도 조절 (staircase 방식).
///
/// - 연속 [upAfter]번 맞히면 한 단계 올림
/// - 연속 [downAfter]번 틀리면 한 단계 내림
/// - 단계가 바뀌면 연속 기록은 처음부터 다시 셈
/// 항상 "조금 어려운" 수준을 유지해서 지루하지도, 좌절하지도 않게 한다.
enum LevelChange { up, down, none }

class AdaptiveLevel {
  AdaptiveLevel({
    required this.min,
    required this.max,
    int? level,
    this.upAfter = 2,
    this.downAfter = 2,
    int correctStreak = 0,
    int wrongStreak = 0,
  }) : assert(min <= max),
       level = (level ?? min).clamp(min, max),
       _correctStreak = correctStreak,
       _wrongStreak = wrongStreak;

  final int min;
  final int max;
  final int upAfter;
  final int downAfter;
  int level;
  int _correctStreak;
  int _wrongStreak;

  int get correctStreak => _correctStreak;
  int get wrongStreak => _wrongStreak;

  LevelChange record(bool correct) {
    if (correct) {
      _wrongStreak = 0;
      _correctStreak++;
      if (_correctStreak >= upAfter) {
        _correctStreak = 0;
        if (level < max) {
          level++;
          return LevelChange.up;
        }
      }
    } else {
      _correctStreak = 0;
      _wrongStreak++;
      if (_wrongStreak >= downAfter) {
        _wrongStreak = 0;
        if (level > min) {
          level--;
          return LevelChange.down;
        }
      }
    }
    return LevelChange.none;
  }

  Map<String, dynamic> toMap() => {
    'level': level,
    'correctStreak': _correctStreak,
    'wrongStreak': _wrongStreak,
  };

  factory AdaptiveLevel.fromMap(
    Map<String, dynamic> map, {
    required int min,
    required int max,
  }) => AdaptiveLevel(
    min: min,
    max: max,
    level: map['level'] as int?,
    correctStreak: (map['correctStreak'] as int?) ?? 0,
    wrongStreak: (map['wrongStreak'] as int?) ?? 0,
  );
}
