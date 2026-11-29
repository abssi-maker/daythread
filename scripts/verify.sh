#!/usr/bin/env bash
# One-command check. Run from anywhere:  bash scripts/verify.sh            (checks + builds)
#                                        bash scripts/verify.sh --deploy   (also deploys rules + web page)
# Every step writes its full output to .logs/ (git-ignored) so it can be read back and fixed.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="$ROOT/.logs"
mkdir -p "$LOGS"
SUMMARY="$LOGS/summary.txt"
: > "$SUMMARY"

step() { # step <name> <command...>
  local name="$1"; shift
  printf '%-28s' "$name"
  if "$@" > "$LOGS/$name.log" 2>&1; then
    echo "PASS"; echo "$name PASS" >> "$SUMMARY"
  else
    echo "FAIL  (see .logs/$name.log)"; echo "$name FAIL" >> "$SUMMARY"
  fi
}

echo "DayThread check · $(date)" | tee -a "$SUMMARY"

# 1. Config files you add (never committed)
PLIST="$ROOT/ios/DayThread/GoogleService-Info.plist"
if [ -f "$PLIST" ]; then
  BID=$(/usr/libexec/PlistBuddy -c "Print :BUNDLE_ID" "$PLIST" 2>/dev/null)
  PID=$(/usr/libexec/PlistBuddy -c "Print :PROJECT_ID" "$PLIST" 2>/dev/null)
  echo "ios plist: found (project $PID, bundle $BID)" | tee -a "$SUMMARY"
  [ "$BID" = "app.daythread.ios" ] || echo "  WARNING: bundle ID in the plist is $BID; Xcode uses app.daythread.ios. Make them match." | tee -a "$SUMMARY"
else
  echo "ios plist: MISSING  (put GoogleService-Info.plist in ios/DayThread/)" | tee -a "$SUMMARY"
fi
ENVF="$ROOT/web/.env.local"
if [ -f "$ENVF" ]; then
  for k in VITE_FIREBASE_API_KEY VITE_FIREBASE_PROJECT_ID VITE_FIREBASE_APP_ID VITE_APPCHECK_DEBUG_TOKEN; do
    grep -q "^$k=." "$ENVF" && echo "web env $k: set" >> "$SUMMARY" || echo "web env $k: EMPTY" | tee -a "$SUMMARY"
  done
else
  echo "web env: MISSING  (copy web/.env.example to web/.env.local and fill it)" | tee -a "$SUMMARY"
fi

# 2. Tools
{ echo "xcode: $(xcodebuild -version 2>&1 | head -1)"; echo "swift: $(swift --version 2>&1 | head -1)"; echo "node: $(node -v 2>&1)"; } | tee -a "$SUMMARY"

# 3. Web page
step web-install npm --prefix "$ROOT/web" install --no-fund --no-audit
step web-test    npm --prefix "$ROOT/web" test
step web-build   npm --prefix "$ROOT/web" run build

# 4. Shared rules (Swift)
step swift-test  swift test --package-path "$ROOT/ios/DayThreadCore"

# 5. iPhone app: fetch Firebase 12.19.x, then compile for a device without signing
step ios-resolve xcodebuild -project "$ROOT/ios/DayThread.xcodeproj" -scheme DayThread -resolvePackageDependencies
step ios-build   xcodebuild -project "$ROOT/ios/DayThread.xcodeproj" -scheme DayThread \
                   -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO build

# 6. Optional deploy (needs `npx firebase-tools login` once)
if [ "${1:-}" = "--deploy" ]; then
  PROJECT=$(grep '^VITE_FIREBASE_PROJECT_ID=' "$ENVF" 2>/dev/null | cut -d= -f2)
  step deploy npx --yes firebase-tools deploy --only firestore:rules,hosting --project "$PROJECT" --non-interactive
  grep -Eo 'https://[a-z0-9.-]+\.web\.app' "$LOGS/deploy.log" | head -1 | sed 's/^/hosting url: /' | tee -a "$SUMMARY"
fi

echo "Done. Summary: .logs/summary.txt"
