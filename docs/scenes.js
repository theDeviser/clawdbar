// Plays Clawdbar's idle scenes from what `make site` exports from the app's
// own drawing code:
//   scenes/<id>.png   every frame of a 96 × 12 stage, 15 to a row, transparent
//   scenes/<id>.json  title, poster frame, length, credits, and the comic text
//                     as tick ranges: speech bubbles (pointing at the speaker's
//                     head at sprite x, y), narration boxes and impact words
// Draws frames over black glass at a whole-number scale so pixels stay square,
// with optional falling snow behind, and draws the comic text exactly as the
// bar does, in sprite-pixel units (speech is 3.6 px tall, so it scales with
// the art). Pauses while off screen; under Reduce motion shows the poster
// frame only, without text.
//
//   ClawdbarScenes.play(canvas, "duel", { snow: false })
//   ClawdbarScenes.play(canvas, "duel", { fromPoster: true })  (opens on the poster frame)
//   ClawdbarScenes.parade(canvas)       the parade, from sprites.js
//   ClawdbarScenes.meta("duel")  → Promise of the scene's JSON (title, credit, …)
window.ClawdbarScenes = (() => {
  "use strict";
  const W = 96, H = 12, COLS = 15, FPS = 15;
  const SKIP = 30;   // the first 2 s are the bar's caption beat: an empty stage
  const INK = "#1F1A17", AMBER = "#FFC233";
  const FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', system-ui, sans-serif";
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const cache = {};
  const json = id => fetch("scenes/" + id + ".json").then(r => r.ok ? r.json() : null).catch(() => null);
  const load = id => cache[id] || (cache[id] = Promise.all([
    new Promise((ok, fail) => { const i = new Image(); i.onload = () => ok(i); i.onerror = fail; i.src = "scenes/" + id + ".png"; }),
    json(id),
  ]));

  // ---- comic text, in device pixels; U = device pixels per sprite pixel.
  // Stage coordinates follow the app: x from the left, y up from the bottom.
  function bubble(g, c, U, sx, sy, alpha) {
    const fs = 3.6 * U, padX = 1.6 * U, padY = 0.5 * U, gapX = 2 * U, lineH = fs * 1.05;
    const sw = W * U, sh = H * U;
    g.font = `600 ${fs}px ${FONT}`;
    const maxW = Math.min(sw * 0.62, 50 * U);
    // Wrap to at most two lines.
    const lines = [];
    let cur = "";
    for (const word of c.text.split(/\s+/)) {
      const next = cur ? cur + " " + word : word;
      if (cur && g.measureText(next).width > maxW) { lines.push(cur); cur = word; } else cur = next;
    }
    if (cur) lines.push(cur);
    if (lines.length > 2) lines.splice(1, lines.length - 1, lines.slice(1).join(" "));
    const tw = Math.max(...lines.map(l => g.measureText(l).width));
    const w = Math.ceil(tw) + padX * 2, h = Math.min(sh - 1, Math.ceil(lines.length * lineH) + padY * 2);
    const hx = c.x * U, hy = c.y * U;
    const onLeft = hx < sw / 2;
    let bx = onLeft ? hx + gapX : hx - gapX - w;
    bx = Math.max(1, Math.min(sw - w - 1, bx));
    const by = Math.max(1, Math.min(sh - h - 1, hy + U - h / 2 + 2 * U));   // bottom edge, y up
    // to canvas (y down)
    const X = x => sx + x, Y = y => sy + sh - y;
    const r = Math.min(h / 2, 2.4 * U);
    const baseX = onLeft ? bx + 1.2 * U : bx + w - 1.2 * U;
    const tip = [onLeft ? Math.max(hx + 0.4 * U, bx - 1.6 * U) : Math.min(hx - 0.4 * U, bx + w + 1.6 * U),
                 Math.max(1, Math.min(by + 0.4 * U, hy + 0.5 * U))];
    const tail = () => {
      g.beginPath();
      g.moveTo(X(baseX), Y(by + 1.6 * U));
      g.lineTo(X(tip[0]), Y(tip[1]));
      g.lineTo(X(baseX + (onLeft ? 1.6 : -1.6) * U), Y(by + 0.2 * U));
      g.closePath();
    };
    g.save();
    g.globalAlpha = alpha;
    g.beginPath();
    g.roundRect ? g.roundRect(X(bx), Y(by + h), w, h, r) : g.rect(X(bx), Y(by + h), w, h);
    g.fillStyle = "#fff"; g.fill();
    g.lineWidth = 0.4 * U; g.strokeStyle = c.color || "#fff"; g.stroke();
    tail(); g.fillStyle = "#fff"; g.fill();
    g.fillStyle = INK; g.textAlign = "center"; g.textBaseline = "middle";
    const top = Y(by + h) + padY;
    lines.forEach((l, i) => g.fillText(l, X(bx + w / 2), top + lineH * (i + 0.5)));
    g.restore();
  }

  function narration(g, c, U, sx, sy, alpha) {
    const fs = 3.4 * U;
    g.save();
    g.globalAlpha = alpha;
    g.font = `700 ${fs}px ${FONT}`;
    const w = Math.min(W * U - 2, g.measureText(c.text).width + 2.4 * U), h = fs * 1.2 + 0.6 * U;
    g.fillStyle = AMBER; g.fillRect(sx + 1, sy + 1.2 * U - 0.6 * U, w, h);
    g.fillStyle = INK; g.textBaseline = "middle";
    g.fillText(c.text, sx + 1 + 1.2 * U, sy + 0.6 * U + h / 2, w - 2.4 * U);
    g.restore();
  }

  function impact(g, c, U, sx, sy, alpha) {
    const fs = 6.4 * U;
    g.save();
    g.globalAlpha = alpha;
    g.translate(sx + W * U / 2, sy + H * U / 2);
    g.rotate(-5 * Math.PI / 180);   // the app turns 5° anticlockwise
    g.font = `900 ${fs}px ${FONT}`;
    g.textAlign = "center"; g.textBaseline = "middle";
    g.lineJoin = "round"; g.lineWidth = fs * 0.09 * 2; g.strokeStyle = "#000";
    g.strokeText(c.text, 0, 0);
    g.fillStyle = c.color || AMBER;
    g.fillText(c.text, 0, 0);
    g.restore();
  }

  function play(canvas, id, opts = {}) {
    const g = canvas.getContext("2d");
    const flakes = Array.from({ length: 26 }, () => ({ x: Math.random(), y: Math.random(), v: .01 + Math.random() * .015, a: .22 + Math.random() * .23 }));
    let img = null, meta = null, tick = 0, last = 0, visible = true, played = false;

    load(id).then(([i, m]) => { img = i; meta = m; draw(); }).catch(() => {});
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(es => {
        visible = es[0].isIntersecting;
        if (visible && !played && !reduce) { played = true; window.clawdbarTrack?.("scene_play", { scene: id }); }
      }).observe(canvas);
    }
    const length = () => meta?.length || 450;
    const cardAt = t => meta?.cards?.find(c => t >= c.from && t <= c.to) || null;

    function draw() {
      const dpr = devicePixelRatio || 1, r = canvas.getBoundingClientRect();
      const cw = Math.round(r.width * dpr), ch = Math.round(r.height * dpr);
      if (!cw || !ch) return;
      if (canvas.width !== cw || canvas.height !== ch) { canvas.width = cw; canvas.height = ch; }
      g.imageSmoothingEnabled = false;
      g.fillStyle = "#000"; g.fillRect(0, 0, cw, ch);
      if (opts.snow) {
        for (const f of flakes) {
          if (!reduce) { f.y += f.v / 2; if (f.y > 1.05) { f.y = -.05; f.x = Math.random(); } }
          g.fillStyle = `rgba(255,255,255,${f.a})`;
          const s = Math.max(2, Math.round(ch / 14));
          g.fillRect(Math.round(f.x * cw), Math.round(f.y * ch), s, s);
        }
      }
      if (!img) return;
      const n = length();
      const k = Math.max(1, Math.floor(Math.min(cw / W, ch / H)));       // whole-number scale
      const from = opts.fromPoster ? (meta?.poster ?? SKIP) : SKIP;   // teasers open on the best moment
      const t = reduce ? (opts.poster ?? meta?.poster ?? 0) : SKIP + (from - SKIP + tick) % (n - SKIP);
      const sx = Math.round((cw - W * k) / 2), sy = ch - H * k;
      g.drawImage(img, (t % COLS) * W, Math.floor(t / COLS) * H, W, H, sx, sy, W * k, H * k);
      const c = reduce ? null : cardAt(t);
      if (!c) return;
      const alpha = Math.min(1, (t - c.from + 1) / 3);
      if (c.kind === "impact") { g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(0, 0, cw, ch); impact(g, c, k, sx, sy, alpha); }
      else if (c.kind === "speech") bubble(g, c, k, sx, sy, alpha);
      else narration(g, c, k, sx, sy, alpha);
    }
    function loop(ts) {
      requestAnimationFrame(loop);
      if (reduce || !visible || ts - last < 1000 / FPS) return;
      last = ts; tick++; draw();
    }
    addEventListener("resize", draw);
    if (!reduce) requestAnimationFrame(loop);
    return { restart() { tick = 0; draw(); } };
  }
  // The parade (drawn by the page from sprites.js, not exported as a sheet):
  // Tempo leads the cast in single file over confetti.
  function parade(pc) {
    const S = window.CLAWDBAR_SPRITES || [], by = Object.fromEntries(S.map(s => [s.name, s]));
    const lineup = ["Tempo", "Clawd", "Clawd · Propeller", "Sparky", "Sunny", "Clawd · Chef"].filter(n => by[n]).map(n => by[n]);
    const tiles = new Map();
    const tile = (sp, rows) => { const k = sp.name + rows.join(""); let c = tiles.get(k); if (c) return c;
      c = document.createElement("canvas"); c.width = sp.width; c.height = sp.height; const g = c.getContext("2d");
      rows.forEach((row, y) => [...row].forEach((ch, x) => { const col = sp.palette[ch]; if (col) { g.fillStyle = col; g.fillRect(x, y, 1, 1); } }));
      tiles.set(k, c); return c; };
    const runs = sp => sp.moods[reduce ? "Idle" : "Working"] || sp.moods.Idle;
    const frameAt = (r, t) => { if (!r?.length) return null; const tot = r.reduce((a, x) => a + x.ticks, 0); t %= tot; for (const x of r) { if (t < x.ticks) return x.rows; t -= x.ticks; } return r[0].rows; };
    const pg = pc.getContext("2d");
    const bits = Array.from({ length: 40 }, (_, i) => ({ x: Math.random(), y: Math.random(), v: .004 + Math.random() * .008, c: ["#FFC233", "#30D158", "#F4B9A3", "#FFFFFF", "#FF453A", "#1C5ED9"][i % 6] }));
    let head = 0, tick = 0, last = 0, visible = true;
    if ("IntersectionObserver" in window) new IntersectionObserver(es => { visible = es[0].isIntersecting; }).observe(pc);
    function draw() {
      const dpr = devicePixelRatio || 1, r = pc.getBoundingClientRect();
      const cw = Math.round(r.width * dpr), ch = Math.round(r.height * dpr);
      if (!ch || !lineup.length) return;
      if (pc.width !== cw || pc.height !== ch) { pc.width = cw; pc.height = ch; }
      const u = Math.max(1, Math.floor(ch / H)), oy = ch - H * u;
      pg.imageSmoothingEnabled = false;
      pg.fillStyle = "#000"; pg.fillRect(0, 0, cw, ch);
      for (const b of bits) { if (!reduce) { b.y += b.v; if (b.y > 1.05) { b.y = -.05; b.x = Math.random(); } } pg.globalAlpha = .55; pg.fillStyle = b.c; pg.fillRect(Math.round(b.x * cw), Math.round(b.y * ch), u, u); }
      pg.globalAlpha = 1;
      const gap = 26 * u;
      if (!reduce) { head += u * .5; if (head - (lineup.length - 1) * gap > cw) head = -22 * u; }
      lineup.forEach((sp, i) => {
        const x = reduce ? cw - 30 * u - i * gap : head - i * gap;
        if (x < -30 * u || x > cw) return;
        const rows = frameAt(runs(sp), tick + i * 3);
        if (rows) pg.drawImage(tile(sp, rows), Math.round(x + (22 - sp.width) / 2 * u), oy, sp.width * u, H * u);
      });
    }
    function loop(ts) { requestAnimationFrame(loop); if (reduce || !visible || ts - last < 1000 / FPS) return; last = ts; tick++; draw(); }
    addEventListener("resize", draw);
    draw(); if (!reduce) requestAnimationFrame(loop);
  }

  return { play, parade, meta: id => load(id).then(([, m]) => m).catch(() => json(id)) };
})();
