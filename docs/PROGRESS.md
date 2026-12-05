# 진행 상황 · 이어서 작업하기

전체 계획은 [PLAN.md](PLAN.md)를 보세요. 이 문서는 **지금 어디까지 했고, 다음에 무엇을 할지** 정리한 인수인계 문서입니다.

## 단계별 상태
| 단계 | 내용 | 상태 |
|---|---|---|
| 0 | GitHub, Flutter 프로젝트 생성 | ✅ |
| 0-1 | 환경 (Android SDK cmdline-tools, JDK 21) | ✅ (라이선스 동의·실기기 연결은 아직) |
| 1 | 뼈대: 프로필, 홈, 부모 잠금, 소리 설정 | ✅ |
| 2 | 게임 공통 틀 + 숫자 거꾸로 | ✅ |
| 3 | 시장에 가면, 지시 따르기 | ✅ |
| 4 | 영어 단어 (간격 반복, 부모 단어 관리) | ✅ |
| 5 | 오늘의 코스, 스티커북 | ✅ |
| 6 | 함께하기: 번갈아 시장에 가면(협동·대결), 놀이 미션 카드 20장 | ✅ |
| 7 | **부모 기록 화면** | ⏭️ 다음 차례 |
| 8 | 배포 (서명 APK, GitHub Pages PWA) | 대기 |

6단계 뒤에 고친 것: 뒤로 가기를 하면 음성이 바로 멈춤 (앱 전체 NavigatorObserver + 게임 나가기 확인 창 전에 중단, [계속하기]하면 듣기를 처음부터 다시).

## 다음: 7단계 부모 기록 화면 (계획)
- 부모 메뉴 > "기록 보기" (지금은 `lib/features/parent/parent_home_screen.dart`에서 '준비 중' 스낵바)
- `fl_chart` 추가 예정. 내용 후보:
  - 게임별 최고 레벨(`bestCorrectLevel`) 날짜별 추이, 정답률
  - 연속 학습 일수 (`currentStreak`, `StickerRepository.courseDays`)
  - 자주 틀리는 영어 단어 (`WordProgressRepository`의 wrongCount 등)
  - 미션 완료 기록 (`MissionRepository.logFor`), 함께하기 기록 (gameId `together_market`)
- 시작 전에 사용자와 문답으로 화면 구성을 정할 것 (지금까지 단계마다 그렇게 진행함)

## 데이터가 어디에 있나 (Hive, Map 저장)
- `sessions` box: 모든 게임 기록. 공통 키 `profileId, gameId, startedAt, endedAt, correctCount, bestCorrectLevel, stars`
  - gameId: `digit_backward`, `market`, `instruction`, `english`, `course`(코스 완료 = 달력 도장), `mission`(missionId), `together_market`(mode, partner, winner, completed)
- `levels` box: `'<profileId>:<gameId>'` 난이도, `'<profileId>:mission_current'` 뽑아 둔 미션 카드
- `stickers` box: 스티커 (source: course 1장/일, stars 3장/일, mission 3장/일)
- `words`, `wordProgress`, `profiles`, `settings`

## 작업 방식 (사용자와 합의한 것)
- 단계마다 모르는 것은 **문답으로 정하고** 구현 → 직접 확인(Playwright) → 사용자 확인 → 커밋·푸시
- 공개 저장소: 아이 이름·사진 등 개인정보, 키스토어(`key.properties`, `*.jks`)는 커밋하지 않음
- Android 라이선스 동의(`flutter doctor --android-licenses`)는 사용자가 직접
- 실기기 무선 디버깅은 집·회사 네트워크에서 (공용 와이파이에서는 하지 않기로 함)

## 확인 방법
```bash
flutter analyze && flutter test          # 70개
tool/serve_web.sh                         # 빌드 + http://localhost:5560 (서비스 워커 없음)
cd tool/e2e && npm run all                # 서버를 띄운 상태에서 화면 점검 8개
```
- e2e 팁: Flutter 접근성 트리를 켜고(`enableSemantics`) 버튼 이름표로 찾음. 음성은 speechSynthesis를 가로채 기록(`tts()`), `launch(name, { time, speechMs })`로 날짜 고정·말하는 시간 흉내.
- 실패하면 `tool/e2e/screenshots/<이름>/FAILED.png`

## 남은 숙제 (실기기)
- 안드로이드에서 한국어·영어 TTS 음성 확인, 단어 편집기 글자 지우기(실제 키보드) 확인
