import 'package:flutter/material.dart';

/// 그림(이모지)과 이름이 있는 물건.
class Item {
  const Item(this.name, this.emoji);
  final String name;
  final String emoji;

  @override
  String toString() => '$emoji$name';
}

/// '시장에 가면'에 나오는 물건. 초2가 바로 알아볼 수 있는 것만.
const marketItems = [
  Item('사과', '🍎'),
  Item('바나나', '🍌'),
  Item('포도', '🍇'),
  Item('딸기', '🍓'),
  Item('수박', '🍉'),
  Item('귤', '🍊'),
  Item('복숭아', '🍑'),
  Item('레몬', '🍋'),
  Item('당근', '🥕'),
  Item('토마토', '🍅'),
  Item('옥수수', '🌽'),
  Item('감자', '🥔'),
  Item('오이', '🥒'),
  Item('브로콜리', '🥦'),
  Item('버섯', '🍄'),
  Item('우유', '🥛'),
  Item('빵', '🍞'),
  Item('달걀', '🥚'),
  Item('치즈', '🧀'),
  Item('생선', '🐟'),
  Item('사탕', '🍬'),
  Item('쿠키', '🍪'),
  Item('도넛', '🍩'),
  Item('아이스크림', '🍦'),
];

/// '지시 따르기'의 물건.
const instructionObjects = [
  Item('사과', '🍎'),
  Item('별', '⭐'),
  Item('강아지', '🐶'),
  Item('고양이', '🐱'),
  Item('공', '⚽'),
  Item('자동차', '🚗'),
  Item('꽃', '🌸'),
  Item('물고기', '🐟'),
];

/// '지시 따르기'의 상자 색깔.
class BoxColor {
  const BoxColor(this.name, this.color);

  /// "빨간", "파란"처럼 '상자' 앞에 붙는 꾸밈말.
  final String name;
  final Color color;
}

const boxColors = [
  BoxColor('빨간', Color(0xFFF25C54)),
  BoxColor('파란', Color(0xFF4F8EF7)),
  BoxColor('노란', Color(0xFFF7C948)),
  BoxColor('초록', Color(0xFF3CB878)),
];
