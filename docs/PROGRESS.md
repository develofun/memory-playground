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
| 7 | 부모 기록 화면: 요약·게임별 그래프·정답률·자주 틀리는 단어·미션/함께하기 | ✅ |
| 8 | 배포: 웹(GitHub Pages), 서명 APK(GitHub Releases v1.0.0) | ✅ (실기기 확인 남음) |

6단계 뒤에 고친 것: 뒤로 가기를 하면 음성이 바로 멈춤 (앱 전체 NavigatorObserver + 게임 나가기 확인 창 전에 중단, [계속하기]하면 듣기를 처음부터 다시).

## 7단계에서 만든 것: 부모 기록 화면
- 부모 메뉴 > 기록 보기 (`lib/features/parent/stats_screen.dart`, 집계는 `stats_logic.dart`)
- 한 페이지 스크롤: 요약(코스 연속 일수, 기간 중 놀았던 날) → 숫자 거꾸로·시장에 가면·지시 따르기 그래프 → 영어 단어 → 미션·함께하기
- 기간 7일/30일 전환, 아이가 둘 이상이면 위쪽 칩으로 전환
- 그래프: 날짜별 그날 최고 단계(하루 여러 판이면 최고값), 정답률은 카드 오른쪽에 숫자로
- 그래프는 `fl_chart` 대신 `CustomPainter`로 직접 그림 (패키지 추가가 권한 확인에서 막혔고, 꺾은선 하나라 충분)
- 시장에 가면 기록에 `attempts`(성공+틀림)를 새로 저장. 이전 기록은 정답률 계산에서 빠짐

## 8단계: 배포
- ✅ 웹: https://develofun.github.io/memory-playground/ — main 푸시 시 `.github/workflows/deploy-web.yml`로 자동 배포
  - Flutter 기본 서비스 워커는 하위 경로에서 캐시를 못 써서 빌드 뒤 `tool/patch_service_worker.sh`로 고침 (실제 주소에서 오프라인 열기 확인)
- ✅ 앱 아이콘 (`tool/icons/make_icons.mjs`), 설치 안내 `docs/INSTALL.md`
- ✅ 서명 설정: `android/key.properties` → 키스토어 `~/.android-keys/memory-playground.jks` (둘 다 커밋 금지, **사용자가 백업 필요**)
- ✅ release APK: https://github.com/develofun/memory-playground/releases/tag/v1.0.0 (`memory-playground-1.0.0.apk`, 54MB, 인증서 CN=Memory Playground)
  - 새 버전 올리는 방법은 README '배포' 참고 (pubspec version의 + 뒤 숫자를 매번 올릴 것)
- ✅ 실기기 APK 설치 확인 (사용자). 앱 검사·출처 허용 경고가 번거로워 **Google Play 내부 테스트**로 가기로 함
- Google Play 준비물: 안내서 `docs/PLAY_STORE.md`, 그래픽·스크린샷 `docs/store/`, 개인정보 처리방침 `web/privacy.html`
  - 1.0.1+2: 숫자 7개일 때 좁은 휴대폰(폭 360)에서 입력 칸이 잘리던 문제 수정 (스토어 스크린샷 찍다가 발견) → GitHub Releases v1.0.1
- ✅ 1.1.0+3 백업과 복원 (앱을 지워도 기록 유지)
  - 부모 메뉴 > 백업과 복원: 백업 파일 만들기(`file_picker` 저장 창, 웹은 다운로드) / 불러오기(기록 통째로 교체, 확인 창)
  - 파일: `기억력놀이터-백업-YYYY-MM-DD.json` (`lib/core/backup.dart`, 형식 app/format/exportedAt/boxes)
  - 마지막 백업 후 7일(또는 백업한 적 없음) → 부모 메뉴 맨 위 안내 카드
  - 안드로이드 자동 백업: `res/xml/backup_rules.xml`, `data_extraction_rules.xml` (app_flutter/ 만). 실기기 확인은 아직
  - 앱 안에서 백업 파일 삭제는 넣지 않기로 함 (재설치 후엔 권한상 못 지움, 내 파일·드라이브에서 정리)
- ✅ 1.2.0+4 놀이 알림 (로컬 알림, 서버 푸시 아님 — 인터넷 권한·데이터 수집 없이 유지)
  - `lib/core/reminder.dart`: `planReminders()`가 앞으로 7일 알림 계산 → `flutter_local_notifications`로 예약 (inexact, 정확한 알람 권한 없음)
  - 그날 모든 아이가 코스를 했으면 안 보냄 / 하면 연속이 이어지는 아이가 있으면 '연속 기록' 알림 / 아니면 '매일 놀이' 알림
  - 다시 계산: 앱 시작, 앱 나갈 때(paused), 코스 완료, 설정 변경, 백업 불러오기
  - 권한: 첫 실행 때 한 번 묻기 (POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED). 부모 메뉴 > 놀이 알림: 켜기/끄기, 시간(기본 오후 7시)
  - 웹은 '안드로이드 앱에서만' 안내. 실기기 알림 표시 확인 완료
  - 패키지 추가 후 웹 빌드에 플러그인이 빠지면 `flutter clean` (오래된 web_plugin_registrant 캐시)
- ✅ 1.3.0+5 웹 설치 안내 띠 (웹 전용, APK는 1.2.0 그대로)
  - 메인 페이지 https://develofun.github.io/ (별도 저장소 develofun/develofun.github.io): 앱 카드 목록 + 기기별 설치 안내
  - `web/index.html`: 휴대폰 브라우저에서 설치하지 않고 열었을 때만 위쪽에 띠. 홈 화면 앱으로 열면 안 보임
    - 안드로이드: 크롬이 설치 가능을 알리면(beforeinstallprompt) [설치] 버튼, 아니면 '크롬 메뉴(⋮) → 앱 설치' 안내
    - 아이폰·아이패드: '사파리 공유 → 홈 화면에 추가' 안내 (설치 안 하면 사파리가 7일 뒤 기록을 지울 수 있음)
    - ✕로 닫으면 7일 동안 안 보임 (localStorage `installBarClosedAt`)
  - 띠가 있으면 앱이 그 아래로 밀림: `web/flutter_bootstrap.js`에서 Flutter를 `#app` 상자(hostElement)에 띄움
    - 상자 모드에서는 Flutter가 viewport 메타와 body 스타일을 넣지 않아서 `index.html`에 직접 넣음 (빠지면 휴대폰에서 앱이 컴퓨터 폭으로 작게 보임)
  - `navigator.storage.persist()`로 저장 공간 유지 요청 (파이어폭스는 권한 창이 떠서 제외)
  - 띠에 `z-index`: 휴대폰에서는 Flutter가 body에 화면 전체 크기의 투명한 접근성 요소(`flt-semantics-placeholder`)를 넣어 띠 버튼 터치를 가져감
    - PC 흉내에서는 이 요소가 작게 만들어져 안 보임 → e2e는 `navigator.platform`을 `Linux armv81`(갤럭시 실제 값)로 바꿔 재현
  - 설치 신호가 오기 전 메뉴 안내는 브라우저별: 크롬 / 삼성 인터넷(현재 페이지 추가 → 웹 앱으로 설치) / 그 밖의 브라우저(일반 문구)
    - 카카오톡·네이버 앱 등 앱 안 브라우저는 설치가 안 되므로 '다른 브라우저로 열기' 안내
    - 아이폰 사파리가 아닌 브라우저는 '사파리' 없이 공유 → 홈 화면에 추가
  - 시크릿 창에서는 브라우저가 설치를 막아서 [설치] 버튼이 안 뜸 (정상)

## 데이터가 어디에 있나 (Hive, Map 저장)
- `sessions` box: 모든 게임 기록. 공통 키 `profileId, gameId, startedAt, endedAt, correctCount, bestCorrectLevel, stars`
  - gameId: `digit_backward`, `market`(attempts), `instruction`, `english`, `course`(코스 완료 = 달력 도장), `mission`(missionId), `together_market`(mode, partner, winner, completed)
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
flutter analyze && flutter test          # 105개
tool/serve_web.sh                         # 빌드 + http://localhost:5560 (서비스 워커 없음)
cd tool/e2e && npm run all                # 서버를 띄운 상태에서 화면 점검 12개 (설치 띠 포함)
```
- e2e 팁: Flutter 접근성 트리를 켜고(`enableSemantics`) 버튼 이름표로 찾음. 음성은 speechSynthesis를 가로채 기록(`tts()`), `launch(name, { time, speechMs })`로 날짜 고정·말하는 시간 흉내.
- 실패하면 `tool/e2e/screenshots/<이름>/FAILED.png`

## 남은 숙제 (실기기)
- 안드로이드에서 한국어·영어 TTS 음성 확인, 단어 편집기 글자 지우기(실제 키보드) 확인
- ✅ 1.2.0 실기기 확인 (2026-12-06): 놀이 알림 표시, 백업 파일 저장·불러오기 정상
- 안드로이드 자동 백업(재설치 시 자동 복원)은 아직 확인 안 함
- ✅ 1.3.0 설치 안내 띠 (2026-12-12, 갤럭시): 크롬 [설치]로 실제 설치, 삼성 인터넷 띠 표시
- 아이폰 사파리에서 띠 표시·홈 화면 추가 후 띠 사라짐은 아직
- 실기기 확인 팁: USB 디버깅 → `adb forward tcp:9222 localabstract:chrome_devtools_remote`(크롬), `Terrace_devtools_remote`(삼성 인터넷) → Playwright `connectOverCDP`
