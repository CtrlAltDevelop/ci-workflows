#!/usr/bin/env bash
# Create an Android upload keystore for a project, with a store password and a
# separate key password you type, and set up signing for flutter-android.yml.
#
# It does three things, and prints no password:
#   1. creates <project>/<android-dir>/app/upload-keystore.jks (JKS, so the key
#      password can differ from the store password — PKCS12 cannot)
#   2. writes <project>/<android-dir>/key.properties for local release builds
#   3. sets ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS
#      and ANDROID_KEY_PASSWORD as secrets on a GitHub Environment, which is
#      where flutter-android.yml (sign: true, environment: <name>) reads them
#
# Usage, from anywhere:
#   android-upload-key.sh [--project DIR] [--android-dir PATH] [--environment NAME]
#                         [--repo OWNER/NAME] [--force] [--no-github]
#
#   --project DIR       project root (default: the git root of the current directory)
#   --android-dir PATH  Android folder inside the project (default: app/android)
#   --environment NAME  GitHub Environment holding the secrets (default: release)
#   --repo OWNER/NAME   GitHub repository (default: the project's own, via gh)
#   --force             replace an existing keystore; the old file is kept
#   --no-github         write the local files only, set no secrets
#
# The environment must exist and be limited to the branch that releases;
# the keystore and key.properties must be git-ignored (Flutter's Android
# template already ignores both).
set -euo pipefail

PROJECT=""
ANDROID_DIR="app/android"
ENVIRONMENT="release"
REPO=""
FORCE=0
GITHUB=1
while [ $# -gt 0 ]; do
  case "$1" in
    --project) PROJECT="${2:?--project needs a directory}"; shift 2 ;;
    --android-dir) ANDROID_DIR="${2:?--android-dir needs a path}"; shift 2 ;;
    --environment) ENVIRONMENT="${2:?--environment needs a name}"; shift 2 ;;
    --repo) REPO="${2:?--repo needs OWNER/NAME}"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --no-github) GITHUB=0; shift ;;
    -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
done

if [ -z "$PROJECT" ]; then
  PROJECT="$(git rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "Not in a git repository. Pass --project DIR." >&2; exit 2; }
fi
PROJECT="$(cd "$PROJECT" && pwd)"
ANDROID="$PROJECT/$ANDROID_DIR"
[ -d "$ANDROID/app" ] || { echo "No Android app folder at $ANDROID/app. Pass --android-dir." >&2; exit 2; }

KS="$ANDROID/app/upload-keystore.jks"
PROPS="$ANDROID/key.properties"
ALIAS="upload"
DNAME="${DNAME:-CN=$(basename "$PROJECT") Upload}"
MIN_LEN=8

find_keytool() {
  if command -v keytool >/dev/null 2>&1 && keytool -help >/dev/null 2>&1; then command -v keytool; return; fi
  local c
  for c in \
    "${JAVA_HOME:-/nonexistent}/bin/keytool" \
    "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" \
    "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" \
    "/opt/homebrew/opt/openjdk@21/bin/keytool"; do
    [ -x "$c" ] && { echo "$c"; return; }
  done
  return 1
}
KEYTOOL="$(find_keytool)" || { echo "keytool not found. Install a JDK or Android Studio." >&2; exit 1; }

if [ -e "$KS" ] && [ "$FORCE" -ne 1 ]; then
  echo "A keystore already exists at $KS. Re-run with --force to replace it (the old file is kept)." >&2
  exit 1
fi

# Refuse before creating anything if git would pick the secrets up.
if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  for f in "$KS" "$PROPS"; do
    git -C "$PROJECT" check-ignore -q "$f" \
      || { echo "$f is not git-ignored. Add it to .gitignore first." >&2; exit 1; }
  done
fi

read_password() { # $1 = prompt, result in REPLY_PASS
  local a b
  read -r -s -p "$1 (min $MIN_LEN chars): " a; echo
  read -r -s -p "Repeat: " b; echo
  [ "$a" = "$b" ] || { echo "Passwords do not match." >&2; exit 1; }
  [ "${#a}" -ge "$MIN_LEN" ] || { echo "Password must be at least $MIN_LEN characters." >&2; exit 1; }
  # A backslash or newline would be misread in key.properties.
  case "$a" in *\\*|*$'\n'*) echo "Password must not contain a backslash or newline." >&2; exit 1 ;; esac
  REPLY_PASS="$a"
}

read_password "Keystore (store) password"; PD_STORE="$REPLY_PASS"
read_password "Key password"; PD_KEY="$REPLY_PASS"
export PD_STORE PD_KEY

# Only now, with valid passwords in hand, move the old key aside.
if [ -e "$KS" ]; then
  OLD="$ANDROID/app/upload-keystore.$(date +%s).jks"
  mv "$KS" "$OLD"
  echo "Old keystore kept at: $OLD"
fi

"$KEYTOOL" -genkeypair -keystore "$KS" -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias "$ALIAS" -dname "$DNAME" -storepass:env PD_STORE -keypass:env PD_KEY >/dev/null 2>&1
chmod 600 "$KS"

( umask 177
  printf 'storeFile=upload-keystore.jks\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' \
    "$PD_STORE" "$ALIAS" "$PD_KEY" > "$PROPS" )

if [ "$GITHUB" -eq 1 ]; then
  [ -n "$REPO" ] || REPO="$(cd "$PROJECT" && gh repo view --json nameWithOwner -q .nameWithOwner)"
  printf '%s' "$PD_STORE" | gh secret set ANDROID_KEYSTORE_PASSWORD --env "$ENVIRONMENT" --repo "$REPO"
  printf '%s' "$PD_KEY"   | gh secret set ANDROID_KEY_PASSWORD --env "$ENVIRONMENT" --repo "$REPO"
  printf '%s' "$ALIAS"    | gh secret set ANDROID_KEY_ALIAS --env "$ENVIRONMENT" --repo "$REPO"
  base64 < "$KS"          | gh secret set ANDROID_KEYSTORE_BASE64 --env "$ENVIRONMENT" --repo "$REPO"
fi

# Confirm both passwords really work: the store opens, and the key is readable.
"$KEYTOOL" -list -v -keystore "$KS" -storepass:env PD_STORE -alias "$ALIAS" -keypass:env PD_KEY 2>/dev/null \
  | grep -E "Keystore type|Certificate fingerprints|SHA256" | head -3
unset PD_STORE PD_KEY
echo
echo "Done. Keystore: $KS"
echo "Now back up the .jks and both passwords somewhere outside this computer."
