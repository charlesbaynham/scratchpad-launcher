#!/usr/bin/env bash
# One-off: create the APK signing key on your own machine and store it as GitHub Actions secrets.
# Needs a JDK (keytool), openssl and a logged-in gh. Usage: scripts/new-signing-key.sh [DIR]
set -euo pipefail
repo=charlesbaynham/scratchpad-launcher
dir=${1:-$HOME/keys/scratchpad-launcher}
alias=scratchpad
for tool in keytool openssl gh; do command -v "$tool" >/dev/null || { echo "Missing: $tool"; exit 1; }; done
gh auth status >/dev/null || exit 1
umask 077
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
keystore=$dir/release.keystore
env_file=$dir/credentials.env

# Reuse an existing key: replacing it would stop the phone accepting updates.
if [ -e "$keystore" ] || [ -e "$env_file" ]; then
    echo "Using the existing key in $dir"
    # shellcheck disable=SC1090
    source "$env_file"
else
    RELEASE_KEYSTORE_PASSWORD=$(openssl rand -hex 24)
    export RELEASE_KEYSTORE_PASSWORD
    cat > "$env_file" <<EOF
export RELEASE_KEYSTORE_PATH="$keystore"
export RELEASE_KEYSTORE_PASSWORD=$RELEASE_KEYSTORE_PASSWORD
export RELEASE_KEY_PASSWORD=$RELEASE_KEYSTORE_PASSWORD
export RELEASE_KEY_ALIAS=$alias
EOF
    keytool -genkeypair -keystore "$keystore" -storetype PKCS12 -alias "$alias" \
        -keyalg RSA -keysize 4096 -validity 36500 -dname "CN=Scratchpad Launcher" \
        -storepass:env RELEASE_KEYSTORE_PASSWORD
fi

base64 < "$keystore" | gh secret set RELEASE_KEYSTORE_BASE64 --repo "$repo"
printf %s "$RELEASE_KEYSTORE_PASSWORD" | gh secret set RELEASE_KEYSTORE_PASSWORD --repo "$repo"
echo "Done. Back up $dir somewhere private: GitHub never shows the secrets again."
