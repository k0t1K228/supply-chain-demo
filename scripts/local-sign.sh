#!/usr/bin/env bash
set -euo pipefail

REF=${REG:-localhost:5000}/${NAME:-supply-chain-demo}
TAG=${1:?usage: $0 <tag>}

docker build -t "$REF:$TAG" .

# гейт: падаем, если есть HIGH/CRITICAL с доступным исправлением
trivy image --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$REF:$TAG"

DIGEST=$(docker push "$REF:$TAG" | awk '/digest:/ {print $3}')
IMG=$REF@$DIGEST
echo "image: $IMG"

mkdir -p sbom
syft "$IMG" -o spdx-json=sbom/sbom.spdx.json -o cyclonedx-json=sbom/sbom.cdx.json

read -rsp "Cosign key password: " COSIGN_PASSWORD; echo
export COSIGN_PASSWORD

cosign sign --yes --key cosign.key --use-signing-config=false --tlog-upload=false "$IMG"
cosign attest --yes --key cosign.key --type spdxjson --predicate sbom/sbom.spdx.json \
  --use-signing-config=false --tlog-upload=false "$IMG"

cosign verify --key cosign.pub --insecure-ignore-tlog=true "$IMG" > /dev/null
cosign verify-attestation --key cosign.pub --type spdxjson --insecure-ignore-tlog=true "$IMG" > /dev/null
echo "OK: $IMG подписан, SBOM приложен"
