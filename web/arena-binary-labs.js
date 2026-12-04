(()=>{'use strict';
let cases=[],examState={},examMode=false;
try{examMode=sessionStorage.getItem('genesis.single.exam')==='1'}catch{}
async function readExam(){examState=await genesisPaidAccess.rpc('genesis_single_exam',{})||{}}
const stages=['Analiza dowodów','Diagnoza','Weryfikacja poprawki'];
function node(tag,text){const n=document.createElement(tag);if(text)n.textContent=text;return n}
function button(text,click){const b=node('button',text);b.type='button';b.onclick=click;return b}
function mount(root){
 const modes=node('div');modes.className='binary-mode-tabs';
 const statusMode=node('p');statusMode.setAttribute('role','status');
 const training=button('Trening Single',()=>switchExam(false)),exam=button('Egzamin Single · 3 błędy',()=>switchExam(true));
 training.setAttribute('aria-pressed',String(!examMode));exam.setAttribute('aria-pressed',String(examMode));
 modes.append(training,exam,node('p',examMode?'Wynik egzaminu jest osobny. Trzy błędy na misję, potem bez ponownego podejścia.':'Trening bez blokady. Postęp jest niezależny od egzaminu.'),statusMode);root.append(modes);
 async function switchExam(want){
  if(want===examMode||leave()===false)return;
  training.disabled=true;exam.disabled=true;
  try{if(want)await readExam();examMode=want;try{sessionStorage.setItem('genesis.single.exam',want?'1':'0')}catch{}
   root.replaceChildren();mount(root);root.querySelector('[aria-pressed="true"]')?.focus();document.dispatchEvent(new Event('binary-progress'));
  }catch(err){statusMode.textContent=err.message}finally{training.disabled=false;exam.disabled=false;}
 }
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
 const saved=examMode?examState[index+1]||{}:c;
 let step=saved.step||0,completed=!!saved.completed,burned=!!saved.burned,state=null;
 let remaining=examMode?(saved.attemptsRemaining??3):null;
 let legacy=0;
 try{const key='genesis.binary.v2.'+index;legacy=sessionStorage.getItem(key+'.done')==='1'?3:Number(sessionStorage.getItem(key))||0}catch{}
 const request=(args={})=>genesisPaidAccess.rpc(examMode?'genesis_single_exam':cryptoLab?'genesis_crypto_stage':'genesis_binary_stage',{p_mission:index+1,...args});
 const card=button('',open),status=node('small');const img=node('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src='./assets/arena2035/'+(index%2?'lobby':'command')+'.png';card.append(img);card.append(node('span',c.title.split(' · ')[0]+'   /   Trudność '+c.level+'/10'),node('strong',c.title.split(' · ')[1]),node('p',c.brief),status);card.dataset.category=c.category||"Binary Exploitation (Pwn)";card.dataset.case=String(index+1);grid.append(card);
 function update(){card.dataset.complete=String(completed);card.dataset.step=String(step);status.textContent=burned?'Spalona · pozostałe próby: 0/3':step===3?'Ukończono · Otwórz omówienie':(step?'Kontynuuj · '+step+'/3 etapów':'Rozpocznij laboratorium')+(examMode?' · próby: '+remaining+'/3':'');card.dataset.burned=String(burned)}
 function apply(next){state=next;step=next.step;completed=next.completed;burned=!!next.burned;remaining=next.attemptsRemaining??null;
 if(examMode)examState[index+1]={step,completed,burned,attemptsRemaining:remaining};
 update();document.dispatchEvent(new Event('binary-progress'))}
 async function open(){
   card.disabled=true;
   try{apply(await request());soloRoute({mission:String(index+1)});active={card,finished:()=>step===3||burned};render();grid.hidden=true;dialog.hidden=false;dialog.querySelector("button").focus()}
   catch(e){status.textContent=e.message}finally{card.disabled=false}
 }
 function render(){
 dialog.replaceChildren();const title=node('h2',c.title);title.id='binary-title';const close=button('← Powrót do wyboru misji',leave);close.setAttribute('aria-label','Zamknij laboratorium');
 dialog.append(close,title,node('small','Trudność '+c.level+'/10 · ukończone etapy '+step+'/3'),node('h3','Odprawa'),node('p',state.brief||c.brief));
 const attemptLine=examMode?node('p','Pozostałe próby: '+remaining+'/3'):null;
 if(attemptLine){attemptLine.setAttribute('role','status');dialog.append(attemptLine);}
 if(burned){dialog.append(node('p','Misja spalona po trzech błędach. Zaliczone etapy zostają, ale nie można już wysłać odpowiedzi.'));return;}
 let inspector;
 if(cryptoLab){inspector=genesisManifestInspector(state.files,step+1,state.solvedPacks);dialog.append(inspector);for(const [name,value] of Object.entries(state.files).sort()){const d=node('details');d.append(node('summary',name),node('pre',value));dialog.append(d)}}
 else dialog.append(node('h3',c.tool),node('pre',c.artifact));
 genesisIntegrity.attach(dialog,{mission:c.title.split(' · ')[0],operator:state.operator,charge:step<3&&!examMode?id=>genesisPaidAccess.rpc('genesis_solo_copy',{p_mode:'bin',p_mission:index+1,p_event:id}):null});
 if(legacy&&!completed&&!examMode)dialog.append(node('p','Archiwalny postęp na tym urządzeniu: '+legacy+'/3. Bieżące etapy potwierdza serwer.'));
 if(step===3){dialog.append(node('h3','Omówienie'),node('p',state.review),...(!cryptoLab?[node('h3',c.doc),node('p',state.result)]:[]),...(!examMode?[button('Powtórz laboratorium',async()=>{try{apply(await request({p_repeat:true}));render()}catch(e){dialog.append(node('p',e.message))}})]:[]),button('Wróć do wyboru misji',leave));return}
 const [q,...options]=cryptoLab?[state.prompts[step]]:state.question;const group=node('fieldset');group.append(node('legend',q));if(cryptoLab){const entry=node('input');entry.type='text';entry.setAttribute('aria-label',q);group.append(entry);inspector?.setAnswerTarget?.(entry)}options.forEach((opt,i)=>{const label=node('label'),input=node('input');input.type='radio';input.name='binary-answer';input.value=i;label.append(input,document.createTextNode(opt));group.append(label)});
 const heading=node('h3','Etap '+(step+1)+' · '+stages[step]);heading.tabIndex=-1;heading.dataset.step=step;const hint=node('details');hint.append(node('summary','Podpowiedź'),node('p',cryptoLab?state.hints[step]:c.hint));const msg=node('p');msg.setAttribute('role','status');
 dialog.append(heading,group,...(!examMode?[hint]:[]),button('Sprawdź decyzję',async event=>{
 const input=group.querySelector(cryptoLab?'input':':checked');if(!input||!String(input.value).trim()){msg.textContent='Wybierz lub wpisz odpowiedź.';return}
 const submit=event.currentTarget;submit.disabled=true;
 try{const next=examMode?await genesisAnswerAttempt(['single-exam',state.operator,index+1,step].join(':'),String(input.value).trim(),p_request=>request({p_step:step,p_answer:String(input.value),p_request})):await request({p_step:step,...(cryptoLab?{p_answer:input.value}:{p_choice:Number(input.value)})});apply(next);
 if(!next.accepted&&!next.burned){if(attemptLine)attemptLine.textContent='Pozostałe próby: '+remaining+'/3';msg.textContent=next.replayed?'Ta próba została już odebrana.':next.invalid?'Wpisz poprawny format odpowiedzi.':next.stale?'Wczytano bieżący etap.':'Wróć do raportu i porównaj odpowiedź z dowodami.';if(next.step===Number(heading.dataset.step))return}
 if(active?.card===card)render();
 }catch(e){msg.textContent=e.message}finally{submit.disabled=false}
 }),msg)
 }
 update();
 });
}
window.genesisBinaryLoad=async()=>{cases=await window.genesisPaidAccess.rpc('genesis_single_cases',{});if(examMode){try{await readExam()}catch{examMode=false}}for(const root of document.querySelectorAll('[data-binary-labs]')){root.replaceChildren();document.getElementById('binary-title')?.closest('dialog')?.remove();mount(root)}document.dispatchEvent(new Event('binary-progress'))};
})();