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
(() => {
  "use strict";
  // The one place to turn counting on: the project's public API key (starts
  // "phc_") and its region host (https://us.i.posthog.com or https://eu.i.posthog.com).
  const POSTHOG = { key: "phc_swMM53NRK6PfhssT3YgCRNGuiVUS4JxDiHkJ4FfYkVyb", host: "https://us.i.posthog.com" };
  const REPO = "theDeviser/clawdbar";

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
