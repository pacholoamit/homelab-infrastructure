# zenhealth-runners

Two self-hosted GitHub Actions runners for `pacholoamit/ZenHealth`. GitHub ties a runner to one repository, so the
ZenOS runners beside them (`../zenos-runners`) cannot take ZenHealth's jobs. They share the namespace `github-runners`
and nothing else: the image is GitHub's own. A runner's identity is on a small Longhorn volume.

| Runner | Label | StatefulSet | What runs on it |
|---|---|---|---|
| `k8s-zenhealth-checks` | `zenhealth-checks` | `checks.yaml` | Checks: what a pull request brings. Never a key. |
| `k8s-zenhealth-deploy` | `zenhealth-deploy` | `deploy.yaml` | The deploy of `main`, with the deploy key, and whether there is a version to release. |

**Never give one runner both labels.** What a pull request's code leaves behind on a runner would be there when the
key is. What keeps them apart does not depend on ZenHealth's workflow files, which a pull request can change:

- **The runner for deploys refuses** every job that is not of `deploy-production.yml`, `agent-installers.yml` or
  `labs-installers.yml` on `main`, before its first step (`scripts/only-main.sh`). If one of them gets another name,
  change it there first.
- **A runner takes one job**, and then its container is made new from the image (`scripts/one-job.sh`). Its identity is
  mounted read-only. After several jobs in a row Kubernetes waits a little longer each time before it starts the
  container again, up to five minutes.
- **Only bun's packages stay for the next job**, on each runner its own: fetching them takes the line at home minutes.
  They go with the pod.
- **Neither reaches anything at home**: only the internet and the cluster's DNS (`network.yaml`).

What this does not keep out: code of a pull request can read the identity of the runner for checks, and change a package
that stays there. So whoever may write to ZenHealth's repository could make its checks say what they like. It never
reaches a deploy or a key. When in doubt, delete the pod `zenhealth-checks-0`, and register the runner anew.

Releases of ZenHealth do not run here: they need Windows and a Mac, and a Linux machine that is thrown away afterwards.

## Switch

ZenHealth's workflows read two repository variables. Without them the jobs run on GitHub's own machines, which are
billed.

```sh
gh variable set ZENHEALTH_RUNNER -R pacholoamit/ZenHealth --body zenhealth-checks
gh variable set ZENHEALTH_RUNNER_DEPLOY -R pacholoamit/ZenHealth --body zenhealth-deploy
gh variable delete ZENHEALTH_RUNNER -R pacholoamit/ZenHealth          # checks go back to GitHub's machines
gh variable delete ZENHEALTH_RUNNER_DEPLOY -R pacholoamit/ZenHealth   # deploys do
```

A job that waits for a runner that is offline goes on waiting. Delete the variable, cancel the run and start it again.

## Status

```sh
gh api repos/pacholoamit/ZenHealth/actions/runners --jq '.runners[] | {name, status, busy, labels: [.labels[].name]}'
kubectl -n github-runners get pods -l 'app in (zenhealth-checks, zenhealth-deploy)' -o wide
```

## Keep it current

**GitHub gives no jobs to a runner that is more than 30 days behind its newest version.** It shows the runner as online
all the same, and the jobs wait. What a runner updates by itself is gone with its container, so the image in both
StatefulSets has to follow https://github.com/actions/runner/releases. Renovate proposes each version as a pull request
here, and somebody has to merge it.

## Change

A change to a StatefulSet replaces the pod as soon as Flux applies it. A job that is running is waited for, up to 15
minutes. A change to a script alone counts from the next container on. To start a runner again by hand:

```sh
kubectl -n github-runners delete pod zenhealth-checks-0 --wait=false
```

## Register

A new runner, or one that GitHub has removed (after 14 days offline), registers with a token that is valid for one hour.
The token never goes into this repository, not even encrypted: it is a secret in the cluster for these minutes only.

```sh
gh api -X POST repos/pacholoamit/ZenHealth/actions/runners/registration-token --jq .token | tr -d '\n' \
  | kubectl -n github-runners create secret generic zenhealth-runner-registration --from-file=RUNNER_TOKEN=/dev/stdin
```

1. For one that was removed, empty its state first: delete the claim `state-zenhealth-<checks|deploy>-0`
   (`--wait=false`), and nothing else.
2. Delete its pod, and wait until GitHub shows the runner online.
3. `kubectl -n github-runners delete secret zenhealth-runner-registration`. The container that runs jobs never had it.

## Capacity

The checks run on k3s-node-3 alone. On 2026-12-27 it had 7.9 GiB of memory free at the least in two weeks, and the
ZenOS runners there had used 0.6 GiB each at the most: their heavy job, `validate`, runs on the TrueNAS box. If it
comes back to this cluster, look at k3s-node-3's memory again. The TrueNAS box has no room for another runner (its
runbook says so).