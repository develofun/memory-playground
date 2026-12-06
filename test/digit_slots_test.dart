import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memory_playground/app.dart';
import 'package:memory_playground/features/games/digit_backward/digit_backward_screen.dart';

void main() {
  testWidgets('숫자 7개 칸이 폭 360 휴대폰에서 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: DigitSlots(count: 7, values: [1, 2, 3])),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull); // RenderFlex overflow 없음
    expect(
      tester.getSize(find.byType(DigitSlots)).width,
      lessThanOrEqualTo(328),
    );
  });

  testWidgets('넓은 화면에서는 칸 크기 그대로 (52)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Center(child: DigitSlots(count: 4, values: [])),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DigitSlots)).width, 4 * (52 + 8));
  });
}
