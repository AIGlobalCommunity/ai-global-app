(() => {
  'use strict';
  let banner;
  window.genesisAnswerFeedback = (reply, accepted, label = 'odpowiedź') => {
    banner?.remove();
    const neutral = reply.replayed ? 'Próbę już rozliczono'
      : reply.completed && accepted == null ? 'Misja już ukończona'
      : reply.stale ? 'Etap już się zmienił'
      : reply.invalid ? 'Sprawdź format odpowiedzi'
      : reply.reviewWait ? 'Oczekiwanie na recenzję'
      : reply.burned && reply.scoreDelta == null ? 'Misja zablokowana'
      : reply.scoredAttempt === false ? 'Próba bez nowego rozliczenia' : '';
    if (!neutral && typeof accepted !== 'boolean') return;
    const points = neutral ? 0 : reply.scoreDelta;
    banner = document.createElement('aside');
    banner.className = 'genesis-answer-feedback';
    banner.dataset.verdict = neutral ? 'info' : accepted ? 'correct' : 'wrong';
    const message = document.createElement('strong');
    message.setAttribute('role','status');
    message.setAttribute('aria-live','polite');
    message.setAttribute('aria-atomic','true');
    const close = document.createElement('button');
    close.type = 'button';
    close.setAttribute('aria-label','Zamknij komunikat o wyniku');
    close.textContent = '×';
    close.onclick = () => banner.remove();
    banner.append(message,close);
    (document.fullscreenElement || document.querySelector('dialog[open]') || document.body).append(banner);
    if (banner.showPopover) {
      banner.setAttribute('popover','manual');
      banner.showPopover();
    }
    const verdict = neutral || (accepted ? '✓ Poprawna ' : '✕ Błędna ') + label;
    const amount = !Number.isFinite(points) ? 'Zmiana punktów niedostępna'
      : (points > 0 ? '+' : points < 0 ? '−' : '') + Math.abs(points).toLocaleString('pl-PL') + ' pkt';
    const remaining = !neutral && Number.isInteger(reply.attemptsRemaining)
      ? reply.burned ? ' · Misja spalona' : ' · Pozostałe próby: ' + reply.attemptsRemaining + '/3' : '';
    message.textContent = verdict + ' · ' + amount + remaining;
  };
})();
