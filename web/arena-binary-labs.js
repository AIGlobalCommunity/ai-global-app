(()=>{'use strict';
let cases=[];
const stages=['Analiza dowodów','Diagnoza','Weryfikacja poprawki'];
function node(tag,text){const n=document.createElement(tag);if(text)n.textContent=text;return n}
function button(text,click){const b=node('button',text);b.type='button';b.onclick=click;return b}
function mount(root){
 root.append(node('p','W Single nie ma limitu prób. Każdy błąd odejmuje 35% wartości misji (350 z 1000 pkt). Wynik może spaść poniżej zera.'));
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
 let step=c.step||0,completed=!!c.completed,state=null;
 let legacy=0;
 try{const key='genesis.binary.v2.'+index;legacy=sessionStorage.getItem(key+'.done')==='1'?3:Number(sessionStorage.getItem(key))||0}catch{}
 const request=(args={})=>genesisPaidAccess.rpc('genesis_single_mission',{p_mission:index+1,...args});
 const card=button('',open),status=node('small');const img=node('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src='./assets/arena2035/'+(index%2?'lobby':'command')+'.png';card.append(img);card.append(node('span',c.title.split(' · ')[0]+'   /   Trudność '+c.level+'/10'),node('strong',c.title.split(' · ')[1]),node('p',c.brief),status);card.dataset.category=c.category||"Binary Exploitation (Pwn)";card.dataset.case=String(index+1);grid.append(card);
 function update(){card.dataset.complete=String(completed);card.dataset.step=String(step);status.textContent=step===3?'Ukończono · Otwórz omówienie':step?'Kontynuuj · '+step+'/3 etapów':'Rozpocznij misję'}
 function apply(next){state=next;step=next.step;completed=next.completed;
 update();document.dispatchEvent(new Event('binary-progress'))}
 async function open(){
   card.disabled=true;
   try{apply(await request());soloRoute({mission:String(index+1)});active={card,finished:()=>step===3};render();grid.hidden=true;dialog.hidden=false;dialog.querySelector("button").focus()}
   catch(e){status.textContent=e.message}finally{card.disabled=false}
 }
 function render(){
 dialog.replaceChildren();const title=node('h2',c.title);title.id='binary-title';const close=button('← Powrót do wyboru misji',leave);close.setAttribute('aria-label','Zamknij laboratorium');
 dialog.append(close,title,node('small','Trudność '+c.level+'/10 · ukończone etapy '+step+'/3'),node('h3','Odprawa'),node('p',state.brief||c.brief));
 const scoreLine=node('p');scoreLine.setAttribute('role','status');
 const showScore=()=>{scoreLine.textContent='Wynik misji: '+state.missionPoints+' pkt · błędy: '+state.wrong+' · odjęte punkty: '+state.penaltyTotal};
 showScore();dialog.append(scoreLine);
 let inspector;
 if(cryptoLab){inspector=genesisManifestInspector(state.files,step+1,state.solvedPacks);dialog.append(inspector);for(const [name,value] of Object.entries(state.files).sort()){const d=node('details');d.append(node('summary',name),node('pre',value));dialog.append(d)}}
 else dialog.append(node('h3',c.tool),node('pre',c.artifact));
 genesisIntegrity.attach(dialog,{mission:c.title.split(' · ')[0],operator:state.operator,charge:step<3?id=>genesisPaidAccess.rpc('genesis_solo_copy',{p_mode:'bin',p_mission:index+1,p_event:id}):null});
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
 if(active?.card===card)render();
 }catch(e){msg.textContent=e.message}finally{submit.disabled=false}
 }),msg)
 }
 update();
 });
}
window.genesisBinaryLoad=async()=>{cases=await window.genesisPaidAccess.rpc('genesis_single_cases',{});for(const root of document.querySelectorAll('[data-binary-labs]')){root.replaceChildren();document.getElementById('binary-title')?.closest('dialog')?.remove();mount(root)}document.dispatchEvent(new Event('binary-progress'))};
})();