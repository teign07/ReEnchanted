#!/usr/bin/env bash
#
# publish_monthly_release.sh — upload a prepared, signed monthly shelf.
#
# Input is a directory made by prepare_monthly_release.py and then signed with
# sign_monthly_issue_manifest.swift: manifest.json, manifest.envelope.json and
# assets/ASSET_ID. Assets go up first and the signed envelope last, so a reader
# never sees a manifest naming a file that is not there yet. Asset IDs are
# immutable storage keys; changed bytes must carry a new ID.
#
# Usage:
#   scripts/publish_monthly_release.sh RELEASE_DIR                  # dry run: list what would upload
#   scripts/publish_monthly_release.sh RELEASE_DIR --publish        # upload, then verify live
#   scripts/publish_monthly_release.sh RELEASE_DIR --publish --all  # re-send every file
#
# A file the live shelf already lists with the same digest is skipped: it went
# up before that shelf's envelope did, and an asset ID never changes its bytes.
# If the live shelf can't be read, every file is sent.
#
# The private signing key is never read here and never uploaded.
set -euo pipefail

BUCKET="reenchanted-monthly-issues"
ORIGIN="https://reenchanted-physical-books.snow-potions.workers.dev"
PUBLIC_KEY="qlO/TluW8kH+biDJa+eJoWu6BY7a6WKduKF3LNhCBw4="
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND="$REPO_ROOT/docs/physical-book-backend"

RELEASE="${1:?usage: publish_monthly_release.sh RELEASE_DIR [--publish] [--all]}"
PUBLISH=0
ALL=0
for arg in "${@:2}"; do
  case "$arg" in
    --publish) PUBLISH=1 ;;
    --all) ALL=1 ;;
    *) echo "error: unknown option $arg" >&2; exit 1 ;;
  esac
done
RELEASE="$(cd "$RELEASE" && pwd)"

[[ -f "$RELEASE/manifest.json" && -f "$RELEASE/manifest.envelope.json" && -d "$RELEASE/assets" ]] ||
  { echo "error: $RELEASE needs manifest.json, manifest.envelope.json and assets/" >&2; exit 1; }
find "$RELEASE" -name "*.key" | grep -q . && { echo "error: a key file is inside the release directory" >&2; exit 1; }

# The envelope must verify against the app's public key and carry exactly the
# manifest bytes, and every declared asset must match its size and digest.
node - "$RELEASE" "$PUBLIC_KEY" <<'EOF'
const { createPublicKey, verify, createHash } = require('crypto');
const fs = require('fs');
const [dir, publicKey] = process.argv.slice(2);
const envelope = JSON.parse(fs.readFileSync(`${dir}/manifest.envelope.json`));
const payload = Buffer.from(envelope.payload, 'base64');
const key = createPublicKey({ format: 'der', type: 'spki',
  key: Buffer.concat([Buffer.from('302a300506032b6570032100', 'hex'), Buffer.from(publicKey, 'base64')]) });
if (!verify(null, payload, key, Buffer.from(envelope.signature, 'base64'))) throw Error('envelope signature does not verify');
if (!payload.equals(fs.readFileSync(`${dir}/manifest.json`))) throw Error('envelope was not signed from this manifest.json');
const manifest = JSON.parse(payload);
for (const issue of manifest.issues) for (const asset of issue.assets) {
  const bytes = fs.readFileSync(`${dir}/assets/${asset.id}`);
  if (bytes.length !== asset.byteCount) throw Error(`${asset.id}: size ${bytes.length} != ${asset.byteCount}`);
  if (createHash('sha256').update(bytes).digest('hex') !== asset.sha256.toLowerCase()) throw Error(`${asset.id}: digest mismatch`);
}
console.log(`Verified envelope (${envelope.keyID}) and ${manifest.issues.reduce((n, i) => n + i.assets.length, 0)} assets.`);
EOF

# Read the live envelope the way an app does: a desk session, then a shelf
# session, then the manifest. Prints nothing if any step fails.
INSTALLATION="publish-check-$(uuidgen)"
json() { python3 -c "import sys,json;print(json.load(sys.stdin)['$1'])"; }
live_envelope() {
  local desk shelf
  desk=$(curl -sf -X POST "$ORIGIN/sessions" -H "X-Installation-ID: $INSTALLATION" \
    -H 'Content-Type: application/json' -d '{}' | json token 2>/dev/null) || return 0
  shelf=$(curl -sf -X POST "$ORIGIN/monthly-issues/session" -H "X-Installation-ID: $INSTALLATION" \
    -H "Authorization: Bearer $desk" -H 'Content-Type: application/json' \
    -d '{"signedTransactions":[]}' | json token 2>/dev/null) || return 0
  curl -sf "$ORIGIN/monthly-issues/manifest" -H "X-Installation-ID: $INSTALLATION" \
    -H "Authorization: Bearer $shelf" || return 0
}

# Which files to send. The helper prints one asset ID per line, then a last
# line: "skipped N" when the live shelf was read, or "unread" when it wasn't.
SELECT_ASSETS='
import base64, json, sys
release = json.load(open(sys.argv[1]))
wanted = [(a["id"], a["sha256"].lower()) for i in release["issues"] for a in i["assets"]]
try:
    envelope = json.load(open(sys.argv[2]))
    live = json.loads(base64.b64decode(envelope["payload"]))
    on_shelf = {a["id"]: a["sha256"].lower() for i in live["issues"] for a in i["assets"]}
except Exception:
    for asset_id, _ in wanted:
        print(asset_id)
    print("unread")
    sys.exit(0)
skipped = 0
for asset_id, digest in wanted:
    if on_shelf.get(asset_id) == digest:
        skipped += 1
    else:
        print(asset_id)
print(f"skipped {skipped}")
'

ASSETS=()
SKIPPED=0
if [[ $ALL -eq 1 ]]; then
  while IFS= read -r id; do ASSETS+=("$id"); done < <(cd "$RELEASE/assets" && ls)
else
  LIVE="$(mktemp)"
  trap 'rm -f "$LIVE"' EXIT
  live_envelope > "$LIVE" || true
  while IFS= read -r line; do
    case "$line" in
      "skipped "*) SKIPPED="${line#skipped }" ;;
      unread) echo "Couldn't read the live shelf; sending every file." ;;
      *) ASSETS+=("$line") ;;
    esac
  done < <(python3 -c "$SELECT_ASSETS" "$RELEASE/manifest.json" "$LIVE")
fi
echo "Assets to upload: ${#ASSETS[@]} (${SKIPPED} already on the live shelf), then manifest.envelope.json -> r2://$BUCKET"
if [[ $PUBLISH -eq 0 ]]; then
  [[ ${#ASSETS[@]} -gt 0 ]] && printf '  %s\n' "${ASSETS[@]}"
  echo "Dry run. Re-run with --publish to upload."
  exit 0
fi

cd "$BACKEND"
for id in ${ASSETS[@]+"${ASSETS[@]}"}; do
  npx wrangler r2 object put "$BUCKET/assets/$id" --file "$RELEASE/assets/$id" \
    --content-type application/octet-stream --remote >/dev/null
  echo "  uploaded assets/$id"
done
npx wrangler r2 object put "$BUCKET/manifest.envelope.json" --file "$RELEASE/manifest.envelope.json" \
  --content-type application/json --remote >/dev/null
echo "  uploaded manifest.envelope.json (last)"

# Read it back. The Worker caches verified inventory for up to 30 seconds, so
# wait that out before comparing.
sleep 31
live_envelope | cmp -s - "$RELEASE/manifest.envelope.json" &&
  echo "Live manifest matches the release." ||
  { echo "error: live manifest differs from $RELEASE/manifest.envelope.json" >&2; exit 1; }
