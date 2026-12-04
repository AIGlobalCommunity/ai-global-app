(()=>{'use strict';
const API='https://gjnddmurmegbklvedhnp.supabase.co',KEY='sb_publishable_Ty3Beae5ztODv0MM3Z_HDA_WEGwOyLP',sessionKeys=['sb-gjnddmurmegbklvedhnp-auth-token','supabase.auth.token','arena2035.guest'];
const $=id=>document.getElementById(id), el=(tag,text)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;return n};
const params=new URLSearchParams(location.search),url=(key,value)=>location.origin+location.pathname+'?'+new URLSearchParams({[key]:value});
let eventId=params.get('event'),spectator=params.get('watch'),snapshot,homeInfo,channel,beat,retry,stopped=false,loading=false,oldRanks={},sequence=0,lastMember='',lastHost='',activeMission=0;
const note=s=>{$('feedback').textContent=s||''};
async function run(fn){try{await fn()}catch(e){if(!stopped)note(e.message||String(e))}}
function btn(text,fn){const b=el('button',text);b.type='button';b.onclick=()=>run(async()=>{b.disabled=true;try{await fn()}finally{b.disabled=false}});return b}
function sec(parent,title,cls){const node=el('section');if(cls)node.className=cls;node.append(el('h2',title));parent.append(node);return node}
function field(parent,label,type='text',val=''){const l=el('label',label),i=el('input');i.type=type;if(type==='checkbox')i.checked=!!val;else i.value=val;l.append(i);parent.append(l);return i}
function select(parent,label,opts){const l=el('label',label),s=el('select');for(const [v,t] of opts)s.add(new Option(t,v));l.append(s);parent.append(l);return s}
function saved(){for(const key of sessionKeys){try{let data=JSON.parse(localStorage.getItem(key));if(data?.currentSession)data=data.currentSession;if(data?.access_token)return {key,data}}catch{}}}
async function auth(path,body){const r=await fetch(API+'/auth/v1/'+path,{method:'POST',headers:{apikey:KEY,'Content-Type':'application/json'},body:JSON.stringify(body)});const j=await r.json();if(!r.ok)throw Error(j.msg||j.message||j.error_description||'Logowanie nie powiodło się');return j}
const token=()=>genesisSession.access(sessionKeys);
const guestKey=id=>'arena2035.event.'+id;
function guestSession(){return eventId?localStorage.getItem(guestKey(eventId)):null}
async function api(action,data={},guest=false){const anonymous=action==='spectate'||guest&&action!=='redeem'||!saved();const r=await genesisSession.request(guest?'agc_arena_guest':'agc_arena_match',{action,data},sessionKeys,anonymous);const j=await r.json();if(!r.ok&&j.message==='Turniej zakończony. Dostęp do archiwum ma organizator.'&&(eventId||spectator)){
 stopped=true;snapshot=null;channel?.close();clearTimeout(retry);
 const main=el('main'),link=el('a','Wróć do lobby');link.href=location.pathname;
 main.append(el('h1','Turniej zakończony'),el('p',j.message),link);document.body.replaceChildren(main);
 throw Error(j.message)
 }if(!r.ok)throw Error(j.message==='query returned no rows'?'Nie znaleziono aktywnego turnieju lub zaproszenia.':j.message||'Błąd połączenia');return j}
let archiveTeam=null;
const call=(action,data={})=>{const session=guestSession();return api(action,{id:eventId,...(archiveTeam&&['stats','history'].includes(action)?{archiveTeam}:{}),...data,...(session?{session}:{})},!!session)};
function qr(parent,link){const d=el('details');d.dataset.invitation=link;d.append(el('summary','Zaproszenie i kod QR'));const a=el('a',link);a.href=link;a.style.overflowWrap='anywhere';d.append(a);d.ontoggle=()=>{if(!d.open||d.querySelector('canvas'))return;const q=qrcode(0,'M');q.addData(link);q.make();const c=el('canvas'),n=q.getModuleCount(),scale=4;c.width=c.height=(n+8)*scale;const ctx=c.getContext('2d');ctx.fillStyle='#fff';ctx.fillRect(0,0,c.width,c.height);ctx.fillStyle='#000';for(let y=0;y<n;y++)for(let x=0;x<n;x++)if(q.isDark(y,x))ctx.fillRect((x+4)*scale,(y+4)*scale,scale,scale);d.append(el('br'),c)};parent.append(d)}
function signin(){const p=sec($('home'),'Wejście do Areny');const email=field(p,'E-mail','email'),pass=field(p,'Hasło','password');p.append(btn('Zaloguj się',async()=>{const s=await auth('token?grant_type=password',{email:email.value,password:pass.value});localStorage.setItem(sessionKeys[0],JSON.stringify(s));location.reload()}));}
async function joinScreen(guest){
 const code=params.get('join'),inv=await api(guest?'preview':'invite',{code},guest);
 const p=sec($('home'),inv.title);p.append(el('p',inv.rules));const nick=field(p,'Pseudonim'),team=select(p,'Drużyna',[['','Automatyczny przydział'],...inv.teams.map(t=>[t.id,t.name+' · wolne miejsca '+t.free])]);
 if(inv.team){team.value=inv.team;team.disabled=true}
 p.append(btn('Dołącz do lobby',async()=>{const j=await api(guest?'enroll':'join',{code,team:team.value||null,nick:nick.value},guest);
 if(guest){localStorage.setItem(guestKey(j.id),j.session);localStorage.setItem('arena2035.invite.'+code,j.id)}
 location.assign(url('event',j.id))}));
}
async function home(){
 if(spectator){await refresh();setInterval(()=>run(refresh),5000);return}
 if(params.has('join')){const previous=localStorage.getItem('arena2035.invite.'+params.get('join'));
 if(previous&&localStorage.getItem(guestKey(previous))){location.replace(url('event',previous));return}
 if(saved()){await joinScreen(false);return}
 signin();try{await joinScreen(true)}catch{note('To zaproszenie wymaga logowania lub zapisy są zamknięte.')}return}
 if(!guestSession()&&!saved()){signin();for(const k of Object.keys(localStorage).filter(k=>k.startsWith('arena2035.event.'))){const a=el('a','Wróć do sesji gościnnej · '+k.slice(-6));a.href=url('event',k.slice('arena2035.event.'.length));$('home').append(a,el('br'))}return}
 if(!eventId)homeInfo=await api('home');
if(eventId){await refresh();const peerCount=snapshot.teams.length*snapshot.seats;const isCaptain=snapshot.members.find(x=>x.team===snapshot.team)?.id===snapshot.me;if(!guestSession()&&(peerCount<=40||snapshot.host||isCaptain))connect();setInterval(()=>run(async()=>{if(!stopped&&!document.hidden){if(snapshot?.team&&!archiveTeam)await call('heartbeat');await refresh()}}),5500+Math.random()*1500);return}
renderArenaHome(false)}
async function roomRpc(action,data={}){
 const response=await genesisSession.request('agc_arena_room_requests',{action,data},sessionKeys);const result=await response.json();if(!response.ok)throw Error(result.message||'Nie udało się obsłużyć zgłoszenia');return result;
}
function roomRequest(root){
 const form=sec(root,'Wniosek o zorganizowanie turnieju CTF'),email=field(form,'E-mail do odpowiedzi','email'),label=el('label','Proponowany termin, liczba graczy i potrzeby grupy'),message=el('textarea'),status=el('p');email.required=true;email.maxLength=254;message.maxLength=1500;label.append(message);status.setAttribute('role','status');
 form.append(label,btn('Wyślij prośbę do administratora',async()=>{if(!email.reportValidity())return;await roomRpc('request',{contact:email.value,message:message.value});form.replaceChildren(status);status.textContent='Prośba została zapisana. Administrator może odpowiedzieć na podany e-mail.'}),status);
}
async function integrityCenter(root){
 const box=sec(root,'Anti-AI & Integrity Center','printable');
 const response=await genesisSession.request('genesis_integrity_events',{p_limit:1000},sessionKeys);
 const rows=await response.json();if(!response.ok)throw Error(rows.message);
 const coverageResponse=await fetch('./genesis-integrity-coverage.json');
 if(coverageResponse.ok){
 const inventory=await coverageResponse.json();const details=el('details');details.append(el('summary','Pokrycie A01–A08 · katalog misji'));
 table(details,['Misja','Nazwa','Tryb','A01','A02','A03','A04','A05','A06','A07','A08'],inventory.map(m=>[m.id,m.name,m.mode,...m.layers]));
 box.append(details);
 }
 const search=field(box,'Filtr: turniej, operator, drużyna, misja, czas lub typ');
 const dimensions=[['mode','Tryb'],['tournament','Turniej'],['team','Drużyna'],['operator','Operator'],['mission','Misja'],['kind','Zdarzenie']];
 const filters=dimensions.map(([key,label])=>[key,select(box,label,[['','Wszystkie'],...Array.from(new Set(rows.map(r=>String(r[key]??'')).filter(Boolean))).sort().map(v=>[v,v])])]);
 const since=field(box,'Od dnia (UTC)','date'),until=field(box,'Do dnia (UTC)','date');
 const view=el('div');box.append(view);
 const header=['Czas UTC','Tryb','Turniej','Drużyna','Operator','Misja','Zdarzenie','Punkty'];
 let values=[];
 function paint(){
 const filtered=rows.filter(r=>filters.every(([key,input])=>!input.value||String(r[key])===input.value)&&(!since.value||r.at.slice(0,10)>=since.value)&&(!until.value||r.at.slice(0,10)<=until.value));
 values=filtered.map(r=>[r.at,r.mode,r.tournament||'',r.team||'',r.operator,r.mission,({adjust:'Rozliczenie wcześniejszej kary',copy:'Próba kopiowania',wrong:'Błędna odpowiedź',bad_flag:'Błędna flaga',hint:'Podpowiedź',score:'Punkty',credit:'Etap zaliczony'})[r.kind]||r.kind,r.points])
 .filter(row=>row.join(' ').toLowerCase().includes(search.value.trim().toLowerCase()));
 view.replaceChildren(el('p','Ostatnie wpisy (maks. 1000) · widoczne '+values.length+' · suma punktów '+values.reduce((sum,row)=>sum+Number(row[7]),0)));
 const previous=new Map(),signals=[];
 for(const r of [...filtered].reverse()){
   if(!['credit','score'].includes(r.kind))continue;
   const key=JSON.stringify([r.operator,r.tournament,r.team,r.mode,r.mission,r.kind]),time=Date.parse(r.at),last=previous.get(key);
   if(last!==undefined&&time>last&&time-last<2000)signals.push([r.operator,r.mission,((time-last)/1000).toFixed(2)+' s']);
   previous.set(key,time);
 }
 view.append(el('p','W wybranym zakresie: wpisy kopiowania '+filtered.filter(r=>r.kind==='copy').length+' · odstępy poniżej 2 s między zaliczeniami: '+signals.length+'. Krótki odstęp podlega interpretacji i nie skutkuje karą.'));
 if(signals.length){const d=el('details');d.append(el('summary','Odstępy między zaliczeniami'));table(d,['Operator','Misja','Odstęp'],signals);view.append(d)}
 const days=new Map();
 for(const row of values){const day=row[0].slice(0,10);days.set(day,(days.get(day)||0)+1)}
 const max=Math.max(1,...days.values());
 for(const [day,count] of Array.from(days).sort()){const label=el('label',day+' · '+count+' zdarzeń ');const bar=el('progress');bar.max=max;bar.value=count;label.append(bar);view.append(label)}
 table(view,header,values);
 }
 search.oninput=paint;for(const input of [...filters.map(f=>f[1]),since,until])input.onchange=paint;paint();
 box.append(btn('Eksport CSV',()=>csv([header,...values])),btn('Drukuj / PDF',()=>window.print()));
}
function roomInbox(root){
 const box=sec(root,'Prośby o utworzenie CTF'),list=el('div');let before=null;
 async function read(append){const rows=await roomRpc('list',append?{before}:{});if(!append)list.replaceChildren();if(!rows.length&&!append)list.append(el('p','Brak zgłoszeń.'));
 for(const row of rows){const item=el('article'),reply=el('a','Odpowiedz e-mailem');reply.href='mailto:'+encodeURIComponent(row.contact)+'?subject='+encodeURIComponent('Twoja prośba o turniej CTF');item.append(el('strong',row.contact),el('small',' · '+new Date(row.created_at).toLocaleString('pl-PL')),el('p',row.message),reply);list.append(item)}
 before=rows.at(-1)?.created_at;more.hidden=rows.length<50}
 const more=btn('Wczytaj starsze zgłoszenia',()=>read(true));more.hidden=true;box.append(btn('Odśwież zgłoszenia',()=>read(false)),list,more);run(()=>read(false));
}
function renderArenaHome(admin,tab='turnieje'){
 const root=$('home');root.replaceChildren();$('hero').className=admin?'command':'';
 if(homeInfo.organizer){
 const nav=el('nav');nav.className='row';nav.setAttribute('aria-label','Tryb konta');
 for(const [label,value] of [['Użytkownik',false],['Administrator',true]]){
 const button=btn(label,()=>renderArenaHome(value));button.setAttribute('aria-pressed',String(admin===value));button.disabled=admin===value;nav.append(button)}
 root.append(nav);
 }
 showArenaRole(admin);
 if(admin){const tabs=el('nav');tabs.className='row';tabs.setAttribute('aria-label','Panel administratora');root.append(tabs);
 for(const [key,label] of [['turnieje','Turnieje'],['wnioski','Wnioski'],['integrity','Integrity Center']]){const b=btn(label,()=>renderArenaHome(true,key));b.setAttribute('aria-pressed',String(tab===key));tabs.append(b)}
 if(tab==='integrity'){run(()=>integrityCenter(root));return}
 if(tab==='wnioski'){roomInbox(root);return}createForm()}
const p=sec($('home'),'Twoje turnieje');
 const current=homeInfo.events.filter(e=>e.state!=='ended'),past=homeInfo.events.filter(e=>e.state==='ended');
 const publicRooms=homeInfo.publicEvents.filter(e=>!current.some(m=>m.id===e.id));
 const labels={running:'W trakcie',paused:'Pauza',lobby:'Zapisy',ended:'Zakończony'};
 function eventLink(parent,e){const a=el('a',e.title+' · '+e.mode+' · '+(labels[e.state]||e.state));a.href=url('event',e.id);parent.append(a,el('br'))}
 function schedule(parent,e){if(!e.start_at)return;const start=el('small');start.dataset.lobbyStart=e.start_at;parent.append(start);updateStart(start)}
 for(const e of current){eventLink(p,e);if(e.state==='lobby')schedule(p,e)}
 if(!current.length&&!homeInfo.publicEvents.length){p.append(el('p','Brak dostępnych turniejów.'));if(!admin)roomRequest(p)}
 if(past.length&&admin){
 const archive=el('details');archive.append(el('summary','Archiwum turniejów ('+past.length+')'));past.forEach(e=>eventLink(archive,e));p.append(archive)
 }
for(const e of publicRooms){const a=el('a','Dołącz · '+e.title);a.href=url('join',e.join_code);p.append(a,el('br'));schedule(p,e)}}
function browseCatalog(root,catalog){
 const panel=sec(root,'Katalog misji · Jeopardy','mission-deck'),grid=el('div'),detail=el('div');
 grid.className='division-grid';panel.append(grid,detail);
 const aliases={'Analiza binarna':'Reverse Engineering','Incident Response':'Blue Team','OT Security':'Network Security','Data Privacy':'Miscellaneous'};
 for(const [name,description,icon,color] of divisions){
 const missions=catalog.filter(m=>(aliases[m.category]||m.category)===name);
 const card=btn('',()=>{detail.replaceChildren(el('h3',name));
 for(const m of missions)detail.append(el('p','OP'+String(m.id).padStart(3,'0')+' · '+m.title+' · trudność '+m.difficulty+'/10'));
 detail.append(el('p',missions.length?'Aby grać, wybierz turniej poniżej lub dołącz przez zaproszenie drużyny.':'Zadania w przygotowaniu.'));detail.scrollIntoView({block:'nearest'})});
 card.className='division-card';card.style.setProperty('--accent',color);
 card.append(el('span',icon),el('strong',name),el('span',description),el('small',missions.length?'Dostępne misje: '+missions.length:'W przygotowaniu'));grid.append(card)
 }
  const demo=sec(panel,'Przykład · dane demonstracyjne');
 demo.append(el('strong','CTF Arena Multiplayer · Nocna zmiana · Drużyna Orion'),el('p','Do końca 24 min 18 s · miejsce 2 · wynik 540 pkt'));
 table(demo,['Operator','Zdobyte','Kary','Netto'],[['Marta','+360','−20','340'],['Adam','+220','−20','200']]);
}
function createForm(){const p=sec($('home'),'Tournament Command Center');$('hero').className='command';const f=el('div');f.className='fields';p.append(f);const title=field(f,'Nazwa turnieju'),mode={value:'TEAM CTF'},teams=field(f,'Liczba drużyn (1–32)','number','2'),seats=field(f,'Osób w drużynie (1–5)','number','5'),start=field(f,'Najwcześniejszy start','datetime-local'),minutes=field(f,'Czas (min)','number','60'),description=field(f,'Opis'),rules=field(f,'Regulamin');const tie=select(f,'Remis po punktach',[['missions','Liczba misji, czas, numer drużyny'],['time','Czas ostatniego zaliczenia, numer drużyny']]),base=field(f,'Punkty za poziom trudności','number','100'),weights=[1,2,3].map(k=>field(f,'Waga etapu '+k,'number','1'));const namePanel=el('fieldset');namePanel.className='team-name-grid';namePanel.append(el('legend','Nazwy drużyn'));f.after(namePanel);
 const names=[];
 function syncNames(values){const count=Math.min(32,Math.max(0,Number(teams.value)||0));for(let i=0;i<count;i++){if(!names[i]){names[i]=field(namePanel,'Drużyna '+(i+1),'text','Drużyna '+(i+1));names[i].maxLength=40}if(values)names[i].value=values[i]||'Drużyna '+(i+1)}names.forEach((v,i)=>v.parentElement.hidden=i>=count)}
 teams.addEventListener('input',()=>syncNames());syncNames();
 const fields={};for(const [k,l,v] of [['assignmentLock','Respektuj wyłączne przydziały kapitana',false],['guests','Dopuść gości',false],['publicBoard','Publiczny ekran widza',false],['ranking','Pokaż ranking uczestnikom',true],['passport','Indywidualne paszporty',false],['hints','Podpowiedzi',true],['template','Zapisz jako szablon',false]])fields[k]=field(f,l,'checkbox',v);for(const [k,l] of [['first','Premia za pierwszą flagę'],['timeBonus','Maksymalna premia czasowa'],['hintPenalty','Kara za podpowiedź']])fields[k]=field(f,l,'number','0');
p.append(el('p','Każda drużyna ma wspólny limit trzech błędów na każdą misję. Błędne etapy i flagi liczą się razem. Trzeci błąd blokuje misję do końca turnieju; zdobyte punkty pozostają.'),el('h3','Misje dopuszczone do turnieju'));const choices=homeInfo.catalog.map(c=>[c.id,field(p,'OP'+c.id+' · '+c.title+' · '+c.category+' · '+c.difficulty+'/10','checkbox',true)]);
if(homeInfo.templates.length){const template=select(p,'Szablon',[['','Wybierz'],...homeInfo.templates.map((t,i)=>[i,t.title])]);template.onchange=()=>{if(template.value==='')return;const cfg=homeInfo.templates[template.value].settings;for(const [i,k] of [[title,'title'],[mode,'mode'],[teams,'teams'],[seats,'seats'],[minutes,'minutes'],[description,'description'],[rules,'rules']])i.value=cfg[k]??'';for(const [k,i] of Object.entries(fields))if(k!=='template'){if(i.type==='checkbox')i.checked=!!cfg[k];else i.value=cfg[k]}syncNames(cfg.teamNames||[]);tie.value=cfg.tie||'missions';base.value=cfg.base||100;weights.forEach((input,i)=>input.value=cfg.weights?.[i]||1);for(const [id,i] of choices)i.checked=cfg.missions.includes(id)}}
p.append(el('p','Punkty bazowe to trudność pomnożona przez wybraną stawkę. Wagi dzielą tę pulę między trzy etapy.'),btn('Utwórz turniej',async()=>{const config={tie:tie.value,base:+base.value,weights:weights.map(x=>+x.value),title:title.value,mode:'TEAM CTF',teams:+teams.value,teamNames:names.slice(0,+teams.value).map(x=>x.value.trim()),seats:+seats.value,start:start.value?new Date(start.value).toISOString():null,minutes:+minutes.value,description:description.value,rules:rules.value,missions:choices.filter(x=>x[1].checked).map(x=>x[0])};for(const [k,i] of Object.entries(fields))config[k]=i.type==='checkbox'?i.checked:+i.value;const j=await api('create',{config});location.assign(url('event',j.id))}))}
async function connect(){if(stopped||spectator||!eventId)return;let ref=1;const jwt=await token();if(!jwt)return;const ws=new WebSocket(API.replace('https:','wss:')+'/realtime/v1/websocket?apikey='+KEY+'&vsn=1.0.0');channel=ws;
 const send=(topic,event,payload)=>ws.send(JSON.stringify({topic,event,payload,ref:String(ref++)}));const topic='realtime:arena-'+eventId;
 ws.onopen=()=>{send(topic,'phx_join',{access_token:jwt,config:{broadcast:{self:false},presence:{key:''},postgres_changes:[{event:'UPDATE',schema:'public',table:'agc_arena_pulse',filter:'event=eq.'+eventId}]}});beat=setInterval(()=>{if(ws.readyState===1)send('phoenix','heartbeat',{})},25000)};
 let timer;ws.onmessage=({data})=>{try{const p=JSON.parse(data);if(p.event==='postgres_changes'&&!timer){timer=setTimeout(()=>{timer=null;run(refresh)},400)}if(p.event==='phx_error')ws.close()}catch{}};
 ws.onclose=()=>{clearInterval(beat);clearTimeout(timer);if(!stopped)retry=setTimeout(()=>run(async()=>{await refresh();await connect()}),4000)};
}
window.addEventListener('pagehide',()=>{stopped=true;clearTimeout(retry);channel?.close()});
let observedActivity=null,observedRank=null;
let soundEnabled=false,soundContext;
function announceTeam(){
 const event=snapshot.latestActivity,rank=snapshot.board?.find(t=>t.id===snapshot.team)?.pos;
 const changes=[];
 if(event && observedActivity!==null && event.id!==observedActivity){
 const row=historyRow(event);
 changes.push([row[1],row[2],row[5],row[4]+' pkt'].filter(Boolean).join(' · '));
 }
 if(rank && observedRank && rank!==observedRank)changes.push((rank<observedRank?'Awans':'Spadek')+' na miejsce '+rank);
 if(changes.length){
 note(changes.join(' · '));
 if(soundEnabled && soundContext){const oscillator=soundContext.createOscillator(),gain=soundContext.createGain();
 gain.gain.value=.035;oscillator.frequency.value=event?.points<0?300:640;oscillator.connect(gain);gain.connect(soundContext.destination);
 oscillator.start();oscillator.stop(soundContext.currentTime+.12);}
 }
 observedActivity=event?.id??0;observedRank=rank;
}
let chosen='Dashboard';
function drawTabs(){
 if(!snapshot.team)return;
 let nav=$('team-tabs');
 if(!nav){
 nav=el('nav');nav.id='team-tabs';nav.className='row';$('controls').before(nav);
 for(const label of ['Dashboard','Misje','Ranking na żywo','Wynik drużyny','Skład','Historia']){
 const button=btn(label,async()=>{chosen=label;drawTabs();
 if(label==='Historia')$('live').querySelector('[data-show-history]')?.click();
 if(label==='Misje')($('mission-catalog')||$('controls')).scrollIntoView({block:'start'});
 });button.dataset.name=label;nav.append(button)}
 }
 for(const button of nav.children)button.setAttribute('aria-pressed',String(chosen===button.dataset.name));
 for(const section of $('live').children){
 const tab={'Punktacja mojej drużyny':'Wynik drużyny','Ranking drużyn':'Ranking na żywo','Wyniki drużyn w czasie':'Ranking na żywo','Lobby drużyn':'Skład'}[section.querySelector('h2')?.textContent]||'Misje';
 section.hidden=chosen==='Dashboard'&&$('team-analytics')?.classList.contains('ops-center')||chosen!==tab && !(chosen==='Dashboard'&&section.querySelector('h2')?.textContent==='Wyniki drużyn w czasie');
 }
 document.body.dataset.dashboard=String(chosen==='Dashboard');$('controls').hidden=!['Dashboard','Skład'].includes(chosen);const adminPanel=$('organizer-overview');if(adminPanel)adminPanel.hidden=chosen!=='Dashboard';const analytics=$('team-analytics');if(analytics)analytics.hidden=chosen!=='Dashboard';
 const chat=$('dashboard-chat')?.querySelector('dialog');if(chat){if(chosen==='Dashboard'&&!chat.open){chat.show();chat.dataset.inline='true'}else if(chosen!=='Dashboard'&&chat.dataset.inline){chat.close();delete chat.dataset.inline}}
 const summary=$('dashboard-roster');if(summary)summary.hidden=chosen!=='Dashboard'&&chosen!=='Skład';const catalog=$('mission-catalog');if(catalog)catalog.hidden=!['Dashboard','Misje'].includes(chosen)||(chosen==='Misje'&&!!activeMission);
 $('play').hidden=chosen!=='Misje';
 const report=$('report');report.hidden=report.dataset.teamLog?chosen!=='Historia':chosen!=='Dashboard';
}
let chartSeries=[],chartFingerprint='',clockOffset=0,chartWindow=0;
const hiddenTeams=new Map();
function openChartPreview(source,board){
 if($('chart-preview'))return;
 const dialog=el('dialog');dialog.id='chart-preview';dialog.setAttribute('aria-label','Wyniki drużyn w czasie');
 const close=el('button','Zamknij ×');close.type='button';close.onclick=()=>dialog.close();
 dialog.append(close);document.body.append(dialog);
 performanceChart(dialog,board,true);
 dialog.querySelector('details').open=source.querySelector('details').open;
 const parent=source.parentElement;
 dialog.addEventListener('close',()=>{
  const expanded=dialog.querySelector('details').open;
  dialog.remove();
  for(const chart of document.querySelectorAll('.team-score-chart'))chart.dispatchEvent(new Event('chart-sync'));
  const current=parent.querySelector('.team-score-chart');
  if(current){current.querySelector('details').open=expanded;current.querySelector('.expand-chart')?.focus({preventScroll:true})}
 },{once:true});
 dialog.showModal();close.focus();
}
function performanceChart(parent,board,preview=false){
 const section=sec(parent,'Wyniki drużyn w czasie');
 section.className='team-score-chart';
 const options=el('div');options.className='row';section.append(options);
 if(!preview){
  const expand=el('button','Pełny ekran');expand.type='button';expand.className='expand-chart';expand.setAttribute('aria-haspopup','dialog');
  expand.onclick=()=>openChartPreview(section,board);options.append(expand);
  section.addEventListener('click',event=>{if(!event.target.closest('button,select,option,label,input,details'))openChartPreview(section,board)});
  $('chart-preview')?.querySelector('.team-score-chart')?.dispatchEvent(new Event('chart-sync'));
 }
 const hours=select(options,'Zakres',[['0','Cały turniej'],['15','15 minut'],['5','5 minut']]);
 hours.value=String(chartWindow);
 const legend=el('details');legend.dataset.legend='';legend.append(el('summary','Wybierz drużyny'));section.append(legend);
 const graph=el('div');graph.className='chart-canvas';section.append(graph);
 function draw(){
 graph.replaceChildren();
 const visible=board.filter(team=>hiddenTeams.get(team.id)??true);
 if(!visible.length){graph.append(el('p','Brak danych do wyświetlenia.'));return}
 const start=Date.parse(snapshot.start),now=Date.now()+clockOffset;
 const horizon=snapshot.state==='paused'?Date.parse(snapshot.paused):snapshot.state==='ended'?Math.min(now,Date.parse(snapshot.deadline)||now):now;
 const end=Math.max(start+1000,horizon,...chartSeries.map(x=>Date.parse(x.bucket)));
 const from=chartWindow?Math.max(start,end-chartWindow*60000):start;
 const times=[...new Set([from,end,...chartSeries.map(x=>Date.parse(x.bucket)).filter(t=>t>=from && t<=end)])].sort((a,b)=>a-b);
 const lines=visible.map(team=>{
 const deltas=new Map(chartSeries.filter(x=>x.team===team.id).map(x=>[Date.parse(x.bucket),Number(x.delta)]));
 let value=0;for(const [at,delta] of deltas)if(at<from)value+=delta;
 return times.map(at=>value+=deltas.get(at)||0);
 });
 let max=1,min=0;for(const line of lines)for(const score of line){max=Math.max(max,score);min=Math.min(min,score)}
 const svg=svgNode('svg',{viewBox:'0 0 680 215',class:'plot',role:'img','aria-label':'Wyniki netto drużyn w czasie'});
 const X=t=>52+(t-from)/Math.max(1,end-from)*610,Y=v=>180-(v-min)/(max-min)*154;
 function label(x,y,value){const n=svgNode('text',{x,y,fill:'#bad0da','font-size':12});n.textContent=value;svg.append(n)}
 for(const fraction of [0,.5,1]){const y=26+154*fraction;svg.append(svgNode('line',{x1:52,x2:662,y1:y,y2:y,stroke:'#293c51'}))}
 label(0,28,max+' pkt');label(0,180,min+' pkt');label(52,206,Math.floor((from-start)/60000)+' min');label(610,206,Math.floor((end-start)/60000)+' min');
 visible.forEach((team,i)=>{
 const color=palette(team.slot),points=times.map((t,j)=>[X(t),Y(lines[i][j])].join(',')).join(' ');
 svg.append(svgNode('polyline',{points,fill:'none',stroke:color,'stroke-width':1.25,'vector-effect':'non-scaling-stroke'}));
 times.forEach((t,j)=>{if(times.length*visible.length>900&&j!==times.length-1)return;const dot=svgNode('circle',{cx:X(t),cy:Y(lines[i][j]),r:1.25,fill:color});const title=svgNode('title',{});title.textContent=team.name+' · '+lines[i][j]+' pkt · '+new Date(t).toLocaleTimeString();dot.append(title);svg.append(dot)});
 });graph.append(svg);
 }
 hours.onchange=()=>{chartWindow=Number(hours.value);draw()};
 const checks=new Map();
 function sync(){
  const teams=snapshot.board||board;
  const ids=new Set(teams.map(team=>team.id));
  for(const [id,check] of checks)if(!ids.has(id)){check.parentElement.remove();checks.delete(id)}
  board=teams;hours.value=String(chartWindow);
  for(const team of teams){
   let check=checks.get(team.id);
   if(!check){check=field(legend,team.pos+'. '+team.name,'checkbox',true);checks.set(team.id,check);
    check.onchange=()=>{hiddenTeams.set(team.id,check.checked);draw()};
   }
   check.parentElement.firstChild.textContent=team.pos+'. '+team.name;
   check.checked=hiddenTeams.get(team.id)??true;
  }
  draw();
 }
 section.addEventListener('chart-sync',sync);
 sync();
}
async function refresh(){if(loading||stopped)return;loading=true;try{snapshot=spectator?await api('spectate',{code:spectator}):await call('state');
 const owner=snapshot.host;document.body.classList.toggle('event-board',!spectator);
 if(owner){
 const roleKey='arena.view.'+snapshot.id;
 let switcher=$('event-view');
 if(!switcher){switcher=el('nav');switcher.id='event-view';switcher.setAttribute('aria-label','Tryb konta');$('hero').append(switcher);
 for(const [label,value] of [['Użytkownik','user'],['Administrator','admin']]){const link=btn(label,()=>{sessionStorage.setItem(roleKey,value);location.reload()});link.dataset.view=value;switcher.append(link)}}
 const player=sessionStorage.getItem(roleKey)==='user';
 for(const b of switcher.querySelectorAll('button')){b.setAttribute('aria-pressed',String(b.dataset.view===(player?'user':'admin')));b.disabled=false}
 if(player&&snapshot.state==='ended'&&snapshot.canExport){
 const teams=snapshot.teams;let pick=$('archive-team');
 if(!pick){pick=select(switcher,'Podgląd drużyny',teams.map(t=>[t.id,t.name]));pick.id='archive-team';pick.value=teams.find(t=>t.id===sessionStorage.getItem(roleKey+'.team'))?.id||snapshot.team||teams[0].id;pick.onchange=()=>{sessionStorage.setItem(roleKey+'.team',pick.value);location.reload()}}
 archiveTeam=pick.value;snapshot=await call('state',{archiveTeam})
 }else if(player){const code=snapshot.join_code;snapshot={...snapshot,host:false,canExport:false,join_code:null,spectator:null,teams:snapshot.teams.map(t=>({...t,code:null}))};
 if(!snapshot.team){let info=$('join-as-player');if(!info){info=sec($('home'),'Udział w turnieju');info.id='join-as-player'}info.replaceChildren(el('p','Twoje konto nie należy do drużyny w tym turnieju.'));if(code&&snapshot.state==='lobby'&&!snapshot.closed){const link=el('a','Wybierz drużynę i dołącz');link.href=url('join',code);info.append(link)}}}
 }
 $('title').textContent=spectator?snapshot.title:[snapshot.team&&!snapshot.host?'CTF Ops Center · MULTI':'CTF Arena Multiplayer',snapshot.title,snapshot.teams?.find(t=>t.id===snapshot.team)?.name].filter(Boolean).join(' · ');if(snapshot.team){let hud=$('participant-hud');if(!hud){hud=el('div');hud.id='participant-hud';$('clock').after(hud)}const scores=snapshot.teamScores||[],sum=k=>scores.reduce((n,x)=>n+Number(x[k]),0),own=snapshot.board?.find(t=>t.id===snapshot.team);hud.textContent='Wynik '+sum('net')+' pkt · zdobyte +'+sum('plus')+' · kary '+sum('minus')+(own?' · miejsce '+own.pos+' · ukończone misje '+own.solved:'')}$('hero').className=snapshot.host?'command':'';if(snapshot.serverNow)clockOffset=Date.parse(snapshot.serverNow)-Date.now();
 if(snapshot.team && !snapshot.host && snapshot.board?.length){
 const key=JSON.stringify(snapshot.board.map(x=>[x.id,x.reached,x.points,x.stages]));
 if(key!==chartFingerprint){const stats=await call('stats');chartSeries=stats.series;chartFingerprint=key}
 }
 if(snapshot.team&&!snapshot.host&&snapshot.state!=='lobby'){
 const scope=snapshot.id+'/'+snapshot.team;if(scope!==opsScope){opsScope=scope;opsRead=0;opsLog=[]}
 if(Date.now()-opsRead>15000){opsRead=Date.now();try{opsLog=((await call('history',{})).events||[]).filter(x=>x.team===snapshot.team||x.kind==='notice')}catch{opsLog=[]}}
 }
 showArenaRole(snapshot.host,spectator);if(snapshot.host){const stats=await call('stats');chartSeries=stats.series||[];snapshot.completions=stats.completions||[];$('host-mission-results')?.dispatchEvent(new Event('arena-results'));drawOrganizerDashboard(snapshot,stats)}drawTeamProgress(snapshot);drawLive();if(snapshot.team){let roster=$('dashboard-roster');if(!roster){roster=el('section');roster.id='dashboard-roster';$('live').after(roster)}roster.replaceChildren(el('h2','Skład · '+snapshot.teams.find(t=>t.id===snapshot.team)?.name));table(roster,['Uczestnik','Zdobyte','Kary','Netto'],(snapshot.teamScores||[]).map(x=>[x.nick,'+'+x.plus,x.minus,x.net]))}teamChat(snapshot);if(!spectator){controls();drawTabs();drawMissionCatalog();drawTabs();if(snapshot.team)announceTeam();if(snapshot.team && snapshot.config.scoreVersion===2 && snapshot.config.missionMode!=='independent'){if(snapshot.activeMission && snapshot.state==='running' && activeMission!==snapshot.activeMission)await openMission(snapshot.activeMission);if(!snapshot.activeMission){activeMission=0;$('play').replaceChildren()}}}tick()}finally{loading=false}}
function updateStart(node){const at=Date.parse(node.dataset.lobbyStart),seconds=Math.max(0,Math.ceil((at-Date.now()-clockOffset)/1000));
 node.textContent='Planowany start · '+new Date(at).toLocaleString('pl-PL')+' · '+(seconds?'Za '+Math.floor(seconds/3600)+' godz. '+Math.floor(seconds/60)%60+' min '+seconds%60+' s':'Oczekiwanie na rozpoczęcie przez organizatora');node.style.display='block'}
function tick(){document.querySelectorAll('[data-lobby-start]').forEach(updateStart);for(const item of document.querySelectorAll('[data-started]')){const secs=Math.max(0,Math.floor(((Date.parse(item.dataset.finished)||Date.now()+clockOffset)-Date.parse(item.dataset.started))/1000));item.textContent=(item.dataset.operator?item.dataset.operator+' · ':'Czas zadania · ')+Math.floor(secs/60)+' min '+secs%60+' s'}const s=snapshot;if(!s)return;let t=s.state==='lobby'?Date.parse(s.start):Date.parse(s.deadline);let left=Number.isFinite(t)?Math.max(0,Math.ceil((t-(s.state==='paused'?Date.parse(s.paused):Date.now()+clockOffset))/1000)):0;$('clock').textContent=({lobby:'Lobby',running:'Do końca turnieju',paused:'Pauza · pozostało',ended:'Zakończony'})[s.state]+(s.state!=='ended'?' · '+Math.floor(left/60)+' min '+left%60+' s':'');const count=$('dashboard-countdown');if(count)count.textContent=s.state==='lobby'?'Lobby':s.state==='ended'?'Koniec':Math.floor(left/60)+':'+String(left%60).padStart(2,'0');if(s.id!=='demo20'&&s.state==='running'&&!left&&!loading)run(refresh)}
setInterval(tick,1000);
const palette=i=>'hsl('+((i*137.5)%360)+' 70% 64%)';
let chatUI=null;
function teamChat(s){
 if(!s.team||spectator){chatUI?.remove();chatUI=null;return}
 const key=[s.id,s.team,s.me].join('/');
 if(chatUI?.dataset.key!==key){
 chatUI?.remove();chatUI=el('div');chatUI.dataset.key=key;chatUI.className='no-print';
 const dialog=el('dialog'),title=el('h2','Czat drużyny'),feed=el('div'),input=el('textarea'),feedback=el('p');
 dialog.style.cssText='width:min(420px,90vw);border:1px solid #426277;border-radius:14px;background:#101f2d;color:white';
 feed.style.cssText='height:min(40dvh,350px);overflow:auto;overflow-wrap:anywhere;white-space:pre-wrap';
 input.maxLength=500;input.placeholder='Wiadomość do drużyny';input.setAttribute('aria-label',input.placeholder);input.style.width='100%';
 const launcher=btn('Czat drużyny',()=>{dialog.showModal();feed.scrollTop=feed.scrollHeight;chatUI.read();input.focus()});
 launcher.style.cssText='position:fixed;right:1rem;bottom:1rem;z-index:8';
 const send=btn('Wyślij',async()=>{const body=input.value.trim();if(!body)return;input.disabled=true;try{await call('chat',{text:body});input.value='';feedback.textContent='';await refresh()}catch(e){feedback.textContent=e.message}finally{input.disabled=false;input.focus()}});
 input.onkeydown=e=>{if(e.key==='Enter'&&!e.shiftKey&&!e.isComposing){e.preventDefault();send.click()}};
 const status=el('small');dialog.append(btn('Zamknij ×',()=>dialog.close()),title,status,feed,input,send,feedback);
 chatUI.id='dashboard-chat';chatUI.append(launcher,dialog);$('live').after(chatUI);
 let latest=0,read=null;
 chatUI.read=()=>{read=latest;launcher.textContent='Czat drużyny'};
 chatUI.update=state=>{
 status.textContent=state.teams.find(t=>t.id===state.team)?.name+' · '+state.members.filter(x=>x.team===state.team&&x.online).length+' online';
 const messages=state.chat||[],last=Number(messages.at(-1)?.id||0);
 if(last===latest && feed.childElementCount)return;
 const atBottom=feed.scrollHeight-feed.clientHeight-feed.scrollTop<30;
 latest=last;feed.replaceChildren();
 for(const x of messages){const row=el('p');row.append(el('strong',x.kind==='notice'?'Organizator':x.nick||'Uczestnik'),el('small',' · '+new Date(x.created).toLocaleTimeString('pl-PL',{hour:'2-digit',minute:'2-digit'})),el('br'),document.createTextNode(x.detail||''));feed.append(row)}
 if(!messages.length)feed.append(el('p','Brak wiadomości. Rozpocznij rozmowę.'));
 if(read===null||dialog.open)chatUI.read();else launcher.textContent='Czat drużyny ('+messages.filter(x=>x.id>read).length+')';
 if(atBottom)feed.scrollTop=feed.scrollHeight;
 };
 }
 chatUI.update(s);if(archiveTeam)chatUI.querySelectorAll('textarea,textarea+button').forEach(x=>x.disabled=true);
}
let opsFilter='Wszystkie',opsLog=[],opsRead=0,opsScope='';
const missionCategory=m=>({'Binary Exploitation':'Binary Exploitation (Pwn)',Pwn:'Binary Exploitation (Pwn)','Analiza binarna':'Reverse Engineering','Incident Response':'Blue Team','OT Security':'Network Security','Data Privacy':'Miscellaneous'}[m.category]||m.category);
function opsArt(category){
 const files={'Web Security':'web',Cryptography:'crypto','Digital Forensics':'forensics','Binary Exploitation (Pwn)':'pwn','Binary Exploitation':'pwn','Reverse Engineering':'reverse'};
 const img=el('img');img.className='ops-art';img.src='./assets/ctf-ops/'+(files[category]||'misc')+'.webp';img.alt='';return img;
}
function rankingOverlay(board,open){
 let dialog=$('ranking-overlay');
 if(!dialog&&!open)return;
 if(!dialog){
  dialog=el('dialog');dialog.id='ranking-overlay';dialog.setAttribute('aria-labelledby','ranking-title');
  const header=el('header'),title=el('h2','Ranking zespołów');title.id='ranking-title';
  const close=btn('Zamknij ×',()=>dialog.close());header.append(title,close);dialog.append(header);document.body.append(dialog);
  dialog.addEventListener('close',()=>document.querySelector('.expand-ranking')?.focus());
 }
 if(!open&&!dialog.open)return;
 const tableCopy=board.querySelector('.scroll').cloneNode(true);
 const previous=dialog.querySelector('.scroll'),offset=previous?.scrollTop||0;
 if(previous)previous.replaceWith(tableCopy);else dialog.append(tableCopy);
 tableCopy.scrollTop=offset;
 if(!dialog.open)dialog.showModal();
}
function drawOps(s,root){
 const rows=s.missionStatus||[],ids=s.missions||[],total=ids.length;
 const done=rows.filter(x=>x.completed).length;
 const active=rows.filter(x=>!x.completed&&(x.started||x.stages||x.operators?.length)).length;
 const pct=n=>Math.min(100,Math.round(100*n/Math.max(1,total)));
 root.className='ops-center';root.replaceChildren();
 const status=sec(root,'Status misji');const value=el('strong',pct(done)+'%');value.className='ops-value';
 const bar=el('progress');bar.max=100;bar.value=pct(done);bar.setAttribute('aria-label','Postęp drużyny');
 status.append(value,bar,el('p',done+' / '+total+' misji ukończonych'));
 status.className='ops-status';const metrics=el('div');metrics.className='ops-counts';
 const remaining=ids.filter(id=>!rows.some(r=>r.mission===id&&r.completed));
 const unlocked=new Set(s.config?.missionMode==='independent'?(s.unlocked||ids):ids);
 const discovered=remaining.filter(id=>unlocked.has(id)).length;
 for(const [label,n] of [['Ukończone',done],['W trakcie',active],['Pozostałe odkryte',discovered],['Nieodkryte',remaining.length-discovered]]){const cell=el('div');cell.append(el('small',label),el('b',n));metrics.append(cell)}status.append(metrics);if(s.config?.missionMode==='independent')status.append(el('small','W trakcie wlicza się do odkrytych. Kolejna pula w kategorii po ukończeniu 7 z 10 misji.'));
 const board=sec(root,'Ranking zespołów');board.className='ops-ranking';
 table(board,['#','Zespół','Punkty','Misje','Postęp'],(s.board||[]).map(t=>[t.pos,t.name+(t.id===s.team?' · Ty':''),t.points,t.solved,pct(t.solved)+'%']));
 board.querySelectorAll('tbody tr').forEach((row,i)=>{const team=s.board[i];const meter=el('progress');meter.value=pct(team.solved);meter.max=100;meter.setAttribute('aria-label','Postęp '+team.name);row.lastElementChild.append(meter)});
 const expand=btn('Pełny ekran',()=>rankingOverlay(board,true));expand.className='expand-ranking';expand.setAttribute('aria-haspopup','dialog');board.querySelector('h2').append(expand);
 board.addEventListener('click',event=>{if(!expand.contains(event.target))rankingOverlay(board,true)});
 rankingOverlay(board,false);
 const feed=sec(root,'Wydarzenia na żywo');feed.className='ops-events';const filters=el('div');filters.className='ops-filters';feed.append(filters);
 const list=el('div');feed.append(list);
 function events(){list.replaceChildren();for(const b of filters.children)b.setAttribute('aria-pressed',String(b.textContent===opsFilter));
 const filtered=opsLog.filter(x=>opsFilter==='Wszystkie'||(opsFilter==='Flagi'?(x.kind==='score'&&x.stage===3||x.kind==='wrong'&&!x.stage):opsFilter==='System'?x.kind==='notice':!!x.mission));
 for(const x of filtered.slice(0,6)){const row=historyRow(x);list.append(el('p',[row[0],row[1],row[2],row[5],row[4]==='—'?'':row[4]+' pkt'].filter(Boolean).join(' · ')))}
 if(!filtered.length)list.append(el('p','Brak wpisów w tym widoku.'))}
 for(const name of ['Wszystkie','Flagi','Zadania','System'])filters.append(btn(name,()=>{opsFilter=name;events()}));events();
 const overview=sec(root,'Zadania drużyny');const ring=el('strong',String(total));ring.className='ops-ring';ring.style.background='radial-gradient(circle,#0b1727 52%,transparent 54%),conic-gradient(#31dfa5 0 '+pct(done)+'%,#31abff 0 '+pct(done+active)+'%,#334158 0)';overview.className='ops-overview';const legend=el('div');for(const [label,n] of [['Rozwiązane',done],['W trakcie',active],['Nierozpoczęte',Math.max(0,total-done-active)]]){const line=el('p');line.append(el('span',label),el('b',n+' ('+pct(n)+'%)'));legend.append(line)}overview.append(ring,legend);
 const connection=sec(root,'Stan turnieju');connection.className='ops-state';connection.append(el('p','Synchronizacja · '+new Date().toLocaleTimeString('pl-PL')),el('p','Drużyny · '+s.teams.length),el('p','Uczestnicy online · '+(s.members||[]).filter(x=>x.online).length));
 const players=sec(root,'Punkty zawodników');players.className='ops-players';
 table(players,['Zawodnik','Zdobyte','Kary','Netto'],(s.teamScores||[]).map(row=>[row.nick,'+'+row.plus,row.minus,row.net]));
 if(s.config?.missionMode!=='independent'){
  const cats=sec(root,'Kategorie zadań');cats.className='ops-categories';
  cats.append(categoryGrid((s.catalog||[]).filter(m=>ids.includes(m.id)),rows,false,false));
 }
 performanceChart(root,s.board||[]);root.lastElementChild.classList.add('ops-chart');

}
function drawTeamProgress(s){
 let root=$('team-analytics');
 if(!s.team){root?.remove();return}
 if(!root){root=el('section');root.id='team-analytics';$('hero').after(root)}
 if(!s.host&&s.state!=='lobby'){drawOps(s,root);return}
 const rows=s.missionStatus||[],total=s.missions.length;
 const completed=rows.filter(x=>x.completed).length;
 const started=rows.filter(x=>!x.completed&&(x.started||x.stages||x.operators?.length)).length;
 const points=(s.teamScores||[]).reduce((sum,x)=>sum+Number(x.net),0);
 const key=JSON.stringify([total,rows.map(x=>[x.mission,x.completed,x.stages]),started,points,s.board?.find(t=>t.id===s.team)?.pos]);
 if(key===root.dataset.key)return;root.dataset.key=key;
 root.replaceChildren(el('h2','Drużyna · '+(s.teams.find(t=>t.id===s.team)?.name||'')));
 const metrics=el('div');metrics.className='mission-metrics';
 for(const [label,value] of [['Wynik',points+' pkt'],['Miejsce',s.board?.find(t=>t.id===s.team)?.pos||'—'],['Pozostało','—'],['Misje',completed+' / '+total]]){const card=el('div');card.append(el('small',label),el('strong',value));if(label==='Pozostało')card.lastChild.id='dashboard-countdown';metrics.append(card)}
 root.append(metrics);
 function meter(parent,label,n,d){const box=el('label');box.append(el('span',label+' · '+n+' / '+d+' · '+Math.round(100*n/Math.max(1,d))+'%'));const bar=el('progress');bar.max=Math.max(1,d);bar.value=n;box.append(bar);parent.append(box)}
 meter(root,'Postęp misji turnieju',completed,total);
 const groups=el('div');groups.className='analytics-groups';
 for(const category of new Set(s.catalog.filter(m=>s.missions.includes(m.id)).map(m=>m.category))){
 const ids=s.catalog.filter(m=>m.category===category&&s.missions.includes(m.id)).map(m=>m.id);
 meter(groups,category,rows.filter(x=>ids.includes(x.mission)&&x.completed).length,ids.length)}
 root.append(groups);
}
function drawLive(){const s=snapshot,root=$('live');const legendOpen=!!root.querySelector('details[data-legend][open]');const openCodes=new Set([...root.querySelectorAll('details[open][data-invitation]')].map(d=>d.dataset.invitation));root.replaceChildren();const board=s.board||[],people=s.members||[];if(s.members){const p=sec(root,'Lobby drużyn');const readyTeams=s.teams.filter(t=>people.some(x=>x.team===t.id)&&people.filter(x=>x.team===t.id).every(x=>x.ready));p.append(el('p',people.length+' uczestników · '+readyTeams.length+' gotowych drużyn'));const grid=el('div');grid.className='grid';for(const t of s.teams){const box=el('article');box.className='tile';box.style.setProperty('--t',palette(t.slot));const roster=people.filter(x=>x.team===t.id);box.append(el('strong',['◆','▲','⬢','●'][t.slot%4]+' '+t.name),el('p',roster.length+'/'+s.seats+' · wolne miejsca '+(s.seats-roster.length)));roster.forEach((x,i)=>box.append(el('p',(i===0?'Kapitan · ':'')+x.nick+' · '+x.role+' · '+(x.ready?'gotowy':'oczekuje')+' · '+(x.online?'online':'offline'))));if(t.code){const link=url('join',t.code);qr(box,link);if(openCodes.has(link))box.querySelector('details').open=true}grid.append(box)}p.append(grid)}
 if(s.team && s.teamScores){
 const panel=sec(root,'Punktacja mojej drużyny','printable');
 const rows=s.teamScores;
 const own=board.find(t=>t.id===s.team);
 const total=key=>rows.reduce((sum,row)=>sum+Number(row[key]),0);
 panel.append(el('strong','Wynik '+total('net')+' pkt · zdobyte +'+total('plus')+' · stracone '+total('minus')));
 const cards=el('div');cards.className='grid';
 for(const [name,value] of [['WYNIK NETTO',total('net')],['MIEJSCE',own?'#'+own.pos:'—'],['ZDOBYTE','+'+total('plus')],['KARY',total('minus')],['UKOŃCZONE MISJE',own?.solved??'—']]){
 const card=el('article');card.className='tile';card.append(el('small',name),el('p',value));cards.append(card);
 }
 const operators=s.operatorStats||[];
 const percent=(a,b)=>b?Math.round(100*a/b)+'%':'—';
 const good=operators.reduce((n,x)=>n+x.correct+x.flags,0),bad=operators.reduce((n,x)=>n+x.bad_answers+x.bad_flags,0);
 const accuracy=el('article');accuracy.className='tile';accuracy.append(el('small','SKUTECZNOŚĆ'),el('p',percent(good,good+bad)));cards.append(accuracy);
 panel.append(cards);
 const scale=Math.max(1,...rows.map(x=>Math.max(x.plus,-x.minus)));
 for(const row of rows){const member=el('div');member.append(el('b',row.nick+' · '+row.net+' pkt'));
 for(const [value,color] of [[row.plus,'#60df9a'],[-row.minus,'#f48481']]){
 const bar=el('div');bar.className='score-bar';bar.style.width=(100*value/scale)+'%';bar.style.background=color;member.append(bar);
 }panel.append(member)}
 table(panel,['Uczestnik','Zdobyte','Stracone','Saldo'],rows.map(row=>[row.nick,'+'+row.plus,row.minus,row.net]));
 const details=el('details');details.append(el('summary','Szczegóły uczestników'));
 table(details,['Operator','Etapy','Błędne etapy','Flagi','Błędne flagi','Podpowiedzi','Skuteczność','Udział w zdobytych','Udział w karach'],operators.map(x=>{
 const row=rows.find(r=>r.actor===x.actor)||{};
 return [row.nick,x.correct,x.bad_answers,x.flags,x.bad_flags,x.hints,percent(x.correct+x.flags,x.correct+x.flags+x.bad_answers+x.bad_flags),percent(row.plus,total('plus')),percent(row.minus,total('minus'))];
 }));panel.append(details);
 panel.append(btn('Historia punktów drużyny',async()=>{
 const report=$('report');report.dataset.teamLog='1';report.hidden=false;chosen='Historia';drawTabs();report.replaceChildren();
 const log=sec(report,'Historia punktów drużyny');
 const filter=select(log,'Rodzaj wpisu',[['','Wszystkie'],['plus','Dodatnie'],['minus','Ujemne'],['wrong','Błędne odpowiedzi'],['score','Poprawne odpowiedzi'],['flag','Flagi']]);
 const search=field(log,'Szukaj gracza, misji lub opisu');
 const stage=field(log,'Etap','number'),since=field(log,'Od','datetime-local'),until=field(log,'Do','datetime-local');
 const list=el('div');log.append(list);let before;const records=[];
 function draw(){
 const query=search.value.trim().toLocaleLowerCase('pl');
 const rows=records.filter(x=>{
 const delta=scoringKinds.has(x.kind)?x.points:0;
 const types={plus:delta>0,minus:delta<0,wrong:x.kind==='wrong',score:x.kind==='score'||x.kind==='credit',flag:x.kind==='score'&&x.stage===3||x.kind==='wrong'&&!x.stage};
 if(filter.value && !types[filter.value])return false;
 if(stage.value && Number(stage.value)!==x.stage)return false;
 const date=Date.parse(x.created);
 return !(since.value && date<Date.parse(since.value) || until.value && date>Date.parse(until.value));
 }).map(historyRow).filter(row=>row.join(' ').toLocaleLowerCase('pl').includes(query));
 list.replaceChildren();
 if(rows.length)table(list,historyHead,rows);
 else list.append(el('p','Brak pasujących wpisów na pobranych stronach.'));
 }
 for(const input of [filter,search,stage,since,until])input.oninput=draw;
 const more=btn('Pokaż wcześniejsze wpisy',loadPage);
 async function loadPage(){
 const page=(await call('history',before?{before}:{})).events;
 records.push(...page.filter(x=>x.team===s.team||x.kind==='notice'));draw();
 before=page.at(-1)?.id;if(page.length===250)log.append(more);else more.remove();
 }
 await loadPage();log.scrollIntoView();
 }));panel.lastElementChild.dataset.showHistory='1';
 }
 if((s.host||s.team) && board.length){performanceChart(root,board);root.prepend(root.lastElementChild);root.querySelector('details[data-legend]').open=legendOpen;}
 if(board.length){const p=sec(root,'Ranking drużyn','printable');const ceiling=Math.max(1,...board.map(t=>Math.abs(t.points)));for(const t of board){const delta=oldRanks[t.id]?oldRanks[t.id]-t.pos:0,line=el('div');line.className='tile'+(delta?' changed':'');const move=el('b',delta?(delta>0?'▲ ':'▼ ')+Math.abs(delta):'');move.className=delta>0?'up':'down';line.append(el('strong',t.pos+'. '+t.name+' · '+t.points+' pkt '),move,el('p',t.solved+' misji · '+t.stages+' etapów · '+Math.round(100*t.stages/(3*s.missions.length))+'%'+(t.last_score?' · '+new Date(t.last_score).toLocaleTimeString():'')));const meter=el('progress');meter.value=t.stages;meter.max=3*s.missions.length;meter.setAttribute('aria-label','Postęp misji');const bar=el('div');bar.className='score-bar';bar.style.width=(Math.abs(t.points)/ceiling*100)+'%';bar.style.background=t.points<0?'#ed927e':palette(t.slot);if(s.team===t.id)line.style.border='2px solid #55d4c6';if(t.plus!=null)line.append(el('p','Zdobyte +'+t.plus+' · stracone '+t.minus+' · do lidera '+(board[0].points-t.points)+' pkt'));line.append(bar,meter);p.append(line);oldRanks[t.id]=t.pos}}
 const feed=s.team?[]:(s.chat||s.history||[]);if(feed.length){const p=sec(root,spectator?'Wydarzenia turnieju':'Komunikaty i czat drużyny');for(const x of feed.slice(-20))p.append(el('p',new Date(x.created).toLocaleTimeString()+' · '+(x.nick||'')+' '+(x.detail||x.notice||x.kind+' '+(x.points||0)+' pkt')))}
 if(spectator){const p=sec(root,'Ekran publiczny');p.append(btn('Pełny ekran',()=>document.documentElement.requestFullscreen()));if(s.series?.length)plot(p,s.series,s.board,false)}
}
async function act(name,data={}){const r=await call(name,{request:crypto.randomUUID(),...data});await refresh();return r}
function showArenaRole(admin,watch=false){
 let badge=$('arena-role');if(!badge){badge=el('span');badge.id='arena-role';$('title').before(badge)}
 badge.dataset.admin=String(!!admin);badge.textContent=watch?'Widz':admin?'Administrator':'Użytkownik';
}
let organizerFingerprint='';
function drawOrganizerDashboard(s,stats){
 let root=$('organizer-overview');
 if(!root){root=el('section');root.id='organizer-overview';$('hero').after(root)}
 const fingerprint=JSON.stringify([s.teams,s.members,s.board,stats.ledgerRows]);
 if(fingerprint===organizerFingerprint)return;organizerFingerprint=fingerprint;
 const online=s.members.filter(m=>m.online&&!m.blocked).length;
 root.replaceChildren(el('h2','Przegląd turnieju'),el('p',s.teams.length+' drużyn · '+s.members.length+' uczestników · online '+online));
 const grid=el('div');grid.className='organizer-grid';root.append(grid);
 for(const team of s.teams){
 const card=el('article'),result=s.board?.find(t=>t.id===team.id),members=s.members.filter(m=>m.team===team.id);
 card.append(el('h3',team.name),el('strong',(result?.points??0)+' pkt'),el('p','Miejsce '+(result?.pos??'—')+' · ukończone misje '+(result?.solved??0)));grid.append(card);
 if(!members.length)card.append(el('p','Brak uczestników'));
 for(const m of members){const score=stats.ledgerRows?.find(x=>x.team===team.id&&x.actor===m.id),row=el('div');row.className='organizer-player';
 row.append(el('b',m.nick),el('small',(m.blocked?'Zablokowany':m.online?'Online':'Offline')+' · '+(m.role||'Uczestnik')),el('span','+'+(score?.plus??0)+' / '+(score?.minus??0)+' · netto '+(score?.net??0)),btn(m.blocked?'Odblokuj':'Zablokuj',()=>act(m.blocked?'unblock':'block',{member:m.id})));card.append(row)}
 }
}
function controls(){const s=snapshot;const roster=s.members.filter(x=>x.team===s.team);const key=[s.state,s.activeMission,s.host,s.team,s.join_code,s.closed,roster.map(x=>x.id).join(','),s.members.map(x=>x.id).join(','),s.assignments.map(x=>x.mission+':'+x.member).join(',')].join('|');if(key===lastHost)return;lastHost=key;const root=$('controls');root.replaceChildren();
 if(s.host){const p=sec(root,'Tournament Command Center');const catalog=el('details');catalog.append(el('summary','Katalog misji turnieju'));p.append(catalog);const pick=select(catalog,'Wybierz misję',[['','Wybierz zadanie'],...s.catalog.filter(m=>s.missions.includes(m.id)).map(m=>[m.id,m.title])]);const list=el('div');catalog.append(list);
 function showFinishers(){list.replaceChildren();if(!pick.value)return;const rows=(snapshot.completions||[]).filter(x=>x.mission===Number(pick.value));if(rows.length)table(list,['Drużyna','Ukończył(a)','Czas zaliczenia'],rows.map(x=>[snapshot.teams.find(t=>t.id===x.team)?.name||'—',x.nick,new Date(x.at).toLocaleString('pl-PL')]));else list.append(el('p','Żadna drużyna jeszcze nie ukończyła tej misji.'))}
 pick.onchange=showFinishers;catalog.addEventListener('arena-results',showFinishers);catalog.id='host-mission-results';p.append(el('p',s.config.description||''));if(s.state==='lobby'&&!s.closed)qr(p,url('join',s.join_code));if(s.spectator){const a=el('a','Otwórz ekran publiczny');a.href=url('watch',s.spectator);p.append(a)}
 const controls=el('div');controls.className='row tournament-actions';p.querySelector('h2').after(controls);const choices=s.state==='lobby'?[['start','Rozpocznij'],['close','Zamknij zapisy'],['rotate','Odnów zaproszenia'],['revoke','Unieważnij zaproszenia']]:s.state==='running'?[['pause','Pauza']]:s.state==='paused'?[['resume','Wznów']]:[];
 for(const [op,label] of choices)controls.append(btn(label,()=>act(op)));if(s.state!=='ended'){const finish=el('details');finish.append(el('summary','Zakończ turniej'),el('p','Spowoduje to zamknięcie rozgrywki dla wszystkich drużyn.'),btn('Potwierdź zakończenie',async()=>{await act('end');note('Turniej zakończony.')}));controls.append(finish)}
 const details=el('details');details.append(el('summary','Zarządzanie turniejem i korekty'));p.append(details);const message=field(details,'Komunikat lub uzasadnienie korekty');const broadcast=field(p,'Czat administratora · wiadomość do wszystkich drużyn');broadcast.maxLength=600;
 p.append(btn('Wyślij do wszystkich',async()=>{await act('notice',{text:broadcast.value});broadcast.value='';note('Komunikat wysłany do wszystkich drużyn.')}));
 const team=select(details,'Drużyna',s.teams.map(t=>[t.id,t.name])),pts=field(details,'Korekta punktów','number','0');details.append(btn('Zapisz korektę',()=>act('adjust',{team:team.value,points:+pts.value,text:message.value})));
 if(s.state==='lobby'){const member=select(details,'Uczestnik',s.members.map(x=>[x.id,x.nick]));details.append(btn('Przenieś do drużyny',()=>act('move',{team:team.value,member:member.value})));const title=field(details,'Nazwa','text',s.title),rules=field(details,'Regulamin','text',s.config.rules||'');details.append(btn('Zapisz nazwę i regulamin',()=>act('edit',{title:title.value,rules:rules.value})))}
 if(['running','paused'].includes(s.state)){const time=field(details,'Przedłuż o minuty','number',5);details.append(btn('Przedłuż',()=>act('extend',{minutes:+time.value})))}}
 if(s.team&&!archiveTeam){const p=sec(root,'Stanowisko uczestnika');
 if(guestSession()){const d=el('details');d.append(el('summary','Powiąż raport ze zweryfikowanym kontem'));const mail=field(d,'Adres konta','email'),password=field(d,'Hasło konta','password');d.append(btn('Przypisz moje zaliczenia',async()=>{const session=await auth('token?grant_type=password',{email:mail.value,password:password.value});localStorage.setItem(sessionKeys[0],JSON.stringify(session));await api('redeem',{id:eventId,session:guestSession()},true);localStorage.removeItem(guestKey(eventId));location.reload()}));p.append(d)}
 const mine=s.mine||[];p.append(el('p','Twoje zaliczenia indywidualne: '+mine.reduce((v,x)=>v+x.points,0)+' pkt · zweryfikowane etapy '+mine.filter(x=>x.kind==='credit').length));if(s.state==='lobby'){p.append(btn('Gotowość · przełącz',()=>act('ready',{ready:!snapshot.members.find(x=>x.id===s.me)?.ready})),btn('Opuść turniej',async()=>{await call('leave');localStorage.removeItem(guestKey(eventId));location.assign(location.pathname)}))}
 
 const missions=s.catalog.filter(x=>s.missions.includes(x.id)),mission=select(p,'Misja',missions.map(m=>[m.id,'OP'+m.id+' · '+m.title+' · '+m.difficulty+'/10']));
 if(roster[0]?.id===s.me){const d=el('details');d.append(el('summary','Kapitan · skład i zadania'));p.append(d);const member=select(d,'Operator',roster.map(x=>[x.id,x.nick])),role=field(d,'Opis roli (do 40 znaków)'),name=field(d,'Nazwa drużyny');role.maxLength=40;d.append(btn('Zapisz nazwę',()=>act('teamname',{text:name.value})),btn('Przydziel rolę',()=>act('role',{member:member.value,text:role.value})),btn('Przydziel misję',()=>act('assign',{member:member.value,mission:+mission.value})))}
 for(const a of s.assignments||[])p.append(el('p','OP'+a.mission+' → '+(roster.find(x=>x.id===a.member)?.nick||'operator')));
 if(s.config.missionMode==='independent'){
 const sound=field(p,'Dźwięk zmian punktacji','checkbox',soundEnabled);sound.onchange=()=>{soundEnabled=sound.checked;if(soundEnabled){soundContext??=new AudioContext();soundContext.resume()}};
 }else if(s.state==='running' && s.config.scoreVersion===2){
 const sound=field(p,'Dźwięk zmian punktacji','checkbox',soundEnabled);sound.onchange=()=>{soundEnabled=sound.checked;if(soundEnabled){soundContext??=new AudioContext();soundContext.resume()}};
 const grid=el('div');grid.className='grid';
 for(const item of missions){
 const card=el('article');card.className='tile';
 card.append(el('strong','OP'+item.id+' · '+item.title),el('p',item.category+' · '+item.difficulty+'/10'));
 if(!s.activeMission && roster[0]?.id===s.me)card.append(btn('Rozpocznij misję',()=>act('launch',{mission:item.id})));
 if(s.activeMission===item.id)card.append(el('b','W trakcie'));
 grid.append(card);
 }
 p.append(grid);
 }else if(s.state==='running')p.append(btn('Otwórz stanowisko misji',()=>openMission(+mission.value)));else $('play').replaceChildren();}
 if(s.host&&s.canExport)root.append(btn('Analiza, raporty i eksport',reports));}
const divisions=[
 ['Binary Exploitation (Pwn)','Pamięć i programy binarne','◇','#ff956c'],
 ['Cloud & Container Security','Chmura, kontenery i uprawnienia','☁','#88cbff'],
 ['Malware Analysis','Analiza zachowania próbek','◉','#eb8fab'],
 ['Miscellaneous','Zadania interdyscyplinarne','✣','#f2ca78'],
 ['Cryptography','Szyfry, kodowanie i analiza wiadomości','⌘','#5ce5eb'],
 ['Web Security','Bezpieczeństwo aplikacji webowych','◈','#f9b86c'],
 ['Digital Forensics','Analiza dowodów cyfrowych','▤','#b4a1ff'],
 ['Blue Team','Monitoring i reagowanie na incydenty','⬡','#5de4a9'],
 ['Network Security','Analiza ruchu i topologii','⌬','#72b7ff'],
 ['Reverse Engineering','Analiza programów i formatów','▧','#ff8aa4'],
 ['OSINT','Analiza jawnych źródeł informacji','◎','#f2d879'],
 ['Steganography','Ukryte informacje i nośniki','▨','#b7e67b'],
 ['AI Security','Bezpieczeństwo modeli i danych','✧','#ed9cff'],
 ['Linux Security','Systemy, uprawnienia i konfiguracja','>_','#6fe4d3']
];
function arenaCover(id){const img=document.createElement('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src=id<=25?'./assets/cyber-war/first-signal/op-'+String(id).padStart(3,'0')+'.webp':'./assets/arena2035/command.png';img.onerror=()=>{img.onerror=null;img.src='./assets/arena2035/command.png'};return img}
let division='',catalogFingerprint='',listMode=false,missionFilter='all',missionQuery='';
function categoryGrid(missions,rows,selectable,inCatalog){
 const grid=el('div');grid.className='ctf-category-grid';
 const completed=new Set(rows.filter(row=>row.completed).map(row=>row.mission));
 for(const [name,description,icon,color] of divisions){
  const items=missions.filter(m=>missionCategory(m).toLowerCase()===name.toLowerCase());
  const card=el(selectable?'button':'div');card.dataset.category=name;
  if(inCatalog)card.className='division-card';
  const mark=el('b',icon);mark.style.color=color;mark.setAttribute('aria-hidden','true');
  card.append(mark,el('strong',name),el('small',description),el('small','Ukończone '+items.filter(m=>completed.has(m.id)).length+' / '+items.length));
  if(selectable){
   card.type='button';card.setAttribute('aria-pressed',String(division===name));
   card.onclick=()=>chooseDivision(name);
  }
  grid.append(card);
 }
 return grid;
}
function chooseDivision(name){
 division=name;
 if(snapshot.id!=='demo20'){chosen='Misje';drawTabs()}
 drawMissionCatalog();
 $('mission-catalog')?.querySelector('.catalog-browser')?.scrollIntoView({block:'start'});
}
function drawMissionCatalog(){
 const s=snapshot;
 if(!s?.team||s.config.missionMode!=='independent')return;
 let root=$('mission-catalog');
 if(!root){root=el('div');root.id='mission-catalog';$('controls').before(root)}
 const key=JSON.stringify([s.state,s.missionStatus,s.catalog,s.missions,s.assignments,s.teamScores,s.board?.find(t=>t.id===s.team),division,activeMission,listMode,missionFilter,s.unlocked]);
 if(key===catalogFingerprint)return;catalogFingerprint=key;
 const typing=root.contains(document.activeElement)&&document.activeElement.type==='search';
 const caret=typing?document.activeElement.selectionStart:0;root.replaceChildren();
 if(s.state==='lobby'){const waiting=sec(root,'Oczekiwanie na start');const timer=el('p');timer.dataset.lobbyStart=s.start;waiting.append(timer,el('p','Misje pojawią się po rozpoczęciu turnieju przez organizatora.'));updateStart(timer);return}
 const p=sec(root,'Katalog misji · Jeopardy','mission-deck');
 if(!$('catalog-shortcut')){
  const link=el('a','Katalog misji i filtry');link.id='catalog-shortcut';link.href='#katalog';
  link.onclick=()=>{if(s.id!=='demo20'){chosen='Misje';drawTabs()}};
  $('hero').append(link);
 }
 const intro=el('p','Wybierz własną misję. Możesz współpracować z innymi operatorami lub wykonywać niezależne zadanie. Punkty i kary są wspólne dla drużyny.');intro.className='deck-intro';p.append(intro);
 const own=s.board?.find(t=>t.id===s.team),rows=s.teamScores||[],sum=k=>rows.reduce((n,r)=>n+Number(r[k]||0),0);
 const metrics=el('div');metrics.className='mission-metrics';
 for(const [label,value] of [['DRUŻYNA',s.teams.find(t=>t.id===s.team)?.name||'—'],['WYNIK NETTO',sum('net')+' pkt'],['ZDOBYTE','+'+sum('plus')],['KARY',sum('minus')],['POZYCJA',own?'#'+own.pos:'—']]){
 const card=el('div');card.append(el('small',label),el('strong',value));metrics.append(card)}
 p.append(metrics);
 const allowed=s.catalog.filter(m=>s.missions.includes(m.id)),status=new Map((s.missionStatus||[]).map(x=>[x.mission,x]));
 const group=missionCategory;
 const other=allowed.filter(m=>!divisions.some(d=>d[0].toLowerCase()===group(m).toLowerCase()));
 p.append(el('h3','Kategorie zadań'),categoryGrid(allowed,s.missionStatus||[],true,true));
 const browser=el('div');browser.className='catalog-browser';p.append(browser);
 const nav=el('nav');nav.setAttribute('aria-label','Kategorie misji');browser.append(nav);
 for(const name of ['',...divisions.map(d=>d[0]),...(other.length?['Pozostałe specjalizacje']:[])]){
  const button=btn(name||'Wszystkie kategorie',()=>chooseDivision(name));
  button.setAttribute('aria-pressed',String(division===name));nav.append(button);
 }
 const content=el('div');browser.append(content);
 browser.id='katalog';
 const heading=el('h3',division||'Wszystkie odkryte misje');content.append(heading);
 const tools=el('div');tools.className='catalog-tools';content.append(tools);
 tools.append(btn('Wyczyść filtry',()=>{missionQuery='';missionFilter='all';catalogFingerprint='';chooseDivision('')}));
 const search=field(tools,'Szukaj misji','search',missionQuery);search.placeholder='Kod, tytuł, opis lub operator';
 const filter=select(tools,'Stan misji',[['all','Wszystkie'],['done','Ukończone'],['todo','Nieukończone'],['working','W trakcie']]);
 const fold=v=>v.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/ł/g,'l');
 const result=el('p');result.setAttribute('role','status');content.append(result);
 function searchCards(){
  const words=fold(missionQuery.trim()).split(/\s+/).filter(Boolean);let visible=0;
  for(const card of missionGrid.children){
   const state=card.dataset.state;
   const matches=missionFilter==='all'||(missionFilter==='todo'?state!=='done':missionFilter===state);
   card.hidden=!matches||!words.every(w=>fold(card.textContent).includes(w));if(!card.hidden)visible++;
  }
  result.textContent='Liczba misji: '+visible;notice.hidden=visible!==0;
 }
 search.oninput=()=>{missionQuery=search.value;searchCards()};filter.value=missionFilter;filter.onchange=()=>{missionFilter=filter.value;searchCards()};
 if(division)content.append(btn('← Wróć do kategorii misji',async()=>{division='';drawMissionCatalog()}));
 content.append(btn(listMode?'Kafelki':'Lista',()=>{listMode=!listMode;drawMissionCatalog()}));if(division){
 const categoryItems=allowed.filter(x=>group(x).toLowerCase()===division.toLowerCase()).sort((a,b)=>a.id-b.id);
 const next=categoryItems.findIndex(x=>s.unlocked&&!s.unlocked.includes(x.id));
 if(next>=10){const solved=categoryItems.slice(next-10,next).filter(x=>status.get(x.id)?.completed).length;content.append(el('p','Do kolejnego pakietu brakuje '+Math.max(0,7-solved)+' ukończonych zadań.'))}
 }
 const missionGrid=el('div');missionGrid.className='mission-grid';if(listMode)missionGrid.style.gridTemplateColumns='1fr';content.append(missionGrid);
 for(const m of allowed.filter(x=>!s.unlocked||s.unlocked.includes(x.id)).filter(x=>!division||(division==='Pozostałe specjalizacje'?other.includes(x):group(x).toLowerCase()===division.toLowerCase()))){
 const state=status.get(m.id)||{},burned=state.attemptsRemaining===0,ops=(state.operators||[]).filter(x=>x.online),assignment=s.assignments.find(x=>x.mission===m.id),locked=s.config.assignmentLock&&assignment&&assignment.member!==s.me;

 const card=el('article');card.className='mission-card';card.append(arenaCover(m.id));card.append(opsArt(m.category));
 const top=el('div');top.className='row';top.append(el('small','OP'+String(m.id).padStart(3,'0')+' · '+m.category),el('small','TRUDNOŚĆ '+m.difficulty+'/10'));card.append(top,el('h3',m.title));
 if(m.description)card.append(el('p',m.description));
 const badge=el('span',state.completed?'✓ Ukończona':burned?'Spalona':state.started||ops.length?'● W trakcie':'○ Dostępna');badge.className='mission-status '+(state.completed?'done':ops.length?'busy':'');card.append(badge);
 const progress=el('progress');progress.max=3;progress.value=state.stages||0;progress.setAttribute('aria-label','Zaliczone etapy drużyny');card.append(progress,el('small',(state.stages||0)+'/3 etapów punktowych'));
 if(state.score&&Number.isFinite(state.score.points)){
  const fmt=p=>(p>0?'+':p<0?'−':'')+Math.abs(p).toLocaleString('pl-PL')+' pkt';
  const score=el('div');score.className='arena-mission-score';
  score.append(el('strong','Wynik drużyny: '+fmt(state.score.points)));
  const contributors=Array.isArray(state.score.operators)?state.score.operators:[];
  if(contributors.length){
   const list=el('ul');list.setAttribute('aria-label','Wkład operatorów drużyny');
   for(const op of contributors){const row=el('li');row.dataset.impact=op.points>0?'gain':op.points<0?'loss':'none';row.append(el('span',op.nick),el('strong',fmt(op.points)));list.append(row)}
   score.append(list);
  }
  card.append(score);
 }
 if(state.attemptsRemaining!=null&&!state.completed)card.append(el('small','Pozostałe próby: '+state.attemptsRemaining+'/3'));
 if(state.started){const timer=el('small');timer.dataset.started=state.started;timer.dataset.finished=state.finished||'';card.append(timer)}if(state.finisher)card.append(el('small','Ukończenie: '+state.finisher));
 if(ops.length)card.append(el('p','Operatorzy: '+ops.map(x=>x.nick).join(', ')));
 if(assignment)card.append(el('small','Przydział: '+(s.members.find(x=>x.id===assignment.member)?.nick||'Operator')));
 card.dataset.state=state.completed?'done':state.started||ops.length?'working':'available';
 for(const op of ops){if(!state.completed&&op.entered){const line=el('small');line.dataset.operator=op.nick;line.dataset.started=op.entered;card.append(line)}}
 const open=btn(state.completed?'Zaliczona':burned?'Spalona':activeMission===m.id?'Wróć do stanowiska':ops.length?'Dołącz do misji':'Otwórz misję',async()=>{chosen='Misje';drawTabs();await openMission(m.id);drawMissionCatalog();$('play').scrollIntoView({block:'start'})});
 open.disabled=s.state!=='running'||!!locked||!!state.completed||burned;card.append(open);if(s.id==='demo20')open.remove();missionGrid.append(card);
 }
 const notice=el('p','Brak dostępnych misji dla wybranych kryteriów.');content.append(notice);searchCards();
 if(typing){search.focus({preventScroll:true});search.setSelectionRange(caret,caret)}
 if(s.state!=='running')content.append(el('p',s.state==='lobby'?'Katalog jest dostępny do podglądu. Poczekaj na rozpoczęcie turnieju.':'Rozgrywka nie przyjmuje odpowiedzi.'));
}
let workbenchLoad;
function loadWorkbench(){if(window.genesisCaseWorkbench)return Promise.resolve(window.genesisCaseWorkbench);
 if(!workbenchLoad)workbenchLoad=new Promise((resolve,reject)=>{const script=document.createElement('script');script.src='./genesis-case-workbench.js';script.onload=()=>resolve(window.genesisCaseWorkbench);script.onerror=()=>{workbenchLoad=null;script.remove();reject(Error('Nie udało się pobrać stanowiska. Spróbuj ponownie.'))};document.head.append(script)});return workbenchLoad}
async function submitArenaAnswer(name,data){
 if(!String(data.answer).trim())return {invalid:true};
 const scope=['multi',eventId,snapshot.team,snapshot.me,data.mission,name,data.stage??'flag'].join(':');
 const result=await genesisAnswerAttempt(scope,String(data.answer).trim(),request=>call(name,{...data,request}));
 genesisAnswerFeedback(result,result.accepted,name==='flag'?'multi-flag':'multi-stage');
 await refresh();
 return result;
}
async function openMission(m){const s=await call('open',{mission:m});if(s.completed&&snapshot.config.missionMode==='independent'){await act('mission_exit');activeMission=0;$('play').replaceChildren();drawMissionCatalog();note('Drużyna już ukończyła tę misję.');return}const workbench=s.burned?null:await loadWorkbench();activeMission=m;drawTabs();const root=$('play');root.replaceChildren();const p=sec(root,'OP'+m+' · '+snapshot.catalog.find(x=>x.id===m).title);
 if(snapshot.config.missionMode==='independent')p.append(btn('← Wróć do katalogu',async()=>{await act('mission_exit');activeMission=0;root.replaceChildren();drawMissionCatalog();drawTabs();$('mission-catalog')?.scrollIntoView({block:'start'})}));
 if(s.burned){p.append(el('p','Misja spalona po trzech błędach. Nie przyjmuje już odpowiedzi. Zdobyte punkty pozostają.'));p.scrollIntoView({block:'start'});return;}
 const attempts=s.attemptsRemaining==null?null:el('p','Pozostałe próby: '+s.attemptsRemaining+'/3');if(attempts){attempts.setAttribute('role','status');p.append(attempts);}
 function showAttempt(result){
  if(result.invalid){note('Wpisz odpowiedź.');return false;}
  if(result.attemptsRemaining!=null&&attempts)attempts.textContent='Pozostałe próby: '+result.attemptsRemaining+'/3';
  return true;
 }
 genesisIntegrity.attach(p,{mission:'OP'+m,operator:snapshot.me?.slice(0,8),team:snapshot.team?.slice(0,8),
 charge:s.integrity?async request=>{const reply=await call('copy',{mission:m,request});return reply}:null});
 let inspector;
 if(s.prompts){inspector=genesisManifestInspector(s.files,s.next,s.solvedPacks);p.append(inspector);
   if(m>=1003&&m<=1018) p.append(el('p',s.splitReview?'Po drugim etapie inny członek drużyny sprawdza dowody i zatwierdza werdykt.':'Analiza, weryfikacja dowodu i decyzja końcowa są dostępne na tym stanowisku.'));
   else p.append(el('p','Podzielcie pracę: porównajcie niezależnie politykę, manifest oraz dziennik kontrolny, a następnie uzgodnijcie wspólny raport.'));
 }else p.append(workbench.view(m,s.files));
 for(const [path,value] of Object.entries(s.files)){const d=el('details');d.append(el('summary',path),el('pre',value));p.append(d)}
 if(s.reviewWait){const waiting=el('p','Drugi etap zaliczony. Etap trzeci musi wykonać inny członek drużyny.');waiting.setAttribute('role','status');p.append(waiting,btn('Odśwież stan misji',()=>openMission(m)));}
 else if(s.next<=3){const answer=field(p,(s.prompts||workbench.questions[m])[s.next-1]);inspector?.setAnswerTarget?.(answer);p.append(btn('Sprawdź etap '+s.next,async()=>{const r=await submitArenaAnswer('answer',{mission:m,stage:s.next,answer:answer.value});if(!showAttempt(r))return;if(r.reviewWait||r.replayed||r.burned){await openMission(m);return}note(r.accepted?'Etap zaliczony.':r.attemptsRemaining!=null?'Błędna odpowiedź · pozostałe próby: '+r.attemptsRemaining+'/3':'Błędna odpowiedź · kara '+(r.due??snapshot.config.wrongPenalty)+' pkt');if(r.accepted)await openMission(m)}))}else{const flag=field(p,'Flaga końcowa');p.append(el('p','Flaga z zaliczenia etapów: '+s.flag),btn('Zatwierdź flagę drużyny',async()=>{const result=await submitArenaAnswer('flag',{mission:m,answer:flag.value});if(!showAttempt(result))return;if(result.burned||result.replayed){await openMission(m);return}note(result.completed?'Drużyna już ukończyła tę misję.':result.accepted?'Flaga zatwierdzona.':result.attemptsRemaining!=null?'Błędna flaga · pozostałe próby: '+result.attemptsRemaining+'/3':'Błędna flaga · kara '+(result.due??snapshot.config.wrongPenalty)+' pkt');if((result.accepted||result.completed)&&snapshot.config.missionMode==='independent'){await act('mission_exit');activeMission=0;root.replaceChildren();drawMissionCatalog();drawTabs();$('mission-catalog')?.scrollIntoView({block:'start'})}}))}
 if(snapshot.config.hints){const box=el('details');box.append(el('summary','Podpowiedzi · kara '+(snapshot.config.hintPenalty||0)+' pkt za poziom'));p.append(box);for(let stage=1;stage<=4;stage++)box.append(btn('Poziom '+stage,async()=>{const d=await act('hint',{mission:m,stage});box.append(el('p',d.hint))}))}p.scrollIntoView({block:'start'})}
const scoringKinds=new Set(['score','copy','wrong','hint','adjust']);
const historyHead=['Czas','Uczestnik','Misja','Etap','Zmiana pkt','Powód'];
function historyRow(x){
 const reason=x.detail || {copy:'Próba skopiowania materiałów misji',score:x.stage===3?'Poprawna flaga (z naliczonymi premiami)':'Zaliczony etap',wrong:x.stage?'Błędna odpowiedź etapu':'Błędna flaga',hint:'Użycie podpowiedzi',adjust:'Korekta organizatora · '+(x.detail||''),credit:'Indywidualne zaliczenie'}[x.kind] || x.detail || x.kind;
 return [new Date(x.created).toLocaleString('pl-PL'),x.kind==='adjust' && !x.mission?'Organizator':x.nick,x.mission?'OP'+x.mission:'',x.stage,scoringKinds.has(x.kind)?(x.points>0?'+'+x.points:x.points):'—',reason];
}
function table(parent,head,rows){const wrap=el('div'),t=el('table');wrap.className='scroll';const h=t.createTHead().insertRow();for(const label of head)h.append(el('th',label));const b=t.createTBody();for(const row of rows){const tr=b.insertRow();for(const v of row)tr.insertCell().textContent=v??''}wrap.append(t);parent.append(wrap)}
const svgNode=(tag,attrs)=>{const n=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const [k,v] of Object.entries(attrs))n.setAttribute(k,v);return n};
function plot(parent,series,teams,rank){const times=[...new Set(series.map(x=>x.bucket))].sort();if(!times.length){parent.append(el('p','Brak zdarzeń punktowych.'));return}
 const totals=new Map(teams.map(t=>[t.id,0])),samples=[];for(const time of times){for(const x of series.filter(x=>x.bucket===time))totals.set(x.team,(totals.get(x.team)||0)+Number(x.delta));const ordered=[...totals].sort((a,b)=>b[1]-a[1]);samples.push(new Map(ordered.map(([k,v])=>[k,rank?1+ordered.findIndex(x=>x[1]===v):v])))}
 const svg=svgNode('svg',{viewBox:'0 0 640 180',class:'plot',role:'img','aria-label':rank?'Pozycja według punktów w kolejnych przedziałach czasu':'Punkty w czasie'});const vals=samples.flatMap(s=>[...s.values()]),lo=Math.min(0,...vals),hi=Math.max(1,...vals);teams.forEach((team,i)=>{const points=samples.map((s,j)=>[12+616*j/Math.max(1,times.length-1),rank?12+150*(s.get(team.id)-1)/Math.max(1,teams.length-1):164-150*((s.get(team.id)||0)-lo)/(hi-lo)].join(',')).join(' ');const line=svgNode('polyline',{points,fill:'none',stroke:palette(team.slot||i+1),'stroke-width':1.25,'vector-effect':'non-scaling-stroke'});line.append(svgNode('title',{}));line.firstChild.textContent=team.name;svg.append(line)});parent.append(svg,el('small',new Date(times[0]).toLocaleTimeString()+' — '+new Date(times.at(-1)).toLocaleTimeString()))}
function csv(rows){const safe=v=>{const s=String(v??'');return '"'+(/^[=+@\-\s]/.test(s)?"'":'')+s.replaceAll('"','""')+'"'};const uri=URL.createObjectURL(new Blob(['\uFEFF'+rows.map(r=>r.map(safe).join(';')).join('\r\n')],{type:'text/csv;charset=utf-8'}));const a=el('a');a.href=uri;a.download='genesis-turniej.csv';a.click();setTimeout(()=>URL.revokeObjectURL(uri),1000)}
async function reports(){const s=snapshot;if(!s.host||!s.canExport)return;const [stats,first]=await Promise.all([call('stats'),call('export')]);const root=$('report');delete root.dataset.teamLog;root.hidden=false;root.replaceChildren();const p=sec(root,'Raport · '+s.title,'printable');const names=new Map(s.teams.map(t=>[t.id,t.name]));const board=s.board||[],ranking=board.map(t=>[t.pos,t.name,t.points,t.solved,t.stages]);table(p,['Miejsce','Drużyna','Punkty','Misje','Etapy'],ranking);
 const ledgerHead=['Drużyna','Operator','Punkty dodatnie','Punkty ujemne','Saldo'];
 const ledgerRows=(stats.ledgerRows||[]).map(x=>[names.get(x.team),x.nick,x.plus,x.minus,x.net]);
 p.append(el('h3','Rozliczenie punktów drużyn'));table(p,ledgerHead,ledgerRows);
 const personal=stats.players.map(x=>[names.get(x.team),x.nick,x.points,x.credits,x.errors,x.hints,Math.round(100*x.credits/Math.max(1,x.errors+x.credits))+'%']);p.append(el('h3','Wkład uczestników'));const top=Math.max(1,...stats.players.map(x=>Math.abs(x.points)));for(const x of stats.players){const row=el('div',x.nick+' · '+x.points+' pkt');const bar=el('div');bar.className='score-bar';bar.style.width=100*Math.abs(x.points)/top+'%';row.append(bar);p.append(row)}table(p,['Drużyna','Operator','Wkład pkt','Etapy','Błędy','Podpowiedzi','Skuteczność'],personal);
 p.append(el('h3','Punktacja w czasie'));plot(p,stats.series,board,false);p.append(el('h3','Pozycja według liczby punktów'));plot(p,stats.series,board,true);
 const cats=s.catalog.filter(x=>s.missions.includes(x.id));p.append(el('h3','Aktywność drużyn · zaliczone etapy na misję'));table(p,['Drużyna',...cats.map(c=>'OP'+c.id)],board.map(t=>[t.name,...cats.map(c=>stats.cells.find(x=>x.team===t.id&&x.mission===c.id)?.stages||0)]));
 p.append(el('h3','Ocena postępów'));for(const t of board){const rows=stats.cells.filter(x=>x.team===t.id),completed=rows.filter(x=>x.stages===3).map(x=>cats.find(c=>c.id===x.mission)?.title),practice=rows.filter(x=>x.errors>0||x.stages<3).map(x=>cats.find(c=>c.id===x.mission)?.title);p.append(el('p',t.name+' · ukończono: '+(completed.join(', ')||'brak')+' · do powtórzenia według prób i błędów: '+(practice.join(', ')||'brak wskazań')))}
 p.append(el('h3','Punktacja według kategorii'));table(p,['Drużyna','Kategoria','Punkty','Etapy'],stats.cells.map(x=>[names.get(x.team),cats.find(c=>c.id===x.mission)?.category,x.points,x.stages]));
 if(board.length){const lhs=select(p,'Pierwsza drużyna',board.map(t=>[t.id,t.name])),rhs=select(p,'Druga drużyna',board.map(t=>[t.id,t.name]));rhs.selectedIndex=Math.min(1,board.length-1);const output=el('p');const compare=()=>{const [a,b]=[lhs,rhs].map(x=>board.find(t=>t.id===x.value));output.textContent=a.name+' / '+b.name+' · '+a.points+' / '+b.points+' pkt · zaliczone etapy '+a.stages+' / '+b.stages};lhs.onchange=rhs.onchange=compare;p.append(output);compare()}
 if(stats.competencies.length){p.append(el('h3','Kompetencje potwierdzone indywidualnie'));for(const t of s.teams){const axis=['K','S','T','ECSF'],vals=axis.map(k=>stats.competencies.find(x=>x.team===t.id&&x.axis===k)?.total||0);if(!vals.some(Boolean))continue;const scale=Math.max(...vals),svg=svgNode('svg',{viewBox:'0 0 160 160',width:140,role:'img','aria-label':t.name+' '+vals.join('/')});svg.append(svgNode('polygon',{points:'80,10 150,80 80,150 10,80',stroke:'#567',fill:'none'}),svgNode('polygon',{points:[[80,80-70*vals[0]/scale],[80+70*vals[1]/scale,80],[80,80+70*vals[2]/scale],[80-70*vals[3]/scale,80]].map(a=>a.join(',')).join(' '),fill:'#31b6a888',stroke:'#5ed'}));p.append(el('p',t.name+' · '+axis.map((a,i)=>a+' '+vals[i]).join(' · ')),svg)}}
 if(first.evidence.length){p.append(el('h3','Twój paszport'));table(p,['Misja','Etap','Katalog','Element','Pomoc'],first.evidence.map(x=>[x.mission,x.stage,x.framework,x.element_id,x.assistance]));p.append(el('p','Dalsze szkolenie według zdobytych elementów:'));const a=el('a','Wybierz ścieżkę NIST lub ENISA');a.href='./genesis-cyber-war.html';p.append(a)}
 const history=[...first.events];let page=first.events;while(page.length===250){page=(await call('history',{before:page.at(-1).id})).events;history.push(...page)}p.append(el('h3','Dziennik zdarzeń'));table(p,['Drużyna',...historyHead],history.map(x=>[names.get(x.team),...historyRow(x)]));
 p.append(el('p','Remisy w rankingu rozstrzyga regulamin turnieju. Wykres pozycji porównuje sumy punktów w przedziałach czasu.'));if(s.canExport)p.append(btn('Eksport CSV',()=>csv([['Miejsce','Drużyna','Punkty','Misje','Etapy'],...ranking,[],ledgerHead,...ledgerRows,[],['Drużyna','Operator','Wkład','Etapy','Błędy','Podpowiedzi','Skuteczność'],...personal,[],['Drużyna',...historyHead],...history.map(x=>[names.get(x.team),...historyRow(x)])])),btn('Drukuj raport / PDF',()=>window.print()));
 if(s.state==='ended'&&s.team){p.append(btn('Dyplom uczestnictwa',()=>{const sheet=sec(root,'Dyplom uczestnictwa','printable');document.body.classList.add('diploma-print');sheet.classList.add('diploma');sheet.append(el('h2',s.members.find(x=>x.id===s.me)?.nick),el('p','Udział w turnieju '+s.title+' · '+names.get(s.team)));p.classList.remove('printable');window.print();document.body.classList.remove('diploma-print');sheet.remove();p.classList.add('printable')}))}
 p.scrollIntoView();}
function demoTournament(){
 const names=['BlueHex','Orion','Root Squad','Black Orbit','Cyber Wolves','Zero Day','Ghost Protocol','Red Forge','NullSec','Signal Fox','Vector Nine','Cipher Owls','Delta SOC','Amber Guard','Night Shift','Byte Harbor','Iron Key','Echo Unit','Nova Labs','Silver Trace'];
 const categories=['Web Security','Cryptography','Digital Forensics','Blue Team','OSINT','Network Security'];
 const catalog=Array.from({length:48},(_,i)=>({id:i+1,category:categories[i%categories.length],title:['Audyt nagłówków','Analiza wiadomości','Rekonstrukcja sesji','Analiza alertu','Weryfikacja źródła','Analiza ruchu'][i%6]+' · '+(1+Math.floor(i/6)),difficulty:2+i%8}));
 for(let i=48;i<72;i++)catalog.push({...catalog[i%6],id:i+1,title:catalog[i%6].title.split(' · ')[0]+' · '+(1+Math.floor(i/6))});
 const now=Date.now(),start=now-48*60000;
 const byTeam=names.map((name,i)=>{
  const events=[];let solved=0;
  for(let turn=0;turn<8+i*7%25;turn++){
   const wrong=(turn+i)%5===0,kind=wrong?'wrong':'score',stage=wrong?0:3;
   const points=wrong?-35:100+(i+turn)%6*30;
   if(!wrong)solved++;
   const at=start+Math.floor((turn+1)*46*60000/(8+i*7%25))+i*500;
   events.push({team:i+1,created:new Date(at).toISOString(),mission:(i+turn)%48+1,kind,stage,points,nick:name+' / '+['Echo','Vega','Iris','Atlas'][turn%4]});
   chartSeries.push({team:i+1,bucket:new Date(at).toISOString(),delta:points});
  }
  return {id:i+1,name,slot:i,points:events.reduce((sum,e)=>sum+e.points,0),solved,events};
 });
 const board=[...byTeam].sort((a,b)=>b.points-a.points||a.id-b.id).map((team,i)=>({...team,pos:i+1}));
 snapshot={id:'demo20',config:{missionMode:'independent'},assignments:[],state:'running',start:new Date(start).toISOString(),deadline:new Date(now+7200000).toISOString(),catalog,missions:catalog.map(m=>m.id),teams:byTeam,board,members:Array.from({length:80},(_,i)=>({online:i%11!==0}))};
 document.body.classList.add('event-board');document.body.dataset.dashboard='true';
 $('title').textContent='CTF Ops Center · Cyber Fortress';
 const picker=select($('hero'),'Turniej demonstracyjny · widok drużyny',byTeam.map(t=>[String(t.id),t.name]));
 const root=el('section');root.id='team-analytics';$('hero').after(root);
 function show(){const t=byTeam[Number(picker.value)-1];snapshot.team=t.id;
 const totals=new Map();
 for(const event of t.events){
  const row=totals.get(event.nick)||{nick:event.nick,plus:0,minus:0,net:0};
  row[event.points<0?'minus':'plus']+=event.points;row.net+=event.points;totals.set(event.nick,row);
 }
 snapshot.teamScores=[...totals.values()];
 const solved=new Set(t.events.filter(e=>e.kind==='score').map(e=>e.mission));let active=0;
 snapshot.unlocked=catalog.filter(m=>{
  const items=catalog.filter(c=>c.category===m.category);
  return items.indexOf(m)<10||items.slice(0,10).filter(c=>solved.has(c.id)).length>=7;
 }).map(m=>m.id);
 snapshot.missionStatus=catalog.map(m=>({mission:m.id,completed:solved.has(m.id),started:!solved.has(m.id)&&active++<2+t.slot%5}));
 opsLog=[...t.events,{created:new Date(now-60000).toISOString(),kind:'notice',detail:'Organizator: pozostały dwie godziny rozgrywki.'}].reverse();
 drawOps(snapshot,root);drawMissionCatalog();tick()}
 picker.value='2';picker.onchange=show;show();
}
if(params.get('demo')==='20')demoTournament();else run(home);
})();