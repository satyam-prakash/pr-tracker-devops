#!/bin/bash
# ============================================================
# Nagios NRPE Plugin: check_pr_tracker_services.sh
# Usage: check_pr_tracker_services.sh <app|monitor>
# ============================================================

ROLE="${1:-app}"

if [ "$ROLE" = "monitor" ]; then
  UNITS=(
    pr-tracker-poller
    nagios4
    apache2
  )
else
  UNITS=(
    nginx
    pr-tracker-gateway
    pr-tracker-auth
    pr-tracker-main
    pr-tracker-ai
    pr-tracker-mongodb
  )
fi

FAILED=()
for u in "${UNITS[@]}"; do
  if ! systemctl is-active --quiet "$u"; then
    FAILED+=("$u")
  fi
done

if [ ${#FAILED[@]} -gt 0 ]; then
  echo "CRITICAL - Inactive $ROLE services: ${FAILED[*]} | active=$((${#UNITS[@]} - ${#FAILED[@]}))"
  exit 2
fi

echo "OK - All ${#UNITS[@]} PR Tracker ($ROLE) systemd services are active | active=${#UNITS[@]}"
exit 0
