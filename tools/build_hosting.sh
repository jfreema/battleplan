#!/usr/bin/env bash
# Builds the one Hosting site (ARCH §6.6, D40) into build/hosting/:
#
#   build/hosting/              the website (website/, copied as is; on dev,
#                               every page gets a robots noindex meta tag)
#   build/hosting/app/          the Flutter web app, built with --base-href /app/
#   build/hosting/.well-known/  apple-app-site-association and assetlinks.json
#                               for the flavor (hosting/well-known/<flavor>/)
#
# Usage: tools/build_hosting.sh [dev|prod] [extra flutter build web args...]
#   tools/build_hosting.sh dev
#   tools/build_hosting.sh dev --dart-define=USE_EMULATORS=true
#   APPLE_TEAM_ID=ABCDE12345 tools/build_hosting.sh prod
#
# APPLE_TEAM_ID (not a secret) fills in apple-app-site-association; until it
# is set the file keeps a placeholder and iOS Universal Links don't verify
# (ROADMAP task 110). Works without a website/ folder: the root then gets a
# one-line page linking to the app.
set -euo pipefail
cd "$(dirname "$0")/.."

flavor="${1:-dev}"
if [ $# -gt 0 ]; then shift; fi
case "$flavor" in
  dev | prod) ;;
  *) echo "Usage: $0 [dev|prod] [flutter build web args...]" >&2; exit 64 ;;
esac

out=build/hosting
app="$out/app"
well_known_src="hosting/well-known/$flavor"

# 0. The pages' Content-Security-Policy (firebase.json, #5) allows the
# website no inline scripts, styles or event handlers, and the web app no
# inline scripts: a page that grows one fails here, not in a browser.
python3 - website/*.html web/index.html <<'PY'
import os, re, sys
bad = []
for path in sys.argv[1:]:
    if not os.path.isfile(path):
        continue
    text = open(path).read()
    for m in re.finditer(r'<script\b([^>]*)>', text):
        if 'src=' not in m.group(1) and 'application/ld+json' not in m.group(1):
            bad.append(f'{path}: an inline <script>')
    if path.startswith('website/'):
        if re.search(r'<style\b', text):
            bad.append(f'{path}: a <style> element')
        if re.search(r'\sstyle="', text):
            bad.append(f'{path}: a style="" attribute')
        if re.search(r'\son[a-z]+="', text):
            bad.append(f'{path}: an inline event handler')
if bad:
    sys.exit("Not allowed by the pages' Content-Security-Policy (firebase.json):\n" + "\n".join(bad))
PY

rm -rf "$out"
mkdir -p "$out"

# 1. The website at the root. It must not have its own app/ folder.
if [ -d website ]; then
  if [ -e website/app ]; then
    echo "website/app would be replaced by the web app; rename it." >&2
    exit 1
  fi
  cp -R website/. "$out/"
  # The editing notes are for the repo, not the public site.
  rm -f "$out/README.md"
  # The dev site serves the same pages as getbattleplan.app: keep search
  # engines from listing it. Its canonical links still point to
  # getbattleplan.app, and robots.txt still lets crawlers in, so they see this.
  if [ "$flavor" = dev ]; then
    for page in "$out"/*.html; do
      python3 - "$page" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
if '<meta name="robots"' not in text:
    head = '<meta charset="utf-8">'
    if head not in text:
        sys.exit(f"{path} has no {head} to put the noindex after")
    text = text.replace(head, head + '\n  <meta name="robots" content="noindex">', 1)
    open(path, "w").write(text)
PY
    done
  fi
fi
if [ ! -f "$out/index.html" ]; then
  echo "No website/index.html yet: writing a placeholder root page." >&2
  cat > "$out/index.html" <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>BattlePlan</title>
  <style>
    :root { color-scheme: light dark; }
    body { font: 18px/1.5 system-ui, sans-serif; margin: 0; padding: 48px 16px; text-align: center; }
  </style>
</head>
<body>
  <h1>BattlePlan</h1>
  <p>Free team chat and scheduling for sports teams.</p>
  <p><a href="/app/">Open BattlePlan</a></p>
</body>
</html>
HTML
fi

# 2. The web app under /app/ (WASM, with the JS fallback, like CI), numbered
# (ARCH §9): the build number is the count of commits in the checked-out
# history, so every build of a commit has the same number and each push to
# main a higher one, and the commit's short ID goes in too. Settings → About
# shows both. A shallow clone would count wrong, so it needs the full history
# (CI checks out with fetch-depth: 0).
if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  echo "This is a shallow clone, so the build number would be wrong: fetch the full history." >&2
  exit 1
fi
build_number=$(git rev-list --count HEAD)
commit=$(git rev-parse --short=7 HEAD)
echo "Building $flavor build $build_number ($commit)."
flutter build web --wasm -t "lib/main_$flavor.dart" --base-href /app/ -o "$PWD/$app" \
  --build-number="$build_number" --dart-define=APP_COMMIT="$commit" "$@"

rm -f "$app/.last_build_id"

# Long-cached app files (ARCH §6.6): the big files get names with a hash of
# their contents, so firebase.json's hashed-file rule lets browsers keep them
# for a year, and a new release has new names. flutter_bootstrap.js, which
# names them, stays no-cache. dart2js's deferred parts first, since
# main.dart.js names them.
hashed() { # file -> name with an 8-character content hash before the extension
  local dir name stem ext
  dir=$(dirname "$1"); name=$(basename "$1")
  case "$name" in
    *.part.js) stem="${name%.js}"; ext=js ;;
    *) stem="${name%.*}"; ext="${name##*.}" ;;
  esac
  echo "$stem.$(shasum -a 256 "$1" | cut -c1-8).$ext"
}
rename_in() { # file old new: replaces the quoted name old with new in file
  python3 - "$@" <<'PY'
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
if f'"{old}"' not in text:
    sys.exit(f"{path} doesn't name {old}")
open(path, "w").write(text.replace(f'"{old}"', f'"{new}"'))
PY
}
for part in "$app"/main.dart.js_*.part.js; do
  [ -f "$part" ] || continue
  new=$(hashed "$part")
  mv "$part" "$app/$new"
  rename_in "$app/main.dart.js" "$(basename "$part")" "$new"
done
for main in main.dart.wasm main.dart.mjs main.dart.js; do
  [ -f "$app/$main" ] || continue
  new=$(hashed "$app/$main")
  mv "$app/$main" "$app/$new"
  rename_in "$app/flutter_bootstrap.js" "$main" "$new"
done
# The fonts get hashed names too, renamed in assets/FontManifest.json, which
# names them and stays no-cache. The icon fonts hold only the icons a build
# uses (Flutter's icon tree shaking), so a build that adds an icon changes
# them under the same name: kept a day by that name, a browser that had the
# app open the day before drew the new icon from the old font, as nothing
# (#170's smiley beside Send, 2026-12-07). A font two families share (Black
# in Battleplan Sans and Battleplan Sans Black) is renamed once.
python3 - "$app/assets" <<'PY'
import hashlib, json, os, sys
assets = sys.argv[1]
manifest_path = os.path.join(assets, "FontManifest.json")
with open(manifest_path) as f:
    manifest = json.load(f)
renamed = {}
for family in manifest:
    for font in family["fonts"]:
        old = font["asset"]
        if old not in renamed:
            path = os.path.join(assets, old)
            with open(path, "rb") as f:
                digest = hashlib.sha256(f.read()).hexdigest()[:8]
            stem, ext = os.path.splitext(old)
            renamed[old] = f"{stem}.{digest}{ext}"
            os.rename(path, os.path.join(assets, renamed[old]))
        font["asset"] = renamed[old]
if not renamed:
    sys.exit(f"{manifest_path} names no fonts.")
with open(manifest_path, "w") as f:
    json.dump(manifest, f, separators=(",", ":"))
print(f"Gave {len(renamed)} fonts hashed names in {manifest_path}.")

# The engine asks for the manifest, then for every font in it, only once it
# runs, and the first frame waits for them all. A preload link for each in
# index.html starts them with the page instead (ARCH §5.6). crossorigin
# because the engine reads them with fetch(), which only picks up a preload
# made that way.
index_path = os.path.join(os.path.dirname(assets), "index.html")
with open(index_path) as f:
    html = f.read()
if "</head>" not in html:
    sys.exit(f"{index_path} has no </head> to put the fonts' preloads before.")
links = "".join(
    f'  <link rel="preload" as="fetch" crossorigin href="assets/{name}">\n'
    for name in ["FontManifest.json", *renamed.values()]
)
with open(index_path, "w") as f:
    f.write(html.replace("</head>", links + "</head>", 1))
PY
grep -q '<base href="/app/">' "$app/index.html" || {
  echo "$app/index.html doesn't have base href /app/." >&2
  exit 1
}

# Firebase's own scripts, which the app loads from www.gstatic.com once it
# runs and its first frame waits for, get modulepreload links in index.html,
# so browsers fetch them alongside the app (ARCH §5.6).
dart run tools/preload_firebase.dart "$app/index.html"

# The web engine's fallback fonts (Roboto, the emoji, and Noto for other
# scripts), served from /app/fonts/fallback/ so browsers never fetch them
# from fonts.gstatic.com; web/flutter_bootstrap.js points the engine there
# (ARCH §5.5). About 22 MB, downloaded here, not kept in the repo.
dart run tools/fetch_fallback_fonts.dart "$app/fonts/fallback"
grep -q "fontFallbackBaseUrl" "$app/flutter_bootstrap.js" || {
  echo "$app/flutter_bootstrap.js doesn't set fontFallbackBaseUrl." >&2
  exit 1
}

# 3. .well-known at the root, for Universal Links and App Links.
mkdir -p "$out/.well-known"
if [ -d "$well_known_src" ]; then
  cp -R "$well_known_src/." "$out/.well-known/"
fi
aasa="$out/.well-known/apple-app-site-association"
if [ -f "$aasa" ]; then
  if [ -n "${APPLE_TEAM_ID:-}" ]; then
    sed -i.bak "s/APPLE_TEAM_ID/$APPLE_TEAM_ID/g" "$aasa" && rm -f "$aasa.bak"
  else
    echo "APPLE_TEAM_ID isn't set: apple-app-site-association keeps its placeholder." >&2
  fi
fi
# assetlinks.json lists the SHA-256 of every key that signs the Android app:
# the upload key (the Android build's run summary) and, for prod, Play App
# Signing's key (Play Console, App integrity). They only exist once the
# upload key is made and the first bundle is in Google Play, so until then
# there's no file and this warns (docs/DEVELOPMENT.md, App Links).
[ -f "$out/.well-known/assetlinks.json" ] ||
  echo "No hosting/well-known/$flavor/assetlinks.json yet: Android App Links won't verify. It needs the upload key's and (prod) Play App Signing's SHA-256 (docs/DEVELOPMENT.md, App Links)." >&2

for f in "$out"/.well-known/*; do
  [ -f "$f" ] || continue
  python3 -m json.tool "$f" > /dev/null || { echo "$f isn't valid JSON." >&2; exit 1; }
done

echo "Built $out ($flavor): website at /, app at /app/, .well-known at the root."
