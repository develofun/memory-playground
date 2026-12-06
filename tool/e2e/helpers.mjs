// E2E 공통 도구: 브라우저 실행, 접근성 트리 켜기, TTS 기록, 스크린샷, 프로필 만들기.
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const DEFAULT_URL = 'http://localhost:5560';

/**
 * @param {string} name 스크린샷 폴더 이름
 * @param {{ time?: Date, viewport?: {width:number,height:number}, scale?: number, speechMs?: number }} [opts]
 *   time: 앱이 보는 현재 시각 고정 (날짜가 중요한 복습 테스트용), viewport·scale: 화면 크기 (스토어 스크린샷용)
 */
export async function launch(name, opts = {}, url = process.argv[2] ?? DEFAULT_URL) {
  const shotDir = join(dirname(fileURLToPath(import.meta.url)), 'screenshots', name);
  mkdirSync(shotDir, { recursive: true });

  const browser = await chromium.launch();
  const page = await browser.newPage({
    viewport: opts.viewport ?? { width: 800, height: 1000 },
    deviceScaleFactor: opts.scale ?? 1,
  });

  const errors = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  // 앱에 넣은 글꼴로 충분하면 구글 글꼴 서버에 한글·이모지를 요청할 일이 없어야 한다.
  const fontFetches = [];
  page.on('request', (req) => {
    const u = req.url();
    if (u.includes('fonts.gstatic.com') && !u.includes('/roboto/')) fontFetches.push(u);
  });

  // speechSynthesis를 가로채 '무엇을 어떤 언어로 말했는지' 기록 (소리는 안 남).
  // opts.speechMs: 한 마디를 말하는 데 걸리는 시간 (기본 30ms). cancel()하면 바로 끝나고 기록된다.
  await page.addInitScript((speechMs) => {
    window.__tts = [];
    window.__cancels = 0;
    window.__speaking = null;
    const finish = (u) => {
      if (window.__speaking !== u) return;
      window.__speaking = null;
      u.dispatchEvent(new Event('end'));
    };
    window.speechSynthesis.speak = (u) => {
      window.__tts.push({ text: u.text, lang: u.lang });
      window.__speaking = u;
      setTimeout(() => u.dispatchEvent(new Event('start')), 0);
      setTimeout(() => finish(u), speechMs);
    };
    window.speechSynthesis.cancel = () => {
      window.__cancels++;
      if (window.__speaking) finish(window.__speaking);
    };
  }, opts.speechMs ?? 30);

  let step = 0;
  const shot = async (label) => {
    step += 1;
    const file = join(shotDir, `${String(step).padStart(2, '0')}-${label}.png`);
    await page.waitForTimeout(400);
    await page.screenshot({ path: file });
    console.log(`📸 ${file}`);
  };
  /** 지금까지 기록된 발화를 꺼내고 비운다. */
  const tts = () => page.evaluate(() => window.__tts.splice(0));
  const button = (name, exact = false) =>
    page.getByRole('button', { name, exact }).first();
  const hasText = async (text) => (await page.getByText(text).count()) > 0;
  /** 접근성 이름표로 찾기 — 묶인 위젯(스티커 배너 등)은 화면 글자 대신 이름표(aria-label 또는 대체 텍스트)로 보인다. */
  const hasLabel = async (label) =>
    (await page.getByLabel(label).count()) + (await page.getByText(label).count()) > 0;

  if (opts.time) await page.clock.setFixedTime(opts.time);
  await page.goto(url);
  await enableSemantics(page);

  const finish = async () => {
    await browser.close();
    if (fontFetches.length) {
      console.log(`⚠️ 외부 글꼴 요청 ${fontFetches.length}건:\n  ` + fontFetches.join('\n  '));
    }
    if (errors.length) {
      console.log('❌ 브라우저 오류:\n  ' + errors.join('\n  '));
      process.exit(1);
    }
    console.log('✅ 완료 (브라우저 오류 없음)');
  };

  // 검증 실패·시간 초과로 멈추면 그 순간 화면을 남긴다 (원인 파악용)
  process.on('uncaughtException', async (e) => {
    console.error(e);
    try {
      await page.screenshot({ path: join(shotDir, 'FAILED.png') });
      console.log(`📸 실패 화면: ${join(shotDir, 'FAILED.png')}`);
    } catch {}
    process.exit(1);
  });

  /** 글자 또는 이름표가 나타날 때까지 기다린다 (화면 전환 중에도 안정적으로). */
  const waitForLabel = async (label, timeout = 10000) => {
    const end = Date.now() + timeout;
    while (Date.now() < end) {
      if (await hasLabel(label)) return;
      await page.waitForTimeout(250);
    }
    throw new Error(`"${label}"이(가) 화면에 나오지 않음`);
  };

  return { page, shot, tts, button, hasText, hasLabel, waitForLabel, finish };
}

/** Flutter 접근성 트리를 켠다 (페이지를 새로 불러올 때마다 필요). */
export async function enableSemantics(page) {
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 30000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  await page.waitForTimeout(800);
}

/** 열린 부모 잠금(곱셈 문제) 창을 푼다. */
export async function solveParentGate({ page, button }) {
  await page.waitForTimeout(500);
  const q = await page.evaluate(() => {
    for (const el of document.querySelectorAll('flt-semantics, [aria-label]')) {
      const t = (el.getAttribute('aria-label') ?? '') + ' ' + (el.textContent ?? '');
      const m = t.match(/(\d+)\s*×\s*(\d+)/);
      if (m) return [Number(m[1]), Number(m[2])];
    }
    return null;
  });
  if (!q) throw new Error('곱셈 문제를 찾지 못함');
  for (const d of String(q[0] * q[1])) await button(d, true).click();
  await button('확인').click();
}

/** 홈에서 🔒 → 곱셈 문제를 풀고 부모 메뉴로 들어간다. */
export async function openParentMenu(app) {
  await app.button('부모님 메뉴').click();
  await solveParentGate(app);
  await app.button('소리 설정').waitFor({ timeout: 10000 });
}

/** 첫 화면에서 프로필을 만들고 홈으로 간다. */
export async function createProfile({ page, button }, name = '테스트') {
  await button('친구 만들기').waitFor({ timeout: 15000 });
  await button('친구 만들기').click();
  const nameBox = page.getByRole('textbox').first();
  await nameBox.waitFor();
  await nameBox.fill(name);
  await button('저장').click();
  await button('오늘의 코스').waitFor({ timeout: 10000 });
}

export function assert(cond, message) {
  if (!cond) throw new Error(`검증 실패: ${message}`);
  console.log(`✔ ${message}`);
}
