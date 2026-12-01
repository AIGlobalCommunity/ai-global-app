(()=>{'use strict';
let cases=[];
const stages=['Analiza dowodów','Diagnoza','Weryfikacja poprawki'];
function node(tag,text){const n=document.createElement(tag);if(text)n.textContent=text;return n}
function button(text,click){const b=node('button',text);b.type='button';b.onclick=click;return b}
function mount(root){
 const dialog=node('dialog');dialog.className='binary-dialog';dialog.setAttribute('aria-labelledby','binary-title');document.body.append(dialog);
 const grid=node('div');grid.className='binary-grid';root.append(grid);
 cases.forEach((c,index)=>{
 const key='genesis.binary.v2.'+index;let step=0;
 try{const saved=Number(sessionStorage.getItem(key));if(Number.isInteger(saved)&&saved>=0&&saved<=3)step=saved}catch{}
 let completed=step===3;try{completed=completed||sessionStorage.getItem(key+'.done')==='1'}catch{}
 const card=button('',open),status=node('small');const img=node('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src='./assets/arena2035/'+['command','lobby','command'][index]+'.png';card.append(img);card.append(node('span',c.title.split(' · ')[0]+'   /   Trudność '+c.level+'/10'),node('strong',c.title.split(' · ')[1]),node('p',c.brief),status);grid.append(card);
 function update(){card.dataset.complete=String(completed);card.dataset.step=String(step);status.textContent=step===3?'Ukończono · Otwórz omówienie':step?'Kontynuuj · '+step+'/3 etapów':'Rozpocznij laboratorium'}
 function save(){completed=completed||step===3;try{sessionStorage.setItem(key,String(step));if(completed)sessionStorage.setItem(key+'.done','1')}catch{}update();document.dispatchEvent(new Event('binary-progress'))}
 function open(){render();dialog.showModal()}
 function render(){
 dialog.replaceChildren();const title=node('h2',c.title);title.id='binary-title';const close=button('×',()=>dialog.close());close.className='binary-close';close.setAttribute('aria-label','Zamknij laboratorium');
 dialog.append(close,title,node('small','Trudność '+c.level+'/10 · ukończone etapy '+step+'/3'),node('h3','Odprawa'),node('p',c.brief),node('h3',c.tool),node('pre',c.artifact));
 if(step===3){dialog.append(node('h3','Omówienie'),node('p',c.review),node('h3',c.doc),node('p',c.result),button('Powtórz laboratorium',()=>{step=0;save();render()}),button('Wróć do wyboru misji',()=>dialog.close()));return}
 const [q,...options]=c.questions[step];const group=node('fieldset');group.append(node('legend',q));options.forEach((opt,i)=>{const label=node('label'),input=node('input');input.type='radio';input.name='binary-answer';input.value=i;label.append(input,document.createTextNode(opt));group.append(label)});
 const heading=node('h3','Etap '+(step+1)+' · '+stages[step]);heading.tabIndex=-1;const hint=node('details');hint.append(node('summary','Podpowiedź'),node('p',c.hint));const msg=node('p');msg.setAttribute('role','status');
 dialog.append(heading,group,hint,button('Sprawdź decyzję',()=>{const v=group.querySelector(':checked');if(!v||Number(v.value)!==c.answers[step]){msg.textContent=v?'Wróć do raportu i porównaj wybraną odpowiedź z dowodami.':'Wybierz odpowiedź.';return}step++;save();render();const next=dialog.querySelector('[tabindex]')||dialog.querySelector('button');next.focus()}),msg)
 }
 update();
 });
}
window.genesisBinaryLoad=async()=>{cases=await window.genesisPaidAccess.rpc('genesis_single_cases',{});for(const root of document.querySelectorAll('[data-binary-labs]')){root.replaceChildren();document.getElementById('binary-title')?.closest('dialog')?.remove();mount(root)}document.dispatchEvent(new Event('binary-progress'))};
})();