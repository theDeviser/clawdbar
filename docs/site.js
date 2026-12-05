// Shared by every page of the website (never by the app, which has no network
// code at all):
//  * Visit counting with PostHog (cookieless mode: no cookies or local
//    storage, IPs dropped by the project), no session recording,
//    Do Not Track honoured. Loaded from PostHog's own CDN only when on.
//  * window.clawdbarTrack(event, props): a no-op while counting is off.
//  * Clicks on [data-track="event"] (optional data-prop-*) and on copy
//    buttons (install_copy) are counted; links to CONTRIBUTING.md count as
//    contribute_click, other repo links as github_click.
//  * The Star button shows the repo's live star count (one request per visit).
//  * Support links (nav, footer, [data-support] on a page): shown only once
//    SUPPORT.url is set, clicks counted as support_click.
//  * The footer's special mention: the duel's licensed voice clips, credited
//    to Toei Animation on every page.
(() => {
  "use strict";
  // The one place to turn counting on: the project's public API key (starts
  // "phc_") and its region host (https://us.i.posthog.com or https://eu.i.posthog.com).
  const POSTHOG = { key: "phc_swMM53NRK6PfhssT3YgCRNGuiVUS4JxDiHkJ4FfYkVyb", host: "https://us.i.posthog.com" };
  const REPO = "theDeviser/clawdbar";
  // Tip jar: everything support-related stays hidden while url is empty.
  // Recommended: "https://github.com/sponsors/<handle>" (no fees on personal
  // accounts, and GitHub visitors already have a saved card); a Ko-fi link
  // ("https://ko-fi.com/<handle>", no fee on one-off tips) works the same.
  // Keep .github/FUNDING.yml in step.
  const SUPPORT = { url: "", label: "Sponsor" };

  const dnt = navigator.doNotTrack === "1" || window.doNotTrack === "1" || navigator.globalPrivacyControl === true;
  if (POSTHOG.key && !dnt) {
    // PostHog's standard loader stub: queues calls until array.js arrives.
    !function(t,e){var o,n,p,r;e.__SV||(window.posthog=e,e._i=[],e.init=function(i,s,a){function g(t,e){var o=e.split(".");2==o.length&&(t=t[o[0]],e=o[1]),t[e]=function(){t.push([e].concat(Array.prototype.slice.call(arguments,0)))}}(p=t.createElement("script")).type="text/javascript",p.crossOrigin="anonymous",p.async=!0,p.src=s.api_host.replace(".i.posthog.com","-assets.i.posthog.com")+"/static/array.js",(r=t.getElementsByTagName("script")[0]).parentNode.insertBefore(p,r);var u=e;for(void 0!==a?u=e[a]=[]:a="posthog",u.people=u.people||[],u.toString=function(t){var e="posthog";return"posthog"!==a&&(e+="."+a),t||(e+=" (stub)"),e},u.people.toString=function(){return u.toString(1)+".people (stub)"},o="capture register register_once unregister opt_out_capturing has_opted_out_capturing opt_in_capturing reset".split(" "),n=0;n<o.length;n++)g(u,o[n]);e._i.push([i,s,a])},e.__SV=1)}(document,window.posthog||[]);
    window.posthog.init(POSTHOG.key, {
      api_host: POSTHOG.host,
      cookieless_mode: "always",        // no cookies or storage; server-side daily hash
      disable_session_recording: true,
      respect_dnt: true,
      autocapture: true,
      capture_pageview: true,
      capture_pageleave: true,
      person_profiles: "never",
      ip: false,
    });
  }
  window.clawdbarTrack = (event, props) => { try { if (POSTHOG.key && !dnt && window.posthog) window.posthog.capture(event, props || {}); } catch (e) {} };

  document.addEventListener("click", e => {
    const el = e.target.closest?.("[data-track], [data-copy], a[href*='github.com/" + REPO + "']");
    if (!el) return;
    if (el.dataset.track) {
      const props = {};
      for (const [k, v] of Object.entries(el.dataset)) if (k.startsWith("prop") && k.length > 4) props[k[4].toLowerCase() + k.slice(5)] = v;
      window.clawdbarTrack(el.dataset.track, props);
    } else if (el.dataset.copy) {
      window.clawdbarTrack("install_copy", { method: el.dataset.copy });
    } else if (/CONTRIBUTING\.md/.test(el.getAttribute("href") || "")) {
      window.clawdbarTrack("contribute_click", { href: el.getAttribute("href") });
    } else {
      window.clawdbarTrack("github_click", { href: el.getAttribute("href") });
    }
  }, true);

  // Support: a small nav button before Star, a footer line, and any
  // [data-support] link already on the page (unhidden, pointed at the url).
  if (/^https:\/\//.test(SUPPORT.url)) {
    const css = document.createElement("style");
    css.textContent = `.sup { display: inline-flex; align-items: center; gap: 7px; padding: 8px 12px; border-radius: 9px; border: 1px solid var(--line); color: var(--fg); text-decoration: none; font: 500 14px var(--body); white-space: nowrap; flex: none; }
.sup:hover { border-color: var(--coral); }
.sup svg { width: 15px; height: 15px; fill: var(--coral-ink); flex: none; }
nav.top .sup + .gh { margin-left: -14px; }
@media (max-width: 720px) { nav.top .sup + .gh { margin-left: -6px; } }
@media (max-width: 480px) { nav.top .sup { padding: 8px 9px; } nav.top .sup .lbl { display: none; } nav.top .sup + .gh { margin-left: -4px; } }
@media (max-width: 420px) { nav.top .wrap .brand { font-size: 0; gap: 0; } }`;
    document.head.appendChild(css);
    const heart = '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M8 14.2 6.9 13.2C3 9.7.5 7.4.5 4.6.5 2.3 2.3.5 4.6.5c1.3 0 2.5.6 3.4 1.6.9-1 2.1-1.6 3.4-1.6 2.3 0 4.1 1.8 4.1 4.1 0 2.8-2.5 5.1-6.4 8.6z"/></svg>';
    const link = (place, html, cls) => `<a${cls ? ` class="${cls}"` : ""} href="${SUPPORT.url.replace(/"/g, "&quot;")}" target="_blank" rel="noopener" data-track="support_click" data-prop-place="${place}">${html}</a>`;
    const star = document.querySelector("nav.top .gh");
    star?.insertAdjacentHTML("beforebegin", link("nav", `${heart}<span class="lbl">Support</span>`, "sup").replace("<a ", '<a aria-label="Support Clawdbar" '));
    const nudge = document.querySelector("footer .nudge");
    nudge?.insertAdjacentHTML("afterend", `<p class="nudge sup-line">Enjoying it? ${link("footer", SUPPORT.label.replace(/</g, "&lt;") + " Clawdbar")}</p>`);
    document.querySelectorAll("[data-support]").forEach(el => {
      el.querySelectorAll("a[data-support-link]").forEach(a => { a.href = SUPPORT.url; a.target = "_blank"; a.rel = "noopener"; });
      el.hidden = false;
    });
  }

  // Special mention, after the footer's privacy line on every page. The
  // clips are © Toei Animation, used with permission, and not MIT licensed.
  document.querySelector("footer .privacy")?.insertAdjacentHTML("beforebegin",
    `<p class="special"><b>Special mention:</b> thank you, Toei Animation. The “Omae wa mou shindeiru” and “Nani?!” voice clips in the duel's <a href="cutscenes.html#duel">Clawd Max: Special edition</a> are © Toei Animation, used with their permission, and a personal favourite of the maintainer. They aren't covered by Clawdbar's MIT License.</p>`);

  // Star count on [data-stars], shown as "★ 12" (cached for the visit; stays
  // plain "Star" if nothing answers). shields.io first: it caches GitHub's
  // count and has its own quota, while GitHub's API allows only 60 calls an
  // hour per IP, which a shared office network runs out of quickly.
  const slots = document.querySelectorAll("[data-stars]");
  if (slots.length) {
    const show = n => {
      if (!Number.isFinite(n) || n < 0) return;
      const t = n >= 1000 ? (n / 1000).toFixed(1).replace(/\.0$/, "") + "k" : String(n);
      slots.forEach(s => { s.textContent = "★ " + t; s.hidden = false; });
    };
    const keep = n => { show(n); try { sessionStorage.setItem("clawdbar-stars", String(n)); } catch (e) {} };
    let cached = null;
    try { cached = sessionStorage.getItem("clawdbar-stars"); } catch (e) {}
    if (cached !== null && /^\d+$/.test(cached)) show(+cached);
    else {
      const parse = v => { const m = String(v || "").trim().toLowerCase().match(/^([\d.]+)(k?)$/); return m ? Math.round(parseFloat(m[1]) * (m[2] ? 1000 : 1)) : NaN; };
      fetch("https://img.shields.io/github/stars/" + REPO + ".json")
        .then(r => r.ok ? r.json() : Promise.reject())
        .then(j => { const n = parse(j.value ?? j.message); if (Number.isFinite(n)) keep(n); else throw 0; })
        .catch(() => fetch("https://api.github.com/repos/" + REPO, { headers: { Accept: "application/vnd.github+json" } })
          .then(r => r.ok ? r.json() : null)
          .then(j => { if (j && typeof j.stargazers_count === "number") keep(j.stargazers_count); })
          .catch(() => {}));
    }
  }
})();
