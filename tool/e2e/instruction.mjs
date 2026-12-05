// 지시 따르기 E2E: 6문항(3번째 일부러 틀림) → 지시 개수 2→2→3→3→3→4 → 결과 → 재진입 시 저장된 단계
import { launch, createProfile, assert } from './helpers.mjs';

const app = await launch('instruction');
const { page, shot, tts, button, hasText } = app;

await createProfile(app);
await button('지시 따르기').click();
await button('시작!').waitFor();
assert(await hasText('듣는 동안에는 그림이 숨어 있어요'), '그림 숨김 안내');
await shot('intro');

/** 지시 문장에서 누를 대상 목록: "그다음 파란 상자의 별을 누르고," → "파란 상자의 별". */
async function heardTargets() {
  await button('다시 듣기').waitFor({ timeout: 20000 }); // 입력 단계
  const parts = (await tts()).map((e) => e.text);
  return {
    parts,
    targets: parts.map((p) =>
      p
        .replace(/^(그다음|마지막으로) /, '')
        .replace(/ (누르고,|눌러요\.)$/, '')
        .replace(/(을|를)$/, ''),
    ),
  };
}

/** 대상 설명에 맞는 칸 버튼: "파란 상자의 별" → "파란 상자 별", "강아지" → "… 상자 강아지" (하나뿐). */
function cellFor(target) {
  if (target.includes(' 상자의 ')) {
    return page.getByRole('button', { name: target.replace(' 상자의 ', ' 상자 '), exact: true });
  }
  return page.getByRole('button', { name: new RegExp(` 상자 ${target}$`) });
}

async function playTrial({ wrong = false, label }) {
  const { parts, targets } = await heardTargets();
  if (label) await shot(`${label}-input`);
  const order = wrong ? [...targets].reverse() : targets;
  for (const t of order) {
    const cell = cellFor(t);
    assert((await cell.count()) === 1, `"${t}" → 칸 하나로 특정`);
    await cell.click();
  }
  await button('다음').waitFor({ timeout: 5000 });
  if (label) await shot(`${label}-feedback`);
  console.log(`  ${wrong ? '✗' : '✓'} "${parts.join(' ')}"`);
  await tts();
  return targets.length;
}

await tts();
await button('시작!').click();
const plan = [false, false, true, false, false, false];
const steps = [];
for (let i = 0; i < plan.length; i++) {
  const label = i === 0 ? 'level2' : i === 2 ? 'level3-wrong' : null;
  steps.push(await playTrial({ wrong: plan[i], label }));
  await button('다음').click();
}
assert(steps.join() === '2,2,3,3,3,4', `지시 개수 변화 ${steps.join('→')}`);

await button('한 번 더').waitFor({ timeout: 10000 });
assert(await hasText('맞힌 문제: 5 / 6'), '결과: 5 / 6');
assert(await hasText('지시 4개까지 기억했어요'), '결과: 최고 지시 4개');
await shot('result');

await button('홈으로').click();
await button('지시 따르기').click();
await tts();
await button('시작!').click();
const { targets } = await heardTargets();
assert(targets.length === 4, `저장된 단계로 시작 (지시 ${targets.length}개)`);
await shot('level4-input');

await page.getByRole('button', { name: 'Back' }).click();
await button('그만하기').click();
await button('오늘의 코스').waitFor({ timeout: 5000 });
assert(true, '나가기 확인 후 홈으로 이동');

await app.finish();
