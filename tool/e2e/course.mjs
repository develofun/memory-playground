// 오늘의 코스·스티커북 E2E
//  1일차: 코스(영어 → 숫자 → 시장(최대 5라운드) → 지시) 완주 → 도장·스티커 → 스티커북
//         같은 날 자유 놀이 별 3개 → 스티커 / 홈 카드 '오늘 완료'
//  2일차: 연속 1일째(어제까지) / 3일차: 연속 끊김
import { launch, createProfile, enableSemantics, assert } from './helpers.mjs';
import { playDigit, playEnglish, playInstruction, playMarket } from './players.mjs';

const DAY = 24 * 60 * 60 * 1000;
const day1 = new Date('2026-12-05T18:00:00+09:00');
const app = await launch('course', { time: day1 });
const { page, shot, tts, button, hasText, hasLabel, waitForLabel } = app;

await createProfile(app);
await shot('home-before');
await button('오늘의 코스').click();
await button('시작!').waitFor();
assert(await hasText('4가지 놀이를 차례로 해요'), '코스 4단계 (영어 포함)');
assert(await hasText('끝까지 하면 달력 도장과 스티커를 받아요'), '보상 안내');
await shot('course-intro');

const games = [
  ['영어 단어', playEnglish],
  ['숫자 거꾸로', playDigit],
  ['시장에 가면', playMarket],
  ['지시 따르기', playInstruction],
];
await tts();
await button('시작!').click();
for (let i = 0; i < games.length; i++) {
  const [title, play] = games[i];
  await button('출발!').waitFor({ timeout: 10000 });
  const intro = (await tts()).map((e) => e.text).join(' ');
  assert(intro.includes(title), `${i + 1}/4 안내: "${intro}"`);
  if (i === 1) await shot('between');
  await button('출발!').click();
  await button('시작!').waitFor();
  assert(await hasText(`(${i + 1}/4)`), `${title} 제목에 코스 진행 (${i + 1}/4)`);
  const count = await play(app);
  assert(await hasText('다음 놀이'), `${title} 결과에 [다음 놀이] (${count}문항)`);
  assert(!(await hasLabel(/새 스티커/)), `${title}: 코스 중에는 별 스티커 없음`);
  if (title === '시장에 가면') assert(count === 5, '코스에서 시장에 가면은 5라운드까지');
  if (i === 2) await shot('game-result-in-course');
  await button('다음 놀이').click();
}

await button('스티커북').waitFor({ timeout: 10000 });
assert(await hasText('오늘의 코스 완료!'), '코스 완료 화면');
assert(await hasText('연속 1일째!'), '연속 1일째');
assert(await hasLabel(/새 스티커/), '코스 완료 스티커');
const doneSpeech = (await tts()).map((e) => e.text).join(' ');
assert(doneSpeech.includes('새 스티커'), `완료 음성: "${doneSpeech}"`);
await shot('course-done');

await button('스티커북').click();
await waitForLabel(/도장 1개/);
assert(await hasLabel('연속 1일째!'), '스티커북: 연속 1일째');
await shot('stickerbook');
await page.getByRole('button', { name: 'Back' }).click(); // 스티커북에서 뒤로 → 홈
await button('오늘의 코스').waitFor({ timeout: 5000 });
assert(await hasText('오늘 완료!'), '홈: 오늘의 코스 완료 표시');
await shot('home-after');

// 자유 놀이 별 3개 → 스티커
await button('지시 따르기').click();
await button('시작!').waitFor();
await playInstruction(app);
assert(await hasLabel(/새 스티커/), '자유 놀이 별 3개 → 새 스티커');
await shot('free-play-sticker');
await button('홈으로').click();

await button('스티커북').click();
await page.getByText(/내 스티커 2 \/ 40/).waitFor({ timeout: 5000 }).catch(async () => {
  await page.mouse.wheel(0, 800);
});
await page.mouse.wheel(0, 800);
await page.waitForTimeout(500);
assert(await hasLabel('내 스티커 2 / 40'), '스티커 2장 (코스 1 + 별 1)');
await shot('stickerbook-collection');

// 2일차·3일차 연속 기록
for (const [offset, expected] of [[1, '연속 1일째!'], [2, '오늘의 코스를 하면 도장을 받아요']]) {
  await page.clock.setFixedTime(new Date(day1.getTime() + offset * DAY));
  await page.goto(page.url().replace(/#.*$/, '#/stickers'));
  await page.reload();
  await enableSemantics(page);
  await waitForLabel(/도장 \d+개/, 15000);
  assert(await hasLabel(expected), `${offset + 1}일차 스티커북: "${expected}"`);
}

await app.finish();
