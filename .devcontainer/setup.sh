#!/bin/bash
# Installs the course tools at the versions the labs were tested with,
# and keeps your keys safe if the workspace is ever rebuilt.
set -e
COSIGN=3.1.4
JQ=1.8.2
# SHA-256 fingerprints from each project's published checksums, checked against the real files.
# If a download doesn't match, setup stops instead of installing it.
JQ_SHA256=b1c22172dd303f3be49e935aa56aa48a8b7a46e0bc838b4997d3bb451495870f
COSIGN_SHA256=6db74c0ad58e69fca184bf0c6c4be40304aa12ab81b4b672042f91979934d547

verify() {  # verify <file> <expected sha256> <name>
  got=$(sha256sum "$1" | cut -d' ' -f1)
  if [ "$got" != "$2" ]; then
    echo "STOP: $3 download does not match its expected fingerprint."
    echo "      expected $2"
    echo "      got      $got"
    echo "      Nothing was installed. Tell your instructor."
    rm -f "$1"; exit 1
  fi
  echo "    fingerprint OK"
}

echo "==> Installing git, a C compiler, make and Python"
sudo apt-get update -qq
sudo apt-get install -y -qq git build-essential make python3 curl ca-certificates >/dev/null

echo "==> Installing jq $JQ"
curl -fsSLo /tmp/jq "https://github.com/jqlang/jq/releases/download/jq-$JQ/jq-linux-amd64"
verify /tmp/jq "$JQ_SHA256" "jq"
sudo install -m 755 /tmp/jq /usr/local/bin/jq && rm -f /tmp/jq

echo "==> Installing cosign $COSIGN"
curl -fsSLo /tmp/cosign.deb "https://github.com/sigstore/cosign/releases/download/v$COSIGN/cosign_${COSIGN}_amd64.deb"
verify /tmp/cosign.deb "$COSIGN_SHA256" "cosign"
sudo dpkg -i /tmp/cosign.deb >/dev/null && rm -f /tmp/cosign.deb

# Codespaces only keeps /workspaces when a workspace is rebuilt. Point the folders the labs
# use for keys and installed files there, so the lesson commands work unchanged and survive a rebuild.
echo "==> Making key folders that survive a rebuild"
KEEP=/workspaces/.course-keep
sudo mkdir -p "$KEEP/ssh" "$KEEP/vsa-keys" "$KEEP/slsa-course"
sudo chown -R "$(id -u):$(id -g)" "$KEEP"; chmod 700 "$KEEP/ssh" "$KEEP/vsa-keys"
if [ ! -e ~/.ssh ] || [ -z "$(ls -A ~/.ssh 2>/dev/null)" ]; then
  rm -rf ~/.ssh && ln -s "$KEEP/ssh" ~/.ssh
else
  for f in slsa_signing slsa_signing.pub; do [ -e ~/.ssh/$f ] || ln -s "$KEEP/ssh/$f" ~/.ssh/$f; done
fi
[ -e ~/vsa-keys ] || ln -s "$KEEP/vsa-keys" ~/vsa-keys
[ -e ~/slsa-course ] || ln -s "$KEEP/slsa-course" ~/slsa-course

# Codespaces signs gh in with a limited token that can't change repository settings.
# The labs need your own sign-in (gh auth login in Module 0), so stop that token taking priority.
grep -q 'SLSA course' ~/.bashrc || cat >> ~/.bashrc <<'RC'

# SLSA course: use your own GitHub sign-in (gh auth login), not the Codespaces token
unset GITHUB_TOKEN
RC

echo ""
echo "==> Done. Your tools:"
echo "    $(gh --version | head -1)"
echo "    $(jq --version)"
echo "    $(cosign version 2>/dev/null | grep -i '^GitVersion' || cosign version 2>&1 | head -1)"
echo "    $(cc --version | head -1)"
echo ""
echo "Next: open a new terminal and carry on with 'Sign in to GitHub' in Module 0."
