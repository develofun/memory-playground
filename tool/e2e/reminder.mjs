// 놀이 알림 E2E (웹): 앱이 알림 패키지 때문에 깨지지 않고, 부모 메뉴에 알림 줄과
// '안드로이드 앱에서만' 안내가 나오는지. 실제 알림은 안드로이드 기기에서 확인.
import { launch, createProfile, openParentMenu, assert } from './helpers.mjs';

const a = await launch('reminder');
await createProfile(a, '하늘');
await openParentMenu(a);
await a.waitForLabel('켜짐 · 오후 7:00');
assert(true, '부모 메뉴: 놀이 알림 켜짐 · 오후 7:00');
await a.button('놀이 알림').click();
await a.waitForLabel('알림은 안드로이드 앱에서만 받을 수 있어요');
assert(true, '웹에서는 안드로이드 전용 안내');
assert(await a.hasLabel('하늘 3일 연속 중이에요'), '알림 예시가 보임');
await a.shot('web');
await a.finish();
