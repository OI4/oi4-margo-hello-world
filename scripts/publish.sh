#!/usr/bin/env bash
# Publishes all artefacts of the OI4 Margo Hello World app to an OCI registry
# (by default the Harbor instance of the Margo sandbox):
#
#   1. container image      <registry>/library/oi4-hello-world:<version>
#   2. Helm chart           <registry>/library/oi4-hello-world-helm:<version>
#   3. Compose archive      <registry>/library/oi4-hello-world-compose:<version>
#   4. Margo app package    <registry>/library/oi4-hello-world-app-package:latest
#
# Requirements: docker, helm, oras, tar – and a registry that trusts/accepts the caller.
# Usage: scripts/publish.sh            (all steps)
#        scripts/publish.sh image|helm|compose|package
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
REGISTRY="${REGISTRY:-harbor.machine:8443}"
ORG="${OCI_ORGANIZATION:-library}"
REGISTRY_USER="${REGISTRY_USER:-admin}"
REGISTRY_PASS="${REGISTRY_PASS:-Harbor12345}" # default of the Margo sandbox Harbor

IMAGE="$REGISTRY/$ORG/oi4-hello-world:$VERSION"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

log() { printf '\n==> %s\n' "$*"; }

login() {
  echo "$REGISTRY_PASS" | docker login "$REGISTRY" -u "$REGISTRY_USER" --password-stdin >/dev/null
  echo "$REGISTRY_PASS" | helm registry login "$REGISTRY" -u "$REGISTRY_USER" --password-stdin >/dev/null 2>&1
  echo "$REGISTRY_PASS" | oras login "$REGISTRY" -u "$REGISTRY_USER" --password-stdin >/dev/null
}

publish_image() {
  log "Building container image $IMAGE"
  docker build --quiet --build-arg VERSION="$VERSION" -t "$IMAGE" "$ROOT"
  log "Pushing container image"
  docker push --quiet "$IMAGE"
}

publish_helm() {
  log "Packaging Helm chart oi4-hello-world-helm:$VERSION"
  local chart="$WORK/chart"
  cp -R "$ROOT/deploy/helm/oi4-hello-world-helm" "$chart"
  sed -i.bak -E "s|^(  repository:).*|\1 $REGISTRY/$ORG/oi4-hello-world|; s|^(  tag:).*|\1 \"$VERSION\"|" "$chart/values.yaml"
  rm -f "$chart/values.yaml.bak"
  helm package "$chart" --version "$VERSION" --app-version "$VERSION" -d "$WORK" >/dev/null
  log "Pushing Helm chart to oci://$REGISTRY/$ORG"
  helm push "$WORK/oi4-hello-world-helm-$VERSION.tgz" "oci://$REGISTRY/$ORG"
}

publish_compose() {
  log "Creating Compose archive oi4-hello-world-compose:$VERSION"
  # Margo expects exactly one top-level directory named after the component
  local dir="$WORK/compose/hello-world-compose"
  mkdir -p "$dir"
  sed -E "s|image: .*oi4-hello-world:.*|image: $IMAGE|" "$ROOT/deploy/compose/compose.yaml" > "$dir/compose.yaml"
  tar -czf "$WORK/oi4-hello-world-compose-$VERSION.tar.gz" -C "$WORK/compose" hello-world-compose
  log "Pushing Compose archive"
  (cd "$WORK" && oras push "$REGISTRY/$ORG/oi4-hello-world-compose:$VERSION" \
    --artifact-type "application/vnd.org.margo.component.compose+json" \
    "oi4-hello-world-compose-$VERSION.tar.gz:application/vnd.org.margo.component.compose.tar+gzip" >/dev/null)
}

publish_package() {
  log "Pushing Margo application package oi4-hello-world-app-package:latest"
  local pkg="$WORK/package"
  cp -R "$ROOT/margo" "$pkg"
  sed -i.bak -E "s|harbor.machine:8443/library|$REGISTRY/$ORG|g; s|^(  version:).*|\1 $VERSION|; s|^(          revision:).*|\1 $VERSION|" "$pkg/margo.yaml"
  rm -f "$pkg/margo.yaml.bak"
  (cd "$pkg" && oras push "$REGISTRY/$ORG/oi4-hello-world-app-package:latest" \
    --artifact-type "application/vnd.margo.app.v1+json" \
    "margo.yaml:application/vnd.margo.app.description.v1+yaml" \
    "resources/icon.svg:application/vnd.margo.app.icon.v1+svg" \
    "resources/description.md:application/vnd.margo.app.descriptionFile.v1+markdown" \
    "resources/release-notes.md:application/vnd.margo.app.releaseNotes.v1+markdown" \
    "resources/license.txt:application/vnd.margo.app.licenseFile.v1+plain" >/dev/null)
}

login
case "${1:-all}" in
  image) publish_image ;;
  helm) publish_helm ;;
  compose) publish_compose ;;
  package) publish_package ;;
  all) publish_image; publish_helm; publish_compose; publish_package ;;
  *) echo "usage: $0 [all|image|helm|compose|package]" >&2; exit 2 ;;
esac
log "Done – version $VERSION published to $REGISTRY/$ORG"
