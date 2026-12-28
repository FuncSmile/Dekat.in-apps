#!/usr/bin/env bash
set -euo pipefail

# Build and atomically publish a Dekat.in Android release APK for backend-hosted updates.
# Backend serves it safely via:
#   GET /api/v1/app/version
#   GET /api/v1/app/download/android

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOBILE_DIR="$ROOT_DIR/dekatin_mobile"
BACKEND_DIR="$ROOT_DIR/dekatin-backend"
RELEASES_DIR="$BACKEND_DIR/releases"
PUBSPEC_PATH="$MOBILE_DIR/pubspec.yaml"
BUILT_APK_PATH="$MOBILE_DIR/build/app/outputs/flutter-apk/app-release.apk"

VERSION=""
BUILD_NUMBER=""
MIN_VERSION=""
FORCE_UPDATE=false
RELEASE_NOTES="Perbaikan performa dan pembaruan tampilan terbaru Dekat.in."
API_URL=""
REMOTE_TARGET=""
SKIP_BUILD=false
NO_BUMP_PUBSPEC=false
KEEP_COUNT=3

usage() {
  cat <<'EOF'
Usage: ./scripts/release_apk.sh --version <X.Y.Z> [options]

Options:
  --version <X.Y.Z>        Release version name (required, e.g. 1.1.0)
  --build-number <int>     Android versionCode (auto-increments if omitted)
  --min-version <X.Y.Z>    Minimum supported version (default: existing or 1.0.0)
  --force                  Mark this release as a forced update
  --notes "<text>"         Release notes shown in the in-app update dialog
  --api-url <url>          Override API_BASE_URL passed via --dart-define
  --remote <user@host:dir> Upload APK + latest.json atomically over SSH/SCP
                           (dir should point to dekatin-backend root on server)
  --skip-build             Reuse existing build/app/outputs/flutter-apk/app-release.apk
  --no-bump-pubspec        Do not modify dekatin_mobile/pubspec.yaml version
  --keep <N>               Number of latest APKs to keep in releases/ (default: 3)
  -h, --help               Show this help message

Examples:
  ./scripts/release_apk.sh --version 1.1.0 --notes "UI baru dan radar lebih cepat"
  ./scripts/release_apk.sh --version 1.2.0 --min-version 1.1.0 --force --api-url https://api.dekat.in
  ./scripts/release_apk.sh --version 1.2.0 --remote ubuntu@server:/opt/dekatin/dekatin-backend
EOF
}

is_semver() {
  [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
}

compute_sha256() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | awk '{print $1}'
  else
    echo "Error: sha256sum or shasum is required" >&2
    exit 1
  fi
}

file_size_bytes() {
  local file="$1"
  if stat -c%s "$file" >/dev/null 2>&1; then
    stat -c%s "$file"
  else
    stat -f%z "$file"
  fi
}

json_escape() {
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$1" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))'
  else
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/}"
    printf '"%s"' "$s"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      VERSION="${2:-}"; shift 2 ;;
    --build-number)
      BUILD_NUMBER="${2:-}"; shift 2 ;;
    --min-version)
      MIN_VERSION="${2:-}"; shift 2 ;;
    --force)
      FORCE_UPDATE=true; shift ;;
    --notes)
      RELEASE_NOTES="${2:-}"; shift 2 ;;
    --api-url)
      API_URL="${2:-}"; shift 2 ;;
    --remote)
      REMOTE_TARGET="${2:-}"; shift 2 ;;
    --skip-build)
      SKIP_BUILD=true; shift ;;
    --no-bump-pubspec)
      NO_BUMP_PUBSPEC=true; shift ;;
    --keep)
      KEEP_COUNT="${2:-3}"; shift 2 ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1 ;;
  esac
done

if [[ -z "$VERSION" ]]; then
  echo "Error: --version <X.Y.Z> is required." >&2
  usage
  exit 1
fi

if ! is_semver "$VERSION"; then
  echo "Error: invalid --version '$VERSION' (expected X.Y.Z)." >&2
  exit 1
fi

if ! [[ "$KEEP_COUNT" =~ ^[0-9]+$ ]] || [[ "$KEEP_COUNT" -lt 1 ]]; then
  echo "Error: --keep must be a positive integer." >&2
  exit 1
fi

# Determine build number (auto-increment from pubspec.yaml and latest.json).
if [[ -z "$BUILD_NUMBER" ]]; then
  pubspec_build=0
  if [[ -f "$PUBSPEC_PATH" ]]; then
    pubspec_line="$(grep -E '^version:[[:space:]]*' "$PUBSPEC_PATH" | head -n1 || true)"
    if [[ "$pubspec_line" =~ \+([0-9]+) ]]; then
      pubspec_build="${BASH_REMATCH[1]}"
    fi
  fi

  manifest_build=0
  if [[ -f "$RELEASES_DIR/latest.json" ]] && command -v python3 >/dev/null 2>&1; then
    manifest_build="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(int(d.get("build_number") or 0))' "$RELEASES_DIR/latest.json" 2>/dev/null || echo 0)"
  fi

  max_build="$pubspec_build"
  if [[ "$manifest_build" -gt "$max_build" ]]; then
    max_build="$manifest_build"
  fi
  BUILD_NUMBER="$((max_build + 1))"
fi

if ! [[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || [[ "$BUILD_NUMBER" -lt 1 ]]; then
  echo "Error: --build-number must be a positive integer." >&2
  exit 1
fi

if [[ -z "$MIN_VERSION" ]]; then
  if [[ -f "$RELEASES_DIR/latest.json" ]] && command -v python3 >/dev/null 2>&1; then
    MIN_VERSION="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("min_supported_version") or "1.0.0")' "$RELEASES_DIR/latest.json" 2>/dev/null || echo "1.0.0")"
  else
    MIN_VERSION="1.0.0"
  fi
fi

if ! is_semver "$MIN_VERSION"; then
  echo "Error: invalid --min-version '$MIN_VERSION' (expected X.Y.Z)." >&2
  exit 1
fi

if [[ ! -f "$MOBILE_DIR/android/key.properties" ]]; then
  echo "WARNING: dekatin_mobile/android/key.properties not found; APK will be signed with DEBUG key." >&2
  echo "         Android devices will reject updating across different signing keys in production." >&2
fi

if [[ "$NO_BUMP_PUBSPEC" == false ]]; then
  echo "==> Updating $PUBSPEC_PATH version to ${VERSION}+${BUILD_NUMBER}"
  sed -i -E "s/^version:[[:space:]]*.*/version: ${VERSION}+${BUILD_NUMBER}/" "$PUBSPEC_PATH"
fi

if [[ "$SKIP_BUILD" == false ]]; then
  BUILD_ARGS=(
    build apk --release
    "--build-name=$VERSION"
    "--build-number=$BUILD_NUMBER"
    "--dart-define=APP_VERSION=$VERSION"
  )
  if [[ -n "$API_URL" ]]; then
    BUILD_ARGS+=("--dart-define=API_BASE_URL=$API_URL")
  fi
  echo "==> Building release APK: flutter ${BUILD_ARGS[*]}"
  (cd "$MOBILE_DIR" && flutter "${BUILD_ARGS[@]}")
else
  echo "==> Skipping build (--skip-build)"
fi

if [[ ! -f "$BUILT_APK_PATH" ]]; then
  echo "Error: APK not found at $BUILT_APK_PATH" >&2
  exit 1
fi

APK_FILENAME="dekatin-v${VERSION}.apk"
SHA256="$(compute_sha256 "$BUILT_APK_PATH")"
SIZE_BYTES="$(file_size_bytes "$BUILT_APK_PATH")"
RELEASED_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
ESCAPED_NOTES="$(json_escape "$RELEASE_NOTES")"

MANIFEST_CONTENT="$(cat <<EOF
{
  "latest_version": "${VERSION}",
  "build_number": ${BUILD_NUMBER},
  "min_supported_version": "${MIN_VERSION}",
  "force_update": ${FORCE_UPDATE},
  "apk_filename": "${APK_FILENAME}",
  "apk_sha256": "${SHA256}",
  "apk_size_bytes": ${SIZE_BYTES},
  "release_notes": ${ESCAPED_NOTES},
  "released_at": "${RELEASED_AT}"
}
EOF
)"

mkdir -p "$RELEASES_DIR"
TMP_APK="$RELEASES_DIR/${APK_FILENAME}.tmp"
TMP_MANIFEST="$RELEASES_DIR/latest.json.tmp"

echo "==> Publishing locally to $RELEASES_DIR/$APK_FILENAME"
cp "$BUILT_APK_PATH" "$TMP_APK"
mv -f "$TMP_APK" "$RELEASES_DIR/$APK_FILENAME"
printf '%s\n' "$MANIFEST_CONTENT" > "$TMP_MANIFEST"
mv -f "$TMP_MANIFEST" "$RELEASES_DIR/latest.json"

# Prune older APKs while keeping the newest KEEP_COUNT releases.
echo "==> Pruning old APKs (keeping latest $KEEP_COUNT)"
mapfile -t OLD_APKS < <(ls -1t "$RELEASES_DIR"/*.apk 2>/dev/null | tail -n "+$((KEEP_COUNT + 1))" || true)
for old_apk in "${OLD_APKS[@]}"; do
  if [[ -n "$old_apk" && "$old_apk" != "$RELEASES_DIR/$APK_FILENAME" ]]; then
    echo "    Removing old release: $(basename "$old_apk")"
    rm -f "$old_apk"
  fi
done

if [[ -n "$REMOTE_TARGET" ]]; then
  REMOTE_HOST="${REMOTE_TARGET%%:*}"
  REMOTE_DIR="${REMOTE_TARGET#*:}"
  if [[ -z "$REMOTE_HOST" || -z "$REMOTE_DIR" || "$REMOTE_HOST" == "$REMOTE_TARGET" ]]; then
    echo "Error: --remote must be in format user@host:/path/to/dekatin-repo-or-backend" >&2
    exit 1
  fi

  # Expand leading ~/ safely on the remote host and auto-detect repo root vs dekatin-backend.
  RESOLVED_REMOTE_RELEASES="$(
    ssh "$REMOTE_HOST" bash -s -- "$REMOTE_DIR" <<'REMOTE_RESOLVE'
set -euo pipefail
dir="$1"
if [[ "$dir" == "~" ]]; then
  dir="$HOME"
elif [[ "$dir" == "~/"* ]]; then
  dir="$HOME/${dir#\~/}"
fi
dir="${dir%/}"
if [[ -d "$dir/dekatin-backend" ]]; then
  releases_dir="$dir/dekatin-backend/releases"
else
  releases_dir="$dir/releases"
fi
mkdir -p "$releases_dir"
cd "$releases_dir"
pwd -P
REMOTE_RESOLVE
  )"

  if [[ -z "$RESOLVED_REMOTE_RELEASES" ]]; then
    echo "Error: failed to resolve remote releases directory for '$REMOTE_TARGET'." >&2
    exit 1
  fi

  echo "==> Uploading atomically to $REMOTE_HOST:$RESOLVED_REMOTE_RELEASES"
  scp "$RELEASES_DIR/$APK_FILENAME" "$REMOTE_HOST:$RESOLVED_REMOTE_RELEASES/${APK_FILENAME}.tmp"
  scp "$RELEASES_DIR/latest.json" "$REMOTE_HOST:$RESOLVED_REMOTE_RELEASES/latest.json.tmp"
  ssh "$REMOTE_HOST" "chmod 644 '$RESOLVED_REMOTE_RELEASES/${APK_FILENAME}.tmp' '$RESOLVED_REMOTE_RELEASES/latest.json.tmp' && mv -f '$RESOLVED_REMOTE_RELEASES/${APK_FILENAME}.tmp' '$RESOLVED_REMOTE_RELEASES/$APK_FILENAME' && mv -f '$RESOLVED_REMOTE_RELEASES/latest.json.tmp' '$RESOLVED_REMOTE_RELEASES/latest.json' && (ls -1t '$RESOLVED_REMOTE_RELEASES'/*.apk 2>/dev/null | tail -n +$((KEEP_COUNT + 1)) | xargs -r rm -f)"
fi

SIZE_MB="$(awk "BEGIN {printf \"%.2f\", $SIZE_BYTES / 1048576}")"
echo ""
echo "Release published successfully!"
echo "  Version   : v${VERSION}+${BUILD_NUMBER} (min: v${MIN_VERSION}, force: ${FORCE_UPDATE})"
echo "  File      : $RELEASES_DIR/$APK_FILENAME (${SIZE_MB} MB)"
echo "  SHA-256   : $SHA256"
echo "  Metadata  : $RELEASES_DIR/latest.json"
echo "  Endpoints : GET /api/v1/app/version | GET /api/v1/app/download/android"
