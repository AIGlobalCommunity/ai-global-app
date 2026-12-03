(() => {
  const panel=document.getElementById('lab');
  document.addEventListener('genesis:mission',async ({detail})=>{
    const mission=Number(detail.mission);
    const solo=!!detail.arena;
    const owner=panel.dataset.integrityOperation=crypto.randomUUID();
    const mark=genesisIntegrity.attach(panel,{mission:(solo?'Single ':'OP')+mission,charge:async id=>{
      const delta=await genesisPaidAccess.rpc(solo?'genesis_solo_copy':'genesis_campaign_copy_attempt',
        {p_mission:mission,p_event:id,...(solo?{p_mode:'single'}:{})});
      if(delta<0)document.dispatchEvent(new Event('genesis:copy-score'));
      return delta;
    }});
    try{
      const operator=await genesisPaidAccess.rpc('genesis_integrity_operator',{});
      if(typeof operator==='string' && panel.dataset.integrityOperation===owner)mark.textContent=mark.textContent.replace(/^Operator [^·]+/,'Operator '+operator+' ');
    }catch{}

  });
  document.addEventListener('genesis:mission-closed',()=>{delete panel.dataset.integrityOperation;genesisIntegrity.detach(panel)});
})();
