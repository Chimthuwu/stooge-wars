// Dependency-free interaction patterns. Each function returns a stop() that removes what it added.
// Load with <script src="motion.js"></script>; everything hangs off window.FX.
(() => {
  const calm = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const clamp = (v, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, v));
  const listen = (target, type, fn, opts) => { target.addEventListener(type, fn, opts); return () => target.removeEventListener(type, fn, opts); };
  // One run per frame, however many events arrive.
  const perFrame = (fn) => { let queued = false; return () => { if (!queued) { queued = true; requestAnimationFrame(() => { queued = false; fn(); }); } }; };

  // Wraps each word in a span, keeping inner elements such as <em>. Screen readers get the plain sentence.
  function splitWords(el) {
    if (el.querySelector('.fx-word')) return [...el.querySelectorAll('.fx-word')];
    el.setAttribute('aria-label', el.textContent.replace(/\s+/g, ' ').trim());
    const words = [];
    const walk = (node) => {
      for (const child of [...node.childNodes]) {
        if (child.nodeType === 1) { walk(child); continue; }
        if (child.nodeType !== 3 || !child.textContent.trim()) continue;
        const parts = child.textContent.split(/(\s+)/).filter(Boolean);
        child.replaceWith(...parts.map((part) => {
          if (/^\s+$/.test(part)) return document.createTextNode(part);
          const span = document.createElement('span');
          span.className = 'fx-word';
          span.setAttribute('aria-hidden', 'true');
          span.textContent = part;
          span.style.setProperty('--i', words.length);
          words.push(span);
          return span;
        }));
      }
    };
    walk(el);
    return words;
  }

  // Scroll-scrubbed word illumination in a pinned chapter:
  // <section class="fx-chapter"><div class="fx-stage"><h2>…</h2><p class="fx-caption">…</p></div></section>
  function wordScrub(chapter, { dim = 0.13, finishAt = 0.82 } = {}) {
    const words = splitWords(chapter.querySelector('h1,h2,h3,[data-fx-words]'));
    const caption = chapter.querySelector('.fx-caption');
    chapter.classList.add('fx-scrub');
    const paint = () => {
      if (calm()) return;
      const box = chapter.getBoundingClientRect();
      const progress = clamp(-box.top / Math.max(1, box.height - innerHeight));
      const head = (progress / finishAt) * words.length;
      words.forEach((word, i) => { word.style.opacity = (dim + (1 - dim) * clamp(head - i)).toFixed(3); });
      caption?.classList.toggle('fx-in', progress >= finishAt);
    };
    const request = perFrame(paint);
    const off = [listen(window, 'scroll', request, { passive: true }), listen(window, 'resize', request)];
    paint();
    return () => off.forEach((fn) => fn());
  }

  // Masked word rise when a heading arrives. Runs once, does not scrub.
  function wordRise(el, { threshold = 0.6 } = {}) {
    for (const word of splitWords(el)) {
      const mask = document.createElement('span');
      mask.className = 'fx-mask';
      word.before(mask);
      mask.append(word);
    }
    return onEnter(el, () => el.classList.add('fx-risen'), threshold);
  }

  function onEnter(el, fn, threshold = 0.3) {
    const watcher = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) { fn(); watcher.disconnect(); }
    }, { threshold });
    watcher.observe(el);
    return () => watcher.disconnect();
  }

  function stagger(container) {
    [...container.children].forEach((child, i) => child.style.setProperty('--i', i));
    container.classList.add('fx-stagger');
    return onEnter(container, () => container.classList.add('fx-in'));
  }

  // Ring-and-dot cursor that grows over anything clickable. Mouse and pen only.
  function reticle({ interactive = 'a,button,[role="button"],input,select,summary,label', onMove } = {}) {
    if (!matchMedia('(pointer: fine)').matches) return () => {};
    const ring = document.createElement('div'), dot = document.createElement('div');
    ring.className = 'fx-ring';
    dot.className = 'fx-dot';
    ring.setAttribute('aria-hidden', 'true');
    dot.setAttribute('aria-hidden', 'true');
    let x = -100, y = -100, rx = -100, ry = -100, frame = 0;
    const place = (node, px, py) => { node.style.transform = `translate(${px}px, ${py}px) translate(-50%, -50%)`; };
    const follow = () => {
      const ease = calm() ? 1 : 0.22;
      rx += (x - rx) * ease;
      ry += (y - ry) * ease;
      place(ring, rx, ry);
      frame = Math.abs(x - rx) + Math.abs(y - ry) > 0.2 ? requestAnimationFrame(follow) : 0;
    };
    const move = (e) => {
      if (!ring.isConnected) { document.body.append(ring, dot); document.documentElement.classList.add('fx-has-reticle'); rx = e.clientX; ry = e.clientY; }
      x = e.clientX;
      y = e.clientY;
      place(dot, x, y);
      ring.classList.toggle('fx-over', !!e.target.closest?.(interactive));
      onMove?.(x, y);
      if (!frame) frame = requestAnimationFrame(follow);
    };
    const off = listen(window, 'pointermove', move, { passive: true });
    return () => { off(); cancelAnimationFrame(frame); ring.remove(); dot.remove(); document.documentElement.classList.remove('fx-has-reticle'); };
  }

  // A still star field whose links appear only around the pointer. Draws on change, not every frame.
  function starfield(canvas, { density = 1 / 9000, reach = 140, link = 85, seed = 7 } = {}) {
    const pen = canvas.getContext('2d');
    let stars = [], pointer = null, state = seed;
    const random = () => (state = (state * 16807) % 2147483647) / 2147483647;
    const draw = () => {
      const scale = devicePixelRatio || 1, w = canvas.clientWidth, h = canvas.clientHeight;
      pen.setTransform(scale, 0, 0, scale, 0, 0);
      pen.clearRect(0, 0, w, h);
      pen.fillStyle = pen.strokeStyle = getComputedStyle(canvas).color;
      const near = [];
      for (const star of stars) {
        const lit = pointer ? clamp(1 - Math.hypot(star.x - pointer.x, star.y - pointer.y) / reach) : 0;
        if (lit) near.push({ ...star, lit });
        pen.globalAlpha = 0.25 + 0.75 * Math.max(lit, star.r - 0.6);
        pen.beginPath();
        pen.arc(star.x, star.y, star.r + lit, 0, Math.PI * 2);
        pen.fill();
      }
      pen.lineWidth = 0.6;
      for (let i = 0; i < near.length; i++) {
        for (let j = i + 1; j < near.length; j++) {
          if (Math.hypot(near[i].x - near[j].x, near[i].y - near[j].y) > link) continue;
          pen.globalAlpha = Math.min(near[i].lit, near[j].lit);
          pen.beginPath();
          pen.moveTo(near[i].x, near[i].y);
          pen.lineTo(near[j].x, near[j].y);
          pen.stroke();
        }
      }
      pen.globalAlpha = 1;
      canvas.dataset.links = near.length;
    };
    const size = () => {
      const scale = devicePixelRatio || 1, w = canvas.clientWidth, h = canvas.clientHeight;
      canvas.width = w * scale;
      canvas.height = h * scale;
      state = seed;
      stars = Array.from({ length: Math.round(w * h * density) }, () => ({ x: random() * w, y: random() * h, r: 0.4 + random() * 1.2 }));
      draw();
    };
    const request = perFrame(draw);
    const point = (x, y) => { const box = canvas.getBoundingClientRect(); pointer = { x: x - box.left, y: y - box.top }; request(); };
    const off = [listen(window, 'resize', size),
      listen(window, 'pointermove', (e) => point(e.clientX, e.clientY), { passive: true }),
      listen(document.documentElement, 'pointerleave', () => { pointer = null; request(); })];
    size();
    return () => off.forEach((fn) => fn());
  }

  // Damped spring: spring(value => …) then .to(target). Settles and stops.
  function spring(apply, { stiffness = 170, damping = 20, from = 0 } = {}) {
    let value = from, velocity = 0, target = from, frame = 0, last = 0;
    const step = (now) => {
      const dt = Math.min(0.032, (now - last) / 1000 || 0.016);
      last = now;
      velocity += (stiffness * (target - value) - damping * velocity) * dt;
      value += velocity * dt;
      const done = Math.abs(target - value) < 0.01 && Math.abs(velocity) < 0.05;
      apply(done ? target : value);
      frame = done ? 0 : requestAnimationFrame(step);
    };
    return {
      to(next) {
        target = next;
        if (calm()) { value = next; velocity = 0; apply(next); return; }
        if (!frame) { last = performance.now(); frame = requestAnimationFrame(step); }
      },
      stop: () => { cancelAnimationFrame(frame); frame = 0; },
    };
  }

  // The element leans towards the pointer and springs back. Keep strength low: it moves a click target.
  function magnetic(el, { strength = 0.25 } = {}) {
    let x = 0, y = 0;
    const paint = () => { el.style.translate = `${x}px ${y}px`; };
    const sx = spring((v) => { x = v; paint(); }), sy = spring((v) => { y = v; paint(); });
    const off = [listen(el, 'pointermove', (e) => {
      if (calm()) return;
      const box = el.getBoundingClientRect();
      sx.to((e.clientX - box.left - box.width / 2 + x) * strength);
      sy.to((e.clientY - box.top - box.height / 2 + y) * strength);
    }), listen(el, 'pointerleave', () => { sx.to(0); sy.to(0); })];
    return () => { off.forEach((fn) => fn()); sx.stop(); sy.stop(); el.style.translate = ''; };
  }

  // Low-frequency oscillator for a custom property. 20 updates a second is enough for slow colour drift.
  function lfo(el, property, { base, depth, rate = 0.08, unit = '', wave = 'sine' }) {
    if (calm()) { el.style.setProperty(property, `${base}${unit}`); return () => {}; }
    const shape = { sine: (p) => Math.sin(p * Math.PI * 2), triangle: (p) => 1 - 4 * Math.abs(Math.round(p - 0.25) - (p - 0.25)) };
    const started = performance.now();
    const timer = setInterval(() => {
      if (document.hidden) return;
      const phase = ((performance.now() - started) / 1000) * rate;
      el.style.setProperty(property, `${(base + depth * shape[wave](phase % 1)).toFixed(2)}${unit}`);
    }, 50);
    return () => { clearInterval(timer); el.style.removeProperty(property); };
  }

  // Cinematic title sequence in front of a page, a few seconds long and always skippable.
  // <div class="fx-intro" data-end="3600"><video muted playsinline preload="auto" src="…"></video>
  //   <b data-at="0" data-until="700">…</b> <div data-at="1800">…</div> <button class="fx-skip">Skip</button></div>
  // `data-at` / `data-until` are milliseconds. The clock starts when the video does, so words land on
  // its cuts, or after `wait` if the video is slow. Put the head snippet from motion-library.md in the
  // page so nothing flashes before the overlay. Returns skip().
  function intro(root, { once, onDone, wait = 900 } = {}) {
    const page = document.documentElement;
    let seen = false;
    try { seen = !!once && !!sessionStorage.getItem(once); } catch { /* storage blocked: play it */ }
    if (calm() || seen) { root.remove(); page.classList.remove('fx-intro-on'); onDone?.(); return () => {}; }
    try { if (once) sessionStorage.setItem(once, '1'); } catch { /* same */ }
    page.classList.add('fx-intro-on');
    const behind = [...document.body.children].filter((el) => el !== root && el.tagName !== 'SCRIPT' && !el.inert);
    behind.forEach((el) => { el.inert = true; });
    const timers = [];
    let done = false, started = false, removed = false, off = [];
    const remove = () => {
      if (removed) return;
      removed = true;
      root.remove();
      page.classList.remove('fx-intro-on');
      onDone?.();
    };
    const finish = () => {
      if (done) return;
      done = true;
      timers.forEach(clearTimeout);
      off.forEach((fn) => fn());
      behind.forEach((el) => { el.inert = false; });
      root.classList.add('fx-leave');
      root.addEventListener('animationend', (e) => { if (e.target === root) remove(); });
      setTimeout(remove, 900); // in case the exit animation is overridden away
    };
    const start = () => {
      if (started || done) return;
      started = true;
      root.classList.add('fx-playing');
      for (const cue of root.querySelectorAll('[data-at]')) {
        timers.push(setTimeout(() => cue.classList.add('fx-on'), +cue.dataset.at));
        if (cue.dataset.until) timers.push(setTimeout(() => cue.classList.remove('fx-on'), +cue.dataset.until));
      }
      timers.push(setTimeout(finish, +root.dataset.end || 3600));
    };
    off = ['keydown', 'wheel', 'touchmove'].map((type) => listen(window, type, finish, { passive: true }));
    off.push(listen(root, 'pointerdown', finish));
    const video = root.querySelector('video');
    if (video) {
      video.muted = true;
      off.push(listen(video, 'playing', start));
      video.play().catch(start);
    }
    timers.push(setTimeout(start, video ? wait : 0));
    root.querySelector('.fx-skip')?.focus({ preventScroll: true });
    return finish;
  }

  window.FX = { intro, splitWords, wordScrub, wordRise, onEnter, stagger, reticle, starfield, spring, magnetic, lfo };
})();
