(()=>{
'use strict';
const by=id=>document.getElementById(id),grid=by('metrics'),status=by('status'),button=by('refresh'),range=by('days'),search=by('filter');
let rows=[];
const e=(tag,t)=>{const a=document.createElement(tag);if(t!==undefined)a.textContent=String(t);return a;};
const code=n=>'OP'+String(n).padStart(3,'0');
const time=n=>Math.floor(n/60)+' min '+n%60+' s';
function metric(root,label,value){const d=e('div');d.append(e('dt',label),e('dd',value));root.append(d);}
function render(){
 const filter=search.value.toLocaleLowerCase('pl').trim();
 const show=rows.filter(m=>[code(m.mission),m.title].join(' ').toLocaleLowerCase('pl').includes(filter));
 grid.replaceChildren();
 for(const m of show){
  const cell=e('article'),d=e('dl');
  cell.append(e('h2',code(m.mission)+' · '+m.title),d);
  metric(d,'Rozpoczęcia',m.started);metric(d,'Ukończenia',m.completed);
  metric(d,'Bez aktywności ≥24 h',m.inactive);
  metric(d,'Mediana aktywnego czasu',m.medianSeconds==null?'Za mało danych ('+m.timed+'/5)':time(m.medianSeconds));
  metric(d,'Osoby z podpowiedzią',m.usedHint+' / '+m.started);
  metric(d,'Otwarte poziomy podpowiedzi',m.hintLevels);
  const stages=Object.entries(m.lastStages);
  if(stages.length){const b=e('details');b.append(e('summary','Gdzie przerwano naukę?'));const list=e('ul');for(const [stage,count] of stages)list.append(e('li',Number(stage)===0?'Przed zaliczeniem etapu 1: '+count:'Po etapie '+stage+': '+count));b.append(list);cell.append(b);}
  grid.append(cell);
 }
}
async function load(){
 button.disabled=true;range.disabled=true;status.textContent='Ładowanie raportu…';
 try{
  const result=await genesisPaidAccess.rpc('genesis_training_quality_report',{p_days:Number(range.value)});
  rows=result.missions;render();
  status.textContent=rows.some(x=>x.started)?'Raport z ostatniego okresu: '+result.days+' dni.':'Nie zebrano jeszcze nowych rozpoczęć w tym okresie.';
 }catch(err){
  rows=[];render();status.textContent=err.message||'Raport jest niedostępny.';
 }finally{button.disabled=false;range.disabled=false;}
}
button.onclick=load;range.onchange=load;search.oninput=render;load();
})();
