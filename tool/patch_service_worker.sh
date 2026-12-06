#!/usr/bin/env bash
# Flutter 기본 서비스 워커는 파일 키를 도메인 루트(origin) 기준으로 계산해서
# GitHub Pages처럼 하위 경로(/memory-playground/)에 올리면 캐시를 못 쓴다 (오프라인 불가).
# 기준을 서비스 워커 scope(하위 경로 포함)로 바꾼다. flutter build web 다음에 실행.
set -euo pipefail
sw="${1:-build/web/flutter_service_worker.js}"
count=$(grep -c 'var origin = self.location.origin;' "$sw" || true)
if [ "$count" -eq 0 ]; then
  echo "패치할 곳을 찾지 못함: $sw (Flutter 버전이 바뀌었는지 확인)" >&2
  exit 1
fi
sed -i.bak "s#var origin = self.location.origin;#var origin = self.registration.scope.replace(/\\\\/\$/, '');#" "$sw"
rm -f "$sw.bak"
echo "서비스 워커 패치: ${count}곳"
