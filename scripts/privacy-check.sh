#!/bin/bash
# Privacy guard: fails if the source or the built app could reach the network,
# read transcripts/credentials, or carry entitlements. Run by CI on every
# push and PR; run it locally with `make privacy` after `make`.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
fail=0
check() { # description, extended regex — must NOT match in Sources/
  local hits
  hits=$(grep -rnE "$2" Sources --include='*.swift' || true)
  if [ -n "$hits" ]; then echo "✗ $1:"; echo "$hits"; fail=1; else echo "✓ no $1"; fi
}

check "networking APIs" 'URLSession|NSURLConnection|NWConnection|NWListener|import Network|CFStream|CFSocket|AF_INET|WKWebView|import WebKit'
check "web URLs" 'https?://'
check "transcript access" '\.claude/projects|transcript_path|\.jsonl'
check "credential access" 'SecItemCopyMatching|SecKeychain|\.credentials|oauth|accessToken'
check "prompt text access" '\["prompt"\]'
check "shell-out" 'Process\(\)|NSTask|posix_spawn|[=(;{][[:space:]]*system\('
check "code loading or scripting" 'dlopen|NSAppleScript|NSUserAppleScriptTask|OSAKit|import JavaScriptCore'
# The hook relay runs inside every Claude Code session: it may only talk to
# Clawdbar's own Unix socket.
hooknet=$(grep -HnE 'curl|wget|https?://|/dev/(tcp|udp)|ssh |scp |nc ([^-]|-[^U])' hooks/*.sh | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' || true)
if [ -n "$hooknet" ]; then echo "✗ hook relay reaches beyond the local socket:"; echo "$hooknet"; fail=1; else echo "✓ hook relay talks only to the local socket"; fi

bin=build/Clawdbar.app/Contents/MacOS/Clawdbar
if [ -x "$bin" ]; then
  linked=$(otool -L "$bin" | grep -E 'Network\.framework|WebKit|CFNetwork' || true)
  if [ -n "$linked" ]; then echo "✗ links network frameworks:"; echo "$linked"; fail=1; else echo "✓ no network frameworks linked"; fi
  ents=$(codesign -d --entitlements - --xml build/Clawdbar.app 2>/dev/null | tr -d '\0')
  if grep -q '<key>' <<< "$ents"; then echo "✗ unexpected entitlements:"; echo "$ents"; fail=1; else echo "✓ no entitlements"; fi
  sig=$(codesign -dv build/Clawdbar.app 2>&1)
  if [[ "$sig" == *flags=*runtime* ]]; then echo "✓ hardened runtime"; else echo "✗ hardened runtime off"; fail=1; fi
else
  echo "• build/Clawdbar.app not built — skipping binary checks (run make first)"
fi
exit $fail
