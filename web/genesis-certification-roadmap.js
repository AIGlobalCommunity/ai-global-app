(() => {
  const toolbar = document.querySelector('[data-filters]');
  if (!toolbar) return;
  const buttons = [...toolbar.querySelectorAll('button[data-filter]')];
  const lanes = [...document.querySelectorAll('[data-lane]')];
  const list = document.querySelector('.lanes');
  const status = toolbar.querySelector('[data-result]');
  toolbar.hidden = false;
  toolbar.addEventListener('click', event => {
    const button = event.target.closest('button[data-filter]');
    if (!button || !toolbar.contains(button)) return;
    const type = button.dataset.filter;
    if (type !== 'all' && !lanes.some(lane => lane.dataset.lane === type)) return;
    for (const candidate of buttons) candidate.setAttribute('aria-pressed', String(candidate === button));
    for (const lane of lanes) lane.hidden = type !== 'all' && lane.dataset.lane !== type;
    list.classList.toggle('filtered', type !== 'all');
    status.textContent = type === 'all' ? 'Widoczne 4 dziedziny pracy.' : 'Wybrano dziedzinę: ' + button.textContent + '.';
  });
})();
