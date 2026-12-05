/// 놀이 미션 카드: 앱 밖에서 부모와 함께 하는 작업기억 놀이.
class Mission {
  const Mission(this.id, this.emoji, this.title, this.description);

  final String id;
  final String emoji;
  final String title;

  /// 아이에게 읽어 주는 설명 (부모가 같이 보며 진행).
  final String description;
}

const missions = [
  Mission('shopping3', '🛒', '마트 심부름', '마트에서 살 물건 세 가지를 듣고, 적지 않고 기억해서 찾아요.'),
  Mission(
    'story_retell',
    '📖',
    '그림책 다시 말하기',
    '오늘 읽은 책 이야기를 처음, 중간, 끝 순서로 말해요.',
  ),
  Mission(
    'car_digits',
    '🚗',
    '숫자 거꾸로 말하기',
    '어른이 말한 숫자 네 개를 거꾸로 말해요. 차 안에서도 할 수 있어요.',
  ),
  Mission(
    'errand3',
    '🧦',
    '세 가지 심부름',
    '"양말 가져오고, 컵 놓고, 불 꺼 줘"처럼 세 가지 일을 순서대로 해요.',
  ),
  Mission('pose3', '🤸', '포즈 따라 하기', '어른이 보여 준 포즈 세 개를 잘 보고, 순서대로 따라 해요.'),
  Mission('clap_rhythm', '👏', '박수 리듬 따라 치기', '어른이 친 박수 리듬을 잘 듣고, 똑같이 따라 쳐요.'),
  Mission('lunch_menu', '🍱', '오늘 점심 떠올리기', '오늘 점심에 나온 음식을 모두 떠올려서 말해요.'),
  Mission(
    'bag_items',
    '🎒',
    '가방 속 물건',
    '가방에 든 물건 다섯 개를 보고, 가방을 닫은 뒤 무엇이 있었는지 말해요.',
  ),
  Mission(
    'whats_missing',
    '🧸',
    '무엇이 없어졌을까',
    '물건 다섯 개를 보고 눈을 감아요. 어른이 하나를 숨기면 무엇이 없어졌는지 맞혀요.',
  ),
  Mission(
    'teach_english',
    '🔤',
    '영어 선생님 되기',
    '오늘 배운 영어 단어 세 개를 엄마 아빠에게 가르쳐 줘요.',
  ),
  Mission('route', '🗺️', '길 안내하기', '집에서 놀이터나 학교까지 가는 길을 순서대로 설명해요.'),
  Mission('phone_number', '📞', '전화번호 기억하기', '엄마나 아빠의 전화번호를 보지 않고 말해 봐요.'),
  Mission('song_line', '🎵', '노래 한 소절', '어른이 부른 노래 한 소절을 듣고, 가사를 따라 불러요.'),
  Mission(
    'table_spots',
    '🧩',
    '제자리 찾기',
    '탁자 위 물건 네 개의 자리를 기억해요. 섞은 뒤에 제자리에 다시 놓아요.',
  ),
  Mission('color_hunt', '🌈', '색깔 보물찾기', '빨간색, 노란색, 파란색 물건을 순서대로 하나씩 찾아와요.'),
  Mission('today3', '📝', '오늘 있었던 일', '오늘 있었던 일 세 가지를 일어난 순서대로 말해요.'),
  Mission('recipe', '🍳', '요리 순서 기억하기', '간식 만드는 순서를 듣고, 순서대로 함께 만들어요.'),
  Mission(
    'number_chain',
    '🔢',
    '숫자 이어 말하기',
    '어른과 번갈아 숫자를 하나씩 더하며, 지금까지 나온 숫자를 모두 말해요.',
  ),
  Mission(
    'picture_look',
    '👀',
    '그림 기억하기',
    '그림이나 사진 한 장을 열까지 세는 동안 보고, 뒤집은 뒤 무엇이 있었는지 말해요.',
  ),
  Mission('living_room', '🛋️', '눈 감고 거실 말하기', '눈을 감고 거실에 있는 물건 다섯 개를 말해요.'),
];

Mission? missionById(String id) {
  for (final m in missions) {
    if (m.id == id) return m;
  }
  return null;
}
