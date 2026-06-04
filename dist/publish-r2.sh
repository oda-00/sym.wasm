#!/bin/sh
# publish-r2.sh — upload the dist/ tree + get.sh to a Cloudflare R2 bucket, so
# that `curl -fsSL https://<your-host>/get.sh | sh` serves the prebuilt
# toolchain while the source repo stays private. Driven by the release workflow
# (.github/workflows/publish-dist.yml) but runnable locally too.
#
#   R2_BUCKET=sigil-dist \
#   CLOUDFLARE_ACCOUNT_ID=xxxx CLOUDFLARE_API_TOKEN=xxxx \
#   sh dist/publish-r2.sh
#
# The bucket ends up mirroring this layout (which get.sh expects):
#   get.sh
#   <target>/symc   <target>/sigil   …   (e.g. x64-linux/symc)
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

: "${R2_BUCKET:?set R2_BUCKET to your R2 bucket name}"
: "${CLOUDFLARE_ACCOUNT_ID:?set CLOUDFLARE_ACCOUNT_ID (account that owns the bucket)}"
: "${CLOUDFLARE_API_TOKEN:?set CLOUDFLARE_API_TOKEN (a token with R2 edit permission)}"
WRANGLER="${WRANGLER:-npx --yes wrangler@3}"

ctype() {  # guess a content-type from the file name
  case "$1" in
    *.wasm)      echo application/wasm ;;
    *.sh)        echo text/x-shellscript ;;
    *.ps1)       echo text/plain ;;
    *.md)        echo text/markdown ;;
    *.html)      echo text/html ;;
    *)           echo application/octet-stream ;;   # symc/sigil/.exe/.efi
  esac
}

put() {  # put <local-file> <bucket-key>
  echo "  -> $2"
  $WRANGLER r2 object put "$R2_BUCKET/$2" --file "$1" \
    --content-type "$(ctype "$1")" --remote >/dev/null
}

echo "publishing dist/ + get.sh to r2://$R2_BUCKET"
# the installer entrypoint lives at the bucket root: <host>/get.sh
put "$ROOT/get.sh" "get.sh"
# the whole dist/ tree, preserving relative paths (no spaces in any name here)
for key in $(cd "$ROOT/dist" && find . -type f | sed 's,^\./,,'); do
  put "$ROOT/dist/$key" "$key"
done
echo "done. test:  curl -fsSL https://<your-host>/get.sh | sh"
