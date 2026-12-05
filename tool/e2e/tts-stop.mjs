// 뒤로 가기 하면 말하던 음성이 멈추는지 (말 한 마디 = 2.5초로 흉내)
import { launch, createProfile, assert } from './helpers.mjs';

const app = await launch('tts-stop', { speechMs: 2500 });
const { page, shot, tts, button, hasText } = app;
const speaking = () => page.evaluate(() => window.__speaking?.text ?? null);
const settle = (ms = 600) => page.waitForTimeout(ms);
/** 음성이 나오기 시작할 때까지 (최대 8초) 기다린다. */
async function untilSpeaking() {
  for (let i = 0; i < 80; i++) {
    if ((await speaking()) !== null) return true;
    await page.waitForTimeout(100);
  }
  return false;
}

await createProfile(app);

// 1) 설명 화면에서 [설명 듣기] 중 뒤로 → 바로 멈춤
await button('숫자 거꾸로').click();
await button('시작!').waitFor();
await settle();
await tts();
await button('설명 듣기').click();
assert(await untilSpeaking(), '설명 읽는 중');
await page.getByRole('button', { name: 'Back' }).click();
await settle(200);
assert((await speaking()) === null, '설명 화면 뒤로 → 음성 멈춤');
await button('오늘의 코스').waitFor();

// 2) 숫자를 듣는 중 뒤로 → 확인 창 뒤에서 계속 읽지 않음
await button('숫자 거꾸로').click();
await button('시작!').waitFor();
await settle();
await button('시작!').click();
assert(await untilSpeaking(), '숫자 읽는 중');
await tts();
await page.getByRole('button', { name: 'Back' }).click();
await button('계속하기').waitFor();
await settle(200);
assert((await speaking()) === null, '확인 창이 뜨면 음성 멈춤');
await settle(3000);
assert((await tts()).length === 0, '확인 창이 떠 있는 동안 다음 숫자를 읽지 않음');
await shot('confirm');

// 3) [계속하기] → 처음부터 다시 들려줌 → 입력까지 정상 진행
await button('계속하기').click();
await settle(1500);
assert((await tts()).some((e) => /^\d$/.test(e.text)), '계속하기 → 숫자를 다시 읽어 줌');
await button('다시 듣기').waitFor({ timeout: 15000 });
console.log('✔ 다 읽은 뒤 입력 화면으로');

// 4) [그만하기] → 홈, 음성 없음
await button('다시 듣기').click();
await settle(800);
await page.getByRole('button', { name: 'Back' }).click();
await button('그만하기').click();
await button('오늘의 코스').waitFor();
await settle(200);
assert((await speaking()) === null, '그만하기 → 음성 멈춤');

// 5) 일반 화면: 홈 인사말(앱 음성)이 나오는 중 스티커북에 갔다가 뒤로
await button('테스트, 안녕!').click();
await button('스티커북').click();
await page.getByRole('button', { name: 'Back' }).waitFor();
assert(await untilSpeaking(), '인사말 읽는 중 (스티커북)');
await page.getByRole('button', { name: 'Back' }).click();
await settle(150);
assert((await speaking()) === null, '일반 화면 뒤로 → 음성 멈춤');

await app.finish();
