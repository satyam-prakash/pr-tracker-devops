#!/bin/bash
# ============================================================
# Nagios Plugin: check_pr_tracker_metrics.sh
# Usage: check_pr_tracker_metrics.sh <metrics_url> <github_rate_limit|ai_error_rate>
# ============================================================

METRICS_URL="${1:-http://127.0.0.1:5003/metrics}"
MODE="${2:-github_rate_limit}"

METRICS_DATA=$(curl -sf --max-time 5 "$METRICS_URL")
if [ $? -ne 0 ] || [ -z "$METRICS_DATA" ]; then
  echo "CRITICAL - Unable to scrape $METRICS_URL"
  exit 2
fi

if [ "$MODE" = "github_rate_limit" ]; then
  REMAINING=$(echo "$METRICS_DATA" | awk '/^github_rate_limit_remaining / {print int($2); exit}')
  if [ -z "$REMAINING" ]; then
    echo "OK - GitHub rate limit metric not yet populated (no upstream GitHub calls yet)"
    exit 0
  elif [ "$REMAINING" -lt 10 ]; then
    echo "CRITICAL - GitHub API rate limit critically low: $REMAINING remaining | remaining=$REMAINING;100;10"
    exit 2
  elif [ "$REMAINING" -lt 100 ]; then
    echo "WARNING - GitHub API rate limit low: $REMAINING remaining | remaining=$REMAINING;100;10"
    exit 1
  else
    echo "OK - GitHub API rate limit remaining: $REMAINING | remaining=$REMAINING;100;10"
    exit 0
  fi

elif [ "$MODE" = "ai_error_rate" ]; then
  RESULT=$(echo "$METRICS_DATA" | awk '
    /^http_requests_total\{/ && /route="\/api\/analyze/ {
      val = $NF + 0
      total += val
      if ($0 ~ /status="5[0-9][0-9]"/) err += val
    }
    END {
      if (total == 0) printf "0.0 0 0"
      else printf "%.2f %d %d", (err / total) * 100, err, total
    }
  ')
  PCT=$(echo "$RESULT" | awk '{print $1}')
  ERR=$(echo "$RESULT" | awk '{print $2}')
  TOT=$(echo "$RESULT" | awk '{print $3}')

  IS_CRIT=$(awk -v p="$PCT" 'BEGIN {print (p > 25) ? 1 : 0}')
  IS_WARN=$(awk -v p="$PCT" 'BEGIN {print (p > 10) ? 1 : 0}')

  if [ "$IS_CRIT" -eq 1 ]; then
    echo "CRITICAL - AI /api/analyze 5xx rate ${PCT}% ($ERR/$TOT) | error_pct=${PCT}%;10;25"
    exit 2
  elif [ "$IS_WARN" -eq 1 ]; then
    echo "WARNING - AI /api/analyze 5xx rate ${PCT}% ($ERR/$TOT) | error_pct=${PCT}%;10;25"
    exit 1
  else
    echo "OK - AI /api/analyze 5xx rate ${PCT}% ($ERR/$TOT) | error_pct=${PCT}%;10;25"
    exit 0
  fi
else
  echo "UNKNOWN - Invalid check mode: $MODE"
  exit 3
fi
