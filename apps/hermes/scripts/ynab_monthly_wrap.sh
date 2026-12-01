#!/usr/bin/env bash
# Cron pre-run for the monthly YNAB wrap. The job fires at 01:00 and 02:00 UTC on the 1st;
# only the run that lands at 12:00 Australia/Sydney (AEDT or AEST) proceeds.
set -euo pipefail
hour=$(TZ=Australia/Sydney date +%H)
if [[ "${FORCE_WRAP:-0}" != "1" && "$hour" != "12" ]]; then
  echo '{"wakeAgent": false}'
  exit 0
fi

# uv ships under /opt/hermes/tools/uv-<version>-<target>/ and is not on PATH in cron/gateway shells.
# Resolve it by glob so image updates that bump the version don't break this script.
uv_bin=$(command -v uv || true)
if [[ -z "$uv_bin" ]]; then
  for c in /opt/hermes/tools/uv-*/uv; do
    [[ -x "$c" ]] && uv_bin="$c"
  done
fi
if [[ -z "$uv_bin" ]]; then
  echo "ynab_monthly_wrap.sh: uv not found on PATH or under /opt/hermes/tools/uv-*/" >&2
  exit 1
fi

cd /opt/data/cache/scratch
exec "$uv_bin" run --quiet --with matplotlib python3 /opt/data/skills/productivity/monthly-financial-wrap/scripts/build_wrap_data.py "$@"
