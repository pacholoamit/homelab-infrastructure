#!/usr/bin/env bash
# Starts the runner for checks, for one job. Then the container ends, and
# Kubernetes makes a new one from the image: nothing that a pull request's code
# left behind is there for the next.
set -euo pipefail
cd /home/runner
for f in .runner .credentials .credentials_rsaparams; do
  install -m 600 "/runner-state/$f" "$f"
done
./env.sh
exec ./run.sh --once
