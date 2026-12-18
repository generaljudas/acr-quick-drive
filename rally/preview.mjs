import { readFileSync, mkdirSync, writeFileSync } from 'node:fs';
const read = file => readFileSync(new URL(file, import.meta.url), 'utf8');
const event = JSON.parse(read('christmas.json'));
const routes = event.stages.map(s => 'data:image/svg+xml;base64,' +
  Buffer.from(read(s.slug + '.svg')).toString('base64'));
const notices = ['ACR-Daily-LICENSE.txt', 'Contour-LICENSE.txt', '../LICENSE'].map(read).join('\n');
const html = read('preview.html')
  .replace('/* rules */', () => read('rules.mjs'))
  .replace('/* data */', () => 'const rally = ' + JSON.stringify(event) + ', routes = ' + JSON.stringify(routes) + ';')
  .replace('<!-- licenses -->', () => notices);
const folder = new URL('../dist/', import.meta.url);
mkdirSync(folder, { recursive: true });
writeFileSync(new URL('Christmas-Rally.html', folder), html);
console.log('Open dist/Christmas-Rally.html for the offline rehearsal.');
