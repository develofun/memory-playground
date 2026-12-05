// 시장에 가면 E2E: 2개→3개→4개(틀림, 기회 1 남음)→4개 재도전(성공)→5개(틀림, 끝) → 결과 → 재진입 시작 길이
import { launch, createProfile, assert } from './helpers.mjs';

const app = await launch('market');
const { page, shot, tts, button, hasText } = app;

await createProfile(app);
await button('시장에 가면').click();
await button('시작!').waitFor();
assert(await hasText('기회가 2번 있어요'), '기회 2번 안내');
await shot('intro');

/** 들려준 물건 이름 목록 ("사과도 있고" → "사과"). */
async function heardItems() {
  await button('하나 지우기').waitFor({ timeout: 20000 }); // 입력 단계
  const texts = (await tts()).map((e) => e.text);
  assert(texts[0] === '시장에 가면', `"${texts.join(' / ')}"`);
  return texts.slice(1).map((t) => t.replace(/도 (있고|있어요)$/, ''));
}

async function playRound({ wrong = false, label } = {}) {
  const items = await heardItems();
  if (label) await shot(`${label}-input`);
  const taps = wrong ? [...items].reverse() : items;
  for (const name of taps) await button(name, true).click();
  await page.getByRole('button', { name: /다음|결과 보기/ }).first().waitFor({ timeout: 5000 });
  const said = (await tts()).map((e) => e.text).join(' ');
  if (label) await shot(`${label}-feedback`);
  console.log(`  [${items.join(', ')}] ${wrong ? '✗' : '✓'} · "${said}"`);
  return items;
}

await tts();
await button('시작!').click();
const r1 = await playRound();
assert(r1.length === 2, '처음 시작 길이 2');
await button('다음').click();

const r2 = await playRound({ label: 'round2' });
assert(r2.length === 3 && r2.slice(0, 2).join() === r1.join(), '맞히면 앞 줄 그대로 + 1개 추가');
await button('다음').click();

const r3 = await playRound({ wrong: true, label: 'wrong' });
assert(r3.length === 4, '4개 줄');
assert(await hasText('기회가 1번 남았어요'), '틀리면 기회 1번 남음 안내');
await button('다음').click();

const r3retry = await playRound();
assert(r3retry.join() === r3.join(), '틀린 줄을 그대로 다시 도전');
await button('다음').click();

const r4 = await playRound({ wrong: true });
assert(r4.length === 5, '5개 줄');
await button('결과 보기').click();

await button('한 번 더').waitFor({ timeout: 10000 });
assert(await hasText('물건 4개까지 기억했어요'), '결과: 최고 4개');
assert(await hasText('성공한 라운드: 3번'), '결과: 성공 3라운드');
const resultSpeech = (await tts()).map((e) => e.text).join(' ');
assert(resultSpeech.includes('별 2개'), `결과 음성: "${resultSpeech}"`);
await shot('result');

// 다시 들어가면 지난 최고(4) - 1 = 3개부터
await button('홈으로').click();
await button('시장에 가면').click();
await tts();
await button('시작!').click();
const again = await heardItems();
assert(again.length === 3, `다음 판은 3개부터 시작 (${again.length}개)`);

await page.getByRole('button', { name: 'Back' }).click();
await button('그만하기').click();
await button('오늘의 코스').waitFor({ timeout: 5000 });
assert(true, '나가기 확인 후 홈으로 이동');

await app.finish();
