#!/bin/bash
# Makes a free, self-made code signing certificate, once. macOS still asks people to approve the app the first time,
# but it can tell that later versions come from the same maker, so Full Disk Access should carry over between them.
#
# The key goes in its own keychain, apart from your login keychain. Nothing is marked as trusted on this Mac.
# Keep a private backup of both places below: if the key is lost, the next version counts as a new app.
set -euo pipefail

identity="Disk Usage Signing"
secrets="$HOME/.config/disk-usage-signing"
keychain="$HOME/Library/Keychains/disk-usage-signing.keychain-db"
if [ -e "$keychain" ] || [ -e "$secrets/keychain-password" ]; then
  echo "A signing certificate already exists. Nothing changed."
  exit 0
fi

umask 077
mkdir -p "$secrets"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
openssl rand -hex 24 > "$secrets/keychain-password"
password="$(cat "$secrets/keychain-password")"

cat > "$work/request.cnf" <<CNF
[req]
distinguished_name = name
x509_extensions = signing
prompt = no
[name]
CN = $identity
[signing]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -config "$work/request.cnf" -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$identity" -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/identity.p12" -passout "file:$secrets/keychain-password"

security create-keychain -p "$password" "$keychain"
security set-keychain-settings "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$work/identity.p12" -k "$keychain" -P "$password" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" >/dev/null
echo "Made the certificate \"$identity\" in $keychain"
