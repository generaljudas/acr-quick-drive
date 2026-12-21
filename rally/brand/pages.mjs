import { readFileSync } from 'node:fs';

const read = file => readFileSync(new URL(file,import.meta.url),'utf8');

// Contour Brand Kit 1.0. Keep the download page signature intact in both builds.
export function applyBrand(template) {
  return template.replace('<!--signature-->', () => read('signature.html'))
    .replace('/* brand */', () => read('rally.css'))
    .replaceAll('<!--terrain-->', () => read('terrain.svg').trim());
}
