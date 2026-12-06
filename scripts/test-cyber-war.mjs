import { readFileSync } from 'node:fs';
import { Script, runInNewContext } from 'node:vm';
import { webcrypto } from 'node:crypto';
import assert from 'node:assert/strict';

const file = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const html = file('web/genesis-cyber-war.html');
const js = ['web/genesis-cyber-op0506.js','web/genesis-cyber-op0708.js','web/genesis-cyber-op0304.js','web/genesis-cyber-campaign.js','web/genesis-cyber-workbench.js'];
for (const path of js) new Script(file(path), { filename: path });
for (const [, content] of html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/g)) {
  if (content.trim()) new Script(content, { filename: 'web/genesis-cyber-war.html:inline' });
}
assert.match(html, /id="op0506"/);
assert.match(html, /id="op0708"/);
assert.match(html, /genesis-cyber-op0506\.js/);
assert.match(html, /GenesisEvidence\.start\(/);
assert.match(html, /GenesisAdvanced\.start\(/);
assert.match(html, /GenesisEvidence\.getFiles\(/);
assert.match(html, /GenesisEvidence\?\.stop\(/);
assert.match(html, /testerMode=!!d\.tester/);
assert.doesNotMatch(html, /mpiw123@gmail\.com/i);
class MockElement {
  constructor(tag){this.tag=tag;this.hidden=true;this.dataset={};this.style={};this.children=[];this.value='';}
  append(...nodes){this.children.push(...nodes)}
  replaceChildren(...nodes){this.children=[...nodes]}
  setAttribute(key,value){this[key]=value}
}
const root=new MockElement('div');
const advancedRoot=new MockElement('div');
const documentMock={getElementById:id=>id==='op0506'?root:id==='op0708'?advancedRoot:null,createElement:tag=>new MockElement(tag)};
const globals = { document:documentMock, crypto: webcrypto, TextEncoder, TextDecoder };
globals.globalThis=globals;
runInNewContext(file('web/genesis-cyber-op0506.js'),globals);
const api=globals.GenesisEvidence;
assert.ok(api && typeof api.start==='function' && typeof api.getFiles==='function');
for (const m of [5,6]) {
  const artifact=api.build(m,'SYNTHETIC_TEST_SAMPLE');
  assert.equal(artifact.m,m);
  assert.equal(artifact.rows.length,16);
  assert.equal(artifact.items.length,10);
  assert.ok(artifact.rows.filter(row=>row.correlation===artifact.corr).length>=3);
  assert.ok(!artifact.rows.some(row=>row.status==='CONFIRMED'));
  assert.ok(artifact.items.some(row=>row.ticket===artifact.ref));
}
const advancedGlobals = { document:documentMock, crypto: webcrypto, TextEncoder, TextDecoder };
advancedGlobals.globalThis=advancedGlobals;
runInNewContext(file('web/genesis-cyber-op0708.js'),advancedGlobals);
const advance=advancedGlobals.GenesisAdvanced;
assert.ok(advance && typeof advance.start==='function');
const n=advance.build(7,'src,dst,action,payload\n192.0.2.1,192.0.2.20,allow,heartbeat\n192.0.2.30,192.0.2.40,deny,GENESIS{abc12345}');
assert.equal(n.packets.length,84);
assert.ok(n.packets.filter(x=>x.flow===n.flow).length>=3);
assert.ok(n.packets.some(x=>x.protocol==='DNS'));
const l=advance.build(8,'[public]\ndebug=false\n[incident]\nartifact=GENESIS{abc12345}');
assert.equal(l.checks.length,15);
assert.ok(l.checks.some(x=>x.deviation));
assert.ok(l.parts.length>=3);

api.start(5,'2026 WARN incident=confirmed evidence=GENESIS{abc12345}');
assert.equal(root.hidden,false);
assert.ok(api.getFiles('soc')['/evidence/case.txt']);
assert.ok(Object.keys(api.getFiles('soc')).some(x=>x.startsWith('/evidence/REQ-')));
api.stop(); assert.equal(root.hidden,true);
api.start(6,'{"status":"quarantined","evidence":"GENESIS{abc12345}"}');
assert.ok(api.getFiles('vault')['/evidence/manifest.csv']);
assert.equal(api.getFiles('vault')['/evidence/manifest.csv'].split('\n').length,11);
api.stop();
advance.start(7,'src,dst,action,payload\n192.0.2.30,192.0.2.40,deny,GENESIS{abc12345}');
assert.equal(advancedRoot.hidden,false);
assert.ok(advance.getFiles('gateway')['/captures/packets.csv'].split('\n').length>80);
advance.stop(); assert.equal(advancedRoot.hidden,true);
advance.start(8,'[incident]\nartifact=GENESIS{abc12345}');
assert.ok(advance.getFiles('soc')['/policy/baseline.csv']);
assert.ok(advance.getFiles('workstation')['/evidence/recovery.csv']);
advance.stop();
console.log('PASS: R16 JS syntax, wiring, tester UI, OP005/006 SIEM/forensics and OP007/008 network/Linux data.');

const requirements = JSON.parse(file('scripts/fixtures/foundation-stage-map.json'));
const nice = JSON.parse(file('web/genesis-nice-official.json'));
const ecsf = JSON.parse(file('web/genesis-ecsf-official.json'));
for (const mission of Array.from({length:96},(_,i)=>i+1)) {
  const rows = requirements.filter(row => row.mission === mission);
  const kinds = new Set();
  for (const row of rows) {
    if (row.framework === 'nice') {
      const element = nice.elements.find(e => e.element_identifier === row.element_id);
      assert.ok(element && element.text);
      assert.equal(row.description, element.text);
      kinds.add(element.element_type);
      // NICE 2.2.0 includes standalone statements. Role coverage uses only published relationships.
      const links = nice.relationships.filter(rel => rel.dest_element_identifier === row.element_id);
      if (['K1195','S0528','S0375','K0968','K0971','K1015','K0159','S0208','K1000','S0523','T1954','T1924','T1846','K0176','T1676','T1669','K0998','S0221','S0768','S0783','S0794','T1949','S0749','K0993','T1933'].includes(row.element_id)) assert.equal(links.length, 0);
      else assert.ok(links.some(rel => rel.source_element_identifier.includes('-WRL-') || rel.source_element_identifier.startsWith('NF-COM-')));
    } else {
      const [type, statement] = row.element_id.split(':');
      assert.ok(ecsf.roles.some(role => role[type]?.includes(statement)));
      kinds.add('ecsf');
    }
  }
  assert.deepEqual(kinds, new Set(['task','knowledge','skill','ecsf']));
}
console.log('PASS: OP001–OP096 catalog identifiers, work roles, T/K/S and ECSF coverage.');

const curriculum=JSON.parse(file('web/genesis-cyber-curriculum.json'));
assert.equal(curriculum.missions.length,600);
assert.equal(curriculum.chapters.length,24);
assert.equal(new Set(curriculum.missions.map(row=>row[0])).size,600);
for(const [i,[title,ids,refs]] of curriculum.missions.entries()){
  assert.ok(title && refs.length);
  for(const id of ids)assert.equal(curriculum.nice[id],nice.elements.find(e=>e.element_identifier===id)?.text);
  for(const ref of refs){const [key,roles]=curriculum.ecsf[ref], [kind,statement]=key.split(':');assert.deepEqual(roles,ecsf.roles.filter(r=>r[kind]?.includes(statement)).map(r=>r.title));assert.ok(roles.length);}
  if(i<curriculum.released){const actual=requirements.filter(r=>r.mission===i+1);assert.deepEqual(new Set(ids),new Set(actual.filter(r=>r.framework==='nice').map(r=>r.element_id)));assert.deepEqual(new Set(refs.map(x=>curriculum.ecsf[x][0])),new Set(actual.filter(r=>r.framework==='ecsf').map(r=>r.element_id)));}
  else for(const k of ['K','S','T'])assert.ok(ids.some(id=>id.startsWith(k)));
}

const allNice=nice.elements.map(x=>x.element_identifier).filter(id=>/^[KST]\d+$/.test(id));
const allEcsf=new Set(ecsf.roles.flatMap(role=>['tasks','skills','knowledge'].flatMap(k=>role[k].map(s=>k+':'+s))));
assert.deepEqual(new Set(curriculum.missions.flatMap(r=>r[1].concat(r[3]||[]))),new Set(allNice));
assert.deepEqual(new Set(curriculum.missions.flatMap(r=>r[2].map(i=>curriculum.ecsf[i][0]))),allEcsf);
assert.equal(curriculum.assessmentMaterials.length,curriculum.chapters.length);


// Direct command tests independent of the browser and RPC mocks.
const labCases=JSON.parse(file('scripts/fixtures/recovery-cases.json'));
let lastEvent, output;
const labVM={window:{},document:{dispatchEvent:event=>{lastEvent=event.detail}},CustomEvent:class{constructor(type,{detail}){this.type=type;this.detail=detail}}};
runInNewContext(file('web/genesis-assurance-labs.js'),labVM);
const execLab=(cmd,m,stage,args)=>{
  const item=labCases[String(m)];
  const visible={...item.files,...(stage>=2?item.stage2:{}),...(stage>=3?item.stage3:{}),...(stage>=4?item.stage4:{})};
  lastEvent=null;
  labVM.window.genesisAssuranceCommand(cmd,m,args,p=>{if(!(p in visible))throw Error('Stage file locked');return visible[p]},v=>{output=v});
  return lastEvent.assuranceRows;
};
const rank=execLab('patchrank',74,1,['/evidence/assets.csv','/evidence/findings.csv']);
assert.equal(rank.length,6);
assert.equal(rank.filter(r=>r.pass).length,4);
assert.equal(rank.find(r=>r.id==='F1').measurements[0][1],38);
assert.equal(execLab('patchrank',74,1,['/evidence/assets.csv','/evidence/findings.csv','F1']).length,1);
assert.throws(()=>execLab('patchrank',75,1,[]),/OP74/);
assert.throws(()=>execLab('patchplan',74,1,['/evidence/patch-options.csv','F1','40']),/locked/);
const pairs=execLab('patchplan',74,2,['/evidence/patch-options.csv','F1','40']);
assert.equal(pairs.length,15);
const best=pairs.filter(r=>r.pass).sort((a,b)=>b.measurements[1][1]-a.measurements[1][1]||a.measurements[0][1]-b.measurements[0][1])[0];
assert.equal(best.id,'P2 | P3');
assert.equal(best.measurements[0][1],39);
assert.equal(best.measurements[1][1],53);
const observations=execLab('controlaudit',75,1,['/evidence/scenarios.csv','/evidence/observations.csv']);
assert.equal(observations.length,4);
assert.equal(observations.filter(r=>r.text.includes('wykluczony')).length,2);
assert.equal(execLab('controlaudit',75,1,['/evidence/scenarios.csv','/evidence/observations.csv','Q01']).length,1);
assert.throws(()=>execLab('auditvoices',75,1,['/evidence/samples.csv','Q01']),/locked/);
const assessors=execLab('auditvoices',75,2,['/evidence/samples.csv','Q01']);
assert.equal(assessors.length,2);
assert.equal(assessors.filter(r=>!r.pass).length,1);
assert.throws(()=>execLab('auditvoices',75,2,['/evidence/retest.csv','Q01']),/locked/);
const retest=execLab('auditvoices',75,3,['/evidence/retest.csv','Q01']);
assert.equal(retest.length,2);
assert.equal(retest.filter(r=>r.pass).length,1);
console.log('PASS: OP074–075 direct console tests, stage file isolation and independent evidence.');

for(const [m,cmd,file,column] of [[76,'custodyview','intake.csv','authority'],[77,'mailview','mail-exports.csv','mailbox'],[78,'vaultview','imaging.csv','writeblock']]){
  const rows=execLab(cmd,m,1,['/evidence/'+file,column]);assert.equal(rows.length,6);
  assert.throws(()=>execLab(cmd,m,1,[Object.keys(labCases[m].stage4)[0],column]),/locked/);
  assert.equal(labCases[m].answers.length,4);
  assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
}
console.log('PASS: OP076–078 four-stage console and evidence isolation.');

for(const m of [76,77,78]){
  const stage=m===78?2:3;
  const fixture=labCases[m];
  const rest=fixture.answers[stage-1].split('|');
  const manifest=Object.entries(fixture['stage'+stage]).find(([k])=>k.endsWith('.csv'))[1];
  const path=manifest.split('\n').slice(1).map(l=>l.split(',')).find(row=>row[2]==='0'.repeat(64))[1];
  const actual=Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(fixture['stage'+stage][path]))).toString('hex');
  assert.equal(actual,rest.at(-1));
}

runInNewContext(file('web/genesis-evidence-command.js'),labVM);
for(const [m,cmd] of [[82,'timewindow'],[83,'seizureboard'],[84,'fragmentboard']]){
 const fixture=labCases[m];
 for(let stage=1;stage<=4;stage++){
  const available={...fixture.files,...(stage>=2?fixture.stage2:{}),...(stage>=3?fixture.stage3:{}),...(stage>=4?fixture.stage4:{})};
  const read=p=>{if(!(p in available))throw Error('locked');return available[p]};
  lastEvent=null;
  labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/'+stage+'-records.txt'],read,()=>{});
  assert.equal(lastEvent.evidenceRows.length,6);
  assert.equal(lastEvent.mission,m);
  const first=lastEvent.evidenceRows[0];
  labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/'+stage+'-records.txt','id',first.id],read,()=>{});
  assert.equal(lastEvent.evidenceRows.length,1);
  if(stage<4)assert.throws(()=>labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/'+(stage+1)+'-records.txt'],read,()=>{}),/locked/);
 }
 assert.throws(()=>labVM.window.genesisEvidenceCommand(cmd,81,[],()=>'',()=>{}),/OP/);
 assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
}
const acq=labCases[84],manifest=acq.stage3['/evidence/3-records.txt'].split('\n').slice(1).map(l=>l.split(' | '));
const mismatch=[];
for(const row of manifest){const digest=Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(acq.stage3[row[1]]))).toString('hex');if(digest!==row[3])mismatch.push(row[0]+'|'+digest);}
assert.deepEqual(mismatch,[acq.answers[2]]);
const parts=acq.stage2['/evidence/2-records.txt'].split('\n').slice(1).map(l=>l.split(' | ')).filter(r=>r[3]==='YES').sort((a,b)=>+a[1]-+b[1]);
assert.equal(parts.map(r=>acq.stage2['/evidence/'+r[4]]).join(''),acq.answers[1].split('|').at(-1));
console.log('PASS: OP082–084 console filters, stage isolation, reconstruction and SHA-256.');

for(const [m,cmd] of [[85,'causaltrace'],[86,'artifactprobe'],[87,'kitbench']]){
 const fixture=labCases[m];
 for(let stage=1;stage<=4;stage++){
  const available={...fixture.files,...(stage>=2?fixture.stage2:{}),...(stage>=3?fixture.stage3:{}),...(stage>=4?fixture.stage4:{})};
  const read=p=>{if(!(p in available))throw Error('locked');return available[p]};
  lastEvent=null;
  labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/'+stage+'-records.txt'],read,()=>{});
  assert.equal(lastEvent.evidenceRows.length,6);
  assert.equal(lastEvent.mission,m);
  if(stage<4)assert.throws(()=>labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/'+(stage+1)+'-records.txt'],read,()=>{}),/locked/);
  if(m===85&&stage===1){labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/1-records.txt','PATH','START','END'],read,v=>output=v);assert.equal(output,fixture.answers[0]);}
  if(m===86&&stage===2){const id=fixture.answers[1].split('|')[0];labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/2-records.txt','HEADER',id],read,v=>output=v);assert.ok(output.includes(fixture.answers[1].split('|').at(-1)));}
  if(m===87&&stage===3){labVM.window.genesisEvidenceCommand(cmd,m,['/evidence/3-records.txt','PLAN'],read,v=>output=v);assert.equal(output,fixture.answers[2]);}
 }
 assert.throws(()=>labVM.window.genesisEvidenceCommand(cmd,81,[],()=>'',()=>{}),/OP/);
 assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
}
const kit=labCases[87],kitRows=kit.stage2['/evidence/2-records.txt'].split('\n').slice(1).map(l=>l.split(' | '));const bad=[];
for(const row of kitRows){const digest=Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(kit.stage2[row[1]]))).toString('hex');if(digest!==row[3])bad.push(row[0],digest);}
assert.equal(bad.join('|'),kit.answers[1]);
console.log('PASS: OP085–087 graph tracing, header reading, toolkit scheduling and stage isolation.');

runInNewContext(file('web/genesis-decision-labs.js'),labVM);
assert.equal(Object.keys(labVM.window.GenesisDecisionLabs.labs).length,3);
for(const m of [88,89,90]){
 const fixture=labCases[m];
 assert.equal(fixture.answers.length,4);
 assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
 const seen=new Set();
 for(let stage=1;stage<=4;stage++){
  const files=fixture[stage===1?'files':'stage'+stage];
  const board=JSON.parse(files['/evidence/decision-'+stage+'.json']);
  assert.ok(board.kind);assert.ok(!seen.has(board.kind)||m===90&&board.kind==='schedule');seen.add(board.kind);
  assert.ok(!JSON.stringify(files).includes(fixture.answers[stage-1]),'Full answer leaked');
  assert.ok(files['/evidence/brief-'+stage+'.txt']);
  if(board.kind==='hash'){
   const matches=[];
   for(const c of board.cards){
    const raw=await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(files[c.path]));
    const digest=Buffer.from(raw).toString('hex');
    if(digest===board.digest)matches.push(c.id);
   }
   assert.deepEqual(matches,[fixture.answers[stage-1].split('|')[0]]);
  }
 }
}
const accord=labCases[90];const original=JSON.parse(accord.files['/evidence/decision-1.json']);const revised=JSON.parse(accord.stage2['/evidence/decision-2.json']);
const originalStarts=accord.answers[0].split('|').slice(1,4).map(Number);
assert.ok(originalStarts.some((s,i)=>s<revised.cards[i].earliest||s+revised.cards[i].duration>revised.cards[i].deadline));
console.log('PASS: OP088–090 decision stage isolation, actual hashes, distinct mechanics, revised mandate.');

runInNewContext(file('web/genesis-field-sim.js'),labVM);
assert.equal(Object.keys(labVM.window.GenesisFieldSim.labs).length,3);
for(const m of [91,92,93]){
 const fixture=labCases[m];
 assert.equal(fixture.answers.length,4);
 assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
 for(let stage=1;stage<=4;stage++){
  const files=fixture[stage===1?'files':'stage'+stage];
  const board=JSON.parse(files['/evidence/field-'+stage+'.json']);
  assert.ok(board.kind);assert.ok(!JSON.stringify(files).includes(fixture.answers[stage-1]),'Full answer leaked');
  assert.ok(files['/evidence/brief-'+stage+'.txt']);
  if(board.kind==='writecheck'){
   const digest=async p=>Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(files[p]))).toString('hex');
   const a=await digest(board.before),b=await digest(board.after);
   assert.equal(fixture.answers[stage-1].split('|')[1],b);
   assert.equal(fixture.answers[stage-1].split('|')[2],a===b?'PASS_TEST':'HOLD');
  }
  if(board.kind==='range')assert.equal(fixture.answers[stage-1].split('|').at(-1),board.hex.slice(board.offset*2,(board.offset+board.length)*2));
 }
}
const triage=labCases[92];
assert.notEqual(JSON.parse(triage.files['/evidence/field-1.json']).confirmed,JSON.parse(triage.stage3['/evidence/field-3.json']).confirmed);
assert.notEqual(triage.answers[0].split('|')[1],triage.answers[2].split('|')[1]);
console.log('PASS: OP091–093 field evidence, revised triage, independent hash and byte-range simulation.');
{
 const packet=labCases[93].stage4;
 const dock=JSON.parse(packet['/evidence/field-4.json']);
 const expectedHex=dock.hex.slice(dock.offset*2,(dock.offset+dock.length)*2);
 const accepted=[];
 let digestOnlyDecoy=false;
 for(const row of packet['/evidence/export-receipts.csv'].split('\n').slice(1)){
  const [id,offset,length,status,digest,path]=row.split(',');
  const hex=packet['/evidence/'+path];
  const actual=Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(hex))).toString('hex');
  if(+offset!==dock.offset && actual===digest)digestOnlyDecoy=true;
  if(+offset===dock.offset && +length===dock.length && status==='SIGNED' && actual===digest && hex===expectedHex)accepted.push(id);
 }
 assert.ok(digestOnlyDecoy,'Fixture should include an authentic digest for a wrong range');
 assert.ok(accepted.length<=1);
 assert.equal(labCases[93].answers[3],[dock.case,accepted.length?'ACCEPT':'HOLD',accepted[0]??'NONE',expectedHex].join('|'));
}


const briefingRoot = new MockElement('div');
const briefingEvents = {};
runInNewContext(file('web/genesis-cyber-briefings.js'), {document:{
 getElementById:id=>id==='standard-briefing'?briefingRoot:null,
 createElement:tag=>new MockElement(tag),
 addEventListener:(name,fn)=>briefingEvents[name]=fn
}});
assert.match(html, /genesis-cyber-briefings\.js\?v=learning-objectives-93/);
const seenBriefingFields=new Set();
for(let mission=1;mission<=93;mission++){
 briefingEvents['genesis:mission']({detail:{mission,arena:false}});
 assert.equal(briefingRoot.hidden,false);
 assert.equal(briefingRoot.children.length,1);
 const [title,list]=briefingRoot.children[0].children;
 assert.equal(title.textContent,'Odprawa zadania · OP'+String(mission).padStart(3,'0'));
 assert.deepEqual(list.children.map(field=>field.children[0].textContent),['Co zrobisz','Co oddasz','Czego się nauczysz']);
 for(const field of list.children){
  const copy=field.children[1].textContent;
  assert.ok(copy.length>=55);
  assert.ok(!seenBriefingFields.has(copy),'Duplicate briefing text');
  assert.doesNotMatch(copy,/GENESIS\{|\/evidence\//);
  seenBriefingFields.add(copy);
 }
}
for(const detail of [{mission:93,arena:true},{mission:94,arena:false},{mission:0,arena:false}]){
 briefingEvents['genesis:mission']({detail});
 assert.equal(briefingRoot.hidden,true);
 assert.equal(briefingRoot.children.length,0);
}
console.log('PASS: OP001–093 distinct briefings, objectives, report guidance and Arena isolation.');

runInNewContext(file('web/genesis-observatory.js'),labVM);
const obs=labVM.window.GenesisObservatory;
assert.equal(Object.keys(obs.labs).length,3);
for(const m of [94,95,96]){
 const fixture=labCases[m];
 assert.equal(fixture.answers.length,4);
 assert.equal(new Set(requirements.filter(r=>r.mission===m).map(r=>r.stage)).size,4);
 for(let stage=1;stage<=4;stage++){
  const files=fixture[stage===1?'files':'stage'+stage];
  const b=JSON.parse(files['/evidence/observatory-'+stage+'.json']);
  assert.ok(b.kind);assert.ok(!JSON.stringify(files).includes(fixture.answers[stage-1]),'Full answer leaked');
  assert.ok(files['/evidence/brief-'+stage+'.txt']);
  if(b.kind==='calibrate'){
   const good=b.cards.filter(c=>b.samples.every(s=>obs.matches(s.text,c.mode,c.tokens)===(s.label==='ALERT')));
   assert.equal(good.length,1);assert.equal(good[0].id,fixture.answers[stage-1].split('|')[1]);
  }
  if(b.kind==='scanner')assert.equal(b.cards.filter(c=>obs.matches(files[c.path],b.mode,b.tokens)).map(c=>c.id).join(','),fixture.answers[stage-1].split('|')[1]);
  if(b.kind==='extract'){
   const bytes=b.hex.match(/../g),start=bytes.findIndex((v,i)=>v+bytes[i+1]===b.startMarker)+2,end=bytes.findIndex((v,i)=>i>=start&&v+bytes[i+1]===b.endMarker);
   assert.equal([b.case,start,end-start,bytes.slice(start,end).join('')].join('|'),fixture.answers[stage-1]);
  }
  if(b.kind==='integrity'){
   const matches=[];for(const c of b.cards){const digest=Buffer.from(await webcrypto.subtle.digest('SHA-256',new TextEncoder().encode(files[c.path]))).toString('hex');if(digest===b.digest)matches.push(c.id);}
   assert.deepEqual(matches,[fixture.answers[stage-1].split('|')[1]]);
  }
 }
}
console.log('PASS: OP094–096 compound scan calibration, marker extraction, replay and packet evidence.');
