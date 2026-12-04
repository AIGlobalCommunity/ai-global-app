(()=>{'use strict';
const memory=new Map();
async function fingerprint(answer) {
 const text=String(answer);
 const digest=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(text));
 return Array.from(new Uint8Array(digest),n=>n.toString(16).padStart(2,'0')).join('');
}
window.genesisAnswerAttempt=async(scope,answer,submit)=>{
 const key='genesis.attempt.v1:'+scope;
 let mark, persistent=true;
 try{mark=await fingerprint(answer);}catch{mark=String(answer);persistent=false;}
 let saved=memory.get(key);
 if(persistent){try{saved=JSON.parse(sessionStorage.getItem(key))||saved}catch{}}
 const pending=saved?.mark===mark?saved:{mark,id:crypto.randomUUID()};
 memory.set(key,pending);
 if(persistent){try{sessionStorage.setItem(key,JSON.stringify(pending))}catch{}}
 const result=await submit(pending.id);
 if(memory.get(key)?.id===pending.id)memory.delete(key);
 if(persistent){try{if(JSON.parse(sessionStorage.getItem(key))?.id===pending.id)sessionStorage.removeItem(key)}catch{}}
 return result;
};
})();
