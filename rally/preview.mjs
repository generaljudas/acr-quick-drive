import { applyBrand } from './brand/pages.mjs';
import { readFileSync, mkdirSync, writeFileSync, existsSync } from 'node:fs';
const read = file => readFileSync(new URL(file, import.meta.url), 'utf8');
const event = JSON.parse(read('christmas.json'));
const routes = event.stages.map(s => {
  if (!/^[a-z0-9-]+$/.test(s.slug)) throw new Error('Invalid route slug');
  const file = new URL(s.slug + '.svg', import.meta.url);
  return existsSync(file) ? 'data:image/svg+xml;base64,' + readFileSync(file).toString('base64') : null;
});
const notices = ['ACR-Daily-LICENSE.txt', 'Contour-LICENSE.txt', '../LICENSE'].map(read).join('\n');
const html = applyBrand(read('preview.html'))
  .replace('/* rules */', () => read('rules.mjs'))
  .replace('/* data */', () => 'const rally = ' + JSON.stringify(event).replaceAll('<', '\\u003c') +
    ', routes = ' + JSON.stringify(routes) + ';')
  .replace('<!-- licenses -->', () => notices);
const folder = new URL('../dist/', import.meta.url);
mkdirSync(folder, { recursive: true });
writeFileSync(new URL('Christmas-Rally.html', folder), html);
console.log('Open dist/Christmas-Rally.html for the offline rehearsal.');
