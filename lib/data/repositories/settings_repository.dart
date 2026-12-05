import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';

import '../../core/storage.dart';

/// 말하기 속도 배율 (0.6 ~ 1.4, 기본 1.0).
class SpeechRateNotifier extends Notifier<double> {
  Box get _box => Hive.box(Boxes.settings);

  @override
  double build() =>
      (_box.get(SettingKeys.speechRate, defaultValue: 1.0) as num).toDouble();

  Future<void> set(double value) async {
    state = value;
    await _box.put(SettingKeys.speechRate, value);
  }
}

/// 하루 새 영어 단어 수 (1 ~ 5, 기본 3).
class NewWordsPerDayNotifier extends Notifier<int> {
  Box get _box => Hive.box(Boxes.settings);

  @override
  int build() => _box.get(SettingKeys.newWordsPerDay, defaultValue: 3) as int;

  Future<void> set(int value) async {
    state = value.clamp(1, 5);
    await _box.put(SettingKeys.newWordsPerDay, state);
  }
}

final newWordsPerDayProvider = NotifierProvider<NewWordsPerDayNotifier, int>(
  NewWordsPerDayNotifier.new,
);

final speechRateProvider = NotifierProvider<SpeechRateNotifier, double>(
  SpeechRateNotifier.new,
);
