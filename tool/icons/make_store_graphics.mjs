// Play 스토어 그래픽: 512px 앱 아이콘(꽉 찬 사각형, 스토어가 모서리를 깎음) + 1024×500 대표 이미지.
// 실행: node tool/icons/make_store_graphics.mjs  → docs/store/
import { chromium } from '../e2e/node_modules/playwright/index.mjs';
import { mkdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const out = join(root, 'docs', 'store');
mkdirSync(out, { recursive: true });
const jua = readFileSync(join(root, 'assets/fonts/Jua-Regular.ttf')).toString('base64');
const icon = readFileSync(join(root, 'web/icons/Icon-maskable-512.png')).toString('base64');

const feature = `
<html><head><style>
  @font-face { font-family: Jua; src: url(data:font/ttf;base64,${jua}); }
  body { margin: 0; width: 1024px; height: 500px; overflow: hidden;
         background: linear-gradient(135deg, #FFB46B, #FF7A2E); font-family: Jua; color: #fff;
         display: flex; align-items: center; gap: 48px; padding: 0 72px; box-sizing: border-box; }
  img { width: 300px; height: 300px; border-radius: 64px; box-shadow: 0 12px 32px rgba(150,60,10,.35); }
  h1 { font-size: 88px; margin: 0; font-weight: normal; text-shadow: 0 4px 0 rgba(160,60,0,.25); }
  p { font-size: 36px; margin: 16px 0 0; line-height: 1.35; color: #FFF4E8; }
</style></head><body>
  <img src="data:image/png;base64,${icon}">
  <div><h1>기억력 놀이터</h1><p>듣고, 기억하고, 함께 놀면서<br>쑥쑥 자라는 기억력</p></div>
</body></html>`;

const browser = await chromium.launch();
let page = await browser.newPage({ viewport: { width: 1024, height: 500 } });
await page.setContent(feature);
await page.evaluate(() => document.fonts.ready);
await page.waitForTimeout(300);
await page.screenshot({ path: join(out, 'feature-graphic.png') });
console.log('docs/store/feature-graphic.png (1024×500)');

page = await browser.newPage({ viewport: { width: 512, height: 512 } });
await page.setContent(`<body style="margin:0"><img src="data:image/png;base64,${icon}" width="512" height="512" style="display:block"></body>`);
await page.waitForTimeout(200);
await page.screenshot({ path: join(out, 'icon-512.png') });
console.log('docs/store/icon-512.png (512×512)');
await browser.close();
