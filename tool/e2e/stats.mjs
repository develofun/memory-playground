// 부모 기록 화면 E2E
//  12/4 시장에 가면 (2개✓ 3개✓ ✗ ✗ → 최고 3, 2/4) → 12/5 (2개✓ 3개✓ 4개✓ ✗ ✗ → 최고 4, 3/5)
//  → 부모 메뉴 > 기록 보기: 요약, 정답률(5/9 = 56%), 날짜별 그래프 이름표, 7일/30일 전환
import { launch, createProfile, openParentMenu, assert } from './helpers.mjs';

const app = await launch('stats', { time: new Date('2026-12-04T18:00:00+09:00') });
const { page, shot, tts, button, hasText, hasLabel, waitForLabel } = app;

async function playRound(wrong) {
  await button('하나 지우기').waitFor({ timeout: 20000 });
  const items = (await tts())
    .map((e) => e.text)
    .filter((t) => /도 (있고|있어요)$/.test(t))
    .map((t) => t.replace(/도 (있고|있어요)$/, ''));
  for (const name of wrong ? [...items].reverse() : items) await button(name, true).click();
  await page.getByRole('button', { name: /다음|결과 보기/ }).first().waitFor({ timeout: 5000 });
  return items.length;
}

/** 시장에 가면 한 판: 맞히는 라운드 n번 후 두 번 틀려서 끝. */
async function playMarket(okRounds) {
  await button('시장에 가면').click();
  await button('시작!').waitFor();
  await tts();
  await button('시작!').click();
  for (let i = 0; i < okRounds; i++) {
    await playRound(false);
    await button('다음').click();
  }
  await playRound(true);
  await button('다음').click();
  await playRound(true);
  await button('결과 보기').click();
  await button('홈으로').waitFor({ timeout: 10000 });
  await button('홈으로').click();
  await button('오늘의 코스').waitFor({ timeout: 10000 });
}

await createProfile(app, '첫째');
await playMarket(2);
await page.clock.setFixedTime(new Date('2026-12-05T18:00:00+09:00'));
await playMarket(3);

await openParentMenu(app);
assert(await hasText('게임별 기억력 그래프'), '부모 메뉴: 기록 보기 설명');
await button('기록 보기').click();
await waitForLabel('첫째의 기록');
await page.waitForTimeout(500);

assert(await hasText('최근 7일 중 2일 놀았어요'), '요약: 2일 놀았어요');
assert(await hasText('오늘의 코스 연속 기록 없음'), '요약: 코스 연속 없음');
assert(await hasText('정답률 56%'), '시장에 가면 정답률 5/9 = 56%');
assert(await hasText('2판 · 최고 물건 4개'), '시장에 가면 2판, 최고 4개');
assert(await hasLabel('날짜별 최고 기록: 12/4 물건 3개, 12/5 물건 4개'), '그래프 이름표 (날짜별 최고)');
assert(await hasText('이 기간에는 기록이 없어요'), '안 한 게임은 빈 안내');
assert((await page.getByRole('button', { name: '🐶' }).count()) === 0, '아이가 한 명이면 아이 칩 없음');
await shot('7days');

await page.mouse.wheel(0, 2000);
await page.waitForTimeout(500);
assert(await hasText('아직 틀린 단어가 없어요'), '영어: 틀린 단어 없음');
assert(await hasLabel('번갈아 시장에 가면: 협동 0판 · 대결 0판'), '함께하기 0판');
await shot('bottom');

await page.mouse.wheel(0, -4000);
await page.waitForTimeout(300);
const days30 = page.getByRole('radio', { name: '최근 30일' });
await days30.click();
await waitForLabel('최근 30일 중 2일 놀았어요');
assert((await days30.getAttribute('aria-checked')) === 'true', '30일 보기 선택됨');
await shot('30days');

await app.finish();
