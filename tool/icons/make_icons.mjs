// 앱 아이콘 생성: SVG를 크로미움으로 그려 Android·웹 PNG로 저장한다.
// 실행: node tool/icons/make_icons.mjs  (tool/e2e에 playwright 설치 필요: cd tool/e2e && npm install)
// 디자인: 주황 배경 + 겹친 기억 카드 두 장, 앞 카드에 노란 별.
import { chromium } from '../e2e/node_modules/playwright/index.mjs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');

// 그림 내용은 가운데 지름 80% 원(마스커블 안전 영역) 안에 들어가게 둔다.
const art = `
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#FFB46B"/>
      <stop offset="1" stop-color="#FF7A2E"/>
    </linearGradient>
    <filter id="sh" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="6" stdDeviation="8" flood-color="#B4410A" flood-opacity="0.35"/>
    </filter>
  </defs>
  <g filter="url(#sh)">
    <rect x="150" y="140" width="160" height="220" rx="26" fill="#FFE2C6"
          transform="rotate(-14 230 250)"/>
    <rect x="205" y="150" width="160" height="220" rx="26" fill="#FFFFFF"
          transform="rotate(10 285 260)"/>
  </g>
  <path transform="translate(285 262) rotate(10) scale(1.05)"
        d="M0,-62 L17,-21 L61,-19 L27,9 L38,52 L0,28 L-38,52 L-27,9 L-61,-19 L-17,-21 Z"
        fill="#FFC531" stroke="#F29A00" stroke-width="6" stroke-linejoin="round"/>
`;

/** rounded: 둥근 모서리 + 투명 바깥 (일반 아이콘), false: 꽉 찬 사각형 (마스커블). */
const svg = (rounded) => `
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  ${art.split('</defs>')[0]}</defs>
  <rect width="512" height="512" rx="${rounded ? 112 : 0}" fill="url(#bg)"/>
  ${art.split('</defs>')[1]}
</svg>`;

const targets = [
  ...[
    ['mdpi', 48],
    ['hdpi', 72],
    ['xhdpi', 96],
    ['xxhdpi', 144],
    ['xxxhdpi', 192],
  ].map(([d, s]) => [`android/app/src/main/res/mipmap-${d}/ic_launcher.png`, s, true]),
  ['web/icons/Icon-192.png', 192, true],
  ['web/icons/Icon-512.png', 512, true],
  ['web/icons/Icon-maskable-192.png', 192, false],
  ['web/icons/Icon-maskable-512.png', 512, false],
  ['web/favicon.png', 32, true],
];

const browser = await chromium.launch();
for (const [path, size, rounded] of targets) {
  const page = await browser.newPage({ viewport: { width: size, height: size } });
  await page.setContent(
    `<html><body style="margin:0;background:transparent">
       <img src="data:image/svg+xml;base64,${Buffer.from(svg(rounded)).toString('base64')}"
            width="${size}" height="${size}" style="display:block"></body></html>`,
  );
  await page.waitForLoadState('load');
  await page.screenshot({ path: join(root, path), omitBackground: true });
  await page.close();
  console.log(`${path} (${size}px)`);
}
await browser.close();
