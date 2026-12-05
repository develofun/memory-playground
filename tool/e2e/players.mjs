// 게임별 '끝까지 맞히며 플레이' 도우미 (오늘의 코스 E2E 등에서 사용).
// 각 함수는 게임 설명 화면([시작!] 버튼)에서 시작해 결과 화면([다음 놀이] 또는 [한 번 더])에서 끝난다.

const RESULT = /다음 놀이|한 번 더/;

async function visible(locator) {
  return (await locator.count()) > 0 && (await locator.first().isVisible());
}

/** 조건 중 하나가 보일 때까지 기다렸다가 그 이름을 돌려준다. */
async function waitForAny(page, checks, timeout = 20000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    for (const [name, locator] of Object.entries(checks)) {
      if (await visible(locator)) return name;
    }
    await page.waitForTimeout(250);
  }
  throw new Error(`기다리던 화면이 나오지 않음: ${Object.keys(checks).join(', ')}`);
}

/**
 * 버튼을 누른다. 화면 전환 중이라 Playwright가 '눌렀는지' 확인하지 못해도,
 * 버튼이 사라졌으면(= 앱이 다음 화면으로 넘어갔으면) 누른 것으로 본다.
 */
async function tap(app, name) {
  const locator = app.button(name, true);
  await locator.waitFor();
  await app.page.waitForTimeout(600); // 전환 애니메이션이 끝나 버튼이 멈출 때까지
  try {
    await locator.click({ timeout: 5000 });
  } catch (e) {
    if (await visible(locator)) throw e;
  }
}

/** 설명 화면의 [시작!]. */
async function startGame(app) {
  await app.button('시작!').waitFor();
  await app.tts();
  await tap(app, '시작!');
}

const spoken = async (app) => (await app.tts()).map((e) => ({ text: e.text, en: e.lang === 'en-US' }));
const result = (page) => page.getByRole('button', { name: RESULT });
const nextOrResult = (page) => page.getByRole('button', { name: /^(다음|결과 보기)$/ });

export async function playDigit(app) {
  const { page, button } = app;
  await startGame(app);
  let trials = 0;
  for (;;) {
    const state = await waitForAny(page, {
      input: page.getByRole('button', { name: '다시 듣기' }),
      switch: page.getByText('연습 끝! 이제 진짜예요'),
      result: result(page),
    });
    if (state === 'result') return trials;
    if (state === 'switch') {
      await app.tts();
      await tap(app, '시작!');
      continue;
    }
    const practice = (await page.getByText('들은 순서대로 눌러요').count()) > 0;
    const digits = (await spoken(app)).map((s) => s.text).filter((t) => /^\d$/.test(t));
    for (const d of practice ? digits : [...digits].reverse()) await button(d, true).click();
    await nextOrResult(page).first().waitFor({ timeout: 5000 });
    await app.tts();
    await nextOrResult(page).first().click();
    trials++;
  }
}

export async function playMarket(app) {
  const { page, button } = app;
  await startGame(app);
  let rounds = 0;
  for (;;) {
    const state = await waitForAny(page, {
      input: page.getByRole('button', { name: '하나 지우기' }),
      result: result(page),
    });
    if (state === 'result') return rounds;
    const items = (await spoken(app))
      .map((s) => s.text)
      .filter((t) => /도 (있고|있어요)$/.test(t))
      .map((t) => t.replace(/도 (있고|있어요)$/, ''));
    for (const name of items) await button(name, true).click();
    await nextOrResult(page).first().waitFor({ timeout: 5000 });
    await app.tts();
    await nextOrResult(page).first().click();
    rounds++;
  }
}

export async function playInstruction(app) {
  const { page, button } = app;
  await startGame(app);
  let trials = 0;
  for (;;) {
    const state = await waitForAny(page, {
      input: page.getByRole('button', { name: '처음부터' }),
      result: result(page),
    });
    if (state === 'result') return trials;
    const targets = (await spoken(app)).map((s) =>
      s.text
        .replace(/^(그다음|마지막으로) /, '')
        .replace(/ (누르고,|눌러요\.)$/, '')
        .replace(/(을|를)$/, ''),
    );
    for (const t of targets) {
      const cell = t.includes(' 상자의 ')
        ? page.getByRole('button', { name: t.replace(' 상자의 ', ' 상자 '), exact: true })
        : page.getByRole('button', { name: new RegExp(` 상자 ${t}$`) });
      await cell.click();
    }
    await nextOrResult(page).first().waitFor({ timeout: 5000 });
    await app.tts();
    await nextOrResult(page).first().click();
    trials++;
  }
}

export async function playEnglish(app) {
  const { page, button } = app;
  await startGame(app);
  let quizzes = 0;
  for (;;) {
    // 익히기 카드는 항상 퀴즈보다 먼저 나오므로, 퀴즈가 시작되면 카드는 더 찾지 않는다
    // (퀴즈 답 뒤 [다음]이 잠깐 남아 있는 순간을 카드로 착각하지 않도록)
    const state = await waitForAny(page, {
      quiz: page.getByText('무슨 그림일까요?'),
      ...(quizzes === 0 && { card: page.getByRole('button', { name: '다음', exact: true }) }),
      result: result(page),
    });
    if (state === 'result') return quizzes;
    if (state === 'card') {
      await page.waitForTimeout(300);
      await app.tts();
      await button('다음', true).click();
      await page.waitForTimeout(300);
      continue;
    }
    await page.waitForTimeout(500);
    const word = (await spoken(app)).filter((s) => s.en).pop()?.text;
    await button(word, true).click();
    await nextOrResult(page).first().waitFor({ timeout: 5000 });
    await page.waitForTimeout(300);
    await app.tts();
    await nextOrResult(page).first().click();
    quizzes++;
  }
}
