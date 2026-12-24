const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:2300,height:950}});p.on('pageerror',e=>console.log('ERR',e.message));p.on('requestfailed',r=>console.log('MISS',r.url().slice(-60)));
const go=async f=>{await p.goto('http://localhost:8123/'+f);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(500)};
const sh=async(e,o)=>e.screenshot({path:'out/'+o,type:'jpeg',quality:88});
for(let i=1;i<6;i++){await go(`lk${i}.html`);await sh(await p.$('.row'),`look${i}.jpg`)}
await go('logos.html');await sh(await p.$('#s'),'logos.jpg');
await go('flow.html');await sh(await p.$('#s'),'workflow.jpg');const e=await p.$$('#s .L1');for(let i=0;i<e.length;i++){await sh(e[i],`step-${String(i+1).padStart(2,'0')}.jpg`);if(i==15)await e[i].screenshot({path:'out/paywall.png'})}
await b.close()})()
