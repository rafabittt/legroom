// Legroom website effects. No dependencies. Everything degrades to a static page
// with prefers-reduced-motion or without JavaScript.
(() => {
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];

  // ---------- squarified treemap (Bruls, Huizing & van Wijk), as in the app ----------
  function squarify(values, x, y, w, h) {
    const total = values.reduce((a, b) => a + b.v, 0) || 1;
    const items = values.map(d => ({ ...d, a: d.v / total * w * h })).sort((a, b) => b.a - a.a);
    const out = [];
    let row = [], rect = { x, y, w, h };
    const worst = (r, side) => {
      const s = r.reduce((a, b) => a + b.a, 0), mx = Math.max(...r.map(d => d.a)), mn = Math.min(...r.map(d => d.a));
      return Math.max(side * side * mx / (s * s), (s * s) / (side * side * mn));
    };
    const layout = (r) => {
      const s = r.reduce((a, b) => a + b.a, 0);
      if (rect.w >= rect.h) {
        const cw = s / rect.h; let cy = rect.y;
        r.forEach(d => { const ch = d.a / cw; out.push({ ...d, x: rect.x, y: cy, w: cw, h: ch }); cy += ch; });
        rect = { x: rect.x + cw, y: rect.y, w: rect.w - cw, h: rect.h };
      } else {
        const ch = s / rect.w; let cx = rect.x;
        r.forEach(d => { const cw = d.a / ch; out.push({ ...d, x: cx, y: rect.y, w: cw, h: ch }); cx += cw; });
        rect = { x: rect.x, y: rect.y + ch, w: rect.w, h: rect.h - ch };
      }
    };
    for (const it of items) {
      const side = Math.min(rect.w, rect.h);
      if (!row.length || worst([...row, it], side) <= worst(row, side)) row.push(it);
      else { layout(row); row = [it]; }
    }
    if (row.length) layout(row);
    return out;
  }

  // ---------- hero: living treemap that "moves things to the Trash" ----------
  const tree = $(".tree");
  if (tree) {
    let id = 0;
    const rnd = () => Math.pow(Math.random(), 1.6) * 90 + 6;
    let data = Array.from({ length: 34 }, () => ({ id: id++, v: rnd() }));
    const els = new Map();
    const GAP = 6;
    const draw = () => {
      const W = tree.clientWidth, H = tree.clientHeight;
      const laid = squarify(data, 0, 0, W, H);
      const seen = new Set();
      laid.forEach(d => {
        seen.add(d.id);
        let el = els.get(d.id);
        if (!el) { el = document.createElement("div"); el.className = "blk gone"; tree.appendChild(el); els.set(d.id, el);
          requestAnimationFrame(() => requestAnimationFrame(() => el.classList.remove("gone"))); }
        Object.assign(el.style, { left: d.x + GAP / 2 + "px", top: d.y + GAP / 2 + "px",
          width: Math.max(0, d.w - GAP) + "px", height: Math.max(0, d.h - GAP) + "px" });
      });
      for (const [k, el] of els) if (!seen.has(k)) { el.remove(); els.delete(k); }
    };
    draw();
    addEventListener("resize", () => draw(), { passive: true });
    if (!reduce) {
      // one block goes to the Trash, once, and leaves some legroom; then the hero holds still
      setTimeout(() => {
        const pick = data.filter(d => d.v > 10)[4], el = pick && els.get(pick.id); if (!el) return;
        el.classList.add("hot");
        setTimeout(() => el.classList.add("gone"), 900);
      }, 1200);
    }
  }

  // ---------- nav background on scroll ----------
  const nav = $(".nav");
  const onScroll = () => nav && nav.classList.toggle("scrolled", scrollY > 30);
  addEventListener("scroll", onScroll, { passive: true }); onScroll();

  // ---------- bento: mini treemap with labels ----------
  const mini = $(".mini-tree");
  if (mini) {
    const apps = JSON.parse(mini.dataset.items);
    const palette = ["124,140,255", "96,165,250", "52,211,153", "167,139,250", "45,212,191", "129,140,248", "56,189,248", "110,231,183"];
    const els = apps.map((a, i) => {
      const el = document.createElement("div"); el.className = "blk";
      el.style.background = `rgba(${palette[i % palette.length]},.30)`;
      el.innerHTML = `<div>${a.n}<small>${a.s}</small></div>`; mini.appendChild(el); return el;
    });
    const lay = () => {
      const W = mini.clientWidth, H = mini.clientHeight;
      const vals = apps.map((a, i) => ({ id: i, v: a.v }));
      squarify(vals, 0, 0, W, H).forEach(d => Object.assign(els[d.id].style,
        { left: d.x + 2 + "px", top: d.y + 2 + "px", width: d.w - 4 + "px", height: d.h - 4 + "px" }));
    };
    lay(); addEventListener("resize", lay, { passive: true });
  }

  // ---------- tour tabs (nothing changes on its own) ----------
  const show = $(".show");
  if (show) {
    const tabs = $$(".tab", show), shots = $$(".shot", show), cap = $(".caption", show);
    const go = (i) => {
      tabs.forEach((t, j) => { t.setAttribute("aria-selected", String(j === i)); t.tabIndex = j === i ? 0 : -1; });
      shots.forEach((s, j) => s.classList.toggle("on", j === i));
      cap.textContent = tabs[i].dataset.caption;
      tabs[i].focus();
    };
    tabs.forEach((t, i) => {
      t.addEventListener("click", () => go(i));
      t.addEventListener("keydown", (e) => {
        const n = tabs.length, k = { ArrowRight: (i + 1) % n, ArrowLeft: (i - 1 + n) % n, Home: 0, End: n - 1 }[e.key];
        if (k !== undefined) { e.preventDefault(); go(k); }
      });
    });
    // the other screenshots download only when someone gets close to the tabs
    const warm = () => $$("img", show).forEach((im) => { im.loading = "eager"; });
    ["pointerenter", "focusin", "touchstart"].forEach((e) => $(".tabs", show).addEventListener(e, warm, { once: true, passive: true }));
  }

  // ---------- live data from GitHub: stars, latest version and size ----------
  const REPO = "rafabittt/legroom";
  const cache = (k, f) => {
    try { const c = JSON.parse(sessionStorage.getItem(k)); if (c && Date.now() - c.t < 6e5) return Promise.resolve(c.v); } catch {}
    return f().then(v => { try { sessionStorage.setItem(k, JSON.stringify({ t: Date.now(), v })); } catch {} return v; });
  };
  const get = (u) => fetch(u, { headers: { Accept: "application/vnd.github+json" } }).then(r => r.ok ? r.json() : Promise.reject(r.status));
  cache("lg-repo", () => get(`https://api.github.com/repos/${REPO}`).then(j => ({ stars: j.stargazers_count })))
    .then(({ stars }) => stars >= 10 && $$("[data-stars]").forEach(el => { el.querySelector("b").textContent = new Intl.NumberFormat(document.documentElement.lang, { notation: "compact" }).format(stars); el.hidden = false; }))
    .catch(() => {});
  cache("lg-rel", () => get(`https://api.github.com/repos/${REPO}/releases/latest`).then(j => {
    const dmg = (j.assets || []).find(a => a.name.endsWith(".dmg"));
    return { tag: j.tag_name, url: dmg && dmg.browser_download_url, size: dmg && dmg.size };
  })).then(({ tag, url, size }) => {
    if (url) $$("[data-dl]").forEach(a => a.href = url);
    const v = (tag || "").replace(/^v/, "");
    $$("[data-version]").forEach(el => el.textContent = v);
    if (size) $$("[data-size]").forEach(el => el.textContent = (size / 1e6).toLocaleString(document.documentElement.lang, { maximumFractionDigits: 1 }) + " MB");
  }).catch(() => {});
})();
