#!/usr/bin/env python3
"""Wrap a website page source into a full HTML document.

    python3 scripts/wrap-page.py docs/page.html > docs/index.html

A page source starts with its head material (<title>, <meta>, <link>, <style>,
JSON-LD) and its body begins at the first line starting with "<nav". The head
part goes into <head>, where search engines read the title, description,
canonical link and structured data; the rest goes into <body>. A page without
a <nav> line goes into <body> whole. The page's <footer>…</footer> is replaced
by the shared site footer, docs/footer.html.
"""
import os
import re
import sys

HEAD = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<link rel="icon" href="icon.png">
<link rel="apple-touch-icon" href="icon.png">
<meta name="theme-color" content="#E7E8EB" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#121316" media="(prefers-color-scheme: dark)">
"""


def main():
    page = open(sys.argv[1], encoding="utf-8").read()
    footer = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "footer.html"), encoding="utf-8").read()
    page, n = re.subn(r"<footer\b.*?</footer>", lambda m: footer.strip(), page, count=1, flags=re.S)
    if n != 1:
        sys.exit(f"{sys.argv[1]}: no <footer> to replace")
    lines = page.splitlines(keepends=True)
    cut = next((i for i, l in enumerate(lines) if l.startswith("<nav")), 0)
    # A <base> (the 404 page's) must come before every link in <head>.
    base = [l for l in lines[:cut] if l.startswith("<base ")]
    rest = [l for l in lines[:cut] if not l.startswith("<base ")]
    out = sys.stdout
    out.write(HEAD.replace('<meta charset="utf-8">\n', '<meta charset="utf-8">\n' + "".join(base), 1))
    out.write("".join(rest))
    out.write("</head>\n<body>\n")
    out.write("".join(lines[cut:]))
    out.write("\n</body>\n</html>\n")


if __name__ == "__main__":
    main()
