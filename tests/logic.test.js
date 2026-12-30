'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const P=require('../site/logic.js');
const input={job:'pd-101',category:'Training notes',pages:'25',printMode:'Monochrome'};
const now='2030-05-20T10:00:00.000Z';
test('registers normalized job with numeric page count without mutating source',()=>{const old=[];const next=P.register(old,input,'1',now);assert.equal(old.length,0);assert.deepEqual(next[0],{id:'1',job:'PD-101',category:'Training notes',pages:25,printMode:'Monochrome',createdAt:now,status:'pending'});});
test('rejects duplicate IDs even with different case or after completion',()=>{const r=P.register([],input,'1',now);assert.throws(()=>P.register(r,{...input,job:'PD-101'},'2',now),/already registered/);assert.throws(()=>P.register(P.complete(r,'1',now),input,'2',now),/already registered/);});
test('allows independent jobs and sums pages',()=>{const r=P.register(P.register([],input,'1',now),{...input,job:'PD-102',category:'Assignment',pages:'10'},'2',now);assert.deepEqual(P.totals(r),{total:2,pending:2,completed:0,pages:35});});
test('validates job ID, category and page boundaries',()=>{for(const bad of [{job:'101'},{category:'Invalid'},...['','0','-1','501','2.5','NaN','1e2'].map(pages=>({pages}))])assert.throws(()=>P.register([],{...input,...bad},'1',now));for(const pages of ['1','500'])assert.equal(P.register([],{...input,pages},'1',now)[0].pages,Number(pages));});
test('completes a pending job and retains original request details',()=>{const r=P.register([],input,'1',now);const next=P.complete(r,'1',now);assert.equal(r[0].status,'pending');assert.equal(next[0].status,'completed');assert.equal(next[0].pages,25);assert.equal(next[0].completedAt,now);});
test('rejects unknown or completed jobs, duplicate internal IDs and bad timestamps',()=>{const r=P.register([],input,'1',now);assert.throws(()=>P.complete(r,'missing',now));assert.throws(()=>P.complete(P.complete(r,'1',now),'1',now));assert.throws(()=>P.register(r,{...input,job:'PD-102'},'1',now),/ID/);assert.throws(()=>P.register([],input,'1','invalid'),/timestamp/);});
test('filters pending and completed jobs without altering totals',()=>{const r=P.register(P.complete(P.register([],input,'1',now),'1',now),{...input,job:'PD-102',pages:'10'},'2',now);assert.equal(P.filter(r,'completed').length,1);assert.equal(P.filter(r,'pending').length,1);assert.equal(P.filter(r,'all').length,2);assert.deepEqual(P.totals(r),{total:2,pending:1,completed:1,pages:35});});

// ---- V2: print mode and estimated charge ----
const v1Record={id:'old',job:'PD-900',category:'Report',pages:12,createdAt:now,status:'pending'};
test('prices Monochrome at INR 2 per page',()=>{const r=P.register([],input,'1',now);assert.deepEqual(P.pricing(r[0]),{printMode:'Monochrome',rate:2,charge:50});});
test('prices Colour at INR 8 per page',()=>{const r=P.register([],{...input,printMode:'Colour'},'1',now);assert.deepEqual(P.pricing(r[0]),{printMode:'Colour',rate:8,charge:200});});
test('prices the 1 and 500 page boundaries in both modes',()=>{for(const [printMode,pages,charge] of [['Monochrome','1',2],['Monochrome','500',1000],['Colour','1',8],['Colour','500',4000]])assert.equal(P.pricing(P.register([],{...input,printMode,pages},'1',now)[0]).charge,charge);});
test('rejects missing or unknown print modes',()=>{for(const printMode of [undefined,null,'','colour','Color','Duplex','toString',2])assert.throws(()=>P.register([],{...input,printMode},'1',now),/print mode/);});
test('keeps V1 records usable and unpriced',()=>{const next=P.register([v1Record],input,'new',now);assert.equal(P.pricing(next[0]),null);assert.deepEqual(next[0],v1Record);const done=P.complete(next,'old',now);assert.equal(done[0].status,'completed');assert.equal(P.pricing(done[0]),null);assert.deepEqual(P.totals(next),{total:2,pending:2,completed:0,pages:37});assert.throws(()=>P.register(next,{...input,job:'PD-900'},'x',now),/already registered/);});
// INTENTIONAL-FAILURE demo: remove these two lines to fix CI
test('demo: 25 Colour pages cost INR 999',()=>{assert.equal(P.pricing({printMode:'Colour',pages:25}).charge,999);});
