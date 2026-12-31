// ---------- PortPeek demos ----------
(function () {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const esc = s => s.replace(/[&<>]/g, m => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[m]));

  // hero: type a port, see who has it, free it
  const typed = document.getElementById('typed'), list = document.getElementById('results');
  const scenes = [
    { q: '8080', free: '8080', rows: [{ p: ':8080', n: 'java', s: 'pid 4312 · you · all interfaces', sel: 1 }] },
    { q: '3000', free: '3000', rows: [{ p: ':3000', n: 'node', s: 'pid 9120 · you · localhost', sel: 1 }, { p: ':3001', n: 'node', s: 'pid 9144 · you · localhost' }] },
    { q: '5432', free: '5432', rows: [{ p: ':5432', n: 'postgres', s: 'pid 611 · you · localhost', sel: 1 }] }
  ];
  (async function run() {
    for (let i = 0; ; i = (i + 1) % scenes.length) {
      const sc = scenes[i]; typed.textContent = ''; list.innerHTML = '';
      for (const ch of sc.q) { typed.textContent += ch; await sleep(130); }
      await sleep(250);
      list.innerHTML = sc.rows.map((r, n) => `<li class="${r.sel ? 'sel' : ''}" style="animation-delay:${n * 90}ms"><span class="ic wide">${r.p}</span><div class="t">${esc(r.n)}<small>${esc(r.s)}</small></div>${r.sel ? '<span class="act">Free port</span>' : ''}</li>`).join('');
      await sleep(1800);
      const first = list.querySelector('li.sel');
      if (first) { first.classList.add('gone'); await sleep(700); list.insertAdjacentHTML('afterbegin', `<li class="ok">Port ${sc.free} is free ✓</li>`); }
      await sleep(2300);
    }
  })();

  // playground
  const BASE = [
    { port: 3000, proc: 'node', pid: 9120, user: 'you', note: 'localhost' },
    { port: 5432, proc: 'postgres', pid: 611, user: 'you', note: 'localhost' },
    { port: 6379, proc: 'redis-server', pid: 702, user: 'you', note: 'localhost' },
    { port: 8080, proc: 'java', pid: 4312, user: 'you', note: 'all interfaces' },
    { port: 443, proc: 'nginx', pid: 88, user: 'root', note: 'all interfaces' }
  ];
  let data = BASE.map(x => ({ ...x }));
  const inp = document.getElementById('q'), rows = document.getElementById('rows'), verdict = document.getElementById('verdict'), toast = document.getElementById('toast');
  const matches = (d, q) => q && (String(d.port) === q || d.proc.toLowerCase().includes(q));

  function render() {
    const q = inp.value.trim().toLowerCase();
    rows.innerHTML = '';
    data.forEach(d => {
      const tr = document.createElement('tr'); if (matches(d, q)) tr.className = 'hl'; tr.dataset.port = d.port;
      tr.innerHTML = `<td>:${d.port}</td><td>${d.proc}<br><small style="color:var(--muted)">pid ${d.pid} · ${d.note}</small></td><td>${d.user}</td><td></td>`;
      const b = document.createElement('button'); b.className = 'mini-btn';
      if (d.user === 'you') { b.textContent = 'Free port'; b.onclick = () => free(d, tr); } else { b.textContent = 'Needs admin'; b.disabled = true; b.title = 'Owned by root: use sudo in Terminal'; }
      tr.lastElementChild.appendChild(b); rows.appendChild(tr);
    });
    verdict.className = 'verdict'; verdict.textContent = '';
    if (!q) { verdict.textContent = 'Type a port number (like 8080) or a process name.'; return; }
    if (/^\d+$/.test(q)) {
      const hit = data.find(d => String(d.port) === q);
      if (hit) { verdict.className = 'verdict used'; verdict.textContent = `Port ${q} is used by ${hit.proc} (pid ${hit.pid}, owner ${hit.user}, ${hit.note}).`; }
      else { verdict.className = 'verdict free'; verdict.textContent = `Port ${q} is free ✓`; }
    } else {
      const hits = data.filter(d => d.proc.toLowerCase().includes(q));
      if (hits.length) { verdict.className = 'verdict used'; verdict.textContent = hits.map(h => `${h.proc} listens on :${h.port}`).join(' · '); }
      else { verdict.textContent = `Nothing called “${inp.value.trim()}” is listening.`; }
    }
  }
  function free(d, tr) {
    toast.textContent = `Sent SIGTERM to ${d.proc} (pid ${d.pid}). Port ${d.port} is free ✓`;
    tr.classList.add('out');
    setTimeout(() => { data = data.filter(x => x.port !== d.port); render(); }, 550);
  }
  inp.addEventListener('input', render);
  document.querySelectorAll('[data-q]').forEach(b => b.onclick = () => { inp.value = b.dataset.q; toast.textContent = ''; render(); });
  document.getElementById('reset').onclick = () => { data = BASE.map(x => ({ ...x })); toast.textContent = ''; render(); };
  render();
})();
