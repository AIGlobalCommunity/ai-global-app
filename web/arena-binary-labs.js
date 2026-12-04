(()=>{'use strict';
let cases=[];
const formatScore=points=>(points>0?'+':points<0?'−':'')+Math.abs(points).toLocaleString('pl-PL')+' pkt';
const stages=['Analiza dowodów','Diagnoza','Weryfikacja poprawki'];
function node(tag,text){const n=document.createElement(tag);if(text)n.textContent=text;return n}
function button(text,click){const b=node('button',text);b.type='button';b.onclick=click;return b}
function mount(root){
 root.append(node('p','W Single nie ma limitu prób. Każdy błąd odejmuje 35% wartości misji (350 z 1000 pkt). Wynik może spaść poniżej zera.'));
 const privacy=node('div');privacy.className='solo-mission-privacy';
 const label=node('label'),setting=node('input');setting.type='checkbox';setting.disabled=true;
 label.append(setting,document.createTextNode(' Pokazuj moje wyniki poszczególnych misji innym graczom Single'));
 const boardStatus=node('p');boardStatus.setAttribute('role','status');
 privacy.append(label,boardStatus);root.append(privacy);
 const otherScores=new Map();
 let visible=false;
 async function loadBoard(next){
  setting.disabled=true;
  try{
   const board=await genesisPaidAccess.rpc('genesis_single_mission_board',next==null?{}:{p_visible:next});
   if(!privacy.isConnected)return;
   visible=board.visible===true;setting.checked=visible;
   boardStatus.textContent=visible?'Udostępnianie włączone. Możesz je wyłączyć w każdej chwili.':'Udostępnianie wyłączone. Własny wynik nadal widzisz na każdym kaflu.';
   for(const [id,panel] of otherScores){
    const people=Array.isArray(board.missions?.[id])?board.missions[id]:[];
    panel.replaceChildren();
    if(people.length)panel.append(node('span','Najlepsze udostępnione wyniki'));
    for(const entry of people){
     const score=node('span',entry.nick+' · '+formatScore(entry.points));score.className='solo-other-score';panel.append(score);
    }
    panel.hidden=!people.length;
   }
  }catch{setting.checked=visible;boardStatus.textContent='Nie udało się odczytać ani zapisać ustawienia. Spróbuj ponownie.';}
  finally{setting.disabled=false;}
 }
 setting.onchange=()=>loadBoard(setting.checked);
 const dialog=node('section');dialog.hidden=true;dialog.className='binary-dialog';dialog.setAttribute('aria-labelledby','binary-title');root.append(dialog);
 const grid=node('div');grid.className='binary-grid';root.append(grid);
 let active=null;
 function leave(){
 if(active&&!active.finished()&&!confirm('Opuścić misję i wrócić do wyboru? Zaliczony etap zostanie zachowany.'))return false;
 if(active)soloRoute({mission:null});const previous=active;active=null;dialog.hidden=true;grid.hidden=false;previous?.card.focus();return true;
 }
 window.genesisLeaveSoloMission=leave;
 cases.forEach((c,index)=>{
 const cryptoLab=c.category==="Cryptography";
 let step=c.step||0,completed=!!c.completed,state=null,points=Number.isFinite(c.missionPoints)?c.missionPoints:null;
 let legacy=0;
 try{const key='genesis.binary.v2.'+index;legacy=sessionStorage.getItem(key+'.done')==='1'?3:Number(sessionStorage.getItem(key))||0}catch{}
 const request=(args={})=>genesisPaidAccess.rpc('genesis_single_mission',{p_mission:index+1,...args});
 const card=button('',open),status=node('small'),scoreBadge=node('small');scoreBadge.className='solo-mission-points';const shared=node('span');shared.className='solo-other-scores';shared.hidden=true;otherScores.set(index+1,shared);const img=node('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src='./assets/arena2035/'+(index%2?'lobby':'command')+'.png';card.append(img);card.append(node('span',c.title.split(' · ')[0]+'   /   Trudność '+c.level+'/10'),node('strong',c.title.split(' · ')[1]),node('p',c.brief),status,scoreBadge,shared);card.dataset.category=c.category||"Binary Exploitation (Pwn)";card.dataset.case=String(index+1);grid.append(card);
 function update(){
 scoreBadge.dataset.impact=points>0?'gain':points<0?'loss':'none';
 scoreBadge.textContent=points==null?'Twój wynik: —':'Twój wynik: '+formatScore(points)+' netto';
 card.dataset.complete=String(completed);card.dataset.step=String(step);status.textContent=step===3?'Ukończono · Otwórz omówienie':step?'Kontynuuj · '+step+'/3 etapów':'Rozpocznij misję'}
 function apply(next){state=next;step=next.step;completed=next.completed;points=next.missionPoints;
 update();document.dispatchEvent(new Event('binary-progress'))}
 async function open(){
   card.disabled=true;
   try{apply(await request());soloRoute({mission:String(index+1)});active={card,finished:()=>step===3};render();grid.hidden=true;dialog.hidden=false;dialog.querySelector("button").focus()}
   catch(e){status.textContent=e.message}finally{card.disabled=false}
 }
 function render(){
 dialog.replaceChildren();const title=node('h2',c.title);title.id='binary-title';const close=button('← Powrót do wyboru misji',leave);close.setAttribute('aria-label','Zamknij laboratorium');
 dialog.append(close,title,node('small','Trudność '+c.level+'/10 · ukończone etapy '+step+'/3'));
 const itinerary=node('section');itinerary.className='solo-stage-map';itinerary.setAttribute('aria-label','Etapy misji');
 itinerary.append(node('h3','Etapy misji · '+step+'/3 zaliczone'));
 const list=node('ol');
 stages.forEach((name,i)=>{
  const item=node('li');item.dataset.stepState=i<step?'done':i===step?'current':'next';
  if(i===step)item.setAttribute('aria-current','step');
  item.append(node('strong',(i+1)+'. '+name),node('small',i<step?'✓ Zaliczony':i===step?'Teraz':'Następny'));
  list.append(item);
 });
 itinerary.append(list,node('p',completed?'Punkty za pierwsze ukończenie tej misji są już zapisane.':'Zalicz wszystkie 3 etapy, aby otrzymać punkty za ukończenie.'));
 dialog.append(itinerary,node('h3','Odprawa'),node('p',state.brief||c.brief));
 const scoreLine=node('p');scoreLine.setAttribute('role','status');
 const showScore=()=>{scoreLine.textContent='Wynik misji: '+state.missionPoints+' pkt · błędy: '+state.wrong+' · kary za błędy: '+state.penaltyTotal+' pkt · kary za kopiowanie: '+(state.copyPenalty??0)+' pkt'};
 showScore();dialog.append(scoreLine);
 let inspector;
 if(cryptoLab){inspector=genesisManifestInspector(state.files,step+1,state.solvedPacks);dialog.append(inspector);for(const [name,value] of Object.entries(state.files).sort()){const d=node('details');d.append(node('summary',name),node('pre',value));dialog.append(d)}}
 else dialog.append(node('h3',c.tool),node('pre',c.artifact));
 genesisIntegrity.attach(dialog,{mission:c.title.split(' · ')[0],operator:state.operator,copyPenalty:25,
  charge:step<3?id=>genesisPaidAccess.rpc('genesis_solo_copy',{p_mode:'bin',p_mission:index+1,p_event:id}):null,
  onCopyResult:points=>{
   if(!(points<0))return;
   genesisAnswerFeedback({scoreDelta:points},false,'single-copy');
   window.genesisUpdateSingleRanking?.();
   const current=state;
   request().then(next=>{
    if(active?.card===card && state===current && next.step===step){state=next;points=next.missionPoints;update();showScore()}
   }).catch(()=>{});
  }});
 if(legacy&&!completed)dialog.append(node('p','Archiwalny postęp na tym urządzeniu: '+legacy+'/3. Bieżące etapy potwierdza serwer.'));
 if(step===3){dialog.append(node('h3','Omówienie'),node('p',state.review),...(!cryptoLab?[node('h3',c.doc),node('p',state.result)]:[]),button('Powtórz laboratorium',async()=>{try{apply(await request({p_repeat:true}));render()}catch(e){dialog.append(node('p',e.message))}}),button('Wróć do wyboru misji',leave));return}
 const [q,...options]=cryptoLab?[state.prompts[step]]:state.question;const group=node('fieldset');group.append(node('legend',q));if(cryptoLab){const entry=node('input');entry.type='text';entry.setAttribute('aria-label',q);group.append(entry);inspector?.setAnswerTarget?.(entry)}options.forEach((opt,i)=>{const label=node('label'),input=node('input');input.type='radio';input.name='binary-answer';input.value=i;label.append(input,document.createTextNode(opt));group.append(label)});
 const heading=node('h3','Etap '+(step+1)+' · '+stages[step]);heading.tabIndex=-1;heading.dataset.step=step;const hint=node('details');hint.append(node('summary','Podpowiedź'),node('p',cryptoLab?state.hints[step]:c.hint));const msg=node('p');msg.setAttribute('role','status');
 dialog.append(heading,group,hint,button('Sprawdź decyzję',async event=>{
 const input=group.querySelector(cryptoLab?'input':':checked');if(!input||!String(input.value).trim()){msg.textContent='Wybierz lub wpisz odpowiedź.';return}
 const submit=event.currentTarget;submit.disabled=true;
 try{const submitted=await genesisAnswerAttempt(['single',state.operator,index+1,step].join(':'),String(input.value).trim(),p_request=>request({p_step:step,p_request,...(cryptoLab?{p_answer:input.value}:{p_choice:Number(input.value)})}));apply(submitted);showScore();if(active?.card===card)genesisAnswerFeedback(submitted,submitted.accepted,'single-stage');
 if(submitted.accepted||submitted.penalty||submitted.replayed)window.genesisUpdateSingleRanking?.();
 if(!submitted.accepted&&submitted.step===Number(heading.dataset.step)){
  msg.textContent=submitted.penalty?'Błędna odpowiedź. −'+submitted.penalty+' pkt. Możesz spróbować ponownie.':submitted.replayed?'Ta próba została już odebrana.':submitted.invalid?'Wpisz poprawny format odpowiedzi.':'Wczytano bieżący etap.';
  return;
 }
 if(active?.card===card){render();dialog.querySelector('[aria-current="step"]')?.scrollIntoView({block:'nearest'});}
 }catch(e){msg.textContent=e.message}finally{submit.disabled=false}
 }),msg)
 }
 update();
 });
 loadBoard(null);
}
window.genesisBinaryLoad=async()=>{cases=await window.genesisPaidAccess.rpc('genesis_single_cases',{});for(const root of document.querySelectorAll('[data-binary-labs]')){root.replaceChildren();document.getElementById('binary-title')?.closest('dialog')?.remove();mount(root)}document.dispatchEvent(new Event('binary-progress'))};
})();