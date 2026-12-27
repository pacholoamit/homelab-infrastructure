#!/usr/bin/env bash
# Starts the runner, for one job. Then the container ends, and Kubernetes makes
# a new one from the image. What a job left in _work is thrown away here, but for
# the packages that bun has fetched.
set -euo pipefail
cd /home/runner
mkdir -p _work
find _work -mindepth 1 -maxdepth 1 ! -name .packages ! -name lost+found -exec rm -rf {} +
for f in .runner .credentials .credentials_rsaparams; do
  install -m 600 "/runner-state/$f" "$f"
done
./env.sh
exec ./run.sh --once
