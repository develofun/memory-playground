// Play 스토어용 휴대폰 스크린샷 (1080×1920): 5일 동안 놀이한 기록을 만든 뒤 주요 화면을 찍는다.
// 실행: tool/serve_web.sh 를 띄운 채로  cd tool/e2e && node store_screenshots.mjs
// 저장: docs/store/screenshots/
import { mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { launch, createProfile, openParentMenu } from './helpers.mjs';

const outDir = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'docs', 'store', 'screenshots');
mkdirSync(outDir, { recursive: true });

const day = (d) => new Date(`2026-12-0${d}T18:00:00+09:00`);
const app = await launch('store', { time: day(1), viewport: { width: 360, height: 640 }, scale: 3 });
const { page, tts, button } = app;

let n = 0;
async function snap(name) {
  await page.waitForTimeout(700);
  n += 1;
  const file = join(outDir, `${String(n).padStart(2, '0')}-${name}.png`);
  await page.screenshot({ path: file });
  console.log(`📸 ${file}`);
}

async function backToHome() {
  await page.getByRole('button', { name: 'Back' }).click();
  await button('그만하기').waitFor({ timeout: 5000 });
  await button('그만하기').click();
  await button('오늘의 코스').waitFor({ timeout: 10000 });
}

// ── 숫자 거꾸로 ──
async function digitTrial(backward, mistake = false) {
  await button('다시 듣기').waitFor({ timeout: 15000 });
  const spoken = (await tts()).map((e) => e.text).filter((t) => /^\d$/.test(t));
  const answer = backward && !mistake ? [...spoken].reverse() : spoken;
  for (const d of answer) await button(d, true).click();
  await button('다음').waitFor({ timeout: 5000 });
  await button('다음').click();
}

async function playDigit(mistakes, { first = false } = {}) {
  await button('숫자 거꾸로').click();
  await button('시작!').waitFor();
  await tts();
  await button('시작!').click();
  if (first) {
    for (let i = 0; i < 3; i++) await digitTrial(false);
    await button('시작!').waitFor();
    await tts();
    await button('시작!').click();
  }
  for (let i = 0; i < 6; i++) await digitTrial(true, mistakes.includes(i));
  await button('홈으로').waitFor({ timeout: 10000 });
  await button('홈으로').click();
  await button('오늘의 코스').waitFor({ timeout: 10000 });
}

// ── 시장에 가면 ──
async function marketRound(wrong) {
  await button('하나 지우기').waitFor({ timeout: 20000 });
  const items = (await tts())
    .map((e) => e.text)
    .filter((t) => /도 (있고|있어요)$/.test(t))
    .map((t) => t.replace(/도 (있고|있어요)$/, ''));
  for (const name of wrong ? [...items].reverse() : items) await button(name, true).click();
  await page.getByRole('button', { name: /다음|결과 보기/ }).first().waitFor({ timeout: 5000 });
}

async function playMarket(okRounds) {
  await button('시장에 가면').click();
  await button('시작!').waitFor();
  await tts();
  await button('시작!').click();
  for (let i = 0; i < okRounds; i++) {
    await marketRound(false);
    await button('다음').click();
  }
  await marketRound(true);
  await button('다음').click();
  await marketRound(true);
  await button('결과 보기').click();
  await button('홈으로').waitFor({ timeout: 10000 });
  await button('홈으로').click();
  await button('오늘의 코스').waitFor({ timeout: 10000 });
}

// ── 5일 치 기록 ──
await createProfile(app, '하늘');
const plan = [
  { digit: [2, 4], market: 2 },
  { digit: [3], market: 3 },
  { digit: [1, 5], market: 3 },
  { digit: [4], market: 4 },
  { digit: [], market: 5 },
];
for (let d = 0; d < plan.length; d++) {
  await page.clock.setFixedTime(day(d + 1));
  await playDigit(plan[d].digit, { first: d === 0 });
  await playMarket(plan[d].market);
  console.log(`  12/${d + 1} 기록 완료`);
}

// ── 스크린샷 ──
await snap('home');

// 시장에 가면: 그림판에서 순서대로 누르는 중
await button('시장에 가면').click();
await button('시작!').waitFor();
await tts();
await button('시작!').click();
await button('하나 지우기').waitFor({ timeout: 20000 });
const items = (await tts())
  .map((e) => e.text)
  .filter((t) => /도 (있고|있어요)$/.test(t))
  .map((t) => t.replace(/도 (있고|있어요)$/, ''));
for (const name of items.slice(0, 2)) await button(name, true).click();
await snap('market');
await backToHome();

// 숫자 거꾸로: 숫자판
await button('숫자 거꾸로').click();
await button('시작!').waitFor();
await button('시작!').click();
await button('다시 듣기').waitFor({ timeout: 15000 });
await snap('digit');
await backToHome();

// 영어 단어: 익히기 카드
await button('영어 단어').click();
await button('시작!').waitFor();
await button('시작!').click();
await button('다음').waitFor({ timeout: 10000 });
await snap('english');
await backToHome();

// 놀이 미션 카드
await button('함께하기').click();
await button('놀이 미션 카드').click();
await button('카드 뽑기').click();
await snap('mission');
await page.getByRole('button', { name: 'Back' }).click();
await page.waitForTimeout(500);
await page.getByRole('button', { name: 'Back' }).click();
await button('오늘의 코스').waitFor({ timeout: 10000 });

// 스티커북
await button('스티커북').click();
await snap('stickers');
await page.getByRole('button', { name: 'Back' }).click();
await button('오늘의 코스').waitFor({ timeout: 10000 });

// 부모 기록
await openParentMenu(app);
await button('기록 보기').click();
await app.waitForLabel('하늘의 기록');
await page.mouse.wheel(0, 300);
await snap('parent-stats');

await app.finish();
