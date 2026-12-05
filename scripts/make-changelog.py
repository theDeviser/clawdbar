#!/usr/bin/env python3
"""Render CHANGELOG.md into the website's changelog page.

    python3 scripts/make-changelog.py CHANGELOG.md docs/changelog-page.html

Prints the template with <!-- RELEASES --> replaced by a timeline (oldest to
newest, each release's summary line) and one <article> per release. Handles the small Markdown subset CHANGELOG.md uses: "## [x] - date"
release headings, "### Group" headings, "- " bullets (and "  - " sub-bullets), paragraphs, **bold**,
`code` and [links](url). Everything else is escaped as text.
"""
import datetime
import html
import re
import sys


def inline(text):
    s = html.escape(text, quote=False)
    s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
    s = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", s)
    s = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)",
               lambda m: f'<a href="{html.escape(m.group(2))}" target="_blank" rel="noopener">{m.group(1)}</a>', s)
    return s


def parse(md):
    releases, rel, group = [], None, None
    for line in md.splitlines():
        m = re.match(r"^## \[([^\]]+)\](?:\s*-\s*(\S+))?", line)
        if m:
            rel = {"version": m.group(1), "date": m.group(2), "intro": [], "groups": []}
            releases.append(rel)
            group = None
        elif rel is None:
            continue  # the preamble is for contributors
        elif line.startswith("### "):
            group = {"name": line[4:].strip(), "items": [], "subs": {}}
            rel["groups"].append(group)
        elif line.startswith("- "):
            if group is None:
                group = {"name": "", "items": [], "subs": {}}
                rel["groups"].append(group)
            group["items"].append(line[2:].strip())
        elif line.startswith("  - ") and group and group["items"]:
            group["subs"].setdefault(len(group["items"]) - 1, []).append(line[4:].strip())
        elif line.startswith("  ") and group and group["items"]:
            group["items"][-1] += " " + line.strip()
        elif line.strip():
            rel["intro"].append(line.strip())
    return releases


def nice_date(d):
    try:
        return datetime.date.fromisoformat(d).strftime("%-d %B %Y")
    except (TypeError, ValueError):
        return d or ""


def render(releases):
    out, latest_done = [], False
    for r in releases:
        unreleased = r["version"].lower() == "unreleased"
        if not unreleased and not any(g["items"] for g in r["groups"]) and not r["intro"]:
            continue
        if unreleased and not any(g["items"] for g in r["groups"]):
            continue
        vid = "next" if unreleased else "v" + r["version"]
        badge = ""
        if unreleased:
            ver, when = "Next", "Not released yet · already on main"
            badge = '<span class="badge soon">Coming</span>'
        else:
            ver, when = r["version"], nice_date(r["date"])
            if not latest_done:
                badge = '<span class="badge">Latest</span>'
                latest_done = True
        groups = []
        for g in r["groups"]:
            if not g["items"]:
                continue
            kind = re.sub(r"[^a-z]+", "-", g["name"].lower()).strip("-") or "notes"
            title = f'<h3 class="grp {kind}"><i aria-hidden="true"></i>{html.escape(g["name"])}</h3>' if g["name"] else ""
            def sub(n):
                kids = g["subs"].get(n)
                return f'<ul class="sub">{"".join(f"<li>{inline(k)}</li>" for k in kids)}</ul>' if kids else ""
            items = "".join(f"<li>{inline(i)}{sub(n)}</li>" for n, i in enumerate(g["items"]))
            groups.append(f'<section>{title}<ul>{items}</ul></section>')
        intro = "".join(f'<p class="sum">{inline(p)}</p>' for p in r["intro"])
        out.append(f'''<article class="rel" id="{vid}" aria-labelledby="{vid}-t">
  <div class="when"><h2 id="{vid}-t"><a href="#{vid}">{html.escape(ver)}</a></h2><p>{html.escape(when)}</p>{badge}</div>
  <div class="notes">{intro}{"".join(groups)}</div>
</article>''')
    return "\n".join(out)


def timeline(releases):
    """Oldest to newest: one stop per release, its date and summary line."""
    stops = [r for r in reversed(releases) if r["version"].lower() != "unreleased" and r["intro"]]
    if not stops:
        return ""
    items = "".join(
        ('<li class="now">' if n == len(stops) - 1 else "<li>") + f'<a href="#v{html.escape(r["version"])}">'
        f'<span class="v">{html.escape(r["version"])}</span><span class="d">{html.escape(nice_date(r["date"]))}</span>'
        f'<span class="s">{inline(r["intro"][0])}</span></a></li>'
        for n, r in enumerate(stops))
    return f'<nav class="timeline" aria-label="Releases from {html.escape(stops[0]["version"])} to {html.escape(stops[-1]["version"])}"><ol>{items}</ol></nav>'


def main():
    md = open(sys.argv[1], encoding="utf-8").read()
    template = open(sys.argv[2], encoding="utf-8").read()
    marker = "<!-- RELEASES -->"
    assert template.count(marker) == 1, "template needs exactly one " + marker
    releases = parse(md)
    sys.stdout.write(template.replace(marker, timeline(releases) + "\n" + render(releases)))


if __name__ == "__main__":
    main()
