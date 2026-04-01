#!/bin/bash

# Generate self-signed TLS certificate for Keycloak

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CERT_DIR="$SCRIPT_DIR/../certs"

# Create certs directory if it doesn't exist
mkdir -p "$CERT_DIR"

# Generate private key
openssl genrsa -out "$CERT_DIR/tls.key" 2048

# Generate certificate signing request
openssl req -new -key "$CERT_DIR/tls.key" \
  -out "$CERT_DIR/tls.csr" \
  -subj "/CN=keycloak.local/O=Keycloak/C=US"

# Generate self-signed certificate (valid for 365 days)
openssl x509 -req -days 365 \
  -in "$CERT_DIR/tls.csr" \
  -signkey "$CERT_DIR/tls.key" \
  -out "$CERT_DIR/tls.crt"

# Create Kubernetes secret
echo "Creating Kubernetes secret..."
kubectl create secret tls keycloak-tls \
  --cert="$CERT_DIR/tls.crt" \
  --key="$CERT_DIR/tls.key" \
  -n keycloak \
  --dry-run=client -o yaml | kubectl apply -f -

echo "TLS certificate generated and secret created!"
echo "Certificate location: $CERT_DIR/tls.crt"
echo "Private key location: $CERT_DIR/tls.key"
