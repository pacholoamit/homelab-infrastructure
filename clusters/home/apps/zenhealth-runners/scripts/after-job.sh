#!/usr/bin/env bash
# Runs before the pod is stopped, and holds that up while a job is running. The
# pod's terminationGracePeriodSeconds is the most that it can wait.
busy=yes
while [ -n "$busy" ]; do
  busy=
  for comm in /proc/[0-9]*/comm; do
    if read -r name < "$comm" && [ "$name" = Runner.Worker ]; then
      busy=yes
      sleep 3
      break
    fi
  done 2>/dev/null
done
