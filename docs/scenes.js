// Plays Clawdbar's idle scenes from what `make site` exports from the app's
// own drawing code:
//   scenes/<id>.png   every frame of the stage (`width` × 12 sprite pixels:
//                     the bar's status area beside two limit bars), 15 to a
//                     row, transparent
//   scenes/<id>.json  title, stage width, poster frame, length, credits, sound
//                     cues, and the comic text as tick ranges: speech bubbles
//                     (pointing at the speaker's head at sprite x, y),
//                     narration boxes and impact words
// Draws frames over black glass at a whole-number scale so pixels stay square
// (or, with `fill`, at whatever scale fills the glass's height), with optional
// falling snow behind, and draws the comic text exactly as the bar does, in
// sprite-pixel units (speech is 3.6 px tall, so it scales with the art).
// Pauses while off screen; under Reduce motion shows the poster frame only,
// without text.
//
// A scene's JSON may list its endings, each with its own sheet, and the
// showcase roll again at the wider stages a bar with rings leaves:
//   endings: [{ name, slug, length, cards, sounds: [{ t, cue }], frames: "<id>-<slug>.png" }]
//   wider:   [{ width, length, cards, frames: "<id>-w<width>.png" }]
//
//   ClawdbarScenes.play(canvas, "duel", { snow: false })
//   ClawdbarScenes.play(canvas, "duel", { fromPoster: true })  (opens on the poster frame)
//   ClawdbarScenes.play(canvas, "duel", { once: true, onEnd, clear: true, track: false })
//     plays one cut and stops; `clear` leaves the glass behind it showing;
//     with `hold` too, it rests on the last frame instead (restart() replays)
//   ClawdbarScenes.play(canvas, "duel", { fill: true, width: 175, sound: () => on })
//     fills the glass's height, picks the sheet nearest a 175-pixel stage, and
//     plays the cut's sound cues in time with the frames while sound() is true
//   player.ending("blue-k-o", poster)  switches to an ending's cut (null: the
//                             default); `poster` is its still under Reduce motion
//   player.width(175)         switches the default cut to the nearest stage width
//   player.pause() / resume()  holds the frame (and silences it); resume
//                             after a `hold` ending replays from the start
//   player.state()            "playing", "paused" or "ended"
//   player.stop()             stops drawing (and its sounds) for good
//   ClawdbarScenes.still(canvas, "duel", { ending, t, fill })  draws one frame, with its text
//   ClawdbarScenes.parade(canvas, { still, width })  the parade, from sprites.js → { stop, pause, resume, state }
//   ClawdbarScenes.meta("duel")  → Promise of the scene's JSON (title, credit, …)
//   ClawdbarScenes.sound         the shared sound player: cue(name), stop(), unlock()
window.ClawdbarScenes = (() => {
  "use strict";
  const H = 12, COLS = 15, FPS = 15;
  const SKIP = 30;   // the first 2 s are the bar's caption beat: an empty stage
  const INK = "#1F1A17", AMBER = "#FFC233";
  const FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', system-ui, sans-serif";
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const cache = {};
  // Scene data comes from scenes/<id>.json. Opened from disk (file://), the
  // browser refuses fetch, so it falls back to scenes/meta.js (the same data
  // as a script, written by make site); without it, sheets would be sliced
  // at the wrong width.
  let bundle = null;
  const fallback = () => bundle || (bundle = new Promise(ok => {
    if (window.CLAWDBAR_SCENE_META) return ok(window.CLAWDBAR_SCENE_META);
    const s = document.createElement("script");
    s.src = "scenes/meta.js";
    s.onload = () => ok(window.CLAWDBAR_SCENE_META || {});
    s.onerror = () => ok({});
    document.head.appendChild(s);
  }));
  const json = id => (location.protocol === "file:" ? Promise.reject() : fetch("scenes/" + id + ".json").then(r => r.ok ? r.json() : Promise.reject()))
    .catch(() => fallback().then(all => all[id] || null));
  const sheet = file => cache[file] || (cache[file] = new Promise((ok, fail) => {
    const i = new Image(); i.onload = () => ok(i); i.onerror = fail; i.src = "scenes/" + file;
  }));
  const metas = {};
  const meta = id => metas[id] || (metas[id] = json(id));
  const widthOf = (cut, info) => cut?.width || info?.width || 96;

  // ---- sound: docs/sounds/<cue>.wav through Web Audio, so cues overlap,
  // land on their tick and stop at once. Browsers start audio only after a
  // click; any click on the page unlocks it.
  const sound = (() => {
    const AC = window.AudioContext || window.webkitAudioContext;
    let ctx = null, out = null;
    const buffers = {}, live = new Set();
    const init = () => {
      if (ctx || !AC) return ctx;
      ctx = new AC(); out = ctx.createGain(); out.gain.value = 0.45; out.connect(ctx.destination);
      return ctx;
    };
    // A cue's file: .wav, or .mp3 for recorded ones.
    const load = (name, ext) => fetch("sounds/" + name + ext).then(r => r.ok ? r.arrayBuffer() : Promise.reject());
    const buffer = name => buffers[name] || (buffers[name] = load(name, ".wav").catch(() => load(name, ".mp3"))
      .then(b => new Promise((ok, fail) => init().decodeAudioData(b, ok, fail)))
      .catch(() => null));
    function cue(name) {
      if (!init()) return;
      if (ctx.state === "suspended") ctx.resume().catch(() => {});
      const at = ctx.currentTime;
      buffer(name).then(b => {
        if (!b || ctx.currentTime - at > 0.3) return;   // arrived too late to be in time: skip
        const s = ctx.createBufferSource(); s.buffer = b; s.connect(out);
        live.add(s); s.onended = () => live.delete(s); s.start();
      });
    }
    function stop() { for (const s of live) { try { s.stop(); } catch (e) {} } live.clear(); }
    function unlock() { if (init() && ctx.state === "suspended") ctx.resume().catch(() => {}); }
    const preload = names => { if (init()) names.forEach(buffer); };
    document.addEventListener("visibilitychange", () => { if (document.hidden) stop(); });
    // A context made before the visitor's first click starts suspended.
    document.addEventListener("pointerdown", () => { if (ctx && ctx.state === "suspended") ctx.resume().catch(() => {}); }, true);
    return { cue, stop, unlock, preload };
  })();

  // ---- comic text, in device pixels; U = device pixels per sprite pixel.
  // Stage coordinates follow the app: x from the left, y up from the bottom.
  function bubble(g, c, U, sx, sy, alpha, W) {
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

  function narration(g, c, U, sx, sy, alpha, W) {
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

  function impact(g, c, U, sx, sy, alpha, W) {
    const fs = 6.4 * U;
    g.save();
    g.globalAlpha = alpha;
    g.translate(sx + W * U / 2, sy + H * U / 2);
    g.rotate(-5 * Math.PI / 180);   // the app turns 5° anticlockwise
    g.font = `900 ${fs}px ${FONT}`;
    g.textAlign = "center"; g.textBaseline = "middle";
    g.lineJoin = "round"; g.lineWidth = fs * 0.09 * 2; g.strokeStyle = "#000";
    // Keep long impact words inside the stage.
    const room = W * U * 0.94, tw = g.measureText(c.text).width;
    if (tw > room) g.scale(room / tw, room / tw);
    g.strokeText(c.text, 0, 0);
    g.fillStyle = c.color || AMBER;
    g.fillText(c.text, 0, 0);
    g.restore();
  }

  // One frame of a sheet, centred at the bottom of a cw × ch glass, and the
  // comic text that's on at tick t (none under Reduce motion).
  function paint(g, cw, ch, img, W, t, cards, fill, text = !reduce) {
    const s = fill ? Math.min(cw / W, ch / H) : Math.max(1, Math.floor(Math.min(cw / W, ch / H)));
    const sx = Math.round((cw - W * s) / 2), sy = Math.round(ch - H * s);
    g.drawImage(img, (t % COLS) * W, Math.floor(t / COLS) * H, W, H, sx, sy, W * s, H * s);
    const c = text ? cards?.find(x => t >= x.from && t <= x.to) : null;
    if (!c) return;
    const alpha = Math.min(1, (t - c.from + 1) / 3);
    if (c.kind === "impact") { g.fillStyle = "rgba(0,0,0,.35)"; g.fillRect(0, 0, cw, ch); impact(g, c, s, sx, sy, alpha, W); }
    else if (c.kind === "speech") bubble(g, c, s, sx, sy, alpha, W);
    else narration(g, c, s, sx, sy, alpha, W);
  }
  const fitCanvas = canvas => {
    const dpr = devicePixelRatio || 1, r = canvas.getBoundingClientRect();
    const cw = Math.round(r.width * dpr), ch = Math.round(r.height * dpr);
    if (cw && ch && (canvas.width !== cw || canvas.height !== ch)) { canvas.width = cw; canvas.height = ch; }
    return [cw, ch];
  };

  function play(canvas, id, opts = {}) {
    const g = canvas.getContext("2d");
    const flakes = Array.from({ length: 26 }, () => ({ x: Math.random(), y: Math.random(), v: .01 + Math.random() * .015, a: .22 + Math.random() * .23 }));
    let img = null, info = null, cut = null, tick = 0, last = 0, visible = true, played = false, stopped = false, want = 0;
    let poster = null, stageW = opts.width || 0, paused = false, ended = false;

    // The default cut at the stage width asked for: the scene's own sheet or
    // the nearest of its wider ones.
    const defaultCut = m => {
      if (!stageW || !m?.wider?.length) return null;
      const best = [{ width: m.width || 96 }, ...m.wider].reduce((a, b) => Math.abs(b.width - stageW) < Math.abs(a.width - stageW) ? b : a);
      return best.frames ? best : null;   // null: the scene's own sheet
    };
    meta(id).then(m => {
      info = m;
      const c = defaultCut(m);
      return sheet(c ? c.frames : id + ".png").then(i => { if (!img) { img = i; cut = c; } draw(); });
    }).catch(() => {});
    let io = null;
    if ("IntersectionObserver" in window) {
      io = new IntersectionObserver(es => {
        visible = es[0].isIntersecting;
        if (!visible && opts.sound) sound.stop();
        if (visible && !played && !reduce && opts.track !== false) { played = true; window.clawdbarTrack?.("scene_play", { scene: id }); }
      });
      io.observe(canvas);
    }
    // The cut that's on: an ending's or a wider stage's (length, cards), or the scene's own.
    const length = () => cut?.length || info?.length || 450;
    const cards = () => (cut || info)?.cards;
    const cues = () => (cut?.sounds || (cut?.slug ? [] : info?.sounds)) || [];
    const posterAt = () => poster ?? (cut?.slug ? Math.max(0, length() - 20) : (opts.poster ?? info?.poster ?? 0));
    const from = () => opts.fromPoster && !cut?.slug ? (info?.poster ?? SKIP) : SKIP;   // teasers open on the best moment
    const tickAt = k => SKIP + (from() - SKIP + k) % (length() - SKIP);

    function draw() {
      const [cw, ch] = fitCanvas(canvas);
      if (!cw || !ch) return;
      g.imageSmoothingEnabled = false;
      if (opts.clear) g.clearRect(0, 0, cw, ch); else { g.fillStyle = "#000"; g.fillRect(0, 0, cw, ch); }
      if (stopped) return;
      if (opts.snow) {
        for (const f of flakes) {
          if (!reduce) { f.y += f.v / 2; if (f.y > 1.05) { f.y = -.05; f.x = Math.random(); } }
          g.fillStyle = `rgba(255,255,255,${f.a})`;
          const s = Math.max(2, Math.round(ch / 14));
          g.fillRect(Math.round(f.x * cw), Math.round(f.y * ch), s, s);
        }
      }
      if (!img) return;
      paint(g, cw, ch, img, widthOf(cut, info), reduce ? posterAt() : tickAt(tick), cards(), !!opts.fill);
    }
    // The sound cues on tick t (a new loop silences the last one first).
    let warm = null;   // the cut whose sounds are loaded
    function ring(t) {
      if (!opts.sound || reduce || !opts.sound()) return;
      if (warm !== (cut || info)) { warm = cut || info; sound.preload([...new Set(cues().map(c => c.cue))]); }
      if (t === SKIP) sound.stop();
      for (const c of cues()) if (c.t === t) sound.cue(c.cue);
    }
    function loop(ts) {
      if (stopped) return;
      requestAnimationFrame(loop);
      if (reduce || !visible || !img || paused || ended || ts - last < 1000 / FPS - 2) return;
      last = ts - last > 250 ? ts : last + 1000 / FPS;   // keep 15 a second on any display
      // One cut only: stop on its last frame.
      if (opts.once && SKIP + tick + 1 >= length()) {
        if (opts.hold) { ended = true; opts.onEnd?.(); return; }
        stop(); opts.onEnd?.(); return;
      }
      tick++; draw(); ring(tickAt(tick));
    }
    function stop() { if (stopped) return; stopped = true; io?.disconnect(); removeEventListener("resize", draw); if (opts.sound) sound.stop(); draw(); }
    addEventListener("resize", draw);
    if (!reduce) requestAnimationFrame(loop);
    return {
      restart() { tick = 0; paused = false; ended = false; if (opts.sound) sound.stop(); draw(); ring(tickAt(0)); },
      pause() { if (ended) return; paused = true; if (opts.sound) sound.stop(); },
      resume() { if (ended) this.restart(); else paused = false; },
      state: () => ended ? "ended" : paused ? "paused" : "playing",
      now: () => tickAt(tick),
      stop,
      // Switch to one ending's cut (its own sheet); null goes back to the default.
      ending(slug, still) {
        const n = ++want;
        return meta(id).then(m => {
          info = m;
          const e = slug ? m?.endings?.find(x => x.slug === slug) : null;
          if (slug && !e) return false;
          const c = e || defaultCut(m);
          return sheet(c ? c.frames || id + "-" + c.slug + ".png" : id + ".png").then(i => {
            if (n !== want) return false;
            img = i; cut = c; tick = 0; poster = still ?? null; paused = false; ended = false;
            if (opts.sound) sound.stop();
            draw(); ring(tickAt(0)); return true;
          });
        }).catch(() => false);
      },
      // The bar's stage changed width (another limits style): the nearest sheet.
      width(px) {
        stageW = px;
        if (cut?.slug || !info) { draw(); return; }
        const c = defaultCut(info);
        if ((c?.frames || null) === (cut?.frames || null)) { draw(); return; }
        sheet(c ? c.frames : id + ".png").then(i => { if (cut?.slug) return; img = i; cut = c; draw(); }).catch(() => {});
      },
    };
  }

  // One frame of a scene (an ending's, or the showcase roll's), with its comic
  // text, drawn once (at a whole-number scale, or filling the glass with
  // `fill`): the scenes page's card stills.
  function still(canvas, id, { ending = null, t = null, text = true, fill = false } = {}) {
    return meta(id).then(m => {
      const e = ending ? m?.endings?.find(x => x.slug === ending) : null;
      return sheet(e ? e.frames : id + ".png").then(img => {
        // One resize listener per canvas, however often its still changes.
        if (canvas._still) removeEventListener("resize", canvas._still);
        const draw = canvas._still = () => {
          const [cw, ch] = fitCanvas(canvas);
          if (!cw || !ch) return;
          const g = canvas.getContext("2d");
          g.imageSmoothingEnabled = false;
          g.fillStyle = "#000"; g.fillRect(0, 0, cw, ch);
          const at = t ?? m?.poster ?? 0;
          paint(g, cw, ch, img, m?.width || 96, at, (e || m)?.cards, fill, text);
        };
        draw(); addEventListener("resize", draw);
      });
    }).catch(() => {});
  }

  // The parade (drawn by the page from sprites.js, not exported as a sheet):
  // Tempo leads the cast in single file over confetti.
  function parade(pc, opts = {}) {
    const still = reduce || !!opts.still;   // the cast lined up, not moving
    const S = window.CLAWDBAR_SPRITES || [], by = Object.fromEntries(S.map(s => [s.name, s]));
    const lineup = ["Tempo", "Clawd", "Clawd · Propeller", "Sparky", "Sunny", "Clawd · Chef"].filter(n => by[n]).map(n => by[n]);
    const tiles = new Map();
    const tile = (sp, rows) => { const k = sp.name + rows.join(""); let c = tiles.get(k); if (c) return c;
      c = document.createElement("canvas"); c.width = sp.width; c.height = sp.height; const g = c.getContext("2d");
      rows.forEach((row, y) => [...row].forEach((ch, x) => { const col = sp.palette[ch]; if (col) { g.fillStyle = col; g.fillRect(x, y, 1, 1); } }));
      tiles.set(k, c); return c; };
    const runs = sp => sp.moods[still ? "Idle" : "Working"] || sp.moods.Idle;
    const frameAt = (r, t) => { if (!r?.length) return null; const tot = r.reduce((a, x) => a + x.ticks, 0); t %= tot; for (const x of r) { if (t < x.ticks) return x.rows; t -= x.ticks; } return r[0].rows; };
    const pg = pc.getContext("2d");
    const bits = Array.from({ length: 40 }, (_, i) => ({ x: Math.random(), y: Math.random(), v: .004 + Math.random() * .008, c: ["#FFC233", "#30D158", "#F4B9A3", "#FFFFFF", "#FF453A", "#1C5ED9"][i % 6] }));
    let head = 0, tick = 0, last = 0, visible = true, stopped = false, paused = false, io = null;
    if ("IntersectionObserver" in window) { io = new IntersectionObserver(es => { visible = es[0].isIntersecting; }); io.observe(pc); }
    function draw() {
      if (stopped) return;
      const dpr = devicePixelRatio || 1, r = pc.getBoundingClientRect();
      const cw = Math.round(r.width * dpr), ch = Math.round(r.height * dpr);
      if (!ch || !lineup.length) return;
      if (pc.width !== cw || pc.height !== ch) { pc.width = cw; pc.height = ch; }
      // `width`: size the cast for a stage that many sprite pixels wide.
      const u = Math.max(1, Math.floor(opts.width ? Math.min(ch / H, cw / opts.width) : ch / H)), oy = ch - H * u;
      pg.imageSmoothingEnabled = false;
      pg.fillStyle = "#000"; pg.fillRect(0, 0, cw, ch);
      for (const b of bits) { if (!still) { b.y += b.v; if (b.y > 1.05) { b.y = -.05; b.x = Math.random(); } } pg.globalAlpha = .55; pg.fillStyle = b.c; pg.fillRect(Math.round(b.x * cw), Math.round(b.y * ch), u, u); }
      pg.globalAlpha = 1;
      const gap = 26 * u;
      if (!still) { head += u * .5; if (head - (lineup.length - 1) * gap > cw) head = -22 * u; }
      lineup.forEach((sp, i) => {
        const x = still ? cw - 30 * u - i * gap : head - i * gap;
        if (x < -30 * u || x > cw) return;
        const rows = frameAt(runs(sp), tick + i * 3);
        if (rows) pg.drawImage(tile(sp, rows), Math.round(x + (22 - sp.width) / 2 * u), oy, sp.width * u, H * u);
      });
    }
    function loop(ts) { if (stopped) return; requestAnimationFrame(loop); if (still || paused || !visible || ts - last < 1000 / FPS) return; last = ts; tick++; draw(); }
    addEventListener("resize", draw);
    draw(); if (!still) requestAnimationFrame(loop);
    return {
      stop() { stopped = true; io?.disconnect(); removeEventListener("resize", draw); },
      pause() { paused = true; }, resume() { paused = false; }, restart() { paused = false; head = 0; },
      state: () => paused ? "paused" : "playing",
    };
  }

  return { play, still, parade, meta, sound };
})();
