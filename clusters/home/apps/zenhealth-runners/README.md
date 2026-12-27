# zenhealth-runners

Two self-hosted GitHub Actions runners for `pacholoamit/ZenHealth`. GitHub ties a runner to one repository, so the
ZenOS runners beside them (`../zenos-runners`) cannot take ZenHealth's jobs. They share the ZenOS runners' image and
the namespace `github-runners`, which are described there. A runner's identity is on a small Longhorn volume. Its
checkout and caches are in the pod and go with it: the first job after a restart takes longer.

| Runner | Label | StatefulSet | What runs on it |
|---|---|---|---|
| `k8s-zenhealth-checks` | `zenhealth-checks` | `checks.yaml` | Checks: what a pull request brings. Never a key. |
| `k8s-zenhealth-deploy` | `zenhealth-deploy` | `deploy.yaml` | The deploy of `main`, with the deploy key. |

**Never give one runner both labels.** What a pull request's code leaves behind on a runner would be there when the
key is.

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

## Redeploy (after changing a StatefulSet or the image)

Only while the runner shows `busy: false`: deleting its pod cancels the job that it is running. It keeps its identity.

```sh
kubectl -n github-runners delete pod zenhealth-checks-0
```

The image is the ZenOS runners', by its digest. Raise it here when it is raised there.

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
3. `kubectl -n github-runners delete secret zenhealth-runner-registration`, then delete the pod once more while it is
   idle, so that no process keeps the token.

## Capacity

The checks run on k3s-node-3 alone. On 2026-12-27 it had 7.9 GiB of memory free at the least in two weeks, and the
ZenOS runners there had used 0.6 GiB each at the most: their heavy job, `validate`, runs on the TrueNAS box. If it
comes back to this cluster, look at k3s-node-3's memory again. The TrueNAS box has no room for another runner (its
runbook says so).