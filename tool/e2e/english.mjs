// 영어 단어 E2E (날짜를 바꿔 가며 간격 반복 확인)
//  1일차: 새 단어 3개 익히기 → 퀴즈(1개 틀림 → 끝에서 다시) → 결과 → '오늘 공부 끝'
//  2일차: 어제 단어 3개 복습 + 새 단어 3개
//  부모: 단어 추가(입력 검사 포함)·기본 단어 끄기 → 3일차: 추가한 단어가 먼저 나옴
import { launch, createProfile, enableSemantics, openParentMenu, assert } from './helpers.mjs';

const DAY = 24 * 60 * 60 * 1000;
const day1 = new Date('2026-12-05T18:00:00+09:00');
const app = await launch('english', { time: day1 });
const { page, shot, tts, button, hasText } = app;

const said = async () => (await tts()).map((e) => `${e.lang === 'en-US' ? 'EN' : 'KO'}:${e.text}`);

async function openEnglish() {
  await button('영어 단어').click();
  await page.getByRole('button', { name: /시작!|홈으로/ }).first().waitFor();
}

/** 익히기 카드를 모두 넘기며 배운 단어 목록을 돌려준다. */
async function learnCards(count) {
  const learned = [];
  for (let i = 0; i < count; i++) {
    await button('다음').waitFor();
    await page.waitForTimeout(300);
    const s = await said();
    learned.push(s.find((t) => t.startsWith('EN:'))?.slice(3));
    if (i === 0) {
      console.log(`  카드 음성: ${s.join(' / ')}`);
      await shot('learn-card');
    }
    await button('다음').click();
  }
  return learned;
}

/** 퀴즈 한 문항: 들린 단어를 고르거나(wrong이면 다른 그림을) 누른다. */
async function quiz({ wrong = false, label } = {}) {
  await page.getByRole('button', { name: '다시 듣기' }).waitFor({ timeout: 10000 });
  await page.waitForTimeout(500);
  const word = (await said()).filter((t) => t.startsWith('EN:')).pop()?.slice(3);
  const names = await page
    .getByRole('button')
    .evaluateAll((els) => els.map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim()));
  const choices = names.filter((n) => n && !['다시 듣기', 'Back'].includes(n));
  assert(choices.length === 4 && choices.includes(word), `"${word}" 보기 4개 [${choices.join(', ')}]`);
  if (label) await shot(`${label}-question`);
  const pick = wrong ? choices.find((c) => c !== word) : word;
  await button(pick, true).click();
  await page.getByRole('button', { name: /다음|결과 보기/ }).first().waitFor({ timeout: 5000 });
  await page.waitForTimeout(400);
  const fb = await said();
  if (label) await shot(`${label}-answer`);
  console.log(`  🔊 ${word} → ${pick} ${wrong ? '✗' : '✓'} · ${fb.join(' / ')}`);
  await page.getByRole('button', { name: /다음|결과 보기/ }).first().click();
  return word;
}

// ───────── 1일차 ─────────
await createProfile(app);
await openEnglish();
assert(await hasText('새 단어 3개'), '1일차: 새 단어 3개');
await shot('day1-intro');
await tts();
await button('시작!').click();
const learned1 = await learnCards(3);
assert(learned1.join() === 'dog,cat,rabbit', `기본 단어 순서대로 배움 (${learned1.join(', ')})`);

const w1 = await quiz({ wrong: true, label: 'quiz-wrong' });
await quiz({ label: 'quiz-correct' });
await quiz();
const retried = await quiz();
assert(retried === w1, `틀린 단어(${w1})를 끝에서 한 번 더`);

await button('한 번 더').waitFor({ timeout: 10000 });
assert(await hasText('처음에 맞힌 단어: 2 / 3'), '결과: 처음 시도 2 / 3');
assert(await hasText('새로 배운 단어: dog, cat, rabbit'), '결과: 새로 배운 단어 목록');
await shot('day1-result');
await button('한 번 더').click();
await button('더 연습하기').waitFor();
assert(await hasText('오늘 영어 공부 끝!'), '같은 날 다시 들어오면 오늘 공부 끝');
await shot('day1-done');
await button('홈으로').click();

// ───────── 2일차 ─────────
await page.clock.setFixedTime(new Date(day1.getTime() + DAY));
await page.reload();
await enableSemantics(page);
await button('오늘의 코스').waitFor({ timeout: 15000 });
await openEnglish();
assert(await hasText('새 단어 3개 · 복습 3개'), '2일차: 어제 단어 3개 복습 + 새 단어 3개');
await shot('day2-intro');
await tts();
await button('시작!').click();
const learned2 = await learnCards(3);
assert(learned2.join() === 'bird,fish,lion', `이어서 새 단어 (${learned2.join(', ')})`);
const quizzed = [];
for (let i = 0; i < 6; i++) quizzed.push(await quiz());
assert(
  ['dog', 'cat', 'rabbit'].every((w) => quizzed.slice(0, 3).includes(w)),
  `복습 단어가 먼저 (${quizzed.join(', ')})`,
);
await button('한 번 더').waitFor({ timeout: 10000 });
assert(await hasText('처음에 맞힌 단어: 6 / 6'), '2일차 결과 6 / 6');
await button('홈으로').click();

// ───────── 부모: 단어 관리 ─────────
await openParentMenu(app);
await button('영어 단어 관리').click();
await button('단어 추가').waitFor();
await button('단어 추가').click();
/**
 * 빈 칸(이름표로 찾기)을 눌러 포커스한 뒤 키보드로 입력한다.
 * Playwright의 가짜 단축키(전체 선택→지우기)는 Flutter 웹 입력에 전달되지 않으므로
 * 이미 글자가 있는 칸을 지우지 않고, 새 창의 빈 칸에만 입력한다.
 */
async function typeInto(label, text) {
  await page.getByRole('textbox', { name: label }).first().click();
  await page.waitForTimeout(400); // Flutter 웹은 포커스 이동이 비동기 → 기다렸다가 입력
  await page.keyboard.type(text);
  await page.waitForTimeout(200);
}
// 입력 검사: 영어 칸에 한글 → 안내 문구 → 취소
await typeInto(/영어 단어/, '로켓');
await button('저장', true).click();
assert(await hasText('영어 알파벳으로 입력해 주세요'), '영어 칸에 한글 → 입력 안내');
await button('취소', true).click();
// 새 창에서 올바르게 입력
await button('단어 추가').click();
await typeInto(/영어 단어/, 'rocket');
await typeInto(/^뜻/, '로켓');
await typeInto(/그림/, '🚀');
await typeInto(/예문/, 'The rocket is fast.');
await shot('word-editor');
await button('저장', true).click();
await button('rocket 고치기').waitFor({ timeout: 5000 }); // 목록에 추가된 단어의 [고치기] 버튼
assert(await hasText('직접 추가한 단어 1개'), '단어 추가됨');
await page.getByRole('switch', { name: /elephant/ }).click();
await page.waitForTimeout(300);
assert(await hasText('기본 단어 83 / 84개 사용'), '기본 단어 끄기 (elephant)');
await shot('words-manage');

// ───────── 3일차: 추가한 단어가 먼저 ─────────
await page.clock.setFixedTime(new Date(day1.getTime() + 2 * DAY));
await page.goto(page.url().replace(/#.*$/, '#/home'));
await page.reload(); // 주소의 # 부분만 바뀌면 새로 불러오지 않으므로 직접 새로고침
await enableSemantics(page);
await button('오늘의 코스').waitFor({ timeout: 15000 });
await openEnglish();
await tts();
await button('시작!').click();
const learned3 = await learnCards(3);
assert(learned3[0] === 'rocket', `부모가 추가한 단어가 먼저 (${learned3.join(', ')})`);
assert(!learned3.includes('elephant'), '끈 기본 단어(elephant)는 나오지 않음');

await page.getByRole('button', { name: 'Back' }).click();
await button('그만하기').click();
await button('오늘의 코스').waitFor({ timeout: 5000 });

await app.finish();
