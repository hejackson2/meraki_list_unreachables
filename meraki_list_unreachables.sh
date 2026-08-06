#!/usr/bin/env bash
set -euo pipefail

LOOKBACK_HOURS="${1:-24}"

if ! [[ "$LOOKBACK_HOURS" =~ ^[0-9]+$ ]] || [[ "$LOOKBACK_HOURS" -lt 1 ]]; then
  echo "Usage: $0 [lookback_hours]" >&2
  echo "lookback_hours must be a positive integer. Defaults to 24." >&2
  exit 1
fi

if [[ -z "${API_KEY:-}" ]]; then
  read -rsp "Enter Meraki API key: " API_KEY
  echo
fi

if [[ -z "${ORG_ID:-}" ]]; then
  read -rp "Enter Meraki organization ID: " ORG_ID
fi

if [[ -z "$API_KEY" ]]; then
  echo "API key is required." >&2
  exit 1
fi

if [[ -z "$ORG_ID" ]]; then
  echo "Organization ID is required." >&2
  exit 1
fi

TIMESPAN=$((LOOKBACK_HOURS * 3600))

curl -s -L \
  -H "Authorization: Bearer ${API_KEY}" \
  -H "Accept: application/json" \
  "https://api.meraki.com/api/v1/organizations/${ORG_ID}/devices/availabilities/changeHistory?timespan=${TIMESPAN}" \
| jq -r '
  def parse_ts:
    sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601;

  def pad2:
    tostring | if length == 1 then "0" + . else . end;

  def fmt_duration($seconds):
    ($seconds | floor) as $total
    | (($total / 86400) | floor) as $days
    | ((($total % 86400) / 3600) | floor) as $hours
    | ((($total % 3600) / 60) | floor) as $minutes
    | ($total % 60) as $seconds
    | if $days > 0 then
        "\($days)d \($hours | pad2):\($minutes | pad2):\($seconds | pad2)"
      else
        "\($hours | pad2):\($minutes | pad2):\($seconds | pad2)"
      end;

  def duration($alerted; $resolved):
    if $resolved == "UNRESOLVED" then
      "UNRESOLVED"
    else
      (($resolved | parse_ts) - ($alerted | parse_ts)) | fmt_duration(.)
    end;

  map(
    . + {
      statusOld: ([.details.old[]? | select(.name == "status") | .value][0] // "unknown"),
      statusNew: ([.details.new[]? | select(.name == "status") | .value][0] // "unknown")
    }
  )
  | sort_by(.device.serial, .ts)
  | group_by(.device.serial)
  | map(
      . as $events
      | [
          range(0; length) as $i
          | select($events[$i].statusNew == "offline")
          | {
              network:  ($events[$i].network.name // "Unknown"),
              device:   ($events[$i].device.name // "Unnamed"),
              serial:   ($events[$i].device.serial // "Unknown"),
              model:    ($events[$i].device.model // "Unknown"),
              alerted:  $events[$i].ts,
              resolved: (
                [
                  $events[$i+1:][]
                  | select(.statusOld == "offline" and .statusNew == "online")
                ][0].ts // "UNRESOLVED"
              )
            }
            | . + { duration: duration(.alerted; .resolved) }
        ]
    )
  | flatten
  | sort_by(.network, .device)
  | ["Network", "Device", "Serial", "Model", "Alerted", "Resolved", "Duration"],
    (.[] | [.network, .device, .serial, .model, .alerted, .resolved, .duration])
  | @csv
'
