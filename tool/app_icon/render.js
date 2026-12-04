const {chromium}=require('playwright');const fs=require('fs');
// jobs: [svgPath, outPng, size]
const jobs=JSON.parse(fs.readFileSync(process.argv[2]));
(async()=>{const b=await chromium.launch();const p=await b.newPage();
for(const [svg,out,size] of jobs){await p.setViewportSize({width:size,height:size});
await p.setContent(`<html><body style="margin:0;background:transparent"><img style="width:${size}px;height:${size}px;display:block" src="data:image/svg+xml;base64,${fs.readFileSync(svg).toString('base64')}"></body></html>`);
await p.screenshot({path:out,omitBackground:true});}
await b.close()})();
