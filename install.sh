#!/usr/bin/env bash
# Speedscore Netview for Linux: install on Ubuntu (24.04 LTS or newer; x86_64 or arm64).
#
#   curl -fsSL https://raw.githubusercontent.com/Ericsipad/speedscore-netview/main/install.sh | sudo bash
#
# The same command updates or repairs a server that already runs Speedscore Netview; its settings and results stay.
#
# What it does: it downloads the signed release list and the two programs from this repository's bin folder, checks
# the list's signature against the key below and the programs against the list, and hands over to the program's own
# installer. That installer writes every system part, starts the service, checks that it runs, and puts the server
# back as it was if it does not.
#
# It ends by showing the address of the server's setup and recovery page, the page's certificate fingerprint, a
# one-time code to set the page's password, the server's public IP and the link key to type on speedscore.net
# (My Account -> Connected devices -> Add a server).
set -euo pipefail

# The public GitHub repository the program is downloaded from (its bin/ folder).
REPO="Ericsipad/speedscore-netview"
RELEASE_URL="https://raw.githubusercontent.com/$REPO/main/bin"
# The release key (Ed25519, base64): every release list must carry this key's signature.
RELEASE_KEY="mUU+hfdDMxIaJ5lEyfUmBswehnTr/ZuPhADtcdcFtGc="

say() { printf '%s\n' "$*"; }
fail() { printf '\nSpeedscore Netview install: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || fail "run it with sudo:  curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | sudo bash"

# Ubuntu 24.04 or newer only.
[ -r /etc/os-release ] || fail "this is not Ubuntu. Speedscore Netview runs on Ubuntu 24.04 LTS or newer."
. /etc/os-release
[ "${ID:-}" = ubuntu ] || fail "this is ${PRETTY_NAME:-not Ubuntu}. Speedscore Netview runs on Ubuntu 24.04 LTS or newer."
major="${VERSION_ID%%.*}"
[ "$major" -ge 24 ] 2>/dev/null || fail "this is $PRETTY_NAME. Speedscore Netview needs Ubuntu 24.04 LTS or newer."

case "$(uname -m)" in
  x86_64) ARCH=x86_64 ;;
  aarch64) ARCH=aarch64 ;;
  *) fail "this machine type ($(uname -m)) is not supported. Speedscore Netview runs on x86_64 and arm64." ;;
esac

[ "${#RELEASE_KEY}" = 44 ] || fail "this copy of the install script carries no release key. Use the one from github.com/$REPO."

say "Installing Speedscore Netview on $PRETTY_NAME ($ARCH)."

export DEBIAN_FRONTEND=noninteractive
if ! command -v curl >/dev/null 2>&1 || ! command -v openssl >/dev/null 2>&1; then
  say "- curl and openssl"
  apt-get update -q >/dev/null || fail "the package lists could not be read (apt-get update). Nothing was changed."
  apt-get install -y -q curl openssl ca-certificates >/dev/null || fail "curl and openssl could not be installed. Nothing was changed."
fi

umask 077
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
tool="speedscore-netview-recovery-$ARCH"
files="release.json release.json.sig speedscore-netview-$ARCH $tool"
if [ -n "${SPEEDSCORE_NETVIEW_FROM:-}" ]; then
  # A folder that already holds the release (the project's own tests). Its files pass the same checks.
  for f in $files; do cp "$SPEEDSCORE_NETVIEW_FROM/$f" "$tmp/$f" || fail "$f is not in $SPEEDSCORE_NETVIEW_FROM."; done
else
  say "- downloading the release from github.com/$REPO"
  for f in $files; do
    curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --max-time 600 "$RELEASE_URL/$f" -o "$tmp/$f" || fail "the download of $f failed. Nothing was changed; run the command again."
  done
fi

# The list's signature, with the key above (Ed25519 over the file's exact bytes).
{ printf '\x30\x2a\x30\x05\x06\x03\x2b\x65\x70\x03\x21\x00'; printf '%s' "$RELEASE_KEY" | base64 -d; } > "$tmp/key.der" 2>/dev/null || fail "the release key in this script is damaged."
tr -d ' \n\r' < "$tmp/release.json.sig" | base64 -d > "$tmp/sig.bin" 2>/dev/null || fail "the release list's signature is unreadable. Nothing was changed."
openssl pkeyutl -verify -pubin -keyform DER -inkey "$tmp/key.der" -rawin -in "$tmp/release.json" -sigfile "$tmp/sig.bin" >/dev/null 2>&1 \
  || fail "the release list does not carry Speedscore's signature. Nothing was changed."
# The installer program must be one the signed list names.
have="$(sha256sum "$tmp/$tool" | cut -d' ' -f1)"
grep -q "\"sha256\": \"$have\"" "$tmp/release.json" || fail "the downloaded program does not match the signed release list. Nothing was changed."
[ "$(head -c 4 "$tmp/$tool" | od -An -tx1 | tr -d ' \n')" = 7f454c46 ] || fail "the downloaded file is not a Linux program."
chmod 700 "$tmp/$tool"

# The program's own installer: it checks both programs against the list again, writes the system parts in stages,
# starts the service and watches it. On a failure it says which stage failed and puts back what was there.
# Started by the server itself (a systemd unit) and not by a person:
# a release that failed here twice is then not tried a third time by itself.
how=""
[ -z "${SPEEDSCORE_NETVIEW_UPGRADE:-}" ] || [ -z "${INVOCATION_ID:-}" ] || how="--automatic"
"$tmp/$tool" system install --from "$tmp" $how || fail "the install did not finish (the reason is above). Run the command again to continue; sudo speedscore-netview-recovery status shows where it stands."

# An update of a linked server ends here.
[ -z "${SPEEDSCORE_NETVIEW_UPGRADE:-}" ] || { say "Speedscore Netview is updated."; exit 0; }
if [ -e /var/lib/speedscore-netview/server.json ]; then
  say ""
  say "Speedscore Netview is updated. This server stays linked to your account."
  exit 0
fi

say ""
say "Speedscore Netview is installed and running."
say "All services on this server are managed in your Speedscore web dashboard (speedscore.net)."
say ""
# The link key to type on speedscore.net: the service fetches it in its first seconds. `setup` shows it and waits
# until the server is linked (Ctrl+C stops the waiting; `sudo speedscore-netview setup` shows the key again).
for try in 1 2 3 4 5 6 7 8 9 10; do
  if speedscore-netview setup 2>/dev/null; then exit 0; fi
  sleep 3
done
speedscore-netview setup
