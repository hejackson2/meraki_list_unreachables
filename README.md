# Meraki Unreachable Devices Report

A small Bash utility that queries the Cisco Meraki Dashboard API and produces a CSV report of devices that became unreachable/offline within a selected lookback window.

The script uses the Meraki device availability change history endpoint:

```text
GET /organizations/{organizationId}/devices/availabilities/changeHistory
```

It identifies events where a device status changed to `offline`, then finds the next matching status change back to `online` for the same device to determine the resolution time.

## Files

```text
meraki_list_unreachables.sh
```

## Requirements

- Bash
- `curl`
- `jq`
- A Cisco Meraki Dashboard API key
- A Meraki organization ID

On macOS, install `jq` with Homebrew if needed:

```bash
brew install jq
```

On Debian/Ubuntu:

```bash
sudo apt-get update
sudo apt-get install jq curl
```

## Meraki API Access

Your Meraki API key must have access to the target organization.

You can test your API key with:

```bash
curl -L \
  -H "Authorization: Bearer YOUR_MERAKI_API_KEY" \
  -H "Accept: application/json" \
  "https://api.meraki.com/api/v1/organizations"
```

A valid key should return a list of organizations you can access.

## Finding Your Organization ID

Use the same organizations endpoint to list the organizations your API key can access:

```bash
curl -s -L \
  -H "Authorization: Bearer YOUR_MERAKI_API_KEY" \
  -H "Accept: application/json" \
  "https://api.meraki.com/api/v1/organizations" \
| jq -r '.[] | [.id, .name] | @tsv'
```

Example output:

```text
123456    Example Organization
654321    Another Organization
```

Use the value in the first column as `ORG_ID`.

If you already exported your API key, you can run:

```bash
curl -s -L \
  -H "Authorization: Bearer ${API_KEY}" \
  -H "Accept: application/json" \
  "https://api.meraki.com/api/v1/organizations" \
| jq -r '.[] | [.id, .name] | @tsv'
```

## Usage

Make the script executable:

```bash
chmod +x meraki_list_unreachables.sh
```

Run with the default lookback window of 24 hours:

```bash
./meraki_list_unreachables.sh
```

Run with a custom lookback window, in hours:

```bash
./meraki_list_unreachables.sh 72
```

Save the output to a CSV file:

```bash
./meraki_list_unreachables.sh 24 > meraki_unreachable_devices_last_24h.csv
```

## Environment Variables

The script uses these optional environment variables:

| Variable | Description |
|---|---|
| `API_KEY` | Meraki Dashboard API key |
| `ORG_ID` | Meraki organization ID |

If either variable is not set, the script prompts you for it interactively.

Example using environment variables:

```bash
export API_KEY="your_meraki_api_key"
export ORG_ID="your_org_id"

./meraki_list_unreachables.sh 24 > meraki_unreachable_devices_last_24h.csv
```

Or set them only for a single run:

```bash
API_KEY="your_meraki_api_key" ORG_ID="your_org_id" ./meraki_list_unreachables.sh 24
```

## Output

The script writes CSV to standard output.

Columns:

| Column | Description |
|---|---|
| `Network` | Meraki network name |
| `Device` | Device name |
| `Serial` | Device serial number |
| `Model` | Device model |
| `Alerted` | Timestamp when the device changed to `offline` |
| `Resolved` | Timestamp when the device changed from `offline` to `online`, or `UNRESOLVED` |
| `Duration` | Time between `Alerted` and `Resolved`, or `UNRESOLVED` |

Example:

```csv
"Network","Device","Serial","Model","Alerted","Resolved","Duration"
"Store 123","swa1.store123","Q2XX-XXXX-XXXX","MS210-24P","2026-08-06T14:12:00.000000Z","2026-08-06T14:47:32.000000Z","00:35:32"
"Store 456","ap1.store456","Q3XX-XXXX-XXXX","MR46","2026-08-06T15:10:44.000000Z","UNRESOLVED","UNRESOLVED"
```

The CSV is sorted by `Network`, then `Device`.

## Duration Format

Durations under 24 hours are formatted as:

```text
HH:MM:SS
```

Durations over 24 hours are formatted as:

```text
Xd HH:MM:SS
```

Example:

```text
1d 02:14:09
```

## How It Works

For each availability change event returned by the Meraki API, the script extracts:

- Previous status from `.details.old[]`
- New status from `.details.new[]`

A device is considered unreachable when:

```text
statusNew == "offline"
```

A device is considered resolved when a later event for the same serial number has:

```text
statusOld == "offline"
statusNew == "online"
```

## Important Notes

- The script only sees events returned within the requested lookback window.
- If a device went offline before the lookback window and came back online during the window, the original `Alerted` time may not be present in the data.
- If a device went offline during the window but does not have a later online event in the returned data, `Resolved` and `Duration` are reported as `UNRESOLVED`.
- Timestamps are returned in UTC from the Meraki API.

## Security Notes

Do not commit your API key to GitHub.

Recommended options:

- Export `API_KEY` in your shell session.
- Use a local `.env` file that is excluded by `.gitignore`.
- Use your terminal prompt when the script asks for the key.

Example `.gitignore` entry:

```gitignore
.env
*.csv
```

## License

This project is licensed under the MIT License.

Copyright (c) 2026 hejackson2

The MIT License allows others to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of this software, provided the copyright notice and license text are included with copies or substantial portions of the software.

This software is provided "as is", without warranty of any kind. The author is not liable for claims, damages, or other liability arising from use or misuse of the software.

See [LICENSE](LICENSE) for the full license text.
