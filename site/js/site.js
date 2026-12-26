// Stooge Wars site. No framework, no scroll handling beyond one header class: the page scrolls natively.
(() => {
  "use strict";
  const $ = (s, root = document) => root.querySelector(s);
  const $$ = (s, root = document) => [...root.querySelectorAll(s)];
  const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const thrifty = navigator.connection && navigator.connection.saveData;
  document.documentElement.classList.add("js");

  /* ---------- header ---------- */
  const top = $(".top");
  new IntersectionObserver(([e]) => top.classList.toggle("solid", !e.isIntersecting), { rootMargin: "-80px 0px 0px 0px" })
    .observe($("#sentinel"));
  const links = $$(".top nav a");
  const spy = new IntersectionObserver((entries) => {
    for (const e of entries) {
      if (!e.isIntersecting) continue;
      for (const a of links) a.setAttribute("aria-current", String(a.hash === "#" + e.target.id));
    }
  }, { rootMargin: "-45% 0px -50% 0px" });
  links.forEach((a) => { const s = $(a.hash); if (s) spy.observe(s); });

  /* ---------- UI Vibe Forge motion library (motion.js) ---------- */
  $$(".head h2, .get h2").forEach((h) => FX.wordRise(h));
  FX.wordScrub($("#creed"));

  /* ---------- video: fetched and played only when it is on screen ---------- */
  const load = (v) => {
    if (v.dataset.ready) return;
    v.dataset.ready = "1";
    const small = innerWidth < 720 && v.dataset.small;
    v.src = small ? v.dataset.small : v.dataset.src;
  };
  const player = new IntersectionObserver((entries) => {
    for (const e of entries) {
      const v = e.target;
      if (e.isIntersecting && !v.dataset.held) { load(v); v.play().catch(() => {}); }
      else if (v.dataset.ready) v.pause();
    }
  }, { threshold: 0.25 });
  const hero = $("#hero-video"), pause = $("#hero-pause");
  const icon = (playing) => playing
    ? '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M7 5h4v14H7zM13 5h4v14h-4z"/></svg>'
    : '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M8 5l11 7-11 7z"/></svg>';
  const holdHero = (held) => {
    if (held) { hero.dataset.held = "1"; hero.pause(); }
    else { delete hero.dataset.held; load(hero); hero.play().catch(() => {}); }
    pause.innerHTML = icon(!held);
    pause.setAttribute("aria-label", held ? "Play background footage" : "Pause background footage");
  };
  hero.addEventListener("playing", () => hero.classList.add("on"));
  // Reduced motion or data saving: the still picture stays until the visitor asks for the footage.
  const startHero = () => {
    if (still || thrifty) holdHero(true); else { pause.innerHTML = icon(true); player.observe(hero); }
  };
  pause.addEventListener("click", () => holdHero(!hero.dataset.held));
  // The arena named on screen follows the cut that is playing.
  const cuts = $$("#cuts li"), nowArena = $("#now-arena");
  hero.addEventListener("timeupdate", () => {
    const cut = cuts.filter((c) => Number(c.dataset.t) <= hero.currentTime).pop();
    if (cut && nowArena.textContent !== cut.textContent) nowArena.textContent = cut.textContent;
  });

  /* ---------- the intro, then the page ---------- */
  const intro = $("#intro");
  if (document.documentElement.classList.contains("fx-intro-on")) {
    const film = $("video", intro);
    film.src = film.dataset.src;
    FX.intro(intro, { once: "sw-intro", onDone: startHero });
  } else {
    intro.remove();
    startHero();
  }

  /* ---------- mode panels: play the one on top, pause the ones it covers ---------- */
  const panels = $$(".panel"), films = panels.map((p) => $("video", p));
  if (still || thrifty) {
    films.forEach((v) => { if (v) { v.controls = true; v.preload = "none"; v.src = v.dataset.src; } });
  } else {
    let queued = false;
    const update = () => {
      queued = false;
      const boxes = panels.map((p) => p.getBoundingClientRect());
      films.forEach((v, i) => {
        if (!v) return;
        const box = boxes[i], next = boxes[i + 1];
        const seen = box.top < innerHeight * 0.75 && box.bottom > innerHeight * 0.25;
        const covered = next && next.top < box.top + box.height * 0.2;
        if (seen && !covered) { load(v); if (v.paused) v.play().catch(() => {}); }
        else if (!v.paused) v.pause();
      });
    };
    const request = () => { if (!queued) { queued = true; requestAnimationFrame(update); } };
    addEventListener("scroll", request, { passive: true });
    addEventListener("resize", request);
    update();
  }

  /* ---------- arena terminal ---------- */
  const MODE = { arena: "Arena Match", vehicles: "Vehicles", zombie: "Zombie Apocalypse", invasion: "Alien Invasion", race: "Racing", hog: "Hogs" };
  const A = (id, name, about, modes) => ({ id, name, about, modes: ["arena", ...modes] });
  const ARENAS = [
    A("vice", "Vice District", "Neon boulevard, casino strip and an underground bypass: three ways to run.", ["vehicles", "zombie"]),
    A("neon", "Neon Shores", "Run the port checkpoint. Cross the aquarium roof beneath the eclipse.", ["vehicles", "zombie"]),
    A("bayou", "Bayou Butchery", "A swamp arena with deep water, mud and a lot of room to run.", ["vehicles", "hog"]),
    A("jurassic", "Jurassic Island", "Take the jungle loop from the falls to East Dock. Watch the treeline.", ["vehicles", "race"]),
    A("redline", "Redline City", "Expressways, a car park, workshops and a club: a district built for racing and for a fight.", ["vehicles", "race", "zombie"]),
    A("midnight", "Midnight Interchange", "A mountain pass, a shrine village and a stacked night expressway. Drift it or fight through it.", ["vehicles", "race"]),
    A("lowline", "Lowline", "A housing district under the expressway: night market, court, murals and a boulevard loop.", ["vehicles", "zombie"]),
    A("kickflip", "Kickflip District", "Fly over the stage under the freight line. The drains are watching.", ["vehicles", "zombie"]),
    A("fogbound", "Fogbound", "Cut through the motel to the signal room. Watch the last ferry come in.", ["invasion", "zombie"]),
    A("bridge", "Bridgeworks", "Bridges and decks between two ends, with jump pads.", ["zombie"]),
    A("foundry", "Reactor Foundry", "A foundry floor fought over round the reactor.", ["invasion", "zombie"]),
    A("helix", "Helix Station", "An underground atrium: masonry, a black pit you can fight out of, a catwalk ring and a gallery.", ["zombie"]),
    A("yard", "Salvage Yard", "Container lanes, a crane deck and a night scrapyard, with decks hanging over the lanes.", ["invasion", "zombie"]),
    A("basin", "Psychosis Basin", "A violet lake under an ancient platform complex, watched.", ["zombie"]),
    A("orbital", "Orbital Siege", "Ride the freight lift or launch through the aerials to seize the orbital relay.", ["zombie"]),
    A("quarry", "Stone Quarry", "A 400 m open pit at dusk: terraces, haul roads, a crusher plant, tunnels and a bridge over the pit.", ["vehicles", "zombie"]),
    A("dustbowl", "Dustbowl Divide", "Two walled bases across a dry riverbed, with a mesa road, the badlands and a broken dam between.", ["vehicles", "invasion", "zombie"]),
    A("blackwater", "Blackwater Lock", "A flood-control complex at night: crest road, drained chamber, pump galleries and a gantry.", ["vehicles", "zombie"]),
  ];
  const list = $("#arena-list"), shot = $("#arena-shot"), name = $("#arena-name"), about = $("#arena-about"), chips = $("#arena-modes");
  let chosen = ARENAS[0];
  const show = (arena, focus) => {
    chosen = arena;
    for (const b of $$("button", list)) b.setAttribute("aria-current", String(b.dataset.id === arena.id));
    shot.classList.remove("swap"); void shot.offsetWidth; shot.classList.add("swap");
    shot.srcset = `img/a-${arena.id}-640.webp 640w, img/a-${arena.id}-1280.webp 1280w`;
    shot.src = `img/a-${arena.id}-1280.webp`;
    shot.alt = `${arena.name} in Stooge Wars`;
    name.textContent = arena.name;
    about.textContent = arena.about;
    chips.replaceChildren(...arena.modes.map((m) => Object.assign(document.createElement("li"), { textContent: MODE[m] })));
    if (focus) $(`button[data-id="${arena.id}"]`, list).focus();
  };
  const fill = (mode) => {
    const rows = ARENAS.filter((a) => mode === "all" || a.modes.includes(mode));
    list.replaceChildren(...rows.map((a) => {
      const li = document.createElement("li");
      const b = Object.assign(document.createElement("button"), { type: "button", textContent: a.name });
      b.dataset.id = a.id;
      b.addEventListener("click", () => show(a));
      li.append(b);
      return li;
    }));
    $("#arena-count").textContent = `${rows.length} arenas shown`;
    show(rows.includes(chosen) ? chosen : rows[0]);
  };
  $$(".filters button").forEach((b) => b.addEventListener("click", () => {
    $$(".filters button").forEach((o) => o.setAttribute("aria-pressed", String(o === b)));
    fill(b.dataset.mode);
  }));
  list.addEventListener("keydown", (e) => {
    const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
    if (!step) return;
    e.preventDefault();
    const buttons = $$("button", list);
    const next = buttons[(buttons.indexOf(document.activeElement) + step + buttons.length) % buttons.length];
    show(ARENAS.find((a) => a.id === next.dataset.id), true);
  });
  fill("all");

  /* ---------- arsenal ---------- */
  const rack = $("#rack");
  $$(".rack-nav button").forEach((b) => b.addEventListener("click", () =>
    rack.scrollBy({ left: Number(b.dataset.step) * rack.clientWidth * 0.8, behavior: still ? "auto" : "smooth" })));

  /* ---------- lightbox ---------- */
  const box = $("#box"), big = $("#box-img"), film = $("#box-video"), caption = $("#box-caption");
  const shots = $$("#gallery button");
  let at = 0, opener = null;
  const present = (i) => {
    at = (i + shots.length) % shots.length;
    const b = shots[at];
    big.src = b.dataset.full;
    big.alt = $("img", b).alt;
    caption.textContent = `${b.dataset.caption}  ${at + 1} / ${shots.length}`;
  };
  const open = (reel) => {
    opener = document.activeElement;
    box.classList.toggle("reel", reel);
    big.hidden = reel; film.hidden = !reel;
    box.showModal();
    document.body.style.overflow = "hidden";
  };
  shots.forEach((b, i) => b.addEventListener("click", () => { present(i); open(false); }));
  $("#watch").addEventListener("click", () => {
    film.src = film.dataset.src;
    caption.textContent = "Stooge Wars: in-game footage";
    open(true);
    film.play().catch(() => {});
  });
  box.addEventListener("close", () => {
    film.pause(); film.removeAttribute("src"); film.load();
    document.body.style.overflow = "";
    if (opener) opener.focus();
  });
  $("#box-close").addEventListener("click", () => box.close());
  $("#box-prev").addEventListener("click", () => present(at - 1));
  $("#box-next").addEventListener("click", () => present(at + 1));
  box.addEventListener("keydown", (e) => {
    if (box.classList.contains("reel")) return;
    if (e.key === "ArrowLeft") present(at - 1);
    if (e.key === "ArrowRight") present(at + 1);
  });
  let x0 = null;
  const stage = $(".box-stage", box);
  stage.addEventListener("pointerdown", (e) => { x0 = e.clientX; });
  stage.addEventListener("pointercancel", () => { x0 = null; });
  stage.addEventListener("pointerup", (e) => {
    if (x0 === null || box.classList.contains("reel")) return;
    const dx = e.clientX - x0; x0 = null;
    if (Math.abs(dx) > 45) present(at + (dx < 0 ? 1 : -1));
  });

  /* ---------- the newest release that actually has a Windows download ---------- */
  // The page already carries the release stamped at deploy time (release.json); this only moves it forward.
  fetch("https://api.github.com/repos/Chimthuwu/stooge-wars/releases?per_page=15", { headers: { Accept: "application/vnd.github+json" } })
    .then((r) => (r.ok ? r.json() : Promise.reject(r.status)))
    .then((releases) => {
      for (const rel of releases) {
        if (rel.draft || rel.prerelease) continue;
        const zip = rel.assets.find((a) => a.name === "StoogeWars-windows.zip" && a.state === "uploaded");
        if (!zip) continue;
        $$("[data-download]").forEach((a) => { a.href = zip.browser_download_url; });
        $$("[data-version]").forEach((el) => { el.textContent = rel.tag_name.split("-").slice(0, 2).join(" "); });
        $$("[data-size]").forEach((el) => { el.textContent = `${Math.round(zip.size / 1048576)} MB`; });
        $$("[data-date]").forEach((el) => { el.textContent = rel.published_at.slice(0, 10); });
        $$("[data-notes]").forEach((a) => { a.href = rel.html_url; });
        break;
      }
    })
    .catch(() => {});
})();
