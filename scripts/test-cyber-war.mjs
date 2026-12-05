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
for (const mission of Array.from({length:75},(_,i)=>i+1)) {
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
      if (['K1195','S0528','S0375','K0968','K0971','K1015','K0159','S0208','K1000','S0523','T1954','T1924','T1846','K0176','T1676','T1669','K0998','S0221','S0768','S0783'].includes(row.element_id)) assert.equal(links.length, 0);
      else assert.ok(links.some(rel => rel.source_element_identifier.includes('-WRL-') || rel.source_element_identifier.startsWith('NF-COM-')));
    } else {
      const [type, statement] = row.element_id.split(':');
      assert.ok(ecsf.roles.some(role => role[type]?.includes(statement)));
      kinds.add('ecsf');
    }
  }
  assert.deepEqual(kinds, new Set(['task','knowledge','skill','ecsf']));
}
console.log('PASS: OP001–OP075 catalog identifiers, work roles, T/K/S and ECSF coverage.');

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
