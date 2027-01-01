#!/usr/bin/env bash
# run-dsh-sandboxed — run the optional DeepSeek Harness inside bubblewrap.
#
# dsh is preview software that executes model-generated code and loads plugins,
# and it has no isolation guarantee of its own (see docs/OPTIONAL_SECOND_HARNESS.md).
# This wrapper gives it: only its own directory writable, no home, private /tmp,
# network ON (it must reach the API), and death with the parent process.
#
# Usage:  scripts/run-dsh-sandboxed.sh --version
#         scripts/run-dsh-sandboxed.sh web --no-open
#
# This is a mitigation, not a security claim.

set -euo pipefail

DSH_ROOT="${DSH_ROOT:-$HOME/tools/dsh}"
DSH_HOME="${DSH_HOME:-$DSH_ROOT/home}"
BIN="$DSH_ROOT/node_modules/.bin/dsh"

[ -x "$BIN" ] || { echo "dsh not installed at $BIN — see docs/OPTIONAL_SECOND_HARNESS.md §2"; exit 1; }
command -v bwrap >/dev/null 2>&1 || { echo "bubblewrap (bwrap) is required for the sandboxed run"; exit 1; }
mkdir -p "$DSH_HOME"

exec bwrap \
  --unshare-all --share-net --die-with-parent --new-session \
  --ro-bind /usr /usr --ro-bind /lib /lib --ro-bind /lib64 /lib64 --ro-bind /bin /bin \
  --ro-bind /etc/ssl /etc/ssl --ro-bind /etc/resolv.conf /etc/resolv.conf \
  --bind "$DSH_ROOT" "$DSH_ROOT" \
  --tmpfs /tmp --dev /dev --proc /proc \
  --clearenv \
  --setenv PATH /usr/local/bin:/usr/bin:/bin \
  --setenv HOME "$DSH_HOME" \
  --setenv DSH_HOME "$DSH_HOME" \
  --chdir "$DSH_ROOT" \
  "$BIN" "$@"
