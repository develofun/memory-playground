import 'dart:convert';

import 'package:hive_ce/hive_ce.dart';

import 'rewards.dart';
import 'storage.dart';

/// 백업 파일: 모든 Hive box를 JSON 한 파일로 내보내고 통째로 되돌린다.
///
/// ```json
/// {"app": "memory_playground", "format": 1, "exportedAt": "...",
///  "boxes": {"profiles": {"<key>": {...}}, "sessions": {...}, ...}}
/// ```
const backupAppId = 'memory_playground';
const backupFormat = 1;

/// 백업에 담는 box (전부).
const backupBoxes = [
  Boxes.profiles,
  Boxes.settings,
  Boxes.levels,
  Boxes.sessions,
  Boxes.words,
  Boxes.wordProgress,
  Boxes.stickers,
];

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 불러오기 전에 확인 창에 보여줄 백업 내용.
class BackupData {
  const BackupData({required this.exportedAt, required this.boxes});

  final DateTime exportedAt;
  final Map<String, Map<String, dynamic>> boxes;

  List<String> get profileNames => [
    for (final p in (boxes[Boxes.profiles] ?? const {}).values)
      if (p is Map && p['name'] is String) p['name'] as String,
  ];

  int get sessionCount => boxes[Boxes.sessions]?.length ?? 0;
}

class BackupService {
  /// 지금 기록을 백업용 Map으로.
  static Map<String, dynamic> export({DateTime? now}) => {
    'app': backupAppId,
    'format': backupFormat,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'boxes': {
      for (final name in backupBoxes)
        name: {
          for (final key in Hive.box(name).keys)
            key.toString(): Hive.box(name).get(key),
        },
    },
  };

  static String exportJson({DateTime? now}) => jsonEncode(export(now: now));

  /// `기억력놀이터-백업-2026-12-06.json`
  static String fileName(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '기억력놀이터-백업-${now.year}-${two(now.month)}-${two(now.day)}.json';
  }

  /// 파일 내용을 읽어 검사한다. 이 앱의 백업이 아니거나 깨졌으면 [BackupException].
  static BackupData parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const BackupException('백업 파일이 아니에요 (내용을 읽을 수 없어요)');
    }
    if (json is! Map || json['app'] != backupAppId) {
      throw const BackupException('기억력 놀이터 백업 파일이 아니에요');
    }
    final format = json['format'];
    if (format is! int || format > backupFormat) {
      throw const BackupException('더 새 버전 앱에서 만든 백업이에요. 앱을 업데이트해 주세요');
    }
    final exportedAt = DateTime.tryParse('${json['exportedAt']}');
    final boxes = json['boxes'];
    if (exportedAt == null || boxes is! Map) {
      throw const BackupException('백업 파일이 손상됐어요');
    }
    final result = <String, Map<String, dynamic>>{};
    for (final name in backupBoxes) {
      final entries = boxes[name] ?? const {};
      if (entries is! Map) throw const BackupException('백업 파일이 손상됐어요');
      result[name] = Map<String, dynamic>.from(entries);
    }
    return BackupData(exportedAt: exportedAt, boxes: result);
  }

  /// 지금 기록을 모두 지우고 백업 내용으로 바꾼다.
  /// 마지막 백업 시각은 백업을 만든 시각으로 둔다.
  static Future<void> restore(BackupData data) async {
    for (final name in backupBoxes) {
      final box = Hive.box(name);
      await box.clear();
      await box.putAll(data.boxes[name]!);
    }
    await markBackedUp(data.exportedAt);
  }

  static Future<void> markBackedUp(DateTime at) => Hive.box(
    Boxes.settings,
  ).put(SettingKeys.lastBackupAt, at.toIso8601String());

  static DateTime? lastBackupAt() => DateTime.tryParse(
    '${Hive.box(Boxes.settings).get(SettingKeys.lastBackupAt)}',
  );

  /// 기록이 하나라도 있는지 (백업 안내를 띄울지).
  static bool hasRecords() =>
      Hive.box(Boxes.sessions).isNotEmpty ||
      Hive.box(Boxes.profiles).isNotEmpty;
}

/// 부모 메뉴의 백업 안내 문구. 안내할 필요가 없으면 null.
/// 기록이 있는데 백업한 적이 없거나, 마지막 백업 후 [days]일이 지났으면 알려 준다.
String? backupReminder({
  required DateTime? lastBackupAt,
  required bool hasRecords,
  required DateTime now,
  int days = 7,
}) {
  if (!hasRecords) return null;
  if (lastBackupAt == null) return '아직 백업한 적이 없어요';
  final passed = dateOnly(now).difference(dateOnly(lastBackupAt)).inDays;
  if (passed >= days) return '마지막 백업 후 $passed일 지났어요';
  return null;
}
