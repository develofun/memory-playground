import 'package:memory_playground/core/tts_service.dart';

/// 테스트용 TTS: 소리를 내지 않고 '무엇을 말했는지'만 기록하고 바로 끝난다.
class FakeTts extends TtsService {
  FakeTts() : super(() => 1.0);

  final List<String> spoken = [];

  @override
  Future<void> speak(String text, {TtsLang lang = TtsLang.ko}) async =>
      spoken.add(text);

  @override
  Future<bool> speakSequence(
    List<String> items, {
    TtsLang lang = TtsLang.ko,
    Duration gap = const Duration(milliseconds: 600),
    void Function(int index)? onItem,
  }) async {
    for (var i = 0; i < items.length; i++) {
      onItem?.call(i);
      spoken.add(items[i]);
    }
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<bool> isLanguageAvailable(TtsLang lang) async => true;
}
