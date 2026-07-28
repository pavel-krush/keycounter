#!/bin/bash
# One-time setup: creates a persistent self-signed code-signing identity in the
# login keychain so that rebuilds keep their signature stable. With ad-hoc
# signing, every build gets a fresh CDHash and macOS forgets the Accessibility
# permission. With a stable identity, TCC matches by the certificate and the
# permission survives rebuilds.

set -e

IDENTITY="KeyCounter Self-Signed"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$IDENTITY" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "Identity '$IDENTITY' already exists. Nothing to do."
    exit 0
fi

echo "Creating self-signed code-signing identity '$IDENTITY'..."

TMPDIR=$(mktemp -d)
trap "rm -rf '$TMPDIR'" EXIT

cat > "$TMPDIR/openssl.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions    = v3_req
prompt             = no

[dn]
CN = $IDENTITY

[v3_req]
basicConstraints     = critical, CA:FALSE
keyUsage             = critical, digitalSignature
extendedKeyUsage     = critical, codeSigning
EOF

openssl req -newkey rsa:2048 -nodes \
    -keyout "$TMPDIR/key.pem" \
    -x509 -days 3650 \
    -out "$TMPDIR/cert.pem" \
    -config "$TMPDIR/openssl.cnf"

# macOS `security` tool only accepts legacy PKCS12 ciphers.
openssl pkcs12 -export -legacy \
    -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg SHA1 \
    -inkey "$TMPDIR/key.pem" \
    -in "$TMPDIR/cert.pem" \
    -out "$TMPDIR/cert.p12" \
    -password pass:keycounter \
    -name "$IDENTITY"

security import "$TMPDIR/cert.p12" \
    -k "$KEYCHAIN" \
    -P keycounter \
    -T /usr/bin/codesign \
    -T /usr/bin/security

# Allow codesign to use the key without ACL prompts on each rebuild.
security set-key-partition-list \
    -S apple-tool:,apple:,codesign: \
    -k "" \
    "$KEYCHAIN" >/dev/null 2>&1 || true

echo ""
echo "Done. Verify with:"
echo "  security find-identity -v -p codesigning | grep '$IDENTITY'"
echo ""
echo "Now rebuild: make release"
