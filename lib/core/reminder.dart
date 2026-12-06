import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/repositories/sticker_repository.dart';
import 'rewards.dart';
import 'storage.dart';

/// 알림 기본 시각: 저녁 7시 (자정부터 분).
const defaultReminderMinutes = 19 * 60;

/// 며칠 치 알림을 미리 예약해 두는지. 앱을 열 때마다 다시 계산한다.
const reminderDays = 7;

/// 예약 알림 하나.
class ReminderSlot {
  const ReminderSlot(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => '$at $title / $body';
}

/// 알림 계획에 쓰는 아이 정보: 이름과 오늘의 코스를 한 날들.
typedef ReminderChild = ({String name, Set<DateTime> courseDays});

/// 앞으로 [days]일 동안 보낼 알림.
/// - 그날 모든 아이가 오늘의 코스를 이미 했으면 보내지 않는다.
/// - 그날 하면 연속 기록이 이어지는 아이가 있으면 '연속 기록' 알림,
///   없으면 '매일 놀이' 알림.
/// (내일 이후 알림은 '오늘 한 것'까지 반영한다. 앱을 열 때마다 다시 계산.)
List<ReminderSlot> planReminders({
  required List<ReminderChild> children,
  required DateTime now,
  required int minutes,
  int days = reminderDays,
}) {
  if (children.isEmpty) return const [];
  final slots = <ReminderSlot>[];
  for (var d = 0; d < days; d++) {
    final at = DateTime(
      now.year,
      now.month,
      now.day + d,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!at.isAfter(now)) continue;
    final day = dateOnly(at);
    final pending = [
      for (final c in children)
        if (!c.courseDays.map(dateOnly).contains(day)) c,
    ];
    if (pending.isEmpty) continue;

    final streaks = [
      for (final c in pending)
        if (currentStreak(c.courseDays, at) case final s when s > 0)
          (name: c.name, streak: s),
    ];
    if (streaks.isNotEmpty) {
      final body = streaks.length == 1
          ? '${streaks.single.name} ${streaks.single.streak}일 연속 중이에요. '
                '오늘의 코스로 ${streaks.single.streak + 1}일째를 채워요!'
          : '${streaks.map((s) => '${s.name} ${s.streak}일').join(', ')} '
                '연속 중이에요. 오늘의 코스로 이어 가요!';
      slots.add(ReminderSlot(at, '🔥 연속 기록이 끊기기 전에!', body));
    } else {
      final names = pending.map((c) => c.name).join(', ');
      slots.add(
        ReminderSlot(at, '🧠 기억력 놀이 시간이에요', '$names, 오늘의 코스 하러 가요! (10분)'),
      );
    }
  }
  return slots;
}

/// 알림 설정 (settings box).
class ReminderSettings {
  static Box get _box => Hive.box(Boxes.settings);

  static bool get enabled =>
      _box.get(SettingKeys.reminderEnabled, defaultValue: true) as bool;
  static int get minutes =>
      _box.get(
            SettingKeys.reminderMinutes,
            defaultValue: defaultReminderMinutes,
          )
          as int;
  static bool get permissionAsked =>
      _box.get(SettingKeys.reminderPermissionAsked, defaultValue: false)
          as bool;

  static Future<void> setEnabled(bool v) =>
      _box.put(SettingKeys.reminderEnabled, v);
  static Future<void> setMinutes(int v) =>
      _box.put(SettingKeys.reminderMinutes, v);
  static Future<void> setPermissionAsked() =>
      _box.put(SettingKeys.reminderPermissionAsked, true);
}

/// '저녁 7:00' 같은 표시.
String formatReminderTime(int minutes) {
  final h = minutes ~/ 60;
  final m = (minutes % 60).toString().padLeft(2, '0');
  final part = h < 12 ? '오전' : '오후';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$part $h12:$m';
}

/// 휴대폰 로컬 알림. 인터넷·서버 없이 기기 안에서 예약만 한다.
/// 안드로이드 앱에서만 동작하고, 웹·테스트에서는 아무것도 하지 않는다.
class ReminderService {
  ReminderService(this._stickers);
  final StickerRepository _stickers;

  static const _firstId = 100;
  static const _channel = AndroidNotificationDetails(
    'daily_reminder',
    '놀이 알림',
    channelDescription: '오늘의 코스와 연속 기록을 알려 줘요',
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// 이 기기에서 알림을 쓸 수 있는지.
  /// (위젯 테스트는 데스크톱에서 돌아서 false.)
  bool get supported => !kIsWeb && Platform.isAndroid;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool> _init() async {
    if (!supported) return false;
    if (_ready) return true;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
    _ready = true;
    return true;
  }

  /// 알림 허락을 받았는지 (안드로이드 12 이하는 항상 true).
  Future<bool> isAllowed() async {
    if (!await _init()) return false;
    return await _android?.areNotificationsEnabled() ?? false;
  }

  /// 허락 창을 띄운다 (안드로이드 13 이상). 허락했으면 true.
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    await ReminderSettings.setPermissionAsked();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  /// 폰의 이 앱 알림 설정 화면을 연다.
  Future<void> openSettings() async {
    if (!await _init()) return;
    await _android?.openAppNotificationSettings();
  }

  /// 첫 실행 때 한 번만 허락을 묻는다.
  Future<void> askOnFirstRun() async {
    if (!supported || ReminderSettings.permissionAsked) return;
    await requestPermission();
    await refresh();
  }

  /// 지금 기록과 설정으로 앞으로의 알림을 다시 예약한다.
  Future<void> refresh({DateTime? now}) async {
    if (!await _init()) return;
    for (var i = 0; i < reminderDays; i++) {
      await _plugin.cancel(id: _firstId + i);
    }
    if (!ReminderSettings.enabled) return;

    final profiles = Hive.box(Boxes.profiles);
    final children = [
      for (final key in profiles.keys)
        (
          name: asStringMap(profiles.get(key))['name'] as String,
          courseDays: _stickers.courseDays(key as String),
        ),
    ];
    final slots = planReminders(
      children: children,
      now: now ?? DateTime.now(),
      minutes: ReminderSettings.minutes,
    );
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      await _plugin.zonedSchedule(
        id: _firstId + i,
        scheduledDate: tz.TZDateTime.from(s.at, tz.local),
        notificationDetails: const NotificationDetails(android: _channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: s.title,
        body: s.body,
      );
    }
  }
}

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(ref.read(stickerRepositoryProvider)),
);
