// Plays Clawdbar's idle scenes from the frame sheets that `make site` exports
// from the app's own drawing code (scenes/<name>.png: 450 frames of a 96 × 12
// stage, 15 to a row, transparent). Draws them over black glass at a whole-
// number scale so pixels stay square, with optional falling snow behind.
// Pauses while off screen; under Reduce motion shows one still frame.
//
//   ClawdbarScenes.play(canvas, "sleigh", { snow: true, poster: 250 })
window.ClawdbarScenes = (() => {
  "use strict";
  const W = 96, H = 12, COLS = 15, N = 450, FPS = 15;
  const SKIP = 30;   // the first 2 s are the bar's caption beat: an empty stage
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const sheets = {};
  const load = name => sheets[name] || (sheets[name] = new Promise((ok, fail) => {
    const img = new Image(); img.onload = () => ok(img); img.onerror = fail; img.src = "scenes/" + name + ".png";
  }));

  function play(canvas, name, opts = {}) {
    const g = canvas.getContext("2d");
    const flakes = Array.from({ length: 26 }, () => ({ x: Math.random(), y: Math.random(), v: .01 + Math.random() * .015, a: .22 + Math.random() * .23 }));
    let img = null, tick = 0, last = 0, visible = true;
    load(name).then(i => { img = i; draw(); }).catch(() => {});
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(es => { visible = es[0].isIntersecting; }).observe(canvas);
    }
    function draw() {
      const dpr = devicePixelRatio || 1, r = canvas.getBoundingClientRect();
      const cw = Math.round(r.width * dpr), ch = Math.round(r.height * dpr);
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
      const k = Math.max(1, Math.floor(Math.min(cw / W, ch / H)));       // whole-number scale
      const t = reduce ? (opts.poster || 0) : SKIP + tick % (N - SKIP);
      const sx = (t % COLS) * W, sy = Math.floor(t / COLS) * H;
      g.drawImage(img, sx, sy, W, H, Math.round((cw - W * k) / 2), ch - H * k, W * k, H * k);
    }
    function loop(ts) {
      requestAnimationFrame(loop);
      if (reduce || !visible || ts - last < 1000 / FPS) return;
      last = ts; tick++; draw();
    }
    if (reduce) addEventListener("resize", draw); else requestAnimationFrame(loop);
    return { restart() { tick = 0; draw(); } };
  }
  return { play };
})();
