# 기억력 놀이터 (memory-playground)

초등학교 저학년 아이의 **순간·단기 기억력(작업기억)**을 놀이로 키우는 Flutter 앱입니다.
Android 앱(APK)과 웹(PWA)을 하나의 코드로 만듭니다.

## 설치하기
- **웹(아이폰·컴퓨터)**: https://develofun.github.io/memory-playground/
- **안드로이드 APK**: [Releases](https://github.com/develofun/memory-playground/releases/latest)
- 자세한 방법: [docs/INSTALL.md](docs/INSTALL.md)

## 주요 기능
- 🔢 **숫자 거꾸로 말하기**: 들은 숫자를 거꾸로 입력
- 🛒 **시장에 가면**: 하나씩 늘어나는 물건을 순서대로 기억
- 📋 **지시 따르기**: 2~4단계 지시를 듣고 순서대로 수행
- 🔤 **영어 단어**: 듣고 그림 고르기, 간격 반복 복습
- 👨‍👧 **함께하기**: 부모와 주고받기 게임, 오프라인 놀이 미션 카드
- ⭐ 자동 난이도 조절, 스티커 보상, 부모용 기록 화면, 아이 여러 명 프로필

모든 데이터는 기기 안에만 저장되며, 서버나 로그인은 없습니다.

자세한 계획은 [docs/PLAN.md](docs/PLAN.md), 진행 상황은 [docs/PROGRESS.md](docs/PROGRESS.md)를 참고하세요.

## 실행 방법
```bash
flutter pub get
flutter run -d chrome          # 웹
flutter run -d <android-device> # 안드로이드 (flutter devices로 확인)
flutter test                   # 단위 테스트
```

## 개발 환경
- Flutter 3.38 / Dart 3.10
- Android 빌드: Android Studio에 포함된 JDK 17 이상

## 개발 도구
- **로컬 웹 확인**: `tool/serve_web.sh` → http://localhost:5560
  오프라인 캐시(서비스 워커) 없이 빌드하고 캐시 금지 헤더로 띄웁니다.
  기본 `flutter build web` 결과를 띄우면 새로 빌드해도 브라우저에 예전 화면이 남을 수 있습니다.
- **화면 점검 (Playwright)**: 위 서버를 띄운 채로 화면 흐름·음성 호출·글꼴 로딩을 자동 확인
  ```bash
  cd tool/e2e && npm install && npx playwright install chromium
  npm run all      # smoke + 게임별(digit · market · instruction · english) + course + together + tts-stop + stats
  ```
  스크린샷은 `tool/e2e/screenshots/`에 저장되고, 실패하면 그 순간 화면이 `FAILED.png`로 남습니다.
- **글꼴 다시 만들기**: `tool/fonts/build_fonts.py` (fonttools 필요). 웹에서 한글·이모지가 □로
  깜빡이지 않도록 Jua(기본), Noto Sans KR(빠진 한글 보충), Noto Color Emoji(웹 전용)를 앱에 포함합니다.
  모두 SIL Open Font License 1.1 — `assets/fonts/LICENSE-*.txt`

## 배포
- **웹**: `main`에 푸시하면 GitHub Actions(`.github/workflows/deploy-web.yml`)가 테스트 → 빌드 → GitHub Pages 배포.
  하위 경로(`/memory-playground/`)에서도 오프라인 캐시가 되도록 빌드 뒤 `tool/patch_service_worker.sh`로 서비스 워커를 고칩니다.
- **APK**: 서명 키 `android/key.properties`(커밋 금지, 저장소 밖 키스토어를 가리킴)가 있으면 그 키로 서명합니다.
  ```bash
  # pubspec.yaml의 version을 올린 뒤 (예: 1.0.1+2 — 뒤 숫자는 매번 증가)
  flutter build apk --release
  cp build/app/outputs/flutter-apk/app-release.apk memory-playground-1.0.1.apk
  gh release create v1.0.1 memory-playground-1.0.1.apk --title "v1.0.1" --notes "변경 내용"
  ```
  키스토어를 잃어버리면 같은 앱으로 업데이트할 수 없습니다 (지우고 다시 설치해야 하고 기록이 사라짐). 꼭 백업해 두세요.
- **앱 아이콘**: `node tool/icons/make_icons.mjs` (Playwright로 SVG를 PNG로 저장)
- **Google Play 내부 테스트**: [docs/PLAY_STORE.md](docs/PLAY_STORE.md) (스토어 그래픽·스크린샷은 `docs/store/`)

## 라이선스
Copyright (c) 2026 develofun. All rights reserved. 열람용 공개이며, 허락 없이 복제·배포·스토어 출시할 수 없습니다. 자세한 내용은 [LICENSE](LICENSE).
