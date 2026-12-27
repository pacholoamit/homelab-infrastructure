#!/usr/bin/env bash
# ACTIONS_RUNNER_HOOK_JOB_STARTED on the runner for deploys: runs before the
# first step of every job, and lets only these workflows go on, as `main` has
# them. A pull request can write this runner's label into its own copy of a
# workflow, so the runner itself has to refuse.
if [ "${GITHUB_REF:-}" = refs/heads/main ]; then
  for workflow in deploy-production agent-installers labs-installers; do
    if [ "${GITHUB_WORKFLOW_REF:-}" = "pacholoamit/ZenHealth/.github/workflows/$workflow.yml@refs/heads/main" ]; then
      exit 0
    fi
  done
fi

said="Refused: this machine takes the workflows of main and nothing else, not ${GITHUB_WORKFLOW_REF:-a job that does not say what it is}."
echo "$said"
echo "$said" > /proc/1/fd/1 || true

# A hook that fails still lets steps with `if: always()` run. So the process
# that would run them is ended, and GitHub is told that the job failed.
pid=$$
while [ "$pid" -gt 1 ]; do
  parent=1
  while read -r key value; do
    if [ "$key" = PPid: ]; then parent=$value; fi
  done < "/proc/$pid/status"
  pid=$parent
  read -r name < "/proc/$pid/comm"
  if [ "$name" = Runner.Worker ]; then
    kill -9 "$pid"
    exit 1
  fi
done
# It was not found: end everything here, and the container starts again.
kill -9 -1
