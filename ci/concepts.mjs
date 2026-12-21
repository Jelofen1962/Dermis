import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
import {chromium} from 'playwright-core';

const read = path => readFileSync(path, 'utf8');
const styles = ['pearl', 'journal', 'bloom'];
const inline = (text, path, type) => text.replaceAll('../'+path,
  'data:'+type+';base64,'+readFileSync(path,'base64'));
let css = read('design/studio.css');
for (const family of ['Vazirmatn', 'Alexandria', 'Markazi']) {
  css = inline(css, 'fonts/'+family+'.ttf', 'font/ttf');
}
const licenses = ['OFL','Alexandria-OFL','Markazi-OFL'].map(n=>read('fonts/'+n+'.txt')).join('\n');
const js = inline(read('design/studio.js'),'art/portrait.png','image/png');
const html = read('design/index.html')
  .replace('<link rel="stylesheet" href="studio.css">',()=>'<style>/*\n'+licenses+'\n*/\n'+css+'</style>')
  .replace('<script src="studio.js"></script>',()=>'<script>'+js+'</script>');
mkdirSync('previews', {recursive:true});
const browser=await chromium.launch({channel:'chrome'});
const errors=[];
try {
  for (const style of styles) {
    const path = 'previews/'+style;
    writeFileSync(path+'.html',html.replace('body data-style="pearl"','body data-style="'+style+'"'));
    const page=await browser.newPage({viewport:{width:1320,height:960},reducedMotion:'reduce',offline:true});
    page.on('pageerror', e=>errors.push(String(e)));
    await page.goto(pathToFileURL(path+'.html').href);
    await page.evaluate(()=>document.fonts.ready);
    assert.equal(await page.locator('.screen').count(),3);
    assert(await page.evaluate(()=>[...document.images].every(i=>i.naturalWidth>0) && document.fonts.check('14px Vazir')));
    await page.screenshot({path:path+'.jpg',quality:92});
    for (const width of [390,320]) {
      await page.setViewportSize({width,height:760});
      await page.waitForSelector('.view1',{state:'detached'});
      const check=async()=>{
        const overflow=await page.evaluate(()=>[document.documentElement,...document.querySelectorAll('section, .strip, .week, .step, .metrics, .top')].filter(el=>el.scrollWidth>el.clientWidth+1).map(el=>el.className||el.tagName));
        if(overflow.length) errors.push({style,width,overflow});
      };
      await check();
      await page.click('.strip [data-tick="2"]');
      await page.click('nav [data-page="1"]');
      await page.click('[data-period="0"]');
      const lastStep=await page.locator('.step').last().boundingBox();
      const nav=await page.locator('nav').boundingBox();
      if(lastStep.y+lastStep.height>nav.y) errors.push({style,width,lastStep,nav});
      if(width===320)await page.screenshot({path:path+'-compact.jpg',quality:92});
      assert.equal(await page.getAttribute('[data-tick="2"]','aria-pressed'),'true');
      await check();
      await page.click('[data-tick="2"]');
      await page.click('[data-day="4"]');
      await page.click('[data-period="1"]');
      assert.equal(await page.locator('.step').count(),2);
      await page.click('nav [data-page="2"]');
      await page.click('.metrics [data-metric="3"]');
      assert.equal(await page.locator('.point span').count(),1);
      await check();
      await page.click('[data-markers]');
      assert.equal(await page.locator('.point').count(),0);
      await page.click('nav [data-page="0"]');
    }
    await page.close();
  }
} finally {
  await browser.close();
}
assert.deepEqual(errors,[]);
