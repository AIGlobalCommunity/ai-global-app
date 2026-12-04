(() => {
  const regions = new WeakMap();
  const free = 'input,textarea,[contenteditable]:not([contenteditable=false]),[data-copy-allowed],#output,#cmdform';
  function session() {
    try {
      let id = sessionStorage.getItem('genesis.integrity.session');
      if (!id) sessionStorage.setItem('genesis.integrity.session', id = crypto.randomUUID());
      return id.slice(0,8);
    } catch { return crypto.randomUUID().slice(0,8); }
  }
  const sessionId = session();
  function attach(panel, {mission, operator, team, charge, copyPenalty=10, onCopyResult}) {
    const status = document.createElement('p');
    status.setAttribute('role','status');
    const mark = document.createElement('small');
    mark.style.overflowWrap='anywhere';
    mark.textContent = ['Operator '+(operator || sessionId),mission,'Sesja '+sessionId,team && 'Drużyna '+team].filter(Boolean).join(' · ');
    const rule = document.createElement('div');
    rule.dataset.copyAllowed='';
    rule.append(mark,status);
    const previous=regions.get(panel);
    previous?.rule.remove();
    status.textContent = charge ? 'Ochrona materiałów · próba kopiowania: do −'+copyPenalty+' pkt raz na 10 s. Możesz kopiować własne odpowiedzi, flagę i tekst terminala.' : 'Ochrona materiałów · kopiowanie zablokowane bez kary.';
    panel.prepend(rule);
    panel.dataset.integrityRegion='';
    regions.set(panel,{charge,status,rule,onCopyResult});return mark;
  }
  function detach(panel) {
    if (!panel) return;
    regions.get(panel)?.rule.remove();
    regions.delete(panel); delete panel.dataset.integrityRegion;
  }
  async function protect(event) {
    if (!event.isTrusted || event.target.closest?.(free)) return;
    const selection=window.getSelection();
    if (!selection?.rangeCount || !selection.toString().trim() || /^GENESIS\{[a-z0-9_-]+\}$/i.test(selection.toString().trim())) return;
    const range=selection.getRangeAt(0);
    const node=range.commonAncestorContainer;
    const parent=node.nodeType===1?node:node.parentElement;
    let root=parent?.closest('[data-integrity-region]');
    if(!root)root=Array.from(document.querySelectorAll('[data-integrity-region]')).find(el=>!el.closest('[hidden]') && range.intersectsNode(el));
    const policy=regions.get(root);
    if (!policy || root.closest('[hidden]') || parent?.closest(free)) return;
    event.preventDefault();
    policy.status.textContent='Kopiowanie materiału zostało zablokowane.';
    if (!policy.charge) return;
    try {
      const result=await policy.charge(crypto.randomUUID());
      const points=Number(result?.points ?? result);
      const pending=Number(result?.pending || 0);
      policy.status.textContent='Kopiowanie zablokowane. '+(points<0?'Zapisano '+points+' pkt. ':'Bez dodatkowego odpisu. ')+(pending?'Do rozliczenia z kolejnych punktów: '+pending+' pkt.':'');
      policy.onCopyResult?.(points);
    } catch { policy.status.textContent='Kopiowanie zablokowane. Serwer nie potwierdził rozliczenia.'; }
  }
  for(const name of ['copy','cut','dragstart'])document.addEventListener(name,protect);
  window.genesisIntegrity={attach,detach};
})();
