// Draws the logo, app icon and header background.
// Usage: node Art/render.mjs <path to Chrome>   (writes Art/*.svg and Resources/*)
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url)), out = join(here, '../Resources'), chrome = process.argv[2];

// --- Disk with a magnifying glass. 512 x 512, transparent.
const at = (r, a) => [256 + r * Math.sin(a * Math.PI * 2), 256 - r * Math.cos(a * Math.PI * 2)].map(v => v.toFixed(2)).join(' ');
const wedge = (from, to, r1, r2, fill) => {
  const big = to - from > .5 ? 1 : 0;
  return `<path fill="${fill}" d="M${at(r2, from)}A${r2} ${r2} 0 ${big} 1 ${at(r2, to)}L${at(r1, to)}A${r1} ${r1} 0 ${big} 0 ${at(r1, from)}Z"/>`;
};
const gap = .006;
const slices = [[0, .24, '#2f7bea'], [.24, .43, '#ff7a2f'], [.43, .60, '#ffc23d'], [.60, .74, '#7d5cf0'], [.74, .85, '#39c5d8']];
const disk = `
  <circle cx="256" cy="256" r="214" fill="url(#metal)"/>
  <circle cx="256" cy="256" r="213" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="2.500"/>
  ${[204, 84, 78].map(r => `<circle cx="256" cy="256" r="${r}" fill="none" stroke="#7c8ca8" stroke-opacity=".45" stroke-width="1.500"/>`).join('')}
  ${wedge(.85, 1, 98, 190, '#c3cddd')}
  ${slices.map(([a, b, c]) => wedge(a + gap / 2, b - gap / 2, 98, 190, c)).join('')}
  ${[120, 142, 164].map(r => `<circle cx="256" cy="256" r="${r}" fill="none" stroke="#fff" stroke-opacity=".2" stroke-width="2"/>`).join('')}
  <path d="M256 256L${at(213, .84)}A213 213 0 0 1 ${at(213, .95)}Z" fill="#fff" opacity=".22"/>
  <circle cx="256" cy="256" r="60" fill="url(#hub)"/><circle cx="256" cy="256" r="60" fill="none" stroke="#5d6d8b" stroke-opacity=".5" stroke-width="2"/>
  <circle cx="256" cy="256" r="20" fill="#26395f"/><circle cx="256" cy="256" r="20" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="2"/>`;
const defs = `
  <linearGradient id="metal" x1=".15" y1="0" x2=".85" y2="1"><stop offset="0" stop-color="#fdfeff"/><stop offset=".5" stop-color="#d5dde9"/><stop offset="1" stop-color="#a3b1c8"/></linearGradient>
  <linearGradient id="hub" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f7fb"/><stop offset="1" stop-color="#aab7cc"/></linearGradient>
  <linearGradient id="rim" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#8b9ab5"/></linearGradient>
  <linearGradient id="grip" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ff8a3d"/><stop offset="1" stop-color="#c8460a"/></linearGradient>
  <linearGradient id="shine" x1=".2" y1="0" x2=".6" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".6"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></linearGradient>
  <filter id="drop" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="8" stdDeviation="10" flood-color="#041233" flood-opacity=".5"/></filter>
  <clipPath id="lens"><circle cx="352" cy="340" r="98"/></clipPath>`;
const logo = `
  <g transform="translate(-14 -14) scale(.96)"><g filter="url(#drop)">${disk}</g>
  <g filter="url(#drop)">
    <g transform="rotate(-45 352 340)"><rect x="340" y="440" width="24" height="34" fill="#8b9ab5"/><rect x="333" y="466" width="38" height="92" rx="17" fill="url(#grip)"/><rect x="340" y="476" width="7" height="70" rx="3.500" fill="#fff" opacity=".35"/></g>
    <circle cx="352" cy="340" r="106" fill="#0e2a5e"/>
    <g clip-path="url(#lens)"><g transform="translate(352 340) scale(1.5) translate(-352 -340)">${disk}</g><circle cx="352" cy="340" r="98" fill="#bfe0ff" opacity=".12"/><path d="M254 340a98 98 0 0 1 196 0c-60-46-130-40-196 0z" fill="url(#shine)"/></g>
    <circle cx="352" cy="340" r="104" fill="none" stroke="url(#rim)" stroke-width="15"/>
  </g></g>`;

// --- Flowing lines: paths carried by a wind with a few whirlpools in it.
function flow(w, h, whirls, count, strength) {
  const colors = ['#6fb0ff', '#3f8cff', '#8fd3ff', '#5a78ff', '#9a7bff', '#ff9a5c'];
  let s = '';
  for (let i = 0; i < count; i++) {
    let x = -60, y = -h * .6 + (i + .5) / count * h * 2.2, d = `M${x} ${y.toFixed(1)}`;
    for (let step = 0; step < 1500 && x < w + 80 && x > -200; step++) {
      let u = 1, v = .28 * Math.sin(x / w * 9);
      for (const [cx, cy, g, a] of whirls) { const dx = x - cx, dy = y - cy, k = g / (dx * dx + dy * dy + a * a); u -= dy * k; v += dx * k; }
      const m = Math.hypot(u, v) || 1; x += u / m * 5; y += v / m * 5;
      if (step % 3 === 2) d += `L${x.toFixed(1)} ${y.toFixed(1)}`;
    }
    const c = i % 9 === 4 ? colors[5] : colors[i % 5];
    s += `<path d="${d}" fill="none" stroke="${c}" stroke-width="${[1.5, 3, 1.5, 6, 2][i % 5]}" stroke-linecap="round" stroke-linejoin="round" opacity="${(strength * [.5, .36, .6, .16, .42][i % 5]).toFixed(2)}"/>`;
  }
  return s;
}
const header = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2400 440"><defs>
  <linearGradient id="sky" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#0b2560"/><stop offset=".5" stop-color="#1b55b4"/><stop offset="1" stop-color="#2a2c86"/></linearGradient>
  <radialGradient id="glow"><stop offset="0" stop-color="#6db4ff" stop-opacity=".55"/><stop offset="1" stop-color="#6db4ff" stop-opacity="0"/></radialGradient></defs>
  <rect width="2400" height="440" fill="url(#sky)"/><ellipse cx="1000" cy="220" rx="620" ry="330" fill="url(#glow)"/>
  ${flow(2400, 440, [[420, 300, 190, 60], [1000, 210, -260, 90], [1560, 130, 200, 60], [2060, 300, -190, 60]], 84, 1)}</svg>`;
const mark = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>${defs}</defs>${logo}</svg>`;
const icon = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs>${defs}
  <linearGradient id="tile" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2f7bea"/><stop offset=".55" stop-color="#1747a0"/><stop offset="1" stop-color="#2a2476"/></linearGradient>
  <clipPath id="square"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath></defs>
  <rect x="100" y="100" width="824" height="824" rx="186" fill="url(#tile)"/>
  <g clip-path="url(#square)">${flow(1024, 1024, [[300, 330, 240, 90], [760, 760, -240, 90]], 46, .9)}</g>
  <g transform="translate(195 195) scale(1.270)">${logo}</g></svg>`;

for (const [name, svg] of Object.entries({ header, logo: mark, icon })) writeFileSync(join(here, name + '.svg'), svg);

const temp = mkdtempSync(join(tmpdir(), 'art-'));
function shot(svg, w, h, file) {
  const page = join(temp, 'page.html');
  writeFileSync(page, `<body style="margin:0;overflow:hidden">${svg.replace('<svg ', `<svg width="${w}" height="${h}" style="display:block" `)}`);
  execFileSync(chrome, ['--headless', '--no-sandbox', '--hide-scrollbars', '--default-background-color=00000000', `--window-size=${w},${h}`, `--screenshot=${file}`, 'file://' + page], { stdio: 'ignore' });
}
mkdirSync(join(out, 'AppIcon.iconset'), { recursive: true });
shot(header, 2400, 440, join(out, 'Header.png'));
shot(mark, 512, 512, join(out, 'Logo.png'));
for (const p of [16, 32, 128, 256, 512]) for (const k of [1, 2]) shot(icon, p * k, p * k, join(out, 'AppIcon.iconset', `icon_${p}x${p}${k === 2 ? '@2x' : ''}.png`));
