#!/usr/bin/env bash
# Must fail: a trial harness that reports this as a pass is broken.
set -euo pipefail
echo "candidate-bad: the expected output is missing" >&2
exit 7
