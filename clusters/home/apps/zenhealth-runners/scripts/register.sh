#!/usr/bin/env bash
# Makes the identity of the runner for checks, once, while /runner-state is
# empty. It runs before the runner's own container, which never sees the token
# and cannot write to /runner-state.
set -euo pipefail
if [ -s /runner-state/.runner ]; then exit 0; fi
if [ -z "${RUNNER_TOKEN:-}" ]; then
  echo "/runner-state is empty and there is no token: README.md, \"Register\"." >&2
  exit 1
fi
cd /home/runner
./config.sh --unattended --replace --url "$RUNNER_URL" --token "$RUNNER_TOKEN" \
  --name "$RUNNER_NAME" --labels "$RUNNER_LABELS" --work _work
for f in .runner .credentials .credentials_rsaparams; do
  install -m 600 "$f" "/runner-state/$f"
done
