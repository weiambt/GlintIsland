const toggle = document.querySelector('#toggle');
const island = document.querySelector('#island');
const rows = document.querySelector('#rows');
const tasks = document.querySelectorAll('.task');
toggle.addEventListener('click', () => {
  rows.hidden = !rows.hidden;
  island.classList.toggle('compact', rows.hidden);
  toggle.setAttribute('aria-expanded', String(!rows.hidden));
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
