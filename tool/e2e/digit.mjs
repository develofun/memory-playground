// 숫자 거꾸로 게임 E2E: 연습 3번 → 본게임 6문항(1문항은 일부러 틀림) → 결과 → 재진입 시 연습 생략 → 나가기 확인
import { launch, createProfile, assert } from './helpers.mjs';

const app = await launch('digit');
const { page, shot, tts, button, hasText } = app;

await createProfile(app);
await button('숫자 거꾸로').click();
await button('시작!').waitFor();
assert(await hasText('처음이니까 들은 순서대로 3번 연습해요'), '처음 하는 아이에게 연습 안내 표시');
await shot('intro');

/** 한 문항 풀기: 들려준 숫자를 기록에서 읽어 정답(또는 오답)을 누른다. */
async function playTrial({ backward, makeMistake = false, label }) {
  await button('다시 듣기').waitFor({ timeout: 15000 }); // 다 들려주면 입력 단계
  const spoken = (await tts()).map((e) => e.text).filter((t) => /^\d$/.test(t));
  let answer = backward ? [...spoken].reverse() : spoken;
  if (makeMistake) answer = [...spoken]; // 거꾸로 해야 할 때 순서대로 누르기
  for (const d of answer) await button(d, true).click();
  await button('다음').waitFor({ timeout: 5000 });
  const feedback = (await tts()).map((e) => e.text).join(' ');
  if (label) await shot(label);
  console.log(`  ${backward ? '거꾸로' : '순서대로'} [${spoken.join(',')}] → [${answer.join(',')}] · "${feedback}"`);
  return spoken.length;
}

// 연습 3번 (들은 순서대로, 숫자 2개)
await tts();
await button('시작!').click();
for (let i = 0; i < 3; i++) {
  if (i === 0) {
    await button('다시 듣기').waitFor();
    assert(await hasText('들은 순서대로 눌러요'), '연습 문항 안내');
    await shot('practice-input');
  }
  const len = await playTrial({ backward: false, label: i === 0 ? 'practice-correct' : null });
  assert(len === 2, `연습 ${i + 1}: 숫자 2개`);
  await button('다음').click();
}

// 연습 → 본게임 전환 화면
await button('시작!').waitFor();
assert(await hasText('연습 끝! 이제 진짜예요'), '연습 끝 → 본게임 전환 화면');
await shot('switch-to-real');
await tts();
await button('시작!').click();

// 본게임 6문항: 맞힘 → 맞힘(→3개로 오름) → 틀림 → 맞힘 → 맞힘(→4개로 오름) → 맞힘
const plan = [false, false, true, false, false, false];
const lengths = [];
for (let i = 0; i < plan.length; i++) {
  lengths.push(
    await playTrial({
      backward: true,
      makeMistake: plan[i],
      label: i === 1 ? 'level-up' : plan[i] ? 'gentle-retry' : null,
    }),
  );
  await button(i === plan.length - 1 ? '다음' : '다음').click();
}
assert(JSON.stringify(lengths) === JSON.stringify([2, 2, 3, 3, 3, 4]), `난이도 변화 ${lengths.join('→')} (2번 연속 맞히면 한 칸 오름)`);

// 결과
await button('한 번 더').waitFor({ timeout: 10000 });
assert(await hasText('맞힌 문제: 5 / 6'), '결과: 맞힌 문제 5 / 6');
assert(await hasText('숫자 4개까지 거꾸로 기억했어요'), '결과: 최고 기록 숫자 4개');
const resultSpeech = (await tts()).map((e) => e.text).join(' ');
assert(resultSpeech.includes('별 3개'), `결과 음성: "${resultSpeech}"`);
await shot('result');

// 홈 → 다시 들어가면 연습 없이 시작, 숫자 4개부터
await button('홈으로').click();
await button('숫자 거꾸로').click();
await button('시작!').waitFor();
assert(!(await hasText('3번 연습')), '두 번째부터는 연습 안내 없음');
await tts();
await button('시작!').click();
await button('다시 듣기').waitFor({ timeout: 15000 });
const resumed = (await tts()).map((e) => e.text).filter((t) => /^\d$/.test(t));
assert(resumed.length === 4, `저장된 난이도로 시작 (숫자 ${resumed.length}개)`);

// 게임 중 뒤로 가기 → 확인 창 → 그만하기
await page.getByRole('button', { name: 'Back' }).click();
await button('그만하기').waitFor();
await shot('exit-confirm');
await button('그만하기').click();
await button('오늘의 코스').waitFor({ timeout: 5000 });
assert(true, '나가기 확인 후 홈으로 이동');

await app.finish();
