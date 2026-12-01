(()=>{'use strict';
function sessionToken(){for(const key of ['sb-gjnddmurmegbklvedhnp-auth-token','supabase.auth.token']){try{const value=JSON.parse(localStorage.getItem(key));const token=value?.access_token||value?.currentSession?.access_token;if(token)return token}catch{}}return null}
async function rpc(name,body){const token=sessionToken();if(!token)throw Error('Zaloguj się w zakładce Konto, aby sprawdzić dostęp.');const response=await fetch('https://gjnddmurmegbklvedhnp.supabase.co/rest/v1/rpc/'+name,{method:'POST',headers:{apikey:'sb_publishable_Ty3Beae5ztODv0MM3Z_HDA_WEGwOyLP',Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(body)});const result=await response.json();if(!response.ok)throw Error(result.message||'Nie udało się sprawdzić dostępu.');return result}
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
async function status(){if(sessionToken())pass=await rpc('genesis_single_access',{});else pass=null;paintBalance();paint()}
function setup(){
 const renew=document.getElementById('single-renew');if(!renew)return;
 renew.onclick=async()=>{if(!confirm('Dodać miesiąc dostępu do gry za 1000 GCO?'))return;
 renew.disabled=true;try{pass=await rpc('genesis_single_access',{p_purchase:true,p_expected:pass?.expires_at||null});paintBalance();paint()}catch(e){alert(e.message)}finally{renew.disabled=false}};
 status().catch(()=>{});setInterval(paint,1000);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',setup);else setup();
window.genesisPaidAccess={async enter(mode){const ok=await enter(mode);if(ok)await status();return ok},rpc};
})();