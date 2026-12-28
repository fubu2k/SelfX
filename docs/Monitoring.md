# Monitoring

SelfX Service checks the device status on every device (see [Device status](Configuration.md#device-status)). Two
optional ways show this status centrally. Both only read what the SelfX service already writes on the device.
SelfX itself sends nothing; Intune and Log Analytics collect the data.

| Way | Systems | What you need |
|---|---|---|
| [Intune Remediations](#intune-remediations-windows-11) | Windows 11 | Intune and a license for Remediations (for example Windows Enterprise E3 or E5) |
| [Log Analytics](#log-analytics-with-the-azure-monitor-agent) | Windows 11 and Windows Server | The [inventory file](#inventory-file), the Azure Monitor Agent, a data collection rule and a Log Analytics workspace |

The package wizard offers both on the page *More settings* and puts the files into the output folder
(`Detect-SelfXHealth.ps1`, `SelfX-Inventory-DCR.json`). For a package for Windows Server it offers only the
inventory file: Intune does not manage Windows Server.

## Contents

- [Intune Remediations (Windows 11)](#intune-remediations-windows-11)
- [Inventory file](#inventory-file)
- [Log Analytics with the Azure Monitor Agent](#log-analytics-with-the-azure-monitor-agent)
- [Sample queries (KQL)](#sample-queries-kql)
- [What was not tested](#what-was-not-tested)

## Intune Remediations (Windows 11)

`tools\Intune\Detect-SelfXHealth.ps1` is a detection script for Intune Remediations. It runs as SYSTEM in
Windows PowerShell 5.1, reads the status cache of the service and changes nothing. No remediation script is needed.

**What it checks first.** The cache `%ProgramData%\SelfXService\Cache\Health.json` is used only when:

- Windows is Windows 11 and SelfX is installed (`%ProgramFiles%\SelfXService\Config` exists),
- neither `%ProgramData%\SelfXService`, the folder `Cache` nor the file is a link,
- the file belongs to SYSTEM or the Administrators group (checked by SID),
- the file has 1 to 60000 bytes and is valid JSON,
- the file is younger than two intervals of the background checks (`IntervalMinutes` in `Health_Config.xml`,
  default 15, so 30 minutes).

**Output.** Exactly one line of at most 2000 characters (Intune keeps at most 2048):

```text
SelfX Error | IME=OK; Defender=OK; Compliance=Pending; Applications=Error; Disk=OK; BitLocker=OK; SecureBoot=OK; PendingReboot=OK; Updates=Pending; SearchIndex=OK | FailedApps=0a1b2c3d-0000-4000-8000-00000000000a:0x87D1041C
```

Per check type the worst status of its rows (`Error`, `Pending`, `Unknown`, `OK`), then at most 20 failed apps
with their error code (`Stalled` for a download without progress). The line has no names, no detail texts, no user
names and no paths. It also has no time, so it only changes when the status changes.

The sentences that the window shows on the status cards are not part of this line, the status cache or the log: they
are built in the window from the technical detail, in the language of the user.

The check types stand in the order of the check script: `IME`, `Defender`, `Compliance`, `Applications`, `Disk`,
`BitLocker`, `SecureBoot`, `PendingReboot`, `Updates`, `SearchIndex`. `Service` (own services) and `Custom` (own checks) follow, but only
when `Health_Config.xml` lists any; the example above has none. A type without a row is not in the line, for example
`SearchIndex`, `IME`, `Defender`, `BitLocker` or `SecureBoot` when the check is switched off with `Enabled="false"`. `FailedApps` appears only when at least one app failed
or stalled; without such an app the line ends after the last check type.

| Exit code | Meaning | Intune shows |
|---|---|---|
| `0` | No row is `Error` (`Pending` and `Unknown` are warnings) | Without issues |
| `1` | A row is `Error`, or the cache cannot be used (`SelfX Unavailable \| <reason>`) | With issues |

**Create the script package.** In the Intune admin center: *Devices* > *Manage devices* > *Scripts and
remediations* > *Create script package*.

1. *Detection script file*: `Detect-SelfXHealth.ps1` from the output folder of the wizard. No remediation script.
2. *Run this script using the logged-on credentials*: **No** (SYSTEM).
3. *Enforce script signature check*: **No**. Yes only when the wizard signed the script (trust mode Signature)
   and the signing certificate is trusted on the devices.
4. *Run script in 64-bit PowerShell*: **Yes**.
5. Assign it to the same device groups as SelfX, with a schedule such as daily.

The result is in the package under *Device status*, column *Pre-remediation detection output*.

**Good to know.**

- On battery the background checks pause (`PauseOnBattery`), and with `Background Enabled="false"` the cache is only
  updated when a user opens SelfX. The cache then gets older than two intervals and the line says
  `SelfX Unavailable | status cache is older than ...` (exit code 1).
- When the service refuses every start, the background checks do not run either, and the line says the same. The
  reason is in the event log SelfX (see [Windows event log](Installation.md#windows-event-log)), for example
  event 4005 when normal users may change the installation or open its private copy `System`, 4006 or 4007.
- An action as SYSTEM writes 4010 and then 4011 or 4012. Since protocol 1.3.0 the last field of these three events is
  the run ID of the run (field 5 of 4010, field 7 of 4011 and 4012; the older fields keep their place). The same run ID
  is in `SelfXService.log`, in every line of the script log (`[Run <run id>]`, see
  [Architecture](Architecture.md)) and in the ticket of the user, so a failed action in the event log leads to its log lines (see [Run ID](Configuration.md#run-id)).
  Exit code 3 of a System action means "nothing to do" (for example the Intune service is missing): the window of a solution
  from the list, of the *Fix* button of the Intune service row and of *Try again* on the company apps card
  (`SelfX_Apps_RetryInstall.ps1` without the Intune Management Extension) shows *Not needed any more*; the event stays
  4012 with exit code 3 and the run ID.
  Field list: [Fields for a SIEM](Installation.md#fields-for-a-siem).
- Windows updates and Secure Boot: 4024 names an update that failed at least twice (KB number, error code, attempts), 4025 a device
  whose Secure Boot certificates of 2023 are not in place. Both come from the background check, so on battery and with
  `Background Enabled="false"` only when a user opens SelfX, and not on a terminal server while the device status is off there. Windows writes
  events of its own to the log *System*: [20 (WindowsUpdateClient)](https://learn.microsoft.com/troubleshoot/windows-server/installing-updates-features-roles/troubleshoot-windows-update-error-0x80070002#symptom-4-cumulative-update-rollback)
  for every failed installation and [1801, 1795, 1796 and 1808 (TPM-WMI)](https://support.microsoft.com/kb/5016061) for the certificates.
- Debug mode of the service (see [Debug mode](Configuration.md#debug-mode)): 4016 when it is switched on (field 2 the end
  time in UTC), 4017 when it ends (field 2 `Expired`, `Removed`, `Invalid` or `Unsafe`), 4018 when the key
  `HKLM\SOFTWARE\SelfX\Diagnostics` can be changed by a normal account. A SIEM rule on 4018 finds a manipulated key;
  4016 on many devices at once means a debug script was assigned too widely.
- Policy key not protected (see [Policies](Policies.md)): 4019 when another account than SYSTEM and Administrators may change
  `HKLM\SOFTWARE\Policies\SelfX`; no policy applies then, also no blocked action (blocked actions are allowed again, as
  without a policy). A SIEM rule on 4019 finds a manipulated key. The service writes 4019 again when the rate limit of the
  security events left it out.
- Many rejected requests in a short time (4002) are rate limited: after 10 entries in 10 minutes the service writes
  4099 with the event ID and the number left out, about 15 seconds after the window has ended and also when the
  service stops. Every rejected request counts, also one whose line `SelfXService.Requests.log` leaves out (that log keeps
  at most 20 rejected requests per minute and names the rest in one line `Rate limit: n further rejected request(s) ...`,
  at the latest about 15 seconds after that minute and when the service stops). A SIEM rule on 4002 should therefore
  also count field 3 of 4099 with field 2 = `4002`. A user who starts more than 20 actions as SYSTEM in one hour gets `BUSY`
  (R39), also after a restart of the device, and a caller whose SID cannot be read gets `ERROR Action is not allowed`
  (R36); both write 4002. A file of the check before a start that another program holds is R40 (one line in
  `SelfXService.Requests.log`, no event of its own; 4005 or 4007 of the check as before). The start and end lines of the
  actions stay in `SelfXService.log` (see [Two service logs](Architecture.md#two-service-logs)).
- The file is plain ASCII, so Intune reads it as UTF-8 also with an enforced signature check.
- Microsoft Learn: [Remediations](https://learn.microsoft.com/intune/device-management/tools/deploy-remediations)
  (licenses, settings, the limit of 2048 characters).

## Inventory file

With `<Inventory Enabled="true" />` in `Health_Config.xml` (or the question in the wizard) the service appends one
line to `%ProgramFiles%\SelfXService.Inventory\SelfX.Inventory.json` after every full check. Default: off.
The place is the same on every device, also where the installation had to use a fallback data folder (see [Installation](Installation.md)).

**After an update from 3.1.4 or older:** the file was in `%ProgramData%\SelfXService\Inventory`. Change the file pattern of an existing
data collection rule to the new path, otherwise it collects no new lines. The file at the former place is not written any more; it goes
with the uninstallation.

- Format: JSON Lines (one JSON object per line), UTF-8 without byte order mark, fixed schema.
- Rights: only SYSTEM and administrators can open the folder and the file; the folder gets these rights when it is created. The
  service does not write through a link.
- Size: `MaxSizeKB` (64 to 10240, default 1024). A larger file is renamed to `SelfX.Inventory.json.old`; an older
  `.old` is deleted. The name `.old` does not match the file pattern of the collector, so no line is read twice.
- Windows Server: nothing is written while `TerminalServer_Health` is `Off` (the default). With `AdminOnly` the
  file is written.
- Uninstall removes the folder.
- Trust: the agent reads the file by its path and does not check who wrote it. The folder is below `%ProgramFiles%`, where a standard
  user cannot create anything, also on a device where SelfX was never installed. An administrator of the device can still write lines of
  their choice.

**Schema version 1** (every field in every line, in this order):

| Field | Type | Values |
|---|---|---|
| `SchemaVersion` | int | `1` |
| `TimeGenerated` | datetime | Time of the check in UTC, ISO 8601 |
| `Mode` | string | `Client` (Windows 11) or `TerminalServer` (Windows Server) |
| `Overall` | string | Worst status of all rows: `OK`, `Unknown`, `Pending`, `Error` |
| `IME`, `Defender`, `Compliance`, `Applications`, `Disk`, `BitLocker`, `SecureBoot`, `PendingReboot`, `Updates`, `SearchIndex`, `Service`, `Custom` | string | Worst status of the rows of this type; empty = not checked |
| `FailedApps` | string | `<app id>:<error code>` (or `:Stalled`, `:-` without a valid code), separated by `;`, at most 20 |

Example:

```json
{"SchemaVersion":1,"TimeGenerated":"2026-11-28T08:00:00Z","Mode":"Client","Overall":"Error","IME":"OK","Defender":"OK","Compliance":"Pending","Applications":"Error","Disk":"OK","BitLocker":"OK","SecureBoot":"OK","PendingReboot":"OK","Updates":"Pending","SearchIndex":"OK","Service":"","Custom":"","FailedApps":"0a1b2c3d-0000-4000-8000-00000000000a:0x87D1041C"}
```

The file contains no names, no detail texts and no user names. The device name is added by the collector
(column `Computer`), not by SelfX.

## Log Analytics with the Azure Monitor Agent

The steps follow Microsoft Learn (checked on 2026-11-28). They were **not tried** with SelfX; see
[What was not tested](#what-was-not-tested).

1. **Workspace.** A Log Analytics workspace in the region of the data collection rule.
2. **Table.** Create the custom table `SelfXInventory_CL` before the rule. Microsoft Learn names a REST call for
   this; the columns are those of the schema plus `Computer` and `FilePath`:

   ```powershell
   $columns = @(
       @{ name = 'TimeGenerated'; type = 'dateTime' }, @{ name = 'Computer'; type = 'string' }, @{ name = 'FilePath'; type = 'string' },
       @{ name = 'SchemaVersion'; type = 'int' }, @{ name = 'Mode'; type = 'string' }, @{ name = 'Overall'; type = 'string' }
   ) + @('IME', 'Defender', 'Compliance', 'Applications', 'Disk', 'BitLocker', 'SecureBoot', 'PendingReboot', 'Updates', 'SearchIndex', 'Service', 'Custom', 'FailedApps' |
       ForEach-Object { @{ name = $_; type = 'string' } })
   $body = @{ properties = @{ schema = @{ name = 'SelfXInventory_CL'; columns = $columns } } } | ConvertTo-Json -Depth 5
   Invoke-AzRestMethod -Method PUT -Payload $body -Path '/subscriptions/<subscription-id>/resourcegroups/<resource-group>/providers/microsoft.operationalinsights/workspaces/<workspace-name>/tables/SelfXInventory_CL?api-version=2021-12-01-preview'
   ```

   A table created before 3.2.0 has no column `SecureBoot`: add it to the table (a string) before you use the new rule file. An older rule
   ignores the new field.

3. **Agent.**
   - **Windows 11:** the Azure Monitor Agent client installer (MSI). The device must be Microsoft Entra joined or
     hybrid joined. Rules are associated with a *monitored object* of the tenant and then apply to **all** Windows
     clients of the tenant with this agent; a finer assignment is not possible. Microsoft describes the client
     installer as made for devices that are always connected; it is not optimized for laptops on battery.
   - **Windows Server:** outside Azure as an Azure Arc-enabled server, in Azure as a virtual machine with the agent
     extension. The rule is associated with the machines directly.
4. **Data collection rule.** Start from `SelfX-Inventory-DCR.json` (output folder of the wizard, or `tools\Intune`)
   and replace the values in angle brackets: region, subscription, resource group, workspace and the data collection
   endpoint (the samples of Microsoft Learn for JSON files contain `dataCollectionEndpointId`). The data source is
   `logFiles` with `format` `json` and the exact file pattern
   `C:\Program Files\SelfXService.Inventory\SelfX.Inventory.json`. In the portal: data source *Custom JSON Logs*,
   table `SelfXInventory_CL`, transformation: copy `transformKql` of the file. It drops rows of another schema (schema
   version, mode, status values, length of `FailedApps`) and sets a time in the future to the time of ingestion; it keeps
   `Computer` as the agent writes it. The transformation `source` of earlier versions takes every row as it is.
5. **Association.** Windows Server: associate the rule with the machines. Windows 11: associate the rule with the
   monitored object of the tenant.
6. **Check.** The table `Heartbeat` shows the agent; after the next full check of SelfX (default every 15 minutes)
   the table `SelfXInventory_CL` gets a line per device.

Microsoft Learn:
[Collect JSON file](https://learn.microsoft.com/azure/azure-monitor/vm/data-collection-log-json),
[DCR samples](https://learn.microsoft.com/azure/azure-monitor/data-collection/data-collection-rule-samples#json-logs),
[Azure Monitor Agent on Windows client devices](https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-windows-client).

## Sample queries (KQL)

Latest status per device:

```kusto
SelfXInventory_CL
| summarize arg_max(TimeGenerated, *) by Computer
| project Computer, TimeGenerated, Mode, Overall, IME, Defender, Compliance, Applications, Disk, BitLocker, SecureBoot, PendingReboot, Updates, SearchIndex, FailedApps
```

Devices whose latest status is an error:

```kusto
SelfXInventory_CL
| where TimeGenerated > ago(1d)
| summarize arg_max(TimeGenerated, *) by Computer
| where Overall == "Error"
```

Failed apps by app ID and error code:

```kusto
SelfXInventory_CL
| where TimeGenerated > ago(1d)
| summarize arg_max(TimeGenerated, FailedApps) by Computer
| where isnotempty(FailedApps)
| mv-expand App = split(FailedApps, ";") to typeof(string)
| extend AppId = tostring(split(App, ":")[0]), Code = tostring(split(App, ":")[1])
| summarize Devices = dcount(Computer) by AppId, Code
| order by Devices desc
```

Devices without a line for two days:

```kusto
SelfXInventory_CL
| summarize Last = max(TimeGenerated) by Computer
| where Last < ago(2d)
```

## What was not tested

Tested with the test scripts (mocked, on the development PC): the detection script with a missing, old, broken,
empty, too large or foreign-owned cache, a cache behind a link, the length of the line and that no name or detail
text appears; the inventory line, rotation, links, `TerminalServer_Health` `Off` and the switch in `Health_Config.xml`;
the wizard (questions, files, guide).

**Not tried on a device:**

- the script package in Intune (upload, schedule, the column of the detection output, the signature check with a
  signed script),
- the Azure Monitor Agent on Windows 11 (client installer, monitored object) and on Windows Server (Azure Arc),
- the data collection rule `SelfX-Inventory-DCR.json`, the custom table, the transformation and the queries,
- whether the agent reads the file at its place below `Program Files`,
- whether the agent reads the file again correctly after the rotation to `.old`,
- whether a data collection endpoint is still needed for JSON files in your setup.
