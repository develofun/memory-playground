{{flutter_js}}
{{flutter_build_config}}

// 앱을 body 전체가 아니라 #app 상자 안에 띄운다 (위쪽 설치 안내 띠 자리를 비워 두기 위해).
// 서비스 워커 버전은 --pwa-strategy=none(로컬 확인용) 빌드에서는 null → 서비스 워커를 쓰지 않음.
const serviceWorkerVersion = {{flutter_service_worker_version}};
_flutter.loader.load({
  serviceWorkerSettings: serviceWorkerVersion ? { serviceWorkerVersion } : undefined,
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine({
      hostElement: document.getElementById('app'),
    });
    await appRunner.runApp();
  },
});
