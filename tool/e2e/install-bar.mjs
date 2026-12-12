// 설치 안내 띠 E2E (web/index.html): 휴대폰 브라우저에서 설치 안 하고 열었을 때만 위쪽에 띠,
// 앱은 띠 아래로 밀림, 안드로이드 [설치] 버튼, 닫으면 7일 동안 안 보임, 저장 공간 유지 요청.
// beforeinstallprompt는 진짜로 띄울 수 없어서 가짜 이벤트를 보낸다.
import { chromium, devices } from 'playwright';
import { mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { assert, DEFAULT_URL } from './helpers.mjs';

const url = process.argv[2] ?? DEFAULT_URL;
const shotDir = join(dirname(fileURLToPath(import.meta.url)), 'screenshots', 'install-bar');
mkdirSync(shotDir, { recursive: true });
const browser = await chromium.launch();
const errors = [];
let step = 0;

const ANDROID = devices['Pixel 7'];
const IPHONE = { ...devices['iPhone 13'] };
delete IPHONE.defaultBrowserType;
const DESKTOP = { viewport: { width: 1000, height: 800 } };

/** 기기를 흉내 내서 앱을 연다. standalone: 홈 화면에서 연 것처럼. */
async function open(device, { standalone = false, closedDaysAgo = null, platform = null } = {}) {
  const ctx = await browser.newContext(device);
  const page = await ctx.newPage();
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => m.type() === 'error' && errors.push(`console: ${m.text()}`));
  await page.addInitScript(({ standalone, closedDaysAgo, platform }) => {
    // 실제 휴대폰의 navigator.platform (Flutter는 이 값으로 휴대폰인지 판단한다)
    if (platform) Object.defineProperty(Navigator.prototype, 'platform', { get: () => platform });
    // 저장 공간 유지 요청을 기록
    window.__persist = 0;
    if (navigator.storage) {
      navigator.storage.persisted = async () => false;
      navigator.storage.persist = async () => { window.__persist++; return true; };
    }
    if (standalone) {
      const mm = window.matchMedia.bind(window);
      window.matchMedia = (q) => q.includes('display-mode: standalone')
        ? { matches: true, media: q, addEventListener() {}, removeEventListener() {} }
        : mm(q);
    }
    if (closedDaysAgo !== null) {
      localStorage.setItem('installBarClosedAt', String(Date.now() - closedDaysAgo * 86400000));
    }
  }, { standalone, closedDaysAgo, platform });
  await page.goto(url);
  // 첫 화면이 그려질 때까지 (로딩 화면이 사라짐)
  await page.waitForFunction(() => !document.getElementById('loading'), null, { timeout: 30000 });
  return { ctx, page };
}

const barShown = (page) => page.evaluate(() => !document.getElementById('install-bar').hidden);
/** 띠 아래쪽 끝, 앱 상자 위쪽·높이, 화면 높이 */
const layout = (page) => page.evaluate(() => {
  const bar = document.getElementById('install-bar').getBoundingClientRect();
  const app = document.getElementById('app').getBoundingClientRect();
  const view = document.querySelector('#app flutter-view, #app flt-glass-pane');
  return { barBottom: bar.bottom, appTop: app.top, appHeight: app.height,
    viewTop: view ? view.getBoundingClientRect().top : null, winHeight: innerHeight };
});
const shot = async (page, label) => {
  step += 1;
  const file = join(shotDir, `${String(step).padStart(2, '0')}-${label}.png`);
  await page.waitForTimeout(400);
  await page.screenshot({ path: file });
  console.log(`📸 ${file}`);
};

try {
  // 1) 컴퓨터: 띠 없음, 앱이 화면 전체
  {
    const { ctx, page } = await open(DESKTOP);
    assert(!(await barShown(page)), '컴퓨터: 띠 없음');
    const l = await layout(page);
    assert(l.appTop === 0 && l.appHeight === l.winHeight, '컴퓨터: 앱이 화면 전체');
    assert(await page.evaluate(() => window.__persist) === 1, '저장 공간 유지 요청');
    await ctx.close();
  }

  // 2) 안드로이드 크롬: 띠 + 메뉴 안내 → beforeinstallprompt 오면 [설치] 버튼
  {
    const { ctx, page } = await open(ANDROID);
    assert(await barShown(page), '안드로이드: 띠 보임');
    assert(await page.evaluate(() => innerWidth) === ANDROID.viewport.width, '휴대폰 폭으로 그려짐 (viewport)');
    assert(await page.getByText('크롬 메뉴(⋮) →').isVisible(), '안드로이드: 처음엔 크롬 메뉴 안내');
    assert(!(await page.locator('#install-bar .install').isVisible()), '안드로이드: 처음엔 [설치] 없음');
    let l = await layout(page);
    assert(l.appTop >= l.barBottom - 0.5 && l.viewTop >= l.barBottom - 0.5, '앱이 띠 아래로 밀림 (가리지 않음)');
    assert(Math.abs(l.appTop + l.appHeight - l.winHeight) <= 1.5, '앱이 띠 아래 남은 높이를 다 씀');
    await shot(page, 'android-menu');

    await page.evaluate(() => {
      const e = new Event('beforeinstallprompt', { cancelable: true });
      e.prompt = () => { window.__prompted = true; };
      e.userChoice = Promise.resolve({ outcome: 'accepted' });
      window.dispatchEvent(e);
    });
    assert(await page.locator('#install-bar .install').isVisible(), '설치 가능해지면 [설치] 버튼');
    assert(!(await page.getByText('크롬 메뉴(⋮) →').isVisible()), '[설치]가 생기면 메뉴 안내는 사라짐');
    await shot(page, 'android-install');

    await page.locator('#install-bar .install').click();
    assert(await page.evaluate(() => window.__prompted === true), '[설치] → 설치 창 띄움');
    await page.waitForFunction(() => document.getElementById('install-bar').hidden);
    assert(true, '설치하면 띠 사라짐');
    await page.waitForTimeout(300);
    l = await layout(page);
    assert(l.appTop === 0 && Math.abs(l.appHeight - l.winHeight) <= 1.5, '띠가 사라지면 앱이 화면 전체');
    await shot(page, 'android-installed');
    await ctx.close();
  }

  // 2-1) 브라우저별 안내 문구 (설치 신호가 오기 전)
  {
    const A = ANDROID.userAgent, I = IPHONE.userAgent;
    const cases = [
      ['삼성 인터넷', ANDROID, A.replace(/Chrome\/([\d.]+) Mobile/, 'SamsungBrowser/31.0 Chrome/$1 Mobile'),
        '현재 페이지 추가 → 웹 앱으로 설치', 'samsung'],
      ['안드로이드 파이어폭스', ANDROID, 'Mozilla/5.0 (Android 14; Mobile; rv:133.0) Gecko/133.0 Firefox/133.0',
        '브라우저 메뉴 → 앱 설치 또는 홈 화면에 추가', 'firefox'],
      ['안드로이드 엣지', ANDROID, A + ' EdgA/131.0.0.0', '브라우저 메뉴 → 앱 설치 또는 홈 화면에 추가', 'edge'],
      ['안드로이드 카카오톡', ANDROID, A + ' KAKAOTALK/10.9.0', '크롬에서 열어 주세요', 'kakao-android'],
      ['아이폰 카카오톡', IPHONE, I + ' KAKAOTALK 10.9.0', '사파리에서 열어 주세요', 'kakao-iphone'],
      ['아이폰 네이버 앱', IPHONE, I + ' NAVER(inapp; search; 2000; 12.0.0)', '사파리에서 열어 주세요', 'naver-iphone'],
    ];
    for (const [name, device, userAgent, text, label] of cases) {
      const { ctx, page } = await open({ ...device, userAgent });
      assert(await page.getByText(text).isVisible(), `${name}: "${text}"`);
      assert(!(await page.getByText('크롬 메뉴(⋮) →').isVisible()), `${name}: 크롬 메뉴 안내 없음`);
      await shot(page, label);
      await ctx.close();
    }
    const { ctx, page } = await open({ ...IPHONE, userAgent: I.replace('Version/', 'CriOS/131.0 Version/') });
    const t = await page.locator('#install-bar .msg').textContent();
    assert(t.includes('홈 화면에 추가') && !t.includes('사파리'), '아이폰 크롬: 공유 → 홈 화면에 추가 ("사파리" 없음)');
    await ctx.close();
  }

  // 3) 닫기: 닫으면 다시 열어도 안 보임, 7일 지나면 다시 보임
  {
    const { ctx, page } = await open(ANDROID);
    await page.getByRole('button', { name: '설치 안내 닫기' }).click();
    assert(!(await barShown(page)), '✕ → 띠 닫힘');
    await page.reload();
    await page.waitForFunction(() => !document.getElementById('loading'), null, { timeout: 30000 });
    assert(!(await barShown(page)), '닫은 뒤 다시 열어도 안 보임');
    await ctx.close();

    const six = await open(ANDROID, { closedDaysAgo: 6 });
    assert(!(await barShown(six.page)), '닫은 지 6일: 안 보임');
    await six.ctx.close();
    const eight = await open(ANDROID, { closedDaysAgo: 8 });
    assert(await barShown(eight.page), '닫은 지 8일: 다시 보임');
    await eight.ctx.close();
  }

  // 3-1) 실제 안드로이드처럼 (Flutter가 화면 전체에 투명한 접근성 요소를 깖): 띠 버튼이 터치를 받음
  {
    const { ctx, page } = await open(ANDROID, { platform: 'Linux armv81' });
    const cover = await page.evaluate(() => {
      const el = document.querySelector('flt-semantics-placeholder');
      return el ? el.getBoundingClientRect().height : 0;
    });
    assert(cover > 300, '휴대폰 흉내: Flutter 접근성 요소가 화면 전체를 덮음 (실제 기기와 같은 상황)');
    const hit = await page.evaluate(() => {
      const r = document.querySelector('#install-bar .close').getBoundingClientRect();
      return document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2)?.className;
    });
    assert(hit === 'close', '휴대폰: ✕ 자리 맨 위가 ✕ 버튼');
    await page.locator('#install-bar .close').tap({ timeout: 3000 });
    assert(!(await barShown(page)), '휴대폰: ✕ 터치 → 띠 닫힘');
    await ctx.close();
  }

  // 4) 아이폰: 공유 → 홈 화면에 추가 안내, [설치] 버튼 없음
  {
    const { ctx, page } = await open(IPHONE);
    assert(await barShown(page), '아이폰: 띠 보임');
    assert(await page.getByText('홈 화면에 추가해야 기록이 안전해요').isVisible(), '아이폰: 홈 화면에 추가 안내');
    assert(!(await page.locator('#install-bar .install').isVisible()), '아이폰: [설치] 버튼 없음');
    const l = await layout(page);
    assert(l.viewTop >= l.barBottom - 0.5, '아이폰: 앱이 띠 아래로 밀림');
    await shot(page, 'iphone');
    await ctx.close();
  }

  // 5) 홈 화면에 설치한 앱으로 열면 띠 없음
  for (const [name, device] of [['안드로이드', ANDROID], ['아이폰', IPHONE]]) {
    const { ctx, page } = await open(device, { standalone: true });
    assert(!(await barShown(page)), `${name}: 설치한 앱에서는 띠 없음`);
    await ctx.close();
  }
} catch (e) {
  console.error(e);
  await browser.close();
  process.exit(1);
}

await browser.close();
if (errors.length) {
  console.log('❌ 브라우저 오류:\n  ' + errors.join('\n  '));
  process.exit(1);
}
console.log('✅ 완료 (브라우저 오류 없음)');
