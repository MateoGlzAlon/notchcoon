#!/bin/bash
# Creates the certificate that build.sh signs with, in the login keychain
set -euo pipefail
name="Notchcoon Local Signing"
if security find-certificate -c "$name" > /dev/null 2>&1; then
    # Not a success: `make certificate` would go on and reset the permissions.
    echo "The certificate already exists" >&2
    exit 1
fi
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$name" \
    -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" \
    -keyout "$dir/key.pem" -out "$dir/cert.pem" 2> /dev/null
keychain="$(security login-keychain | xargs)"
# No app may use the key without asking (-T ""), and it cannot be exported (-x).
security import "$dir/key.pem" -k "$keychain" -x -T ""
security import "$dir/cert.pem" -k "$keychain"
echo "Done: certificate \"$name\""
