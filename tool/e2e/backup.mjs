// 백업과 복원 E2E
//  1) 기록이 생기면 부모 메뉴에 백업 안내 → [지금 백업] → 백업 파일 다운로드(이름·내용 확인) → 안내 사라짐
//  2) 새 브라우저(앱을 새로 설치한 상태)에서 다른 아이 만들기 → 잘못된 파일은 거절
//     → 백업 불러오기 → 확인 창(아이 이름·기록 수) → 통째로 바뀌고 기록 화면에 예전 기록
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { launch, createProfile, openParentMenu, assert } from './helpers.mjs';

const time = new Date('2026-12-06T18:00:00+09:00');

// ── 1) 백업 만들기 ──
const a = await launch('backup', { time });
await createProfile(a, '첫째');

// 기록 하나: 시장에 가면 한 판 (첫 줄에서 두 번 틀림)
await a.button('시장에 가면').click();
await a.button('시작!').waitFor();
await a.button('시작!').click();
for (let i = 0; i < 2; i++) {
  await a.button('하나 지우기').waitFor({ timeout: 20000 });
  const items = (await a.tts())
    .map((e) => e.text)
    .filter((t) => /도 (있고|있어요)$/.test(t))
    .map((t) => t.replace(/도 (있고|있어요)$/, ''));
  for (const name of [...items].reverse()) await a.button(name, true).click();
  await a.page.getByRole('button', { name: /다음|결과 보기/ }).first().waitFor({ timeout: 5000 });
  await a.page.getByRole('button', { name: /다음|결과 보기/ }).first().click();
}
await a.button('홈으로').waitFor({ timeout: 10000 });
await a.button('홈으로').click();

await openParentMenu(a);
await a.waitForLabel('아직 백업한 적이 없어요');
await a.shot('reminder');
await a.button('지금 백업', true).click();
await a.button('백업 파일 만들기', true).waitFor();
assert(await a.hasLabel('마지막 백업: 없음'), '백업 화면: 마지막 백업 없음');

const [download] = await Promise.all([
  a.page.waitForEvent('download'),
  a.button('백업 파일 만들기', true).click(),
]);
const file = join(tmpdir(), download.suggestedFilename());
await download.saveAs(file);
assert(download.suggestedFilename() === '기억력놀이터-백업-2026-12-06.json', `파일 이름: ${download.suggestedFilename()}`);
const json = JSON.parse(readFileSync(file, 'utf8'));
assert(json.app === 'memory_playground' && json.format === 1, '백업 형식');
assert(Object.values(json.boxes.profiles).some((p) => p.name === '첫째'), '백업에 프로필');
assert(Object.keys(json.boxes.sessions).length === 1, '백업에 놀이 기록 1개');
await a.waitForLabel('백업 파일을 내려받았어요');
await a.waitForLabel('마지막 백업: 2026년 12월 6일');
await a.shot('saved');

await a.page.getByRole('button', { name: 'Back' }).click();
await a.button('백업과 복원').waitFor();
await a.page.waitForTimeout(500);
assert(!(await a.hasLabel('아직 백업한 적이 없어요')), '백업 후 부모 메뉴 안내 사라짐');
await a.finish();

// ── 2) 새로 설치한 상태에서 불러오기 ──
const b = await launch('backup-restore', { time });
await createProfile(b, '새아이');
await openParentMenu(b);
await b.button('백업과 복원').click();
await b.button('백업 불러오기', true).waitFor();

async function pick(path) {
  const [chooser] = await Promise.all([
    b.page.waitForEvent('filechooser'),
    b.button('백업 불러오기', true).click(),
  ]);
  await chooser.setFiles(path);
}

// 잘못된 파일
const bad = join(tmpdir(), 'not-backup.json');
writeFileSync(bad, '{"hello": 1}');
await pick(bad);
await b.waitForLabel('기억력 놀이터 백업 파일이 아니에요');
assert(true, '다른 파일은 거절');

// 진짜 백업
await b.page.waitForTimeout(800);
await pick(file);
await b.waitForLabel('이 백업을 불러올까요?');
assert(await b.hasLabel('아이: 첫째'), '확인 창: 아이 이름');
assert(await b.hasLabel('놀이 기록 1개'), '확인 창: 기록 수');
await b.shot('confirm');
await b.button('불러오기', true).click();
await b.waitForLabel('첫째, 안녕');
assert(!(await b.hasLabel('새아이')), '지금 기록은 통째로 바뀜 (새아이 없음)');
await b.shot('restored');

await openParentMenu(b);
assert(await b.hasLabel('마지막 백업: 2026년 12월 6일'), '불러온 뒤 마지막 백업 = 백업 만든 날');
await b.button('기록 보기').click();
await b.waitForLabel('첫째의 기록');
assert(await b.hasText('1판 · 최고 -'), '예전 놀이 기록이 기록 화면에 보임');
await b.finish();
