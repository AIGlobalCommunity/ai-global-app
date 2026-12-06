(() => {
  'use strict';
  let banner, bannerContext;
  window.genesisDismissAnswerFeedback=(context)=>{if(!context||context===bannerContext){banner?.remove();banner=null;bannerContext=null;}};
  document.addEventListener('genesis:mission',()=>window.genesisDismissAnswerFeedback());
  document.addEventListener('genesis:mission-closed',()=>window.genesisDismissAnswerFeedback());
  const number = new Intl.NumberFormat('pl-PL');
  const element = (tag, cls, value) => {
    const node = document.createElement(tag);
    node.className = cls;
    if (value) node.textContent = value;
    return node;
  };
  window.genesisAnswerFeedback = (reply, accepted, context = 'campaign-stage') => {
    banner?.remove();
    const isFlag = context.endsWith('-flag');
    const isTraining = context.startsWith('campaign-');
    const isCopy = context === 'single-copy';
    const neutral = reply.replayed ? ['Próba już rozliczona','Ponowne wysłanie nie zmieniło punktów.']
      : reply.completed && accepted == null ? [isTraining?'Zadanie już zaliczone':'Misja już ukończona','Nie przyznano punktów ponownie.']
      : reply.stale ? ['Etap już się zmienił','Sprawdź aktualne zadanie. Ta próba nie zmieniła punktów.']
      : reply.invalid ? ['Sprawdź format odpowiedzi','Odpowiedź nie została oceniona. Nie odjęto punktów.']
      : reply.reviewWait ? ['Oczekiwanie na recenzję','Ten etap musi zatwierdzić inna osoba z drużyny.']
      : reply.burned && reply.scoreDelta == null ? ['Misja zablokowana','Limit trzech błędów został wykorzystany.']
      : reply.scoredAttempt === false ? ['Bez nowego rozliczenia','Ta próba nie zmieniła punktów.'] : null;
    if (!neutral && typeof accepted !== 'boolean') return;

    const points = neutral ? 0 : reply.scoreDelta;
    const known = Number.isFinite(points);
    const verdict = neutral ? 'info' : accepted ? 'correct' : 'wrong';
    const title = neutral ? neutral[0] : isCopy ? 'Kopiowanie zablokowane' : accepted
      ? isFlag ? 'Poprawna flaga' : 'Poprawna odpowiedź'
      : isFlag ? 'Błędna flaga' : 'Błędna odpowiedź';
    let reason;
    if (neutral) reason = neutral[1];
    else if (!known) reason = 'Nie udało się potwierdzić zmiany punktów.';
    else if (accepted && points > 0) reason = context === 'single-stage' ? 'Punkty za ukończenie misji.'
      : isFlag ? 'Punkty za zatwierdzenie flagi końcowej.' : 'Punkty za zaliczenie etapu.';
    else if (isCopy && points < 0) reason = 'Kara za próbę skopiowania chronionego materiału.';
    else if (!accepted && points < 0) reason = context === 'single-stage'
      ? 'Kara za błędną odpowiedź: 35% wartości misji.'
      : context === 'campaign-stage' ? 'Kara za błędną odpowiedź: 30% wartości etapu, do limitu zadania.'
      : isFlag ? 'Kara za błędną flagę.' : 'Kara za błędną odpowiedź na tym etapie.';
    else if (accepted && points === 0) reason = context === 'single-stage'
      ? reply.completed ? 'Nie przyznano punktów ponownie.' : 'Etap zaliczony. Punkty otrzymasz po ukończeniu misji.'
      : reply.flag && !isFlag ? 'Etap zaliczony. Zatwierdź flagę, aby '+(isTraining?'zaliczyć zadanie.':'ukończyć misję.')
      : 'Odpowiedź zaliczona. Wynik się nie zmienił.';
    else if (!accepted && Number.isInteger(reply.attemptsRemaining))
      reason = reply.burned ? 'Trzeci błąd. Misja spalona, zdobyte punkty zostają.'
        : 'Wykorzystano jedną próbę drużyny. Zdobyte punkty zostają.';
    else if (!accepted && points === 0 && context === 'campaign-stage') reason = 'Osiągnięto limit kar punktowych tego zadania.';
    else reason = 'Oceniono tę próbę bez zmiany punktów.';

    const box = element('aside','genesis-answer-feedback');
    banner = box;bannerContext=context;
    box.dataset.verdict = verdict;
    box.dataset.impact = !known || points === 0 ? 'none' : points > 0 ? 'gain' : 'loss';
    const body = element('div','genesis-feedback-body');
    body.setAttribute('role','status');
    body.setAttribute('aria-live','polite');
    body.setAttribute('aria-atomic','true');
    const close = element('button','genesis-feedback-close','×');
    close.type = 'button';
    close.setAttribute('aria-label','Zamknij komunikat o wyniku');
    close.onclick = () => box.remove();
    box.append(body,close);
    (document.fullscreenElement || document.querySelector('dialog[open]') || document.body).append(box);
    if (box.showPopover) {
      box.setAttribute('popover','manual');
      try { box.showPopover(); } catch { box.removeAttribute('popover'); }
    }

    const row = element('div','genesis-feedback-top');
    const verdictNode = element('div','genesis-feedback-verdict');
    const icon = element('span','genesis-feedback-icon',neutral ? 'i' : accepted ? '✓' : '×');
    icon.setAttribute('aria-hidden','true');
    verdictNode.append(icon,element('strong','genesis-feedback-title',title));
    const impact = element('div','genesis-feedback-impact');
    impact.append(element('span','genesis-feedback-impact-label',!known ? 'Zmiana wyniku'
      : points > 0 ? 'Dodane punkty' : points < 0 ? 'Odjęte punkty' : 'Bez zmiany punktów'));
    impact.append(element('strong','genesis-feedback-points',!known ? 'Brak danych'
      : (points > 0 ? '+' : points < 0 ? '−' : '') + number.format(Math.abs(points)) + ' pkt'));
    row.append(verdictNode,impact);
    body.append(row,element('p','genesis-feedback-reason',reason));
    const direction = verdict === 'wrong' ? window.genesisTrainingDirection?.(reply,context) : null;
    if (direction) {
      body.append(element('p','genesis-feedback-reason','Co sprawdzić: '+direction[0]+'. '+direction[1]));
      const brief=document.getElementById('brief');
      if(brief){
        const back=element('button','genesis-feedback-back','Wróć do odprawy');
        back.type='button';
        back.onclick=()=>{box.remove();brief.tabIndex=-1;brief.focus({preventScroll:true});brief.scrollIntoView({block:'center'});};
        body.append(back);
      }
    }
    if (verdict === 'wrong' && Number.isInteger(reply.attemptsRemaining)) {
      body.append(element('p','genesis-feedback-attempts','Pozostałe próby drużyny: ' + reply.attemptsRemaining + '/3'));
    }
  };
})();
