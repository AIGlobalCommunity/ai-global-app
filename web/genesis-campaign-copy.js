(() => {
  const panel = document.getElementById('lab');
  const notice = document.createElement('p');
  notice.setAttribute('role', 'status');
  const rule = 'Materiały misji są chronione. Próba kopiowania lub wycinania kosztuje 10 pkt, najwyżej raz na 10 sekund. Własne odpowiedzi i gotową flagę możesz kopiować.';
  let mission = null;
  document.addEventListener('genesis:mission', ({detail}) => {
    mission = detail.arena ? null : detail.mission;
    notice.hidden = !mission;
    notice.textContent = rule;
    panel.prepend(notice);
  });
  document.addEventListener('genesis:mission-closed', () => { mission = null; });
  async function protect(event) {
    if (!mission || panel.hidden || !event.isTrusted) return;
    if (event.target.closest('input,textarea,[contenteditable=true]')) return;
    const selection = window.getSelection();
    if (!selection.rangeCount || !selection.toString().trim() ||
        !selection.getRangeAt(0).intersectsNode(panel) ||
        /^GENESIS\{[a-z0-9_-]+\}$/i.test(selection.toString().trim())) return;
    event.preventDefault();
    const current = mission;
    notice.textContent = 'Kopiowanie zablokowane.';
    try {
      const delta = await genesisPaidAccess.rpc('genesis_campaign_copy_attempt', {
        p_mission: current, p_event: crypto.randomUUID()
      });
      if (current === mission) notice.textContent = delta === -10
        ? 'Próba kopiowania materiałów misji. Zapisano −10 pkt.'
        : 'Kopiowanie zablokowane bez dodatkowej kary.';
      if (delta === -10 && current === mission) document.dispatchEvent(new Event('genesis:copy-score'));
    } catch {
      if (current === mission) notice.textContent = 'Kopiowanie zablokowane. Brak potwierdzenia aktualnej punktacji.';
    }
  }
  for (const type of ['copy', 'cut']) document.addEventListener(type, protect);
})();
