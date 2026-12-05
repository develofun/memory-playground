// 함께하기 E2E
//  번갈아 시장에 가면: 협동(하트 3개, 틀리면 상대 차례, 최고 기록) → 대결(먼저 틀린 사람이 짐)
//  놀이 미션 카드: 뽑기·다른 카드·새로고침 후 유지·부모 확인(곱셈) → 스티커(하루 3장) → 부모 기록
import { readFileSync } from 'node:fs';
import { launch, createProfile, enableSemantics, openParentMenu, solveParentGate, assert } from './helpers.mjs';

// 그림판 물건 이름 (앱 시드에서 읽음)
const seed = readFileSync(new URL('../../lib/data/seed/items_seed.dart', import.meta.url), 'utf8');
const marketBlock = seed.slice(seed.indexOf('const marketItems'), seed.indexOf('];', seed.indexOf('const marketItems')));
const itemNames = [...marketBlock.matchAll(/Item\('([^']+)'/g)].map((m) => m[1]);

const app = await launch('together', { time: new Date('2026-12-05T18:00:00+09:00') });
const { page, shot, tts, button, hasText, hasLabel, waitForLabel } = app;

const settle = () => page.waitForTimeout(600);
async function tapButton(name, exact = false) {
  await button(name, exact).waitFor({ timeout: 10000 });
  await settle();
  await button(name, exact).click();
}

/** 화면에 보이는 그림판 물건 이름들. */
async function gridNames() {
  const names = await page.getByRole('button').evaluateAll((els) =>
    els.map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim()),
  );
  return names.filter((n) => itemNames.includes(n));
}

let chain = [];

/** [준비됐어요]를 누르고 지금 차례 사람이 할 일을 한다. */
async function turn({ wrong = false } = {}) {
  await tapButton('준비됐어요');
  await settle();
  if (chain.length > 0) {
    let order = wrong ? [...chain].reverse() : chain;
    if (wrong && chain.length === 1) order = [(await gridNames()).find((n) => n !== chain[0])];
    for (const n of order) await button(n, true).click();
    if (wrong) {
      await button(/^(다음|결과 보기)$/).waitFor({ timeout: 5000 });
      return 'miss';
    }
    await waitForLabel('🎉 맞았어요!');
  }
  // 새 물건 고르기 → 줄 전체를 읽어 줌
  const pick = (await gridNames()).find((n) => !chain.includes(n));
  await tts();
  await button(pick, true).click();
  chain.push(pick);
  await button('준비됐어요').waitFor({ timeout: 10000 });
  const spoken = (await tts()).map((e) => e.text);
  const heard = spoken.filter((t) => /도 (있고|있어요)$/.test(t)).map((t) => t.replace(/도 (있고|있어요)$/, ''));
  assert(heard.join(',') === chain.join(','), `줄 전체를 읽어 줌: ${heard.join(', ')}`);
  return 'ok';
}

await createProfile(app);
await tapButton('함께하기');
await tapButton('번갈아 시장에 가면');
await button('시작!').waitFor();
assert(await hasText('누구랑 할까요?'), '설정 화면');
await page.getByRole('checkbox', { name: /아빠/ }).click();
await settle();
await shot('setup');

// ── 협동 ──
await tts();
await tapButton('시작!');
await waitForLabel('테스트 차례!');
assert((await tts()).some((e) => e.text.includes('테스트 먼저')), '아이 먼저 안내');
await shot('handoff');
await turn(); // 테스트: 1개 고르기
assert(await hasText('아빠 차례!'), '차례가 아빠에게');
await turn(); // 아빠: 1개 기억 + 추가
await turn(); // 테스트: 2개 기억 + 추가
await shot('add');
assert(chain.length === 3, '줄 3개');

// 아빠가 틀림 → 하트 2개, 테스트 차례, 같은 줄
assert(await hasText('아빠 차례!'), '아빠 차례');
await turn({ wrong: true });
assert(await hasLabel(/하트가 2개 남았어요/), '협동: 틀리면 하트 하나');
assert(await hasText('정답은 이거였어요'), '정답 보여주기');
await shot('miss');
await tapButton('다음', true);
await waitForLabel('테스트 차례!');
assert(await hasLabel('하트 2개, 줄 3개'), '줄은 그대로 3개');
await turn(); // 테스트: 3개 기억 + 추가 → 4개
await turn({ wrong: true }); // 아빠 틀림 (하트 1)
await tapButton('다음', true);
await turn({ wrong: true }); // 테스트 틀림 (하트 0)
assert(await hasLabel(/하트를 다 썼어요/), '하트를 다 쓰면 끝');
await tapButton('결과 보기');
await waitForLabel(/둘이 합쳐 3개까지/);
assert(await hasText('테스트: 2번 기억 성공'), '아이 기억 성공 2번');
await shot('coop-result');

// ── 대결 ──
await tapButton('방식 바꾸기');
await waitForLabel(/최고 기록: 3개/);
console.log('✔ 협동 최고 기록 표시');
await page.getByRole('radio', { name: /대결/ }).click();
await settle();
assert(await hasText('먼저 틀리는 사람이 져요!'), '대결 설명');
await tapButton('시작!');
chain = [];
await turn(); // 테스트 고르기
await turn({ wrong: true }); // 아빠 틀림
await tapButton('결과 보기');
await waitForLabel(/테스트 승리!/);
await shot('duel-result');
await page.getByRole('button', { name: 'Back' }).click();

// ── 놀이 미션 카드 ──
await tapButton('놀이 미션 카드');
await tts();
await tapButton('카드 뽑기');
await waitForLabel(/미션 카드 /);
const said = (await tts()).map((e) => e.text).join(' ');
assert(said.length > 10, `카드 읽어 주기: "${said}"`);
const cardLabel = () =>
  page.evaluate(() => {
    const texts = [...document.querySelectorAll('flt-semantics')]
      .map((el) => el.getAttribute('aria-label') || el.textContent || '')
      .filter((t) => t.startsWith('미션 카드 '))
      .sort((a, b) => a.length - b.length);
    return texts[0] ?? null;
  });
const first = await cardLabel();
await shot('mission-card');
await tapButton('다른 카드');
await page.waitForTimeout(800);
const second = await cardLabel();
assert(first !== second, `다른 카드: ${first} → ${second}`);

// 새로고침해도 뽑아 둔 카드 유지
await page.reload();
await enableSemantics(page);
await tapButton('함께하기');
await tapButton('놀이 미션 카드');
await waitForLabel(/미션 카드 /, 15000);
assert((await cardLabel()) === second, '새로고침 후에도 같은 카드');

for (let i = 1; i <= 4; i++) {
  if (i > 1) await tapButton('카드 또 뽑기');
  await tapButton('다 했어요!');
  await solveParentGate(app);
  await waitForLabel('미션 완료!');
  if (i <= 3) assert(await hasLabel(/새 스티커/), `${i}번째 미션 → 스티커`);
  else assert(await hasText('오늘 미션 스티커는 다 받았어요.'), '4번째는 스티커 없음 (하루 3장)');
  if (i === 1) await shot('mission-done');
}
assert(await hasText('오늘 한 미션 4개'), '오늘 한 미션 4개');

// 부모 기록
await page.goto(page.url().replace(/#.*$/, '#/home'));
await page.reload();
await enableSemantics(page);
await button('오늘의 코스').waitFor({ timeout: 15000 });
await openParentMenu(app);
await tapButton('놀이 미션 카드');
await waitForLabel('완료한 미션 4번');
await shot('parent-missions');

await app.finish();
