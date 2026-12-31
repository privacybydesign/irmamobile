#!/usr/bin/env bash
# Installs SQLCipher for jobs that build or vet the Go bridge for the (Linux) runner itself:
# irmago links it through cgo and finds it with pkg-config. The Android builds do not need it,
# they use the prebuilt libraries that bind_go.sh downloads.
set -euo pipefail

# When a mirror cannot be reached, `apt-get update` only warns and `apt-get install` then fails
# because it cannot find the package. So every attempt does both.
for attempt in 1 2 3; do
  if sudo apt-get -o Acquire::Retries=3 update && sudo apt-get -o Acquire::Retries=3 install -y libsqlcipher-dev; then
    exit 0
  fi
  echo "::warning::Installing libsqlcipher-dev failed (attempt $attempt of 3)"
  if [ "$attempt" -lt 3 ]; then
    sleep $((attempt * 20))
  fi
done
exit 1
