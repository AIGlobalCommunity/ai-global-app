window.genesisManifestInspector=function(files){
 const panel=document.createElement('section'),button=document.createElement('button'),output=document.createElement('pre');
 button.type='button';button.textContent='Oblicz SHA-256 · payload.txt (UTF-8, z końcowym LF)';
 button.onclick=async()=>{try{const bytes=new TextEncoder().encode(files['payload.txt']);const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));output.textContent=Array.from(hash,x=>x.toString(16).padStart(2,'0')).join('')}catch{output.textContent='Obliczenie skrótu nie powiodło się.'}};
 output.setAttribute('role','status');panel.append(button,output);return panel;
};
