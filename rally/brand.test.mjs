import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { applyBrand } from './brand/pages.mjs';

const file = name => readFileSync(new URL(name,import.meta.url));
const read = name => file(name).toString('utf8');
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const {web,header,app} = JSON.parse(read('brand/brand.json'));

test('Contour 1.0 signature, web palette and responsive sizes',()=>{
  const signature = read('brand/signature.html').trim();
  assert.equal(digest(signature+'\n'),'233bdca52b0a80d73b2ec47995122ce55d29ef761c4bb75ccd3a532040610a53');
  for (const page of ['public.html','preview.html']) {
    const html=applyBrand(read(page));
    assert.ok(html.includes(signature));
    assert.match(html,/<h1>Christmas Rally<\/h1>/);
    assert.doesNotMatch(html,/public shakedown|requires a saved|finish one local hot lap/i);
    for (const color of ['green','gold','ink','muted','paper','line','buttonText','focus','hover','pressed'])
      assert.ok(html.includes(web[color]),color);
    const [desktop,phone]=html.split('@media (max-width: '+header.mobile.maxWidth+'px)');
    for (const [css,ref] of [[desktop,header],[phone,header.mobile]]) {
      const brand=css.match(/\.brand \{[^}]*gap:[^}]+\}/)[0];
      assert.ok(brand.includes('gap: '+ref.gap+'px'));
      assert.ok(brand.includes('font-size: '+ref.fontSize+'px'));
      assert.ok(css.includes('.bar { min-height: '+ref.minimumHeight+'px'));
    }
    assert.ok(phone.includes('.brand svg { width: '+header.mobile.markBox[0]+'px'));
  }
});

test('both Windows clients embed the approved signature and icon',()=>{
  assert.equal(digest(file('brand/Contour.ico')),'f4602e0b293e6a0c0b31fa410bede776abd7a9e71022d1971bfbf1b8ddb31299');
  assert.equal(digest(file('brand/Contour-primary.png')),'2935b098131ac6e2e26a2b620f2875f689111a76f4e87a87abf5b185d6fe755f');
  for (const name of ['Build-Driver.ps1','Build-Timing.ps1']){
    assert.match(read(name),/win32icon:.*Contour\.ico/);
    assert.match(read(name),/resource:.*Contour-primary\.png/);
  }
  assert.ok(read('brand/ContourHeader.cs').includes(app.buildButton));
  assert.match(read('DriverWindow.cs'),/"Christmas Rally"/);
  assert.doesNotMatch(read('DriverWindow.cs'),/shakedown|requires a saved/i);
});
