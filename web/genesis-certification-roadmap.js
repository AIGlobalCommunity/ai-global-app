(() => {
 const picker=document.getElementById('profile-picker');
 if(picker){
  const sections=[...document.querySelectorAll('[data-profile]')];
  const toolbar=document.querySelector('[data-study-controls]');
  toolbar.hidden=false;
  const sync=(scroll=false)=>{
   const hash=location.hash.slice(1);
   const target=sections.find(node=>node.dataset.profile===hash)||sections[0];
   if(!target)return;
   picker.value=target.dataset.profile;
   for(const node of sections)node.hidden=node!==target;
   if(scroll&&hash===target.dataset.profile)target.scrollIntoView({block:'start'});
  };
  picker.addEventListener('change',()=>{location.hash=picker.value;});
  window.addEventListener('hashchange',()=>sync(true));
  sync(true);
 }
 const showReference=()=>{
  const target=document.getElementById(location.hash.slice(1));
  if(target?.matches('details[data-reference]')){target.open=true;target.scrollIntoView({block:'nearest',inline:'center'});}
 };
 window.addEventListener('hashchange',showReference);
 showReference();
 const panel=document.getElementById('cert-focus');
 if(!panel)return;
 const route=new URLSearchParams(location.search);
 const raw=route.get('focus-op')||'', profile=route.get('cert')||'';
 if(route.get('view')!=='campaign'||!/^\d{1,3}$/.test(raw)||!Number(raw)||Number(raw)>600||!/^[a-z0-9-]{1,60}$/.test(profile))return;
 const label='OP'+String(Number(raw)).padStart(3,'0');
 const title=panel.querySelector('strong'), info=panel.querySelector('p'), shortcut=panel.querySelector('button'), back=panel.querySelector('a');
 title.textContent='Nauka do certyfikatu · '+label;
 back.href='./genesis-certification-study.html#'+profile;
 const sync=detail=>{
  if(!detail?.loaded){shortcut.hidden=true;return;}
  if(detail.arena||document.body.dataset.trainingView==='career'){panel.hidden=true;return;}
  panel.hidden=false;
  const task=document.getElementById('missions')?.querySelectorAll('button')[Number(raw)-1];
  if(!task||Number(raw)>detail.total){
   info.textContent='To zadanie nie jest jeszcze dostępne.';shortcut.hidden=true;return;
  }
  if(task.disabled){
   info.textContent='Zadanie jest zablokowane. Ukończ wcześniejsze zadania w Pełnym szkoleniu.';shortcut.hidden=true;return;
  }
  info.textContent=task.dataset.state==='solved'?'Zadanie jest zaliczone. Możesz do niego wrócić.':'Zadanie jest dostępne w Pełnym szkoleniu.';
  shortcut.textContent='Otwórz '+label;
  shortcut.onclick=()=>task.click();
  shortcut.hidden=false;
 };
 document.addEventListener('genesis:progress',e=>sync(e.detail));
 sync(window.genesisProgressSnapshot);
})();
