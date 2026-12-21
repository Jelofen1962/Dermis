const paths = {
  home: 'M3 10 12 3l9 7v9q0 2-2 2h-5v-7h-4v7H5q-2 0-2-2Z',
  day: 'M5 5h14q2 0 2 2v12q0 2-2 2H5q-2 0-2-2V7q0-2 2-2ZM7 3v4m10-4v4M3 10h18m-14 4h1m4 0h1m4 0h.1m-10 4h1m4 0h1',
  scan: 'M3 8V5q0-2 2-2h3m8 0h3q2 0 2 2v3m0 8v3q0 2-2 2h-3m-8 0H5q-2 0-2-2v-3M3 12h18M9 16q3 3 6 0M9 8v1m6-1v1',
  sun: 'M17 12a5 5 0 1 0-10 0 5 5 0 0 0 10 0ZM12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2',
  moon: 'M21 14A9.5 9.5 0 0 1 10 3a9.4 9.4 0 1 0 11 11Z',
  check: 'M4 12l5 5L20 6',
  arrow: 'm14 6-6 6 6 6',
  back: 'm10 6 6 6-6 6',
  bell: 'M5 11a7 7 0 0 1 14 0l2 6H3ZM10 20q2 2 4 0M12 2v2',
  clean: 'M15 12c5 9-10 12-10 3 0-3 3-6 5-10Zm1-7h6m-3-3v6',
  cream: 'M3 10h18v7q0 3-3 3H6q-3 0-3-3ZM4 6h16v4H4ZM9 15h6',
  serum: 'm5 15 11-11q3-3 5 1 1 1-1 3L9 19l-5 1ZM12 6l6 6M8 12l4 4',
  eye: 'M2 12q10-15 20 0-10 15-20 0ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z',
  sparkle: 'M10 4q0 8 8 8-8 0-8 9 0-9-8-9 8 0 8-8ZM19 2v6m-3-3h6',
};
const icon = name => `<svg aria-hidden="true" viewBox="0 0 24 24"><path d="${paths[name]}"/></svg>`;
const fa = value => value.toLocaleString('fa-IR');
const photo = '<img src="../art/portrait.png" alt="پرتره‌ی نمونه">';
const pages = ['خانه','تقویم','بررسی عکس'];
const steps = [
  ['clean','شوینده','۰۸:۰۰','شست‌وشوی ملایم'],
  ['cream','مرطوب‌کننده','۰۸:۰۵','کرم سبک روز'],
  ['sun','ضدآفتاب','۰۸:۱۰','محافظت روزانه'],
  ['clean','پاک‌کننده','۲۱:۰۰','پاک کردن آرایش'],
  ['serum','سرم','۲۱:۰۵','سرم شب'],
];
const metrics = [
  ['یکنواختی','۷۸٪','روی پیشونی، تفاوت رنگ کمتر دیده می‌شه.'],
  ['بافت','۸۲٪','روی گونه چند نقطه با بافت متفاوت دیده می‌شه.'],
  ['درخشندگی','۶۳٪','نور روی بینی بیشتر بازتاب پیدا کرده.'],
  ['سرخی','۱۲٪','روی گونه کمی سرخی دیده می‌شه.'],
  ['لکه‌ها','۴ نقطه','روی گونه چند نقطه کمی تیره‌تر دیده می‌شه.'],
];
const week = ['ش','ی','د','س','چ','پ','ج'];
const checked = [5,4,5,2,0,0,0].map(n => steps.map((_,i)=>i<n));
const count = d => checked[d].filter(Boolean).length;
const main = document.querySelector('main');
const layout = document.querySelector('#layout');
const narrow = matchMedia('(max-width: 1099px)');
let style = document.body.dataset.style;
let page = 0, day = 3, period = 0, metric = 1;
let solo = false, markers = true, reminder = false;
const bell = () => `<button class="bell" data-bell aria-pressed="${reminder}" aria-label="یادآور نمونه">${icon('bell')}</button>`;
const enter = (i,label) => `<button class="primary" data-page="${i}">${label}${icon('arrow')}</button>`;
const bar = d => `<div class="track"><i style="inline-size:${count(d)*20}%"></i></div>`;
const ring = d => `<div class="ring" style="--done:${count(d)*20}%"><b>${fa(count(d)*20)}٪</b></div>`;
const bottle = kind => `<i class="bottle ${kind}" aria-hidden="true"><i></i></i>`;
const products = `<div class="products">${bottle('sun')}${bottle('serum')}${bottle('cream')}</div>`;
function home() {
  const n = count(3);
  const next = steps[checked[3].indexOf(false)];
  const greeting = `<div class="top"><div><small>سه‌شنبه، ۱۸ آذر</small><h1>سلام، باران جان</h1></div>${bell()}<div class="avatar">${photo}</div></div>`;
  const progress = `<div class="progress">${ring(3)}<div><small>مراقبت امروز</small><h2>${n===5?'همه‌ی قدم‌ها رو برداشتی':fa(n)+' قدم از ۵ قدم'}</h2>${enter(1,n===5?'دیدن تقویم':'ادامه‌ی روتین')}</div></div>`;
  const strip = `<div class="strip">${steps.map(([kind,name],i)=>`
    <button data-tick="${i}" aria-pressed="${checked[3][i]}"><i>${icon(checked[3][i]?'check':kind)}</i>${name}</button>`).join('')}</div>`;
  const scan = `<button data-page="2" class="portrait">${photo}<span><small>آخرین بررسی ‌·‌ ۱۶ آذر</small><strong>پوستت از نزدیک</strong></span><i>${icon('scan')}</i></button>`;
  const plan = `<div class="split"><h2>قدم‌های امروز</h2><button data-page="1">تقویم ${icon('arrow')}</button></div>${strip}`;
  const upcoming = `<button class="next" data-page="1">${next?bottle(next[0]):icon('check')}<span><small>${next?'قدم بعدی ‌·‌ '+next[2]:'امروز'}</small><strong>${next?next[1]:'روتینت کامل شد'}</strong></span>${icon('arrow')}</button>`;
  if(style==='journal') return `${scan}${greeting}<div class="journalPlan"><small>روتین امروز ‌·‌ ${fa(n)} از ۵</small><h2>${next?'قدم بعدی ‌·‌ '+next[1]:'برای امروز کافیه'}</h2>${bar(3)}${strip}${enter(1,'تقویم مراقبت')}</div>`;
  if(style==='bloom') return `${greeting}<div class="stage">${products}<div><small>مراقبت امروز</small><h1>${fa(n*20)}٪</h1>${enter(1,'روتین من')}</div></div>${plan}<div class="pair">${scan}${upcoming}</div>`;
  return `${greeting}${progress}${plan}${scan}${upcoming}`;
}
function calendar() {
  const dates = week.map((label,i)=>`<button data-day="${i}" aria-label="${fa(15+i)} آذر" aria-pressed="${i===day}">${label}<b>${fa(15+i)}</b><i class="${count(i)?'marked':''}"></i></button>`).join('');
  const tabs = ['صبح','شب'].map((label,i)=>`<button data-period="${i}" aria-pressed="${period===i}">${icon(i?'moon':'sun')}${label}</button>`).join('');
  const list = steps.map(([kind,name,time,detail],i) => (i<3)!==(period===0)?'':`
    <button class="step" data-tick="${i}" aria-pressed="${checked[day][i]}">
      <b>${fa(i+1-(period?3:0))}</b>${bottle(kind)}
      <span><strong>${name}</strong><small>${detail}</small></span><time>${time}</time>
      <i class="check">${checked[day][i]?icon('check'):''}</i>
    </button>`).join('');
  const summary = `<div class="summary"><div><small>${fa(day+15)} آذر ‌·‌ مجموع صبح و شب</small><h2>${fa(count(day))} قدم از ۵ قدم</h2>${bar(day)}</div>${style==='bloom'?products:ring(day)}</div>`;
  const days = `<div class="week">${dates}</div>`;
  return `<div class="top"><div><small>آذر ۱۴۰۴</small><h1>تقویم مراقبت</h1></div>${bell()}</div>
    ${style==='bloom'?summary+days:days+summary}
    <div class="tabs" data-night="${period}">${tabs}</div><div class="steps">${list}</div>`;
}
function imagePage() {
  const [title,value,note] = metrics[metric];
  const hotspots = [0,1,2,3,4].map(i=>`<button class="point p${i}" data-metric="${i}" aria-pressed="${metric===i}" aria-label="${metrics[i][0]}"><i></i>${metric===i?`<span>${title} ‌·‌ ${value}</span>`:''}</button>`).join('');
  return `<div class="analysis">
    <div class="photo">${photo}
      <div class="top"><button data-page="0" aria-label="برگشت به خانه">${icon('back')}</button><div><small>۱۶ آذر</small><h1>پوستت از نزدیک</h1></div><button data-markers aria-label="نقاط روی عکس" aria-pressed="${markers}">${icon('eye')}</button></div>
      ${markers?hotspots:''}
    </div>
    <div class="sheet"><div class="split"><h2>برآورد از روی عکس</h2>${icon('sparkle')}</div>
      <div class="metrics">${metrics.map(([label,v],i)=>`<button data-metric="${i}" aria-pressed="${i===metric}"><strong>${v}</strong>${label}</button>`).join('')}</div>
      <p>${note}</p><small>نور و زاویه روی این برآورد اثر دارن.</small>
    </div></div>`;
}
function screen(i) {
  const nav = pages.map((name,j)=>`<button data-page="${j}" aria-label="${name}" ${i===j?'aria-current="page"':''}>${icon(['home','day','scan'][j])}${i===j?name:''}</button>`).join('');
  return `<article class="screen view${i}" aria-label="${pages[i]}"><section>${[home,calendar,imagePage][i]()}</section><nav>${nav}</nav></article>`;
}
function render(animate=true) {
  const single = solo || narrow.matches;
  document.body.dataset.style=style;
  document.querySelectorAll('header [data-style]').forEach(el=>el.setAttribute('aria-pressed',el.dataset.style===style));
  layout.textContent=solo?'کنار هم':'نمای تکی';
  const offsets=[...main.querySelectorAll('section')].map(el=>el.scrollTop);
  main.classList.toggle('fresh',animate);
  main.innerHTML=single?screen(page):pages.map((_,i)=>screen(i)).join('');
  if(!animate) main.querySelectorAll('section').forEach((el,i)=>el.scrollTop=offsets[i]||0);
}
document.addEventListener('click',event=>{
  const button=event.target.closest('button');
  if(!button)return;
  const d=button.dataset;
  const index=[...document.querySelectorAll('button')].indexOf(button);
  const onHome=button.closest('.view0');
  if('style' in d) style=d.style;
  if(button===layout) solo=!solo;
  if('page' in d){
    page=Number(d.page);
    if(!narrow.matches)solo=true;
    if(onHome && page===1){day=3;period=checked[3].slice(0,3).every(Boolean)?1:0;}
  }
  if('day' in d) day=Number(d.day);
  if('period' in d)period=Number(d.period);
  if('tick' in d){
    const row=checked[onHome?3:day];
    row[d.tick]=!row[d.tick];
  }
  if('metric' in d){metric=Number(d.metric);markers=true;}
  if('markers' in d)markers=!markers;
  if('bell' in d) reminder=!reminder;
  const changed='page' in d || 'style' in d || button===layout;
  render(changed);
  if(!changed)document.querySelectorAll('button')[index]?.focus({preventScroll:true});
});
narrow.addEventListener('change',()=>render());
render();
