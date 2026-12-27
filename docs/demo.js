const toggle = document.querySelector('#toggle');
const island = document.querySelector('#island');
const rows = document.querySelector('#rows');
const tasks = document.querySelectorAll('.task');
let timer;
let automatic = false;
function openIsland(open) {
  clearTimeout(timer);
  island.classList.remove('peek');
  island.classList.toggle('compact', !open);
  rows.hidden = !open;
  toggle.setAttribute('aria-expanded', String(open));
}
toggle.addEventListener('click', () => {
  automatic = false;
  openIsland(rows.hidden);
});
island.addEventListener('pointerenter', event => {
  if (event.pointerType !== 'mouse') return;
  clearTimeout(timer);
  if (!rows.hidden) return;
  island.classList.add('peek');
  timer = setTimeout(() => {
    automatic = true;
    openIsland(true);
  }, 210);
});
island.addEventListener('pointerleave', () => {
  clearTimeout(timer);
  island.classList.remove('peek');
  if (automatic) timer = setTimeout(() => openIsland(false), 340);
});
for (const selected of tasks) {
  selected.addEventListener('click', () => {
    const opening = selected.getAttribute('aria-expanded') === 'false';
    for (const task of tasks) {
      const show = task === selected && opening;
      task.setAttribute('aria-expanded', String(show));
      task.querySelector('.reply').hidden = !show;
      task.querySelector('small').hidden = show;
    }
  });
}
