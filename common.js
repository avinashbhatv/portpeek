// ---------- theme ----------
const root = document.documentElement;
document.getElementById('theme').onclick = () => {
  const next = root.dataset.theme === 'dark' ? 'light' : 'dark';
  root.dataset.theme = next;
  try { localStorage.setItem('cb-theme', next); } catch (e) {}
};

// ---------- neural background ----------
(function () {
  const c = document.getElementById('neurons'), ctx = c.getContext('2d');
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  let w, h, nodes = [];
  const resize = () => {
    w = c.width = innerWidth; h = c.height = innerHeight;
    nodes = Array.from({ length: Math.min(70, Math.round(w * h / 22000)) }, () => ({
      x: Math.random() * w, y: Math.random() * h, vx: (Math.random() - .5) * .25, vy: (Math.random() - .5) * .25
    }));
  };
  let mx = -999, my = -999;
  addEventListener('mousemove', e => { mx = e.clientX; my = e.clientY; });
  addEventListener('resize', resize); resize();
  (function tick() {
    ctx.clearRect(0, 0, w, h);
    const dark = root.dataset.theme !== 'light';
    const cv = n => getComputedStyle(root).getPropertyValue(n).trim().split(/\s+/).join(',');
    const A = cv('--ar'), B = cv('--br');
    ctx.fillStyle = 'rgba(' + (dark ? B : A) + ',.8)';
    for (const n of nodes) {
      n.x += n.vx; n.y += n.vy;
      if (n.x < 0 || n.x > w) n.vx *= -1;
      if (n.y < 0 || n.y > h) n.vy *= -1;
    }
    for (let i = 0; i < nodes.length; i++) {
      for (let j = i + 1; j < nodes.length; j++) {
        const dx = nodes[i].x - nodes[j].x, dy = nodes[i].y - nodes[j].y, d = Math.hypot(dx, dy);
        if (d < 140) { ctx.beginPath();
          ctx.strokeStyle = 'rgba(' + (dark ? '140,150,255' : A) + ',' + (0.35 * (1 - d / 140)) + ')';
          ctx.moveTo(nodes[i].x, nodes[i].y); ctx.lineTo(nodes[j].x, nodes[j].y); ctx.stroke(); }
      }
      const md = Math.hypot(nodes[i].x - mx, nodes[i].y - my);
      if (md < 170) { ctx.beginPath(); ctx.strokeStyle = 'rgba(' + B + ',' + (0.6 * (1 - md / 170)) + ')'; ctx.moveTo(nodes[i].x, nodes[i].y); ctx.lineTo(mx, my); ctx.stroke(); }
      ctx.beginPath(); ctx.arc(nodes[i].x, nodes[i].y, md < 170 ? 3 : 1.8, 0, 7); ctx.fill();
    }
    requestAnimationFrame(tick);
  })();
})();

// ---------- copy checksum ----------
(function () {
  const b = document.getElementById('copySha'), c = document.getElementById('sha');
  if (!b) return;
  b.onclick = async () => { try { await navigator.clipboard.writeText(c.textContent.trim()); b.textContent = 'Copied'; setTimeout(() => b.textContent = 'Copy', 1400); } catch (e) {} };
})();


// ---------- motion: headline words, reveal on scroll, counters, progress, tilt ----------
(function () {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // headline: reveal word by word
  const h1 = document.querySelector('h1.headline');
  if (h1 && !reduce) {
    let n = 0;
    (function walk(node) {
      [...node.childNodes].forEach(ch => {
        if (ch.nodeType === 3) {
          const frag = document.createDocumentFragment();
          ch.textContent.split(/(\s+)/).forEach(part => {
            if (!part.trim()) { frag.appendChild(document.createTextNode(part)); return; }
            const w = document.createElement('span'); w.className = 'word'; w.textContent = part;
            w.style.setProperty('--wd', (150 + n++ * 110) + 'ms'); frag.appendChild(w);
          });
          ch.replaceWith(frag);
        } else if (ch.nodeType === 1 && ch.classList.contains('grad')) {
          ch.classList.add('word'); ch.style.setProperty('--wd', (150 + n++ * 110) + 'ms');   // gradient word animates as one piece
        } else if (ch.nodeType === 1 && ch.tagName !== 'BR') walk(ch);
      });
    })(h1);
  }

  // reveal on scroll (with a little stagger inside grids)
  const targets = document.querySelectorAll('.block > h2, .block > .sub, .block > .mini, .play, .split > div, .card, .diff, .checks li, .steps li, details, .stat, .dl > *, .code');
  targets.forEach(el => {
    el.classList.add('reveal');
    const sibs = el.parentElement ? [...el.parentElement.children].filter(c => c.classList.contains('card') || c.classList.contains('stat')) : [];
    const i = sibs.indexOf(el); if (i > 0) el.style.setProperty('--d', (i % 3) * 110 + 'ms');
  });
  const io = new IntersectionObserver(es => es.forEach(e => {
    if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target);
      if (e.target.classList.contains('stat')) count(e.target.querySelector('b')); }
  }), { threshold: 0.15, rootMargin: '0px 0px -6% 0px' });
  targets.forEach(el => io.observe(el));
  if (reduce) targets.forEach(el => el.classList.add('in'));

  // count-up numbers
  function count(el) {
    const end = +el.dataset.count, suf = el.dataset.suffix || '';
    if (reduce || end === 0) { el.textContent = end + suf; return; }
    const t0 = performance.now(), dur = 1400;
    (function step(t) {
      const p = Math.min(1, (t - t0) / dur), e = 1 - Math.pow(1 - p, 3);
      el.textContent = Math.round(end * e) + suf;
      if (p < 1) requestAnimationFrame(step);
    })(t0);
  }

  // scroll progress bar
  const bar = document.getElementById('progress');
  const onScroll = () => { const h = document.documentElement; bar.style.width = (100 * h.scrollTop / Math.max(1, h.scrollHeight - h.clientHeight)) + '%'; };
  addEventListener('scroll', onScroll, { passive: true }); onScroll();

  if (reduce) return;

  // hero popup follows the pointer in 3D
  const hero = document.querySelector('.hero'), popup = document.querySelector('.popup');
  if (hero && popup) {
    hero.addEventListener('mousemove', e => {
      const r = hero.getBoundingClientRect();
      const x = (e.clientX - r.left) / r.width - 0.5, y = (e.clientY - r.top) / r.height - 0.5;
      popup.style.setProperty('--ry', (x * 10) + 'deg'); popup.style.setProperty('--rx', (-y * 8) + 'deg');
    });
    hero.addEventListener('mouseleave', () => { popup.style.setProperty('--ry', '0deg'); popup.style.setProperty('--rx', '0deg'); });
  }

  // feature cards: spotlight + tilt
  document.querySelectorAll('.card').forEach(c => {
    c.addEventListener('mousemove', e => {
      const r = c.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
      c.style.setProperty('--mx', x + 'px'); c.style.setProperty('--my', y + 'px');
      c.style.setProperty('--ty', ((x / r.width - 0.5) * 8) + 'deg'); c.style.setProperty('--tx', (-(y / r.height - 0.5) * 8) + 'deg');
    });
    c.addEventListener('mouseleave', () => { c.style.setProperty('--tx', '0deg'); c.style.setProperty('--ty', '0deg'); });
  });
})();
