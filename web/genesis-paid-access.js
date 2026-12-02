(()=>{'use strict';
const api='https://gjnddmurmegbklvedhnp.supabase.co',apikey='sb_publishable_Ty3Beae5ztODv0MM3Z_HDA_WEGwOyLP';
const accountKeys=['sb-gjnddmurmegbklvedhnp-auth-token','supabase.auth.token'];
const loginMessage='Sesja wygasła. Zaloguj się ponownie w zakładce Konto i wróć do gry.';
function session(keys=accountKeys){
 for(const key of keys){
  try{const record=JSON.parse(localStorage.getItem(key)),data=record?.currentSession||record;
   if(data?.access_token)return {key,record,data};
  }catch{}
 }
}
function expiry(data){
 let exp=Number(data.expires_at)||Infinity;
 try{const payload=data.access_token.split('.')[1].replace(/-/g,'+').replace(/_/g,'/');
  exp=Math.min(exp,Number(JSON.parse(atob(payload)).exp)||Infinity);
 }catch{}
 return exp;
}
const pending=new Map();
async function access(keys=accountKeys,rejected=null){
 const old=session(keys);if(!old)return null;
 const due=data=>data.access_token===rejected||expiry(data)<=Date.now()/1000+30;
 if(!due(old.data))return old.data.access_token;
 async function refresh(){
  const current=session(keys);if(!current)throw Error(loginMessage);
  if(!due(current.data))return current.data.access_token;
  if(!current.data.refresh_token)throw Error(loginMessage);
  const response=await fetch(api+'/auth/v1/token?grant_type=refresh_token',{method:'POST',headers:{apikey,'Content-Type':'application/json'},body:JSON.stringify({refresh_token:current.data.refresh_token})});
  if(!response.ok)throw Error(response.status===400||response.status===401?loginMessage:'Nie udało się odnowić sesji. Spróbuj ponownie.');
  const next=await response.json();if(!next.access_token)throw Error(loginMessage);
  const latest=session(keys);
  if(latest?.data.access_token!==current.data.access_token)throw Error('Sesja zmieniła się. Otwórz tryb ponownie.');
  const updated={...current.data,...next};
  if(!next.expires_at)updated.expires_at=next.expires_in?Date.now()/1000+next.expires_in:null;
  localStorage.setItem(current.key,JSON.stringify(current.record.currentSession?{...current.record,currentSession:updated}:updated));
  return next.access_token;
 }
 if(!pending.has(old.key)){
  const task=navigator.locks?navigator.locks.request('lock:'+old.key,refresh):refresh();
  pending.set(old.key,task.finally(()=>pending.delete(old.key)));
 }
 return pending.get(old.key);
}
async function request(name,body,keys=accountKeys,anonymous=false){
 let jwt=anonymous?null:await access(keys);
 if(!jwt&&!anonymous)throw Error('Zaloguj się w zakładce Konto, aby wejść do gry.');
 const send=()=>fetch(api+'/rest/v1/rpc/'+name,{method:'POST',headers:{apikey,...(jwt?{Authorization:'Bearer '+jwt}:{}),'Content-Type':'application/json'},body:JSON.stringify(body)});
 let response=await send();
 if(jwt&&response.status===401){
  const error=await response.clone().json().catch(()=>({}));
  if(/jwt expired|token has expired/i.test(error.message||'')){
   jwt=await access(keys,jwt);if(!jwt)throw Error(loginMessage);response=await send();
   if(response.status===401)throw Error(loginMessage);
  }
 }
 return response;
}
async function rpc(name,body){const response=await request(name,body);const result=await response.json();if(!response.ok)throw Error(result.message||'Błąd serwera');return result}
window.genesisSession={access,request};
async function enter(mode){const status=await rpc('genesis_mode_access',{p_mode:mode});if(status.owned)return true;const label='gry';if(status.balance<1000)throw Error('Dostęp do '+label+' kosztuje 1000 GCO. Twoje saldo: '+status.balance+' GCO.');if(!window.confirm('Odblokować dostęp do '+label+' za 1000 GCO '+'na miesiąc'+'? Saldo przed zakupem: '+status.balance+' GCO.'))return false;return (await rpc('genesis_mode_access',{p_mode:mode,p_purchase:true})).owned}
let pass;
function paint(){
 const label=document.getElementById('single-time'),renew=document.getElementById('single-renew');
 if(!label||!renew)return;
 const left=Math.max(0,Math.ceil((Date.parse(pass?.expires_at)-Date.now())/1000))||0;
 label.textContent=left?'Pozostało '+Math.floor(left/86400)+' dni '+[Math.floor(left/3600)%24,Math.floor(left/60)%60,left%60].map(v=>String(v).padStart(2,'0')).join(':'):'Dostęp na miesiąc · 1000 GCO';
 renew.hidden=false;renew.textContent=left?'Przedłuż o miesiąc · 1000 GCO':'Kup dostęp na miesiąc · 1000 GCO';
}
function paintBalance(){const balance=document.getElementById('balance');if(balance&&Number.isFinite(pass?.balance))balance.textContent=pass.balance.toLocaleString('pl-PL')+' GCO'}
async function status(){if(session())pass=await rpc('genesis_single_access',{});else pass=null;paintBalance();paint()}
function setup(){
 const renew=document.getElementById('single-renew');if(!renew)return;
 renew.onclick=async()=>{if(!confirm('Dodać miesiąc dostępu do gry za 1000 GCO?'))return;
 renew.disabled=true;try{pass=await rpc('genesis_single_access',{p_purchase:true,p_expected:pass?.expires_at||null});paintBalance();paint()}catch(e){alert(e.message)}finally{renew.disabled=false}};
 status().catch(()=>{});setInterval(paint,1000);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',setup);else setup();
window.genesisPaidAccess={async enter(mode){const ok=await enter(mode);if(ok)await status();return ok},rpc};
})();