#!/usr/bin/env bash
# 로컬 확인용: 서비스 워커 캐시 없이 웹을 빌드하고 띄운다.
# (기본 빌드는 오프라인용 캐시 때문에 새로 빌드해도 브라우저에 예전 화면이 남을 수 있음)
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web --pwa-strategy=none
exec python3 tool/dev_server.py "${1:-5560}" build/web
