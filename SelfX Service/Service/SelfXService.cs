/*
Summary:
    Host the local named-pipe endpoint for approved SelfX System actions.

Description:
    Installed by Install.ps1 as SelfXService running as LOCAL SYSTEM. Accepts local
    authenticated users through the default named pipe "SelfX.Service"; network clients
    are denied and users cannot create additional server instances through its ACL.
    PING returns PONG with the service protocol version. RUN accepts only a validated
    script filename listed with Context=System in the installed Issues_List.xml and
    present under the installed Scripts_to_run folder; user actions are not elevated.
    Layout: the service runs from the code folder App; the configuration (Tool_Config.xml,
    Issues_List.xml, Health_Config.xml, Branding, own scripts, language files and text
    overrides of the company) is in the folder Config next to it (GetConfigRoot). A script of the project is
    started from App\Scripts_to_run; an own script of the company from Config\Scripts_to_run
    only when it is listed in Config\SelfX.Config.json with its current SHA256 (also with
    Service_FileCheck=Audit). The file check compares App with SelfX.Code.json and Config with
    SelfX.Config.json; the install folder above them may hold nothing but App and Config. Before the file check only SYSTEM,
    Administrators and TrustedInstaller may change the install folder, App, Config and every entry below them, and nobody
    else may remove or take over a folder above them (IsInstallationProtected; event 4005, also with Service_FileCheck=Audit).
    Trust mode (docs\Architecture.md): before every start the service reads the anchor HKLM\SOFTWARE\SelfX\Trust that
    Install.ps1 wrote (64-bit view; Mode = Hash or Signature, Signers = SHA1 thumbprints). The anchor counts only when the key
    is owned by SYSTEM or Administrators and no other identity may change it; a missing, invalid or unprotected anchor starts
    nothing (event 4006). Mode Hash: the file check as described above. Mode Signature: every file of the two lists is opened
    once (readable for others, not writable, not replaceable) and stays open until the script has ended; SelfX.Code.json must be
    a member of the signed catalog App\SelfX.Code.cat and SelfX.Config.json a member of Config\SelfX.Config.cat; the file check
    runs on the open handles; every .ps1, .psm1, .psd1 and .dll of the lists (the script to start, the scripts it loads, the
    libraries, own scripts of the company) must carry an Authenticode signature; Issues_List.xml, Health_Config.xml and the
    other settings files must be members of SelfX.Config.cat. A signature counts when Windows accepts it (WinVerifyTrust) and
    the signer is in the list of the anchor. Revocation is checked from the local cache only (no network request, so the
    service does not wait without a network). A failed signature check starts nothing (event 4007), also with
    Service_FileCheck=Audit. A positive result is kept for 60 minutes per file (path, write time, size and SHA256 of the open
    handle), so the health runs do not repeat the signature check of unchanged files.
    RUN children receive the SID of the requesting pipe client in SELFX_CALLER_SID, read
    from the client token (identification level), so scripts can deliver results only to
    that user. The variable is absent when the caller cannot be identified.
    Every child gets the run ID of its start in SELFX_RUN_ID (the script log writes it into its lines). Every SELFX_* variable of the
    service environment is removed first; only the values that the service sets reach a script.
    APPRETRY <app id> retries one Intune app: the client sends only an ID in the form of a GUID. The service reads the
    IME cache (HKLM\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps, 64-bit view, read only) itself and accepts the
    ID only when that reading lists the app as not installed; it then starts the fixed repair SelfX_Apps_RetryInstall.ps1
    (listed in Health_Config.xml, same checks as RUN: TerminalServer, OtherSessions, pause, run slot) and hands the ID that
    it read itself to the script in SELFX_APP_ID. The ID is never used as a path or an argument.
    HEALTH accepts no arguments and invokes only the installed HealthStatus.ps1 collector,
    returning bounded JSON as UTF-8/base64. It has its own slot (not the repair lock; a running repair refuses it, R6b) and a
    240-second limit. Optional checks are configured in the administrator-protected Health_Config.xml.
    Every health run also updates the status cache ProgramData\SelfX\Cache\Health.json; after it the service writes the status of
    the rows that it reported with event 4013 to Cache\Health.reported.json (Id, Name, Status only; R6b-R2) and reads only that file
    at its next start, when it is at most 24 hours old
    (readable by SYSTEM and administrators only). With <Inventory Enabled="true"> in Health_Config.xml (default off) every full
    health run also appends one JSON line with a fixed schema (SchemaVersion, time, mode, status per check type, failed apps with
    their error code; no names, no detail texts) to ProgramData\SelfX\Inventory\SelfX.Inventory.json (same rights as the cache;
    rotated to SelfX.Inventory.json.old at MaxSizeKB), for a log collector such as the Azure Monitor Agent. Not written while
    the device status is off (mode TerminalServer with TerminalServer_Health Off). A background thread runs the full health
    collection at the interval of <Background> in Health_Config.xml (default every 15 minutes,
    first run 120 seconds after the start). It pauses on battery power, postpones while the
    processor load is above MaxCpuPercent or a repair is running, and runs PowerShell with
    below-normal priority. STATUS returns the cached result with its time, the interval and
    the background state without running anything, so the GUI and the tray icon show the
    status immediately.
    Starts non-interactive PowerShell 7 (pwsh.exe) with the service identity and captures
    bounded output in ProgramData\SelfX\Logs by default, rotating SelfXService.log. The output of an action is
    written below its end line, one cleaned and indented line per output line, so it cannot look like an entry of
    its own. After PowerShell has ended, the service waits at most OutputDrainTimeoutMs for the rest of the output
    (a process that still holds the inherited handles) and then frees the run slot.
    Every run (RUN, APPRETRY, HEALTH, background check) gets its own job object without a name, created before PowerShell
    starts (a run whose job cannot be created does not start, R32). PowerShell joins it right after the start; a PowerShell
    that cannot join is ended and the run fails (R32). Breakaway is not allowed (no BREAKAWAY_OK, no SILENT_BREAKAWAY_OK),
    so every process that the script starts belongs to the job. At a timeout, when the service stops and when processes of
    the script still run after PowerShell ended (R33, log line and run file), the service ends the job and with it every
    process of the run; KILL_ON_JOB_CLOSE ends them also when the service process itself ends.
    Once a day (also while the background checks are disabled) the log housekeeping deletes
    *.log and *.old files in that folder that are older than Log_Retention_Days of
    Tool_Config.xml (1-3650, default 90). Subfolders such as Logs\Users are never cleaned by
    the service: users can create folders there, and SYSTEM must not follow links they could
    create (the users clean their own log folder, SelfXLog.ps1).
    Runs one action at a time; concurrent requests return BUSY. The default timeout is
    900 seconds, with positive catalog overrides (and TimeoutSeconds on a Health_Config
    Remediation) capped at 7200 seconds. A timeout
    ends the job object of the run (PowerShell and every process it started) and returns TIMEOUT <run id>; completed actions
    return DONE <exit code> <run id>. ERROR reports request/authorization failures.
    Run ID (protocol 1.3.0): every run gets 8 characters from a fixed alphabet without characters that are easy to mix up,
    drawn from the cryptographic random number generator. It is in the start and end line of SelfXService.log, in the last
    field of the events 4010-4012 and in the answer to RUN and APPRETRY (HEALTH: log only). It is a value from the service to
    the client; no request carries one. The log lines of a run also give the time of the checks (file or signature check), of
    the process start and the run time in milliseconds. Every refusal has a fixed reason code (R01 ...) at the start of its
    log line; the answers to the client are unchanged.
    Action side effects may include application closure, network/service interruption
    or disk-check scheduling; termination cannot undo completed changes. The service
    does not itself restart Windows. /console runs with the invoking user's rights;
    /pipe: and /logdir: override the endpoint and log location for troubleshooting.
    Program.Main returns 0 after normal service/console completion, not an action code.
    Windows event log: own classic log SelfX (Applications and Services Logs), source SelfXService, created by Install.ps1.
    Every entry carries its fields as separate insertion strings in a fixed order (field 1 = fixed English text): security
    events 4001-4008 (at most 10 per ID in 10 minutes), System action started/succeeded/failed 4010-4012 and a health row that
    changed to Error 4013 and an Intune app that changed to failed 4014 (at most 20 per ID and minute), 4099 = entries left out
    (written about 15 s after the window is over, also without a further event of the ID, and for open windows at once when the
    service stops; at a shutdown of Windows only when Windows leaves the time and the event log still runs). No user names, no paths, no detail texts; the
    SID of the caller only with EventLog_CallerSid = True in Tool_Config.xml. Fields are cleaned (control characters) and shortened.
    Built with the .NET 10 SDK (Projects\SelfXService\SelfXService.csproj); no remote API is used.

Notes:
    Name    : SelfXService.cs
    Package : SelfX Service
    Context : System (LOCAL SYSTEM service; current user in /console mode)
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Code and configuration in two folders: catalog, Health_Config.xml and Tool_Config.xml are read only from
                                              Config (GetConfigFilePath), scripts of the project only from App; an own script below Config is started
                                              only when SelfX.Config.json lists it with its current SHA256 and the catalog or Health_Config.xml names
                                              it; the file check covers App (SelfX.Code.json), Config (SelfX.Config.json) and the folder above them
    3.1.0    2026-11-27  fubu2k               Text overrides: Texts/<culture>.xml is accepted in SelfX.Config.json (placement rule); nothing below
                                              Texts may be in SelfX.Code.json
    3.1.0    2026-11-27  fubu2k               Trust mode: the anchor HKLM\SOFTWARE\SelfX\Trust is read before every start (event 4006 when it is
                                              missing, invalid or can be changed by normal users). Mode Signature: files are checked through
                                              handles that stay open during the run; lists against the signed catalogs SelfX.Code.cat and
                                              SelfX.Config.cat, scripts and libraries by their embedded signature, settings files against
                                              SelfX.Config.cat (WinVerifyTrust, signer from the anchor, revocation from the cache only; event
                                              4007); positive results are cached for 60 minutes. Mode Hash: unchanged
    3.1.0    2026-11-27  fubu2k               SafeTree /cleanold:<root> /minage:<days>: deletes old entries below one of four fixed folders
                                              (Windows\Temp and three Intune Management Extension content folders, resolved in this file, never
                                              from an argument) through handles, without following links (free disk space, SelfX_Device_FreeSpace.ps1)
    3.1.0    2026-11-27  fubu2k               Environment_Mode (Tool_Config.xml: Client or TerminalServer). TerminalServer: RUN refuses a
                                              script unless all its catalog entries or its remediation are classified TerminalServer Show, for
                                              every caller (event 4008); an unreadable Tool_Config.xml counts as TerminalServer. At the start a
                                              warning when Windows is a session host but the mode is Client (event 4009); the mode is never
                                              switched by the service. The check of other active sessions (OtherSessions) is the same in both modes
    3.1.0    2026-11-28  fubu2k               TerminalServer_Health (Off or AdminOnly, only with Environment_Mode TerminalServer): Off = no
                                              background checks (Background Enabled is ignored), no status cache, HEALTH and STATUS answer
                                              UNAVAILABLE TerminalServer to every caller; AdminOnly = only elevated administrators get HEALTH and
                                              STATUS. Any other value and an unreadable Tool_Config.xml count as Off. The log housekeeping keeps running
    3.1.0    2026-11-28  fubu2k               The mode comes from Windows, not from a setting: product type workstation (Windows 11) = Client,
                                              every other product type (Windows Server, Windows Enterprise multi-session) and version data that
                                              cannot be read = TerminalServer (fail closed). Environment_Mode of Tool_Config.xml is ignored (a note
                                              in the log when it is still there); the warning of event 4009 is gone (the mode can no longer differ)
    3.1.0    2026-11-28  fubu2k               Own event log SelfX (source SelfXService, AutoLog off): entries with separate fields (EventInstance);
                                              new events 4010-4012 (System action started, succeeded, failed: script, result, exit code,
                                              duration, SID only with EventLog_CallerSid = True) and 4013 (health row changed to Error: type,
                                              name, previous status); own rate limit of 20 per ID and minute for them; 4099 with fields
    3.1.0    2026-11-28  fubu2k               APPRETRY <app id> (protocol 1.2.0): retry of one Intune app. The ID must be a GUID and must be
                                              listed as not installed in the own reading of the IME cache (Win32Apps, read only); the fixed
                                              repair SelfX_Apps_RetryInstall.ps1 gets it in SELFX_APP_ID (removed for every other start).
                                              Event 4014 (Intune app changed to failed: app ID, error code, previous state) after a health run,
                                              from the same reading; operational rate limit
    3.1.0    2026-11-28  fubu2k               Inventory file (Health_Config.xml Inventory Enabled="true", default off): after every full health run
                                              one JSON line with schema version 1 in ProgramData\SelfX\Inventory\SelfX.Inventory.json (status per
                                              check type, failed apps with code, no names or detail texts), rotation at MaxSizeKB (64-10240, default
                                              1024) to SelfX.Inventory.json.old, no link followed; nothing while TerminalServer_Health is Off
    3.1.0    2026-11-28  fubu2k               SafeTree (/removetree:, /cleandata:, /cleanold:): every entry below the root is used only when the
                                              final path of its handle is exactly the expected path. A user could turn an empty folder into a
                                              junction in place while it was open, so that the entries listed and opened through it lay outside
                                              the root (delete as SYSTEM outside Windows\Temp). Such entries are kept and counted.
    3.1.0    2026-11-28  fubu2k               Whitelist: every remediation of a script counts, not only the first (OtherSessions Block or TerminalServer
                                              Hide of any entry applies, also together with a catalog action of the script); a script that the catalog
                                              lists with Context User never runs as SYSTEM, also not as a remediation
    3.1.0    2026-11-28  fubu2k               OtherSessions = Block also counts disconnected sessions of other users (WTSDisconnected): with fast
                                              user switching on Windows 11 the session of the other user is disconnected, not active, so a normal
                                              user could restart the device while another user still had open work. A disconnected session
                                              without a user is skipped; an active session without a readable account still fails closed
    3.1.0    2026-11-28  fubu2k               When="NotOK" in the service: a normal user can start a repair that Health_Config.xml offers only while its
                                              check is not OK (and that is no System action of the catalog) only while the status cache of the last 60
                                              minutes lists that row as not OK (answer ERROR NotNeeded otherwise; administrators are not restricted).
                                              HEALTH without a filter is answered from a status cache of the last 60 seconds instead of a new run
    3.1.0    2026-11-28  fubu2k               SafeTree lists every folder through its open handle (GetFileInformationByHandleEx, FileFullDirectoryInfo)
                                              and opens every entry relative to that handle (NtCreateFile with RootDirectory, FILE_OPEN_REPARSE_POINT)
                                              instead of by a path string; the check of the final path stays as a second guard
    3.1.0    2026-11-29  fubu2k               Settings file Assist_Config.xml (on-premises AI interface) is a configuration file; no new request
    3.1.0    2026-11-29  fubu2k               Inventory type SearchIndex (row Windows search of the device status)
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: Assist_Config.xml is no configuration file any more
    3.1.0    2026-11-29  fubu2k               D1: the output of a script reaches SelfXService.log complete (up to MaxOutputLength) and line by line;
                                              every line is cleaned and indented on its own (MaxOutputLineLength), cut output is marked, the JSON of
                                              a successful health run is not copied. Text from a request stays one line of at most 600 characters.
                                              S2: after PowerShell has ended the service waits at most OutputDrainTimeoutMs for the end of the
                                              redirected output (a process started by the script can keep it open); then it stops reading, logs it,
                                              uses the output collected so far and returns the exit code, so the run slot is freed
    3.1.0    2026-11-29  fubu2k               S1: before every start (RUN, APPRETRY, HEALTH, background check) only SYSTEM, Administrators and
                                              TrustedInstaller may change the install folder, App, Config and every entry below them; the folders
                                              above are checked as above pwsh.exe (IsInstallationProtected). A finding or unreadable rights start
                                              nothing in both trust modes, also with Service_FileCheck=Audit (event 4005, own text); a missing
                                              folder (Config during an update) starts nothing and writes only the log
    3.1.0    2026-11-29  fubu2k               Run ID (protocol 1.3.0): each run (RUN, APPRETRY, HEALTH, background check) gets an ID of 8
                                              characters from a fixed alphabet (RandomNumberGenerator.GetString); start and end line of the log,
                                              new last field of 4010-4012, answers DONE <code> <run id> and TIMEOUT <run id> (HEALTH unchanged).
                                              Reason codes R01-R31 for every refusal of ProcessRequest and ProcessAppRetry and every start that
                                              RunScript refuses (log line only, answers unchanged; refusals that were not logged are now logged
                                              through the rate limit without an event). Times in milliseconds: rights and file or signature
                                              check, process start, run time
    3.1.1    2026-12-02  fubu2k               B47: the service keeps SeLoadDriverPrivilege (restart of the network adapters through Plug and Play)
                                              and removes it for good from the token of every PowerShell it starts, except for an action run of
                                              SelfX_Device_AirePlaneMode.ps1 (ChildPrivileges, AdjustTokenPrivileges with SE_PRIVILEGE_REMOVED, read
                                              back). A child that keeps it by mistake is ended before it joins the job and the run fails
    3.1.1    2026-12-02  fubu2k               B47: ApplyChildPrivilegeRule (keep or remove, false on failure); event 4012 with the result
                                              PrivilegeError when the privilege cannot be removed, StartError and an own log line when
                                              PowerShell had already ended
    3.1.1    2026-12-02  fubu2k               B47: after a failed removal EndChild ends the child (Kill of the process tree, wait, taskkill only
                                              as a fallback) and checks its end; a child that does not end is logged; AggregateException of Kill(true)
                                              leads to the wait and the fallback
    3.1.1    2026-12-02  fubu2k               B50: 4099 also without a further event of the same ID: a timer (every 15 s) reports windows that are
                                              over, StopListening (stop and shutdown) reports the open ones; each count once (ReportSuppressedEvents).
                                              Limits and event IDs unchanged
    3.1.1    2026-12-02  fubu2k               B50 review: StopListening reports the open counts at once (before ending the children and every
                                              wait) and once more after the threads for entries limited during the stop; limits named in comments
    3.1.1    2026-12-02  fubu2k               B51: the PowerShell of a start writes plain text: NO_COLOR=1 (PowerShell then renders as PlainText),
                                              the inherited TERM, COLORTERM, FORCE_COLOR and CLICOLOR_FORCE are removed. No ANSI sequence from the output
                                              of PowerShell itself (errors, warnings, formatting) in SelfXService.log; a native program of a script inherits
                                              NO_COLOR, only one that respects it writes without colour; an escape character from a script or program is
                                              still replaced by CleanLogLine
    3.1.1    2026-12-02  fubu2k               B51 review: the claim is limited to the output of PowerShell (see above); the comment on
                                              SELFX_CALLER_SID is back above the line it belongs to
    3.1.1    2026-12-03  fubu2k               B48: every PowerShell of StartScript gets its run ID in SELFX_RUN_ID (set after every inherited
                                              SELFX_* variable is removed, RemoveServiceVariables), so the script log carries the run ID
    3.1.1    2026-12-03  fubu2k               B48 review: a log line when the run ID does not have the fixed form; comment on the
                                              run ID names the script as second receiver
    3.1.1    2026-12-03  fubu2k               W1: the minimum version of PowerShell 7 is one pair of constants (MinimumPowerShellMajor,
                                              MinimumPowerShellMinor; same value, same check before every start); the answer for an older
                                              PowerShell is "ERROR Your PowerShell 7 is too old", the log line names the found and the minimum version
    3.1.1    2026-12-03  fubu2k               B60: every rejected request with an event reaches the rate limit of the log SelfX, also above the
                                              limit of SelfXService.log (20 lines per minute), so 4099 names the real number; the line "Rate limit: n
                                              further rejected request(s) ..." comes through the timer of B50 once the minute is over and at the stop
                                              (ReportRejectedLogs), each count once. Limits, event IDs, texts and answers unchanged
    3.1.1    2026-12-03  fubu2k               B62: When="NotOK" of the row Applications counts only Error or Pending in the status cache (as the
                                              window): with Unknown a normal user gets ERROR NotNeeded for the app retry. Other rows unchanged
    3.1.1    2026-12-03  fubu2k               R1 (D3, D4): debug mode. Switched on only by an administrator with DebugUntilUtc in HKLM\SOFTWARE\SelfX\
                                              Diagnostics (read only when the key is protected like the trust anchor, IsKeyProtected now shared
                                              with ReadTrustAnchor; at most 72 hours after the last change of the key; ends by itself). Events 4016
                                              (on), 4017 (off), 4018 (key not protected). While on: SELFX_DEBUG=1 for every start except the
                                              background check (after RemoveServiceVariables), a run file per action in Logs\Runs (1 MB, 200 files,
                                              14 days, SafeTree.CleanRunFiles), a pipe trace (20 lines per minute, no request text) and
                                              SelfXService.log with 16 MB and three older files. No pipe request, limit or answer changed
    3.1.1    2026-12-03  fubu2k               R1-A1: SelfXService.log.2.old and .3.old are deleted 14 days after their last change once debug mode
                                              is off (CleanupDebugLogFiles). R1-A2: RefreshDebugMode runs one at a time (debugRefreshLock)
    3.1.1    2026-12-03  fubu2k               R1-R: a last change of the diagnostics key more than 5 minutes in the future is invalid (F3, no
                                              sliding cut); lock order of RefreshDebugMode named; comment on its callers; pause for the tests
    3.1.1    2026-12-03  fubu2k               R1-R review: the end of the debug mode comes from the last change of the key only (no end that
                                              moves with the clock within the 5 minutes of F3)
    3.1.1    2026-12-03  fubu2k               R2-R: the start line, the end line and the refusals of a checked script name (Request, Rate limit, Busy)
                                              name the SID of the caller ("for <SID>", "from <SID>") before the account name; "-" when the token gave
                                              no SID in the fixed form. The report of "Send device logs" assigns own actions only by this SID.
    3.1.1    2026-12-04  fubu2k               R6a (S3): one job object per run instead of one for the service (RunJob). Created before the start
                                              (fail closed, R32), PowerShell joins it right after the start and before the privilege rule of B47;
                                              timeout and stop end the job (TerminateJobObject) and so every descendant; processes still running
                                              after PowerShell ended are ended (R33, log line, run file). No breakaway. taskkill and
                                              KillProcessTree removed; EndChild ends through the job, Kill(true) only for a child outside it.
                                              backgroundProcessId removed (the background check has its own job). Protocol, limits and event
                                              IDs unchanged
    3.1.1    2026-12-04  fubu2k               R6a-R: R33 only for processes that still run DescendantSettleMs (500 ms, counted every 50 ms) after
                                              PowerShell ended; the end line and the summary of the background check name ", R33: <n> processes
                                              ended"; the text says "process(es) of the run"; a run that the stop ends has an R21 line; the test
                                              switch has a third value (stop between start and join); comments on the limits of the job. The
                                              service does not start taskkill (HealthStatus.ps1 still does for a check over its time limit)
    3.1.1    2026-12-04  fubu2k               R6b (S5): HEALTH has its own slot (healthLock) and one waiting place (MaxWaitingHealthRequests = 1,
                                              more get BUSY with R34) and no longer takes the run slot of RUN and APPRETRY; a running repair still
                                              refuses HEALTH (R06). Log line when the background check is not due yet
    3.1.1    2026-12-04  fubu2k               R6b-R1: one HEALTH request per user in progress, running or waiting (MaxHealthRequestsPerUser = 1);
                                              every further request of that user is BUSY at once with R05 and event 4002, as within the pause
    3.1.1    2026-12-04  fubu2k               R6b-R2: event 4013 after a restart from the own record Cache\Health.reported.json (Id, Name, Status;
                                              temporary file and rename, no link, MaxCacheLength) instead of the status cache; taken over at the
                                              start only when at most HealthReportedMaxAgeHours (24) old; a row whose event was not written (rate
                                              limit, event log) counts as not reported. WriteEventRecord and EmitEvent return whether the entry was
                                              written
    3.1.1    2026-12-04  fubu2k               R6b-R6: the line "Background health check not due yet" only until the first background run of the process
                                              (backgroundRunStarted), with the time of the last change of the status cache; IsBackgroundCheckDue and
                                              NoteBackgroundNotDue for the test. The interval and StartDelaySeconds work as before
    3.1.1    2026-12-04  fubu2k               R6b-R (code review): a HEALTH request that waited for the health slot checks the run slot again and is
                                              refused with R06 when a repair started while it waited
    3.1.1    2026-12-04  fubu2k               Background check: the interval counts from the last full check (background run, full HEALTH request,
                                              the status cache at the start of the service); a single check of a user no longer delays it
    3.1.1    2026-12-04  fubu2k               4014 after a restart: the last state per app is kept in Cache\Apps.reported.json (Id, State; the same
                                              rules as Health.reported.json) and taken over at the start, so an app that is still failed is not
                                              reported again; an app whose event was not written (rate limit, event log) counts as not reported;
                                              an app ID that the IME cache no longer lists is forgotten (the limit of 200 counts only listed apps)
    3.1.1    2026-12-04  fubu2k               R4: policies of SelfX (HKLM\SOFTWARE\Policies\SelfX, group policy or Intune): read only when the key and
                                              its sub key BlockedActions are protected like the trust anchor (IsKeyProtected), otherwise no policy
                                              applies and event 4019 is written once. The service reads BlockedActions (RUN and APPRETRY of a blocked
                                              script are refused for every caller, also for administrators, R35), Log_Retention_Days,
                                              EventLog_CallerSid, Health_Inventory, TerminalServer_Health (only Off) and DebugUntilUtc (debug mode
                                              with the 72-hour limit counted from the first time the service saw the value, Cache\Policy.debug.txt)
    3.1.1    2026-12-04  fubu2k               R4-R: Ids of BlockedActions are compared without case (ordinal, also doubled entries); Ids that no entry
                                              of the installed catalog carries are logged once per change (ReportPolicy, at most 10 Ids); a record of
                                              the first time of DebugUntilUtc that exists but cannot be read, or is not in the fixed form, keeps the
                                              debug mode of the policy off (it is no longer replaced by "now"); 4019 that was not written (rate limit,
                                              event log) is tried again at the next report; SecurityEvent returns whether the entry was written;
                                              the limits of a text value and of the record are constants (MaxPolicyServiceTextLength,
                                              MaxPolicyDebugRecordBytes)
    3.1.1    2026-12-04  fubu2k               R4-R2: an empty record of the first time of DebugUntilUtc counts as missing (a new record "now"); the
                                              report of unknown Ids reads the catalog again only after a change of the list or of the file (time of
                                              the last write and length), a catalog that cannot be read is tried again; a file of reported states is
                                              written to the disk (Flush(true)) before it is renamed
*/

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Security.Principal;
using System.ServiceProcess;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;
using System.Xml;

namespace SelfX
{
    /// <summary>
    /// Host local requests and serialize execution of catalog-approved System scripts.
    /// </summary>
    public class SelfXService : ServiceBase
    {
        public const string DefaultServiceName = "SelfXService";
        public const string DefaultPipeName = "SelfX.Service";
        public const string Version = "1.3.0";

        // Run ID: every run (RUN, APPRETRY, HEALTH, background check) gets an ID of RunIdLength characters from RunIdAlphabet, drawn
        // from the cryptographic random number generator (NewRunId). The alphabet has no characters that are easy to mix up (0/O,
        // 1/I/L, U/V). The ID is made by the service only and goes only outwards: to the client (the answers "DONE <code> <run id>"
        // and "TIMEOUT <run id>", not HEALTH answers) and to the started script (SELFX_RUN_ID, for its log only). It is in the start
        // and end line of the log and in the events 4010-4012. No request carries a run ID and the service never reads one; it
        // grants nothing. It holds no SID, no time and no counter.
        const string RunIdAlphabet = "23456789ABCDEFGHJKMNPQRSTVWXYZ";
        const int RunIdLength = 8;
        static readonly Regex RunIdPattern = new Regex(@"^[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}\z", RegexOptions.CultureInvariant);
        // B48: every PowerShell that StartScript starts gets its run ID in this variable, so the script log (Write-SelfXLog in
        // SelfXLog.ps1) carries the same ID as SelfXService.log, the events and the answer. The script only writes it; it grants nothing.
        const string RunIdVariable = "SELFX_RUN_ID";
        // Variables with this prefix are set for a child by the service only (SELFX_CALLER_SID, SELFX_CALLER_ADMIN, SELFX_APP_ID,
        // SELFX_RUN_ID). Every one inherited from the service environment is removed before the own values are set.
        const string ServiceVariablePrefix = "SELFX_";

        // Reason codes: every refusal of a request (ProcessRequest, ProcessAppRetry) and every start that RunScript refuses has one
        // fixed code. The code is written at the start of the log line ("[R15] ..."). The answers to the client do not change
        // (ERROR OtherSessions and so on), so older windows keep working. A code is never reused for another reason; a new reason
        // gets the next free number. List in docs\Architecture.md (section "Reason codes").
        const string ReasonEmptyRequest = "R01";
        const string ReasonHealthUnavailable = "R02";
        const string ReasonHealthNotInstalled = "R03";
        const string ReasonHealthInvalidName = "R04";
        const string ReasonHealthRateLimit = "R05";
        const string ReasonHealthSlotBusy = "R06";
        const string ReasonHealthLockTimeout = "R07";
        const string ReasonHealthInvalidRequest = "R08";
        const string ReasonAppInvalidRequest = "R09";
        const string ReasonUnknownCommand = "R10";
        const string ReasonInvalidScriptName = "R11";
        const string ReasonNotSystemAction = "R12";
        const string ReasonTerminalServer = "R13";
        const string ReasonScriptNotFound = "R14";
        const string ReasonOtherUserSignedIn = "R15";
        const string ReasonSessionsUnreadable = "R16";
        const string ReasonNotNeeded = "R17";
        const string ReasonRunRateLimit = "R18";
        const string ReasonRunSlotBusy = "R19";
        const string ReasonUnknownApp = "R20";
        const string ReasonServiceStopping = "R21";
        const string ReasonDataFolderUnsafe = "R22";
        const string ReasonPowerShellMissing = "R23";
        const string ReasonPowerShellUnprotected = "R24";
        const string ReasonPowerShellTooOld = "R25";
        const string ReasonInstallationUnprotected = "R26";
        const string ReasonInstallationIncomplete = "R27";
        const string ReasonTrustAnchor = "R28";
        const string ReasonSignature = "R29";
        const string ReasonFilesDiffer = "R30";
        const string ReasonInternalError = "R31";
        // R6a: the job object of a run could not be created, or PowerShell could not join it (the run does not start or is ended).
        const string ReasonJobUnavailable = "R32";
        // R6a: processes started by the script still ran after PowerShell had ended; the service ended them with the job (log only,
        // the result of the run stays the exit code).
        const string ReasonDescendantsEnded = "R33";
        // R6b (S5): a HEALTH request while a health run is in progress and the one waiting place (MaxWaitingHealthRequests) is taken.
        const string ReasonHealthWaitingFull = "R34";
        // R4: the script is blocked by the policy of SelfX (BlockedActions in HKLM\SOFTWARE\Policies\SelfX); refused for every caller.
        const string ReasonPolicyBlocked = "R35";

        /// <summary>How a refusal is logged (Refuse).</summary>
        enum RefusalLog
        {
            // Rate limited (LogRejected) with a security event (4002 or the given ID).
            Rejected,
            // Rate limited (LogRejected) without an event: refusals that were not logged before this list of codes.
            Quiet,
            // Always logged (Log), without an event: a busy run slot.
            Busy
        }

        const int DefaultTimeoutSeconds = 900;
        const int MaxTimeoutSeconds = 7200;
        const int MaxRequestLength = 512;
        const int MaxOutputLength = 20000;
        // D1: one line of script output in the log is cut at this length (an error record of PowerShell fits well).
        const int MaxOutputLineLength = 1000;
        // S2: after PowerShell has ended, how long the service waits for the end of the redirected output. A process started by
        // the script inherits the write handles and can keep them open long after PowerShell is gone; without a limit the run
        // slot would stay taken until it ends.
        const int OutputDrainTimeoutMs = 10000;
        const int MaxCacheLength = 60000;
        const int HealthTimeoutSeconds = 240;
        const long MaxLogBytes = 5 * 1024 * 1024;
        // Log hardening: text from requests is shortened and cleaned; rejected requests are rate limited so that a user
        // cannot flood the log and rotate older entries out (the log keeps only one .old file).
        const int MaxLogMessageLength = 600;
        const int MaxRejectedLogsPerWindow = 20;
        static readonly TimeSpan RejectedLogWindow = TimeSpan.FromMinutes(1);
        DateTime rejectedWindowStart = DateTime.MinValue;
        int rejectedInWindow = 0;
        int rejectedSuppressed = 0;
        const int DefaultLogRetentionDays = 90;
        // Device log reports (Reports\<SID>) are kept for 7 days at most; the collect action applies the same limit.
        const int ReportRetentionDays = 7;
        // Pipe hardening: every local user can open the pipe, so a connection that sends nothing (or never reads the
        // answer) must not hold a thread forever, and one user must not use up all connections or the run slot.
        const int RequestReadTimeoutMs = 5000;
        const int ResponseWriteTimeoutMs = 10000;
        const int ClientCloseTimeoutMs = 10000;
        const int MaxConnections = 64;
        const int MaxConnectionsPerUser = 8;
        const int RunCooldownSeconds = 15;
        const int HealthCooldownSeconds = 3;
        // A HEALTH request without a filter is answered from the status cache when a full collection wrote it at most this long ago:
        // repeated requests (several windows, a loop) do not occupy the single run slot.
        const int HealthCacheReuseSeconds = 60;
        // R6b (S5): HEALTH has its own slot (healthLock) and does not use the run slot of RUN and APPRETRY. While a health run is in progress
        // at most this many HEALTH requests wait for it (together with the one that runs: one more than this); every other request is BUSY
        // at once (R34). Without the run slot as a brake, many waiting requests would otherwise hold pipe connections for minutes.
        const int MaxWaitingHealthRequests = 1;
        // R6b-R1: at most this many HEALTH requests of one user are in progress (running or waiting) at a time; every further request of that
        // user is BUSY at once (R05). Without it one account could hold the run and the waiting place without a gap (the pause per user
        // starts only at the end of a run) and every other user would get BUSY (R34). Counted under limitLock in healthRequestsPerUser.
        const int MaxHealthRequestsPerUser = 1;
        // A repair with When="NotOK" starts for a normal user only while a status cache of at most this age lists its row as not OK.
        const int RemediationCacheMaxAgeMinutes = 60;
        // The row of the Intune apps: When="NotOK" counts only its states Error and Pending (AnyHealthRowNotOk).
        const string ApplicationsRowId = "Applications";
        readonly object limitLock = new object();
        readonly Dictionary<string, int> connectionsPerUser = new Dictionary<string, int>();
        readonly Dictionary<string, DateTime> cooldowns = new Dictionary<string, DateTime>();
        readonly Dictionary<string, int> healthRequestsPerUser = new Dictionary<string, int>(StringComparer.Ordinal);
        int activeConnections;

        // Grace period after CancelIoEx until the cancelled operation has completed; afterwards the handle is closed.
        const int CancelGraceMs = 2000;
        // Connections whose client process owner cannot be read share one bucket with the per-user limit.
        const string UnknownClientKey = "client:unknown";

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CancelIoEx(SafePipeHandle handle, IntPtr overlapped);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetNamedPipeClientProcessId(SafePipeHandle pipe, out uint processId);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern IntPtr OpenProcess(uint access, bool inheritHandle, uint processId);
        [DllImport("advapi32.dll", SetLastError = true)]
        static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
        // CloseHandle is declared below (used by the client check of F4).
        const uint ProcessQueryLimitedInformation = 0x1000;
        const uint TokenQuery = 0x0008;

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetNamedPipeClientSessionId(SafePipeHandle pipe, out uint clientSessionId);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CloseHandle(IntPtr handle);

        [StructLayout(LayoutKind.Sequential)]
        struct WtsSessionInfo
        {
            public int SessionId;
            public IntPtr WinStationName;
            public int State;
        }

        [DllImport("wtsapi32.dll", SetLastError = true)]
        static extern bool WTSEnumerateSessions(IntPtr server, int reserved, int version, out IntPtr sessionInfo, out int count);

        [DllImport("wtsapi32.dll")]
        static extern void WTSFreeMemory(IntPtr memory);

        // User and domain of a session by name. Unlike WTSQueryUserToken this needs no SeTcbPrivilege (the service must not depend on one of the strongest
        // privileges of LocalSystem).
        [DllImport("wtsapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern bool WTSQuerySessionInformationW(IntPtr server, int sessionId, int infoClass, out IntPtr buffer, out int bytesReturned);

        const int WtsUserName = 5;
        const int WtsDomainName = 7;

        // WTS_CONNECTSTATE_CLASS (wtsapi32.h). A disconnected session is still signed in (fast user switching on Windows 11, a
        // closed remote desktop window): its programs and open documents keep running.
        const int WtsActive = 0;
        const int WtsDisconnected = 4;

        // Version data of the running Windows: the product type decides the mode (Client or TerminalServer, IsTerminalServer).
        // RtlGetVersion is not subject to the compatibility manifest like GetVersionEx and VerifyVersionInfo (deprecated since
        // Windows 10). Layout: RTL_OSVERSIONINFOEXW (wdm.h) = OSVERSIONINFOEXW (winnt.h).
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct OsVersionInfoEx
        {
            public int OSVersionInfoSize;
            public int MajorVersion;
            public int MinorVersion;
            public int BuildNumber;
            public int PlatformId;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string CSDVersion;
            public ushort ServicePackMajor;
            public ushort ServicePackMinor;
            public ushort SuiteMask;
            public byte ProductType;
            public byte Reserved;
        }

        [DllImport("ntdll.dll")]
        static extern int RtlGetVersion(ref OsVersionInfoEx versionInformation);

        // wProductType and wSuiteMask values of OSVERSIONINFOEXW (winnt.h).
        const byte VerNtWorkstation = 1;
        const ushort VerSuiteTerminal = 0x0010;
        const ushort VerSuiteSingleUserTs = 0x0100;

        static readonly Regex ScriptNamePattern = new Regex(@"^[A-Za-z0-9_\-\.]{1,100}\.ps1\z", RegexOptions.IgnoreCase);
        static readonly Regex HealthRequestPattern = new Regex(
            @"^HEALTH(?: (IME|Defender|Compliance|Applications|Disk|BitLocker|PendingReboot|Updates|Service|Custom)(?: ([A-Za-z0-9+/]{2,400}={0,2}))?)?\z",
            RegexOptions.CultureInvariant);

        // APPRETRY <app id>: retry of one Intune app (Win32 app of the Intune Management Extension). The client sends nothing but an
        // ID in the form of a GUID. The service accepts it only when its own reading of the IME cache lists the app as not installed,
        // and hands the ID it read itself to the fixed repair script (environment variable, never a path or an argument).
        const string AppRetryScript = "SelfX_Apps_RetryInstall.ps1";
        const string AppIdVariable = "SELFX_APP_ID";

        // B47: the restart of the network adapters (MSFT_NetAdapter.Restart disables and enables the device through Plug and Play)
        // is refused without SeLoadDriverPrivilege. The service keeps that privilege (Install.ps1, Get-SelfXServicePrivileges) and
        // removes it for good from the token of every PowerShell it starts, except for this one script of the catalog.
        const string DriverPrivilegeScript = "SelfX_Device_AirePlaneMode.ps1";
        const string LoadDriverPrivilege = "SeLoadDriverPrivilege";
        // Result field of event 4012 when the privilege could not be removed from a child (the run is ended, fail closed).
        const string PrivilegeErrorResult = "PrivilegeError";
        // Longest wait for a child to end after its job was ended or after Kill (EndChild).
        const int ChildEndWaitMs = 10000;
        // R6a: answer when the job object of a run cannot be created or PowerShell cannot join it (R32). A plain error for the window.
        const string JobUnavailableAnswer = "ERROR Process control is not available";
        // R6a-R: when processes of the job still run right after PowerShell ended, the service counts again every
        // DescendantSettleStepMs for at most DescendantSettleMs; only what runs after that is ended and reported (R33). A process that
        // ends by itself within this time (for example a console host shortly after its program) is neither ended nor reported. A run
        // whose first count is 0 does not wait (measured: 0 in 400 of 400 runs of an empty script, idle and with one busy core).
        const int DescendantSettleMs = 500;
        const int DescendantSettleStepMs = 50;
        static readonly Regex AppRetryRequestPattern = new Regex(
            @"^APPRETRY ([0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12})\z", RegexOptions.CultureInvariant);
        static readonly Regex AppIdPattern = new Regex(@"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z", RegexOptions.CultureInvariant);
        // A key of the IME cache that stands for an app: <app id> or <app id>_<revision> (HealthStatus.ps1 reads the same form).
        static readonly Regex AppKeyPattern = new Regex(
            @"^([0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12})(?:_[0-9]{1,9})?\z", RegexOptions.CultureInvariant);
        const string Win32AppsKeyPath = @"SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps";
        // Bounds of one reading of the IME cache: keys visited, depth below Win32Apps (user key, app key, older layouts below it),
        // length of one EnforcementStateMessage, apps remembered for event 4014.
        const int MaxAppKeysRead = 2000;
        const int MaxAppKeyDepth = 4;
        const int MaxAppStateLength = 8192;
        const int MaxAppsTracked = 200;
        // Tests only (Test-ServicePipe.ps1 sets it through reflection on a test instance): a key below HKCU read instead of the IME
        // cache. No request, file or environment variable reaches this field; in the service it is always null.
        string win32AppsKeyForTest;
        // Last state per app ID seen by this service process, for event 4014 (change to failed).
        readonly Dictionary<string, int> appStates = new Dictionary<string, int>(StringComparer.Ordinal);
        readonly object appStateLock = new object();

        /// <summary>One entry of the IME cache: app ID (lower case), EnforcementState and ErrorCode of its EnforcementStateMessage.</summary>
        sealed class AppState { public string Id; public int State; public long ErrorCode; }

        // installRoot is the code folder (App on a device), configRoot the configuration folder (Config next to App).
        readonly string installRoot;
        readonly string configRoot;
        readonly string scriptsRoot;
        readonly string catalogPath;
        readonly string logDirectory;
        readonly string cacheFile;
        // R6b-R2: the status of the health rows as reported with event 4013 (Cache\Health.reported.json, written by the service only).
        readonly string healthReportedFile;
        // The last state per Intune app as used for event 4014 (Cache\Apps.reported.json, written by the service only).
        readonly string appsReportedFile;
        // Inventory file for a log collector (Health_Config.xml, element Inventory; default off): one JSON line per full health run.
        readonly string inventoryFile;
        readonly object inventoryLock = new object();
        const int InventorySchemaVersion = 1;
        const int DefaultInventoryMaxKB = 1024;
        const int MinInventoryMaxKB = 64;
        const int MaxInventoryMaxKB = 10240;
        const int MaxInventoryApps = 20;
        // The check types of HealthStatus.ps1 in the fixed order of the schema (Service and Custom can have several rows).
        static readonly string[] InventoryTypes = { "IME", "Defender", "Compliance", "Applications", "Disk", "BitLocker", "PendingReboot", "Updates", "SearchIndex", "Service", "Custom" };
        static readonly Regex InventoryAppCodePattern = new Regex(@"^0x[0-9A-F]{8}\z", RegexOptions.CultureInvariant);
        readonly string pipeName;
        readonly object logLock = new object();
        readonly SemaphoreSlim runLock = new SemaphoreSlim(1, 1);
        // Positive results of the signature check (trust mode Signature), see SignatureCache.
        readonly SignatureCache signatureCache = new SignatureCache();
        // R6a: the job objects of the runs in progress (one per run, see StartScript). StopListening ends them all; a run adds its
        // job only while the service is not stopping (both under runJobsLock), so no job is created after the stop ended them.
        readonly HashSet<ChildJob> runJobs = new HashSet<ChildJob>();
        readonly object runJobsLock = new object();
        // Tests only (Test-ServicePipe.ps1 sets it through reflection on a test instance): 1 = the job of a run cannot be created,
        // 2 = PowerShell cannot join it, 3 = the stop ends the job between the start and the join (stopping and EndRunJobs, as
        // StopListening). The field is part of the release build; no line of the service writes it, no request, file, registry value
        // or environment variable reaches it, so only code inside the service process (reflection) can set it. Every value only makes a
        // run fail (refusal or end of the run), never a start without a job.
        int jobFailureForTest;
        // Serializes all health runs, because each of them writes the status cache.
        readonly SemaphoreSlim healthLock = new SemaphoreSlim(1, 1);
        // R6b (S5): the waiting places of HEALTH requests behind a health run in progress (MaxWaitingHealthRequests).
        readonly SemaphoreSlim healthWaiting = new SemaphoreSlim(MaxWaitingHealthRequests, MaxWaitingHealthRequests);
        readonly ManualResetEvent stopEvent = new ManualResetEvent(false);
        volatile bool stopping;
        // Defense in depth: ProgramData\SelfX is checked when the service starts and before the daily housekeeping.
        // While it is not safe (link, or an owner other than SYSTEM, administrators, TrustedInstaller or the service account)
        // nothing is written there and no status cache is read or produced.
        volatile bool dataFolderSafe = true;
        static readonly string[] TrustedOwnerSids = { "S-1-5-18", "S-1-5-32-544", "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464" };
        // The first pipe instance is created with FirstPipeInstance: when another process already owns the pipe
        // name, the service does not join it but logs the problem and retries.
        bool firstPipeInstanceCreated;
        int pipeInUseFailures;
        // Windows event log: only when running under the Service Control Manager, fixed texts, rate limited per
        // event ID (the event log can be read by every user, so no request text and no user names go there).
        // Own classic log "SelfX" (Applications and Services Logs), source SelfXService; Install.ps1 creates both and moves
        // the source of older versions out of the Application log. Every entry has its fields as separate insertion strings
        // (EventInstance): field 1 is a fixed English text, the other fields follow in a fixed order (docs\Installation.md).
        const string EventLogName = "SelfX";
        const string EventSourceName = "SelfXService";
        bool securityEventsEnabled;
        EventLog eventLog;
        bool eventLogWriteFailed;
        readonly object eventLock = new object();
        readonly Dictionary<int, EventWindow> eventWindows = new Dictionary<int, EventWindow>();
        // Security events (4001-4008): at most 10 per event ID in 10 minutes. Operational events (4010-4014): at most 20 per
        // event ID and minute, so a busy device (several users, terminal server) does not lose them after a few actions.
        const int MaxSecurityEventsPerWindow = 10;
        static readonly TimeSpan SecurityEventWindow = TimeSpan.FromMinutes(10);
        const int MaxOperationalEventsPerWindow = 20;
        static readonly TimeSpan OperationalEventWindow = TimeSpan.FromMinutes(1);
        // Length limits of one insertion string: the message (field 1) and every other field.
        const int MaxEventMessageLength = 800;
        const int MaxEventFieldLength = 256;
        // Tests: when set, entries are collected here instead of the event log (also outside the Service Control Manager),
        // and eventClockForTest replaces the clock of the rate limits (events and the rejected lines of LogRejected).
        List<object[]> eventsForTest;
        DateTime? eventClockForTest;
        const int EventPipeInUse = 4001;
        const int EventRejected = 4002;
        const int EventPowerShellUnprotected = 4003;
        const int EventDataFolderUnsafe = 4004;
        const int EventFilesChanged = 4005;
        const int EventTrustAnchor = 4006;
        const int EventSignature = 4007;
        // Mode TerminalServer: a request for an action that is not classified TerminalServer Show was refused.
        // (Event 4009, "session host but Environment_Mode Client", is no longer written: the mode comes from Windows.)
        const int EventTerminalServerRefused = 4008;
        // Operational events (4009 stays unused). A System action (RUN, also a remediation) started, ended with exit code 0, or
        // failed (other exit code, timeout, start error); a health check row changed to Error.
        const int EventActionStarted = 4010;
        const int EventActionSucceeded = 4011;
        const int EventActionFailed = 4012;
        const int EventHealthError = 4013;
        // An Intune app changed to failed (EnforcementState 5000-5999) in the own reading of the IME cache after a health run.
        const int EventAppInstallFailed = 4014;
        // Tool_Config.xml: EventLog_CallerSid = True adds the SID of the requesting user to 4010-4012; anything else = no SID.
        const string EventCallerSidSetting = "EventLog_CallerSid";
        const string EventNoValue = "-";
        // Answer to HEALTH and STATUS when the device status is not available to the caller (mode TerminalServer).
        const string HealthUnavailableResponse = "UNAVAILABLE TerminalServer";
        const int EventSuppressed = 4099;
        sealed class EventWindow { public DateTime Start = DateTime.MinValue; public int Count; public int Suppressed; }
        // B50: a timer writes 4099 for a window that is over, also when no further event of that ID follows (otherwise a user
        // could cause 10 rejections and keep trying unseen). Every 15 s on the thread pool, so a count is reported about 15 s
        // after its window; StopListening writes the counts of the windows that are still open (stop and shutdown).
        // B60: the same timer writes the summary line of rejected requests that SelfXService.log left out (ReportRejectedLogs).
        static readonly TimeSpan SuppressedEventTimerInterval = TimeSpan.FromSeconds(15);
        Timer suppressedEventTimer;
        // Last status per health row (Id + name) seen by this service process, for event 4013 (change to Error).
        readonly Dictionary<string, string> healthRowStatus = new Dictionary<string, string>(StringComparer.Ordinal);
        readonly object healthRowLock = new object();
        const int MaxHealthRowsTracked = 200;
        // R6b-R2: the file of the reported row status is taken over at the start only when it was written at most this long ago; an older
        // file (the service did not run a check for a day) is ignored and the first run reports its errors again. The same limit holds
        // for Apps.reported.json (event 4014).
        const int HealthReportedMaxAgeHours = 24;
        const string HealthReportedFileName = "Health.reported.json";
        const string AppsReportedFileName = "Apps.reported.json";
        volatile string backgroundState = "Active";
        volatile int backgroundInterval = 15;
        DateTime lastBackgroundAttempt = DateTime.MinValue;
        // UTC ticks of the end of the last successful full health run of this process (background or a full HEALTH request), 0 = none.
        // A single check (HEALTH <Id>) also writes the status cache but never moves the background check.
        long lastFullHealthTicks;
        DateTime lastHousekeeping = DateTime.MinValue;
        string lastBackgroundNote = "";
        // R6b-R6: true once a background run has begun in this service process; the line "not due yet" is written only before that.
        volatile bool backgroundRunStarted;
        Thread listener;
        Thread background;

        /// <summary>
        /// Settings of the background health check (Health_Config.xml, element Background).
        /// </summary>
        sealed class BackgroundSettings
        {
            public bool Enabled = true;
            public int IntervalMinutes = 15;
            public bool PauseOnBattery = true;
            public int MaxCpuPercent = 75;
            public int StartDelaySeconds = 120;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct SystemPowerStatus
        {
            public byte ACLineStatus;
            public byte BatteryFlag;
            public byte BatteryLifePercent;
            public byte SystemStatusFlag;
            public int BatteryLifeTime;
            public int BatteryFullLifeTime;
        }

        [DllImport("kernel32.dll")]
        static extern bool GetSystemPowerStatus(out SystemPowerStatus status);

        [DllImport("kernel32.dll")]
        static extern bool GetSystemTimes(out long idleTime, out long kernelTime, out long userTime);

        /// <summary>
        /// Resolve installed payload paths and configure the service endpoint and logging.
        /// </summary>
        public SelfXService(string pipeName, string logDirectory)
        {
            ServiceName = DefaultServiceName;
            CanStop = true;
            CanShutdown = true;
            // The entries go to the own log SelfX (WriteEventRecord); AutoLog would write to the Application log with the same source.
            AutoLog = false;

            installRoot = AppContext.BaseDirectory.TrimEnd('\\');
            configRoot = GetConfigRoot(installRoot);
            scriptsRoot = Path.Combine(installRoot, "Scripts_to_run");
            catalogPath = GetConfigFilePath("Issues_List.xml");
            this.pipeName = pipeName;
            this.logDirectory = logDirectory;
            // The cache folder is a sibling of the log folder (default ProgramData\SelfX\Cache).
            string dataRoot = Path.GetDirectoryName(logDirectory.TrimEnd('\\'));
            cacheFile = Path.Combine(Path.Combine(string.IsNullOrEmpty(dataRoot) ? logDirectory : dataRoot, "Cache"), "Health.json");
            healthReportedFile = Path.Combine(Path.GetDirectoryName(cacheFile), HealthReportedFileName);
            appsReportedFile = Path.Combine(Path.GetDirectoryName(cacheFile), AppsReportedFileName);
            inventoryFile = Path.Combine(Path.Combine(string.IsNullOrEmpty(dataRoot) ? logDirectory : dataRoot, "Inventory"), "SelfX.Inventory.json");
        }

        /// <summary>
        /// Start the pipe listener when the Service Control Manager starts the service.
        /// </summary>
        protected override void OnStart(string[] args)
        {
            StartListening();
        }

        /// <summary>
        /// Stop accepting connections when the Service Control Manager stops the service.
        /// </summary>
        protected override void OnStop()
        {
            StopListening();
        }

        /// <summary>
        /// Stop accepting connections when Windows notifies the service of shutdown.
        /// </summary>
        protected override void OnShutdown()
        {
            StopListening();
        }

        /// <summary>
        /// Start a background listener without blocking the service start callback.
        /// </summary>
        public void StartListening()
        {
            stopping = false;
            stopEvent.Reset();
            firstPipeInstanceCreated = false;
            pipeInUseFailures = 0;
            VerifyDataFolder();
            if (dataFolderSafe)
            {
                try { Directory.CreateDirectory(Path.GetDirectoryName(cacheFile)); } catch { }
            }
            // R6b-R2: before any request or check, so the first health run after a restart does not report again what was reported (4013).
            SeedReportedHealthRows();
            // The same for the apps of event 4014.
            SeedReportedAppStates();
            listener = new Thread(ListenLoop);
            listener.IsBackground = true;
            listener.Name = "SelfXPipeListener";
            listener.Start();
            background = new Thread(BackgroundLoop);
            background.IsBackground = true;
            background.Name = "SelfXBackgroundHealth";
            background.Start();
            StopSuppressedEventTimer();
            suppressedEventTimer = new Timer(OnSuppressedEventTimer, null, SuppressedEventTimerInterval, SuppressedEventTimerInterval);
            Log("Service started. Version " + Version + ", pipe '" + pipeName + "', code '" + installRoot + "', configuration '" + configRoot + "'.");
            LogEnvironmentMode();
            // R1: debug mode that an administrator switched on before the start is reported at once (log line and 4016).
            RefreshDebugMode();
        }

        /// <summary>
        /// Wake the blocked listener and wait briefly for it to stop accepting connections.
        /// </summary>
        public void StopListening()
        {
            stopping = true;
            stopEvent.Set();
            // B50: report the open counts of rate limited events first, before any wait below. On a shutdown Windows gives the
            // services only a short time (about 20 s by default, WaitToKillServiceTimeout) and may already have stopped the event
            // log, so a report after the waits (up to about 14 s) would often come too late. The timer is stopped first; a callback
            // that is still running cannot report a count twice (ReportSuppressedEvents takes each count under eventLock and sets
            // it to 0).
            StopSuppressedEventTimer();
            ReportSuppressedEvents(true);
            // B60: the same for the rejected requests that SelfXService.log left out (summary line, each count once).
            ReportRejectedLogs(true);
            // R1: and for the trace lines of debug mode.
            ReportTraceLogs(true);
            // N6, R6a: end every run in progress with all its processes (RUN, APPRETRY, HEALTH and background), so that an update
            // or an uninstall does not find a SYSTEM process that still holds files. New runs are refused (stopping).
            EndRunJobs();
            // The thread of an ended action releases the run slot right after the process ended.
            if (runLock.Wait(3000))
            {
                runLock.Release();
            }
            else
            {
                Log("An action was still running 3 s after the service stop was requested.");
            }
            // Unblock WaitForConnection.
            try
            {
                using (NamedPipeClientStream client = new NamedPipeClientStream(".", pipeName, PipeDirection.InOut))
                {
                    client.Connect(1000);
                }
            }
            catch { }
            if (listener != null)
            {
                listener.Join(5000);
            }
            if (background != null)
            {
                background.Join(5000);
            }
            // B50: second report, only for entries that were rate limited while the service stopped (a request that was already
            // being handled). Two 4099 of one ID at a stop are possible; their sum is the number left out. Limit: connection
            // threads (HandleConnection) are not awaited and both Join calls have a time limit, so an entry limited after this
            // report is not reported (SelfXService.log keeps rejected requests with its own limit).
            ReportSuppressedEvents(true);
            ReportRejectedLogs(true);
            ReportTraceLogs(true);
            Log("Service stopped.");
        }

        /// <summary>
        /// Allow local requests while denying network clients and user-owned pipe instances.
        /// </summary>
        PipeSecurity CreatePipeSecurity()
        {
            PipeSecurity security = new PipeSecurity();
            // Remote clients are never allowed.
            security.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.NetworkSid, null), PipeAccessRights.FullControl, AccessControlType.Deny));
            security.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.LocalSystemSid, null), PipeAccessRights.FullControl, AccessControlType.Allow));
            security.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.BuiltinAdministratorsSid, null), PipeAccessRights.FullControl, AccessControlType.Allow));
            security.AddAccessRule(new PipeAccessRule(WindowsIdentity.GetCurrent().User, PipeAccessRights.FullControl, AccessControlType.Allow));
            // ReadWrite does not include CreateNewInstance, so users cannot add their own server instance.
            security.AddAccessRule(new PipeAccessRule(new SecurityIdentifier(WellKnownSidType.AuthenticatedUserSid, null), PipeAccessRights.ReadWrite, AccessControlType.Allow));
            return security;
        }

        /// <summary>
        /// Accept pipe connections and dispatch each connection to the thread pool.
        /// </summary>
        void ListenLoop()
        {
            PipeSecurity security = CreatePipeSecurity();
            while (!stopping)
            {
                NamedPipeServerStream server = null;
                try
                {
                    PipeOptions pipeOptions = PipeOptions.Asynchronous;
                    if (!firstPipeInstanceCreated)
                    {
                        // Fails when any other process already owns this pipe name (for example a user process that
                        // was faster at start): the service must not serve under a name that it does not control.
                        pipeOptions |= PipeOptions.FirstPipeInstance;
                    }
#if NET
                    // .NET (since 5): the constructor with PipeSecurity no longer exists, the access rules are set by this factory.
                    server = NamedPipeServerStreamAcl.Create(pipeName, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                        PipeTransmissionMode.Byte, pipeOptions, 4096, 4096, security);
#else
                    server = new NamedPipeServerStream(pipeName, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                        PipeTransmissionMode.Byte, pipeOptions, 4096, 4096, security);
#endif
                    if (!firstPipeInstanceCreated)
                    {
                        firstPipeInstanceCreated = true;
                        if (pipeInUseFailures > 0)
                        {
                            Log("The pipe name '" + pipeName + "' is free now; the service accepts connections.");
                        }
                        pipeInUseFailures = 0;
                    }
                    server.WaitForConnection();
                    if (stopping)
                    {
                        server.Dispose();
                        break;
                    }
                    NamedPipeServerStream connection = server;
                    server = null;
                    if (Interlocked.Increment(ref activeConnections) > MaxConnections)
                    {
                        Interlocked.Decrement(ref activeConnections);
                        connection.Dispose();
                        LogRejected("Connection limit (" + MaxConnections + ") reached; a connection was refused.");
                    }
                    else
                    {
                        // The per-user limit is applied before any data is read: the key is the owner of the client
                        // process (from the kernel, not from the client), so one user cannot fill the global slots.
                        string clientKey = GetClientProcessKey(connection);
                        if (!EnterUser(clientKey))
                        {
                            Interlocked.Decrement(ref activeConnections);
                            connection.Dispose();
                            LogRejected("Rate limit: more than " + MaxConnectionsPerUser + " open connections from " + clientKey + "; a connection was refused.");
                            continue;
                        }
                        // A thread of its own, so that waiting connections cannot starve the thread pool.
                        Thread worker = new Thread(delegate() { HandleConnection(connection, clientKey); });
                        worker.IsBackground = true;
                        worker.Name = "SelfX.Pipe";
                        worker.Start();
                    }
                }
                catch (Exception ex)
                {
                    if (server != null)
                    {
                        server.Dispose();
                    }
                    if (!stopping && !firstPipeInstanceCreated)
                    {
                        // Logged on the first failure and then once a minute (the retry runs every second).
                        pipeInUseFailures++;
                        if (pipeInUseFailures == 1 || pipeInUseFailures % 60 == 0)
                        {
                            Log("The pipe name '" + pipeName + "' is already in use by another process or cannot be created (" + ex.GetType().Name + "); the service does not accept connections until it is free.");
                            SecurityEvent(EventPipeInUse, EventLogEntryType.Error, "The pipe name of the SelfX service is already in use by another process; the service does not accept connections until it is free.");
                        }
                        Thread.Sleep(1000);
                    }
                    else if (!stopping)
                    {
                        Log("Listener error: " + ex.Message);
                        Thread.Sleep(1000);
                    }
                }
            }
        }

        /// <summary>
        /// Wait for one overlapped pipe operation until the deadline. On a timeout the I/O of the pipe is cancelled
        /// (CancelIoEx works reliably for overlapped I/O, the pipe is opened with PipeOptions.Asynchronous); if it
        /// still does not complete, the handle is closed. Returns false on a timeout.
        /// </summary>
        static bool WaitForPipeIo(NamedPipeServerStream pipe, IAsyncResult pending, int milliseconds)
        {
            if (pending.CompletedSynchronously || pending.AsyncWaitHandle.WaitOne(Math.Max(0, milliseconds)))
            {
                return true;
            }
            try { CancelIoEx(pipe.SafePipeHandle, IntPtr.Zero); } catch { }
            if (!pending.AsyncWaitHandle.WaitOne(CancelGraceMs))
            {
                try { pipe.Dispose(); } catch { }
            }
            return false;
        }

        /// <summary>
        /// Read one request line (bytes up to '\n', at most maxBytes) within one deadline for the whole request.
        /// A client that sends slowly cannot extend the deadline. Returns null on a timeout or when the client
        /// closes the connection before sending anything.
        /// </summary>
        static string ReadRequest(NamedPipeServerStream pipe, int maxBytes, int deadlineMs)
        {
            Stopwatch elapsed = Stopwatch.StartNew();
            MemoryStream line = new MemoryStream();
            byte[] buffer = new byte[256];
            while (line.Length < maxBytes)
            {
                int remaining = deadlineMs - (int)elapsed.ElapsedMilliseconds;
                if (remaining <= 0) return null;
                IAsyncResult pending = pipe.BeginRead(buffer, 0, buffer.Length, null, null);
                if (!WaitForPipeIo(pipe, pending, remaining)) return null;
                int count;
                try { count = pipe.EndRead(pending); }
                catch (IOException) { return null; }
                catch (OperationCanceledException) { return null; }
                catch (ObjectDisposedException) { return null; }
                if (count <= 0) break;
                int newline = Array.IndexOf(buffer, (byte)'\n', 0, count);
                int take = newline >= 0 ? newline : count;
                take = (int)Math.Min(take, maxBytes - line.Length);
                line.Write(buffer, 0, take);
                if (newline >= 0) break;
            }
            if (line.Length == 0 && elapsed.ElapsedMilliseconds >= deadlineMs) return null;
            // Invalid UTF-8 becomes U+FFFD and is then rejected by the request patterns.
            return Encoding.UTF8.GetString(line.ToArray()).Trim();
        }

        /// <summary>
        /// Write the answer within the deadline. Returns false when the client does not read it in time.
        /// </summary>
        static bool WriteResponse(NamedPipeServerStream pipe, string response, int deadlineMs)
        {
            byte[] data = new UTF8Encoding(false).GetBytes(response + "\r\n");
            IAsyncResult pending = pipe.BeginWrite(data, 0, data.Length, null, null);
            if (!WaitForPipeIo(pipe, pending, deadlineMs)) return false;
            try { pipe.EndWrite(pending); }
            catch (IOException) { return false; }
            catch (OperationCanceledException) { return false; }
            catch (ObjectDisposedException) { return false; }
            return true;
        }

        /// <summary>
        /// Keep the connection until the client has read the answer and closed its end, at most until the deadline
        /// (replaces WaitForPipeDrain, which cannot be cancelled). Extra data from the client is discarded.
        /// </summary>
        static void WaitForClientClose(NamedPipeServerStream pipe, int deadlineMs)
        {
            Stopwatch elapsed = Stopwatch.StartNew();
            byte[] buffer = new byte[256];
            while (true)
            {
                int remaining = deadlineMs - (int)elapsed.ElapsedMilliseconds;
                if (remaining <= 0) return;
                IAsyncResult pending = pipe.BeginRead(buffer, 0, buffer.Length, null, null);
                if (!WaitForPipeIo(pipe, pending, remaining)) return;
                try
                {
                    if (pipe.EndRead(pending) <= 0) return;
                }
                catch { return; }
            }
        }

        /// <summary>
        /// Key for the connection limit before anything is read: "sid:" + the owner SID of the client process.
        /// The process ID comes from the kernel (GetNamedPipeClientProcessId); a client cannot choose it. When the
        /// owner cannot be read (process already ended, access denied) the shared unknown bucket is used.
        /// </summary>
        static string GetClientProcessKey(NamedPipeServerStream pipe)
        {
            uint processId;
            try
            {
                if (!GetNamedPipeClientProcessId(pipe.SafePipeHandle, out processId) || processId == 0) return UnknownClientKey;
            }
            catch { return UnknownClientKey; }
            IntPtr process = OpenProcess(ProcessQueryLimitedInformation, false, processId);
            if (process == IntPtr.Zero) return UnknownClientKey;
            try
            {
                IntPtr token;
                if (!OpenProcessToken(process, TokenQuery, out token)) return UnknownClientKey;
                try
                {
                    using (WindowsIdentity owner = new WindowsIdentity(token))
                    {
                        return owner.User != null ? "sid:" + owner.User.Value : UnknownClientKey;
                    }
                }
                catch { return UnknownClientKey; }
                finally { CloseHandle(token); }
            }
            finally { CloseHandle(process); }
        }

        /// <summary>
        /// Key for the per-user limits: the SID from the client token, or the user name when the SID is unknown.
        /// </summary>
        static string LimitKey(string user, string callerSid)
        {
            return callerSid != null ? callerSid : "user:" + user;
        }

        bool EnterUser(string key)
        {
            lock (limitLock)
            {
                int count;
                connectionsPerUser.TryGetValue(key, out count);
                if (count >= MaxConnectionsPerUser) return false;
                connectionsPerUser[key] = count + 1;
                return true;
            }
        }

        void LeaveUser(string key)
        {
            lock (limitLock)
            {
                int count;
                if (!connectionsPerUser.TryGetValue(key, out count)) return;
                if (count <= 1) connectionsPerUser.Remove(key);
                else connectionsPerUser[key] = count - 1;
            }
        }

        /// <summary>R6b-R1: counts a HEALTH request of a user as in progress; false when the user already has MaxHealthRequestsPerUser.</summary>
        bool EnterHealthRequest(string key)
        {
            lock (limitLock)
            {
                int count;
                healthRequestsPerUser.TryGetValue(key, out count);
                if (count >= MaxHealthRequestsPerUser) return false;
                healthRequestsPerUser[key] = count + 1;
                return true;
            }
        }

        /// <summary>R6b-R1: ends a HEALTH request of a user that EnterHealthRequest counted (always in a finally block).</summary>
        void LeaveHealthRequest(string key)
        {
            lock (limitLock)
            {
                int count;
                if (!healthRequestsPerUser.TryGetValue(key, out count)) return;
                if (count <= 1) healthRequestsPerUser.Remove(key);
                else healthRequestsPerUser[key] = count - 1;
            }
        }

        bool InCooldown(string key)
        {
            lock (limitLock)
            {
                DateTime until;
                return cooldowns.TryGetValue(key, out until) && DateTime.UtcNow < until;
            }
        }

        void StartCooldown(string key, int seconds)
        {
            lock (limitLock)
            {
                DateTime now = DateTime.UtcNow;
                if (cooldowns.Count > 500)
                {
                    List<string> expired = new List<string>();
                    foreach (KeyValuePair<string, DateTime> entry in cooldowns)
                    {
                        if (entry.Value <= now) expired.Add(entry.Key);
                    }
                    foreach (string expiredKey in expired) cooldowns.Remove(expiredKey);
                }
                cooldowns[key] = now.AddSeconds(seconds);
            }
        }

        /// <summary>
        /// Read one UTF-8 request, identify its caller and return one protocol response.
        /// </summary>
        void HandleConnection(NamedPipeServerStream pipe, string clientKey)
        {
            string user = "unknown";
            try
            {
                using (pipe)
                {
                    // One deadline for the whole request: a client that sends nothing or sends slowly is closed.
                    string request = ReadRequest(pipe, MaxRequestLength, RequestReadTimeoutMs);
                    if (request == null)
                    {
                        LogRejected("No complete request within " + (RequestReadTimeoutMs / 1000) + " s from " + clientKey + "; the connection was closed.");
                        return;
                    }
                    try { user = pipe.GetImpersonationUserName(); } catch { }
                    string callerSid = GetCallerSid(pipe);
                    bool callerIsAdmin = GetCallerIsAdmin(pipe);
                    long callerSession = -1;
                    try { uint sessionId; if (GetNamedPipeClientSessionId(pipe.SafePipeHandle, out sessionId)) callerSession = sessionId; } catch { }

                    string response;
                    // R1: the pipe trace of debug mode (decided before the request, so one request is traced or not as a whole).
                    bool trace = IsDebugActive();
                    Stopwatch traceWatch = trace ? Stopwatch.StartNew() : null;
                    lastRefusalCode = null;
                    try
                    {
                        response = ProcessRequest(request, user, callerSid, callerIsAdmin, callerSession);
                    }
                    catch (Exception ex)
                    {
                        // N5: the client gets a fixed answer without details (instead of waiting for a timeout);
                        // the log has the type and the cleaned message, never the request content.
                        Log(ReasonTag(ReasonInternalError) + "Request error (" + CleanLogText(user) + "): " + ex.GetType().Name + ": " + CleanLogText(ex.Message));
                        response = "ERROR Internal error";
                        lastRefusalCode = ReasonInternalError;
                    }
                    if (trace)
                    {
                        LogTrace(TraceLine(request, response, lastRefusalCode, traceWatch.ElapsedMilliseconds));
                    }
                    // A client that does not read the answer must not block this thread.
                    if (WriteResponse(pipe, response, ResponseWriteTimeoutMs))
                    {
                        WaitForClientClose(pipe, ClientCloseTimeoutMs);
                    }
                }
            }
            catch (Exception ex)
            {
                Log("Connection error (" + user + "): " + ex.Message);
            }
            finally
            {
                LeaveUser(clientKey);
                Interlocked.Decrement(ref activeConnections);
            }
        }

        /// <summary>
        /// True only when the pipe client token has the local Administrators group enabled
        /// (an elevated administrator). Any error returns false (fail closed: reduced view).
        /// </summary>
        static bool GetCallerIsAdmin(NamedPipeServerStream pipe)
        {
            bool isAdmin = false;
            try
            {
                pipe.RunAsClient(delegate
                {
                    using (WindowsIdentity client = WindowsIdentity.GetCurrent(true))
                    {
                        if (client != null)
                        {
                            isAdmin = new WindowsPrincipal(client).IsInRole(WindowsBuiltInRole.Administrator);
                        }
                    }
                });
            }
            catch
            {
                return false;
            }
            return isAdmin;
        }

        /// <summary>
        /// Return the SID of the pipe client, or null when it cannot be read.
        /// </summary>
        static string GetCallerSid(NamedPipeServerStream pipe)
        {
            string sid = null;
            try
            {
                // Identification-level impersonation is enough to query the client token.
                // GetCurrent(true) returns null without a thread token, never the service identity.
                pipe.RunAsClient(delegate
                {
                    using (WindowsIdentity client = WindowsIdentity.GetCurrent(true))
                    {
                        if (client != null && client.User != null)
                        {
                            sid = client.User.Value;
                        }
                    }
                });
            }
            catch
            {
                return null;
            }
            return sid;
        }

        /// <summary>
        /// Log one refusal with its reason code at the start of the line ("[R15] ...") and return the unchanged answer for the client.
        /// Rejected and Quiet share the rate limit of LogRejected (20 lines per minute); only Rejected writes a security event, for
        /// every refusal, also when its line is left out (the event has its own limit).
        /// </summary>
        string Refuse(string reasonCode, string answer, string message, RefusalLog log, int eventId = EventRejected, string eventText = null)
        {
            string line = ReasonTag(reasonCode) + message;
            lastRefusalCode = reasonCode;
            if (log == RefusalLog.Busy) Log(line);
            else LogRejected(line, log == RefusalLog.Rejected ? eventId : 0, eventText);
            return answer;
        }

        /// <summary>The prefix of a log line with a reason code: "[R15] ".</summary>
        static string ReasonTag(string reasonCode)
        {
            return "[" + reasonCode + "] ";
        }

        /// <summary>
        /// A new run ID: RunIdLength characters from RunIdAlphabet, chosen by the cryptographic random number generator without bias
        /// (RandomNumberGenerator.GetString). It depends on nothing of the request, the caller or the time.
        /// </summary>
        static string NewRunId()
        {
            return RandomNumberGenerator.GetString(RunIdAlphabet, RunIdLength);
        }

        /// <summary>
        /// Validate a request and run one approved action, or return a protocol rejection. Every rejection goes through Refuse with
        /// its reason code. The only answer without a code is UNAVAILABLE to STATUS: it is the normal state answer on a terminal
        /// server and the status icon of every user asks regularly, so it is not logged.
        /// </summary>
        string ProcessRequest(string request, string user, string callerSid, bool callerIsAdmin, long callerSession)
        {
            if (string.IsNullOrEmpty(request))
            {
                return Refuse(ReasonEmptyRequest, "ERROR Empty request", "Empty request from " + user + ".", RefusalLog.Quiet);
            }
            if (request == "PING")
            {
                return "PONG " + Version;
            }
            if (request == "STATUS")
            {
                // Mode TerminalServer: the status describes the server, not the place of work of the user (TerminalServer_Health).
                // No log line here: the status icon of every signed-in user asks regularly.
                if (!IsHealthAllowed(callerIsAdmin)) return HealthUnavailableResponse;
                return GetStatusResponse();
            }
            Match healthMatch = HealthRequestPattern.Match(request);
            if (healthMatch.Success)
            {
                // Mode TerminalServer: checks run only as TerminalServer_Health allows (before anything is started).
                if (!IsHealthAllowed(callerIsAdmin))
                {
                    return Refuse(ReasonHealthUnavailable, HealthUnavailableResponse,
                        "HEALTH request from " + user + " refused: the device status is not available on a terminal server (TerminalServer_Health).", RefusalLog.Rejected);
                }
                string healthScript = Path.Combine(installRoot, "HealthStatus.ps1");
                if (!File.Exists(healthScript))
                {
                    return Refuse(ReasonHealthNotInstalled, "ERROR Health collector not installed", "HEALTH request from " + user + " refused: HealthStatus.ps1 is not installed.", RefusalLog.Quiet);
                }
                // Single-check filter: Id is whitelisted, Name is base64 so no quoting reaches the command line.
                string filter = "";
                if (healthMatch.Groups[1].Success)
                {
                    filter = " -OnlyId " + healthMatch.Groups[1].Value;
                    if (healthMatch.Groups[2].Success)
                    {
                        try { Convert.FromBase64String(healthMatch.Groups[2].Value); }
                        catch (FormatException)
                        {
                            return Refuse(ReasonHealthInvalidName, "ERROR Invalid health check name", "HEALTH request from " + user + " refused: the check name is not valid base64.", RefusalLog.Quiet);
                        }
                        filter += " -OnlyName " + healthMatch.Groups[2].Value;
                    }
                }
                // A full check that the cache already holds from the last minute is not run again.
                if (filter.Length == 0)
                {
                    string cached = ReadFreshHealthCache(TimeSpan.FromSeconds(HealthCacheReuseSeconds));
                    if (cached != null) return "HEALTH " + Convert.ToBase64String(Encoding.UTF8.GetBytes(cached));
                }
                // Per user, a short pause after each check.
                string healthKey = "HEALTH|" + LimitKey(user, callerSid);
                if (InCooldown(healthKey))
                {
                    return Refuse(ReasonHealthRateLimit, "BUSY", "Rate limit: HEALTH request from " + user + " refused.", RefusalLog.Rejected);
                }
                // R6b-R1: one HEALTH request per user in progress (running or waiting). A further request of the same user is refused like a
                // request within the pause (R05, event 4002): it is the same misuse (one account keeps the check busy) and has the same limit.
                if (!EnterHealthRequest(healthKey))
                {
                    return Refuse(ReasonHealthRateLimit, "BUSY", "Rate limit: HEALTH request from " + user + " refused (another HEALTH request of this user is in progress).", RefusalLog.Rejected);
                }
                try
                {
                    // R6b (S5): HEALTH does not take the run slot (runLock) of RUN and APPRETRY. It has its own slot (healthLock), so no
                    // number of HEALTH requests of any users can push a repair out. A repair that is running still keeps HEALTH away (as
                    // before); a repair that starts while a check runs is not refused because of the check. A single-check request has no
                    // cache (the status after a repair must be fresh), so a limit of its own is needed: one run and at most
                    // MaxWaitingHealthRequests waiting request, every other request is BUSY at once (no pipe connection waits for minutes).
                    if (runLock.CurrentCount == 0)
                    {
                        return Refuse(ReasonHealthSlotBusy, "BUSY", "Busy: HEALTH request from " + user + " refused (an action is running).", RefusalLog.Quiet);
                    }
                    bool healthSlotTaken = healthLock.Wait(0);
                    if (!healthSlotTaken)
                    {
                        // A health run (of a user or the background check) is in progress: wait for it, but only in the one waiting place.
                        if (!healthWaiting.Wait(0))
                        {
                            return Refuse(ReasonHealthWaitingFull, "BUSY", "Busy: HEALTH request from " + user + " refused (a health run is in progress and another request already waits).", RefusalLog.Quiet);
                        }
                        try
                        {
                            // A running background collection finishes first (at most HealthTimeoutSeconds).
                            healthSlotTaken = healthLock.Wait(TimeSpan.FromSeconds(HealthTimeoutSeconds + 10));
                        }
                        finally { healthWaiting.Release(); }
                        if (!healthSlotTaken)
                        {
                            StartCooldown(healthKey, HealthCooldownSeconds);
                            return Refuse(ReasonHealthLockTimeout, "BUSY", "Busy: HEALTH request from " + user + " refused (a health run did not end in time).", RefusalLog.Quiet);
                        }
                    }
                    // A request that waited for the slot checks again: a repair may have started meanwhile (RUN does not wait for the
                    // health slot). A running repair keeps HEALTH away (R06), also after the wait.
                    if (runLock.CurrentCount == 0)
                    {
                        healthLock.Release();
                        StartCooldown(healthKey, HealthCooldownSeconds);
                        return Refuse(ReasonHealthSlotBusy, "BUSY", "Busy: HEALTH request from " + user + " refused (an action started while the request waited).", RefusalLog.Quiet);
                    }
                    try
                    {
                        return RunScript(healthScript, "HealthStatus.ps1", HealthTimeoutSeconds, user, true, filter);
                    }
                    finally
                    {
                        healthLock.Release();
                        StartCooldown(healthKey, HealthCooldownSeconds);
                    }
                }
                finally
                {
                    LeaveHealthRequest(healthKey);
                }
            }
            if (request.StartsWith("HEALTH", StringComparison.Ordinal))
            {
                // The request text is not logged: it does not match the pattern and may carry anything.
                return Refuse(ReasonHealthInvalidRequest, "ERROR Invalid health request", "Rejected invalid health request from " + user + ".", RefusalLog.Quiet);
            }
            Match appMatch = AppRetryRequestPattern.Match(request);
            if (appMatch.Success)
            {
                return ProcessAppRetry(appMatch.Groups[1].Value.ToLowerInvariant(), user, callerSid, callerIsAdmin, callerSession);
            }
            if (request.StartsWith("APPRETRY", StringComparison.Ordinal))
            {
                // The request text is not logged: it is not a GUID and may carry anything.
                return Refuse(ReasonAppInvalidRequest, "ERROR Invalid app", "Rejected invalid app retry request from " + user + ".", RefusalLog.Rejected);
            }
            if (!request.StartsWith("RUN ", StringComparison.Ordinal))
            {
                // The request text is not logged.
                return Refuse(ReasonUnknownCommand, "ERROR Unknown command", "Rejected unknown command from " + user + ".", RefusalLog.Quiet);
            }

            string scriptName = request.Substring(4).Trim();
            if (!ScriptNamePattern.IsMatch(scriptName) || scriptName.Contains(".."))
            {
                return Refuse(ReasonInvalidScriptName, "ERROR Invalid action", "Rejected invalid request from " + user + ": '" + scriptName + "'.", RefusalLog.Rejected);
            }

            int timeoutSeconds;
            bool blockOtherSessions;
            bool hideOnTerminalServer;
            // Elevation is granted only to System entries, never arbitrary client-supplied scripts.
            if (!TryGetSystemAction(scriptName, out timeoutSeconds, out blockOtherSessions, out hideOnTerminalServer))
            {
                return Refuse(ReasonNotSystemAction, "ERROR Action is not allowed", "Rejected request from " + user + ": '" + scriptName + "' is not a System action in the catalog.", RefusalLog.Rejected);
            }

            // R4: a script that the policy blocks (BlockedActions) is refused for every caller, also for elevated administrators. The
            // window hides it, but the window is no security boundary. The answer is the one of a script that is not allowed.
            if (IsBlockedByPolicy(scriptName, ReadCurrentPolicy()))
            {
                return Refuse(ReasonPolicyBlocked, "ERROR Action is not allowed", "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: the action is blocked by the policy (BlockedActions).", RefusalLog.Rejected);
            }

            // Mode TerminalServer (from Windows, IsTerminalServer): an action that is not classified TerminalServer Show is refused for
            // every caller, also for elevated administrators. The window hides these actions, but the window is no security boundary.
            // No file, setting or request can switch the mode; version data that cannot be read count as TerminalServer (fail closed).
            if (hideOnTerminalServer && IsTerminalServer())
            {
                return Refuse(ReasonTerminalServer, "ERROR TerminalServer",
                    "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: the action is not available on a terminal server (mode TerminalServer).",
                    RefusalLog.Rejected, EventTerminalServerRefused, "A SelfX action that is not available on a terminal server or session host (mode TerminalServer) was requested and refused. Details are in SelfXService.log in the protected log folder.");
            }

            // The script of the project (App\Scripts_to_run) or an own script of the company that SelfX.Config.json lists with its
            // current SHA256 (Config\Scripts_to_run); nothing else, also not with Service_FileCheck=Audit.
            string scriptPath = ResolveScriptPath(installRoot, configRoot, "Scripts_to_run", scriptName);
            if (scriptPath == null)
            {
                return Refuse(ReasonScriptNotFound, "ERROR Script not found", "Rejected request from " + user + ": script '" + scriptName + "' not found.", RefusalLog.Rejected);
            }

            // Disruptive actions (restart, network, disk check, updates): a normal user may not start them while another
            // user is signed in (active or disconnected session). Elevated administrators are not restricted. Fail closed if
            // sessions cannot be read.
            if (blockOtherSessions && !callerIsAdmin)
            {
                int others = CountOtherUserSessions(callerSid, callerSession);
                if (others != 0)
                {
                    return Refuse(others < 0 ? ReasonSessionsUnreadable : ReasonOtherUserSignedIn, "ERROR OtherSessions",
                        "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: " + (others < 0 ? "sessions could not be checked" : "another user is signed in") + ".", RefusalLog.Rejected);
                }
            }

            // A repair that Health_Config.xml offers only while its check is not OK (When="NotOK"): a normal user may start it only
            // while the status cache says so. The window hides the button otherwise, but the window is no security boundary.
            if (!callerIsAdmin && !IsRemediationNeeded(scriptName))
            {
                return Refuse(ReasonNotNeeded, "ERROR NotNeeded", "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: the status cache does not list its check as not OK (When=NotOK).", RefusalLog.Rejected);
            }

            // The same user cannot start the same action again right after it ended (the run slot is shared by all users).
            string runKey = "RUN|" + LimitKey(user, callerSid) + "|" + scriptName.ToLowerInvariant();
            if (InCooldown(runKey))
            {
                return Refuse(ReasonRunRateLimit, "BUSY", "Rate limit: request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused.", RefusalLog.Rejected);
            }
            // Refuse concurrent repairs rather than queueing potentially conflicting changes.
            if (!runLock.Wait(0))
            {
                return Refuse(ReasonRunSlotBusy, "BUSY", "Busy: request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused.", RefusalLog.Busy);
            }
            try
            {
                return RunScript(scriptPath, scriptName, timeoutSeconds, user, false, "", callerSid, false, callerIsAdmin);
            }
            finally
            {
                runLock.Release();
                StartCooldown(runKey, RunCooldownSeconds);
            }
        }

        /// <summary>
        /// APPRETRY: retry of one Intune app through the fixed repair AppRetryScript. The same checks as RUN (whitelist through
        /// Health_Config.xml or the catalog, TerminalServer before anything else, other sessions, pause per user, one action at a time);
        /// in addition the ID must be listed as not installed in the own reading of the IME cache, read right before the start.
        /// The script gets the ID of that reading in SELFX_APP_ID; it reads the cache again and changes only the entries of this app.
        /// Every rejection goes through Refuse with the same reason code as the matching refusal of RUN (R20 is its own).
        /// </summary>
        string ProcessAppRetry(string requestedId, string user, string callerSid, bool callerIsAdmin, long callerSession)
        {
            int timeoutSeconds;
            bool blockOtherSessions;
            bool hideOnTerminalServer;
            if (!TryGetSystemAction(AppRetryScript, out timeoutSeconds, out blockOtherSessions, out hideOnTerminalServer))
            {
                return Refuse(ReasonNotSystemAction, "ERROR Action is not allowed", "Rejected app retry from " + user + ": '" + AppRetryScript + "' is not a System action or remediation.", RefusalLog.Rejected);
            }
            // R4: the app retry is refused while the policy blocks its script (as RUN). This works as soon as a catalog entry names the
            // script; the delivered catalog has none, so there the app retry cannot be blocked through BlockedActions.
            if (IsBlockedByPolicy(AppRetryScript, ReadCurrentPolicy()))
            {
                return Refuse(ReasonPolicyBlocked, "ERROR Action is not allowed", "App retry from " + user + " refused: the action is blocked by the policy (BlockedActions).", RefusalLog.Rejected);
            }
            // Intune installs no apps on Windows Server; the repair is classified Hide there and refused for every caller.
            if (hideOnTerminalServer && IsTerminalServer())
            {
                return Refuse(ReasonTerminalServer, "ERROR TerminalServer",
                    "App retry from " + user + " refused: the action is not available on a terminal server (mode TerminalServer).",
                    RefusalLog.Rejected, EventTerminalServerRefused, "A SelfX action that is not available on a terminal server or session host (mode TerminalServer) was requested and refused. Details are in SelfXService.log in the protected log folder.");
            }
            string scriptPath = ResolveScriptPath(installRoot, configRoot, "Scripts_to_run", AppRetryScript);
            if (scriptPath == null)
            {
                return Refuse(ReasonScriptNotFound, "ERROR Script not found", "Rejected app retry from " + user + ": script '" + AppRetryScript + "' not found.", RefusalLog.Rejected);
            }
            // The repair restarts the Intune Management Extension (OtherSessions = Block in Health_Config.xml).
            if (blockOtherSessions && !callerIsAdmin)
            {
                int others = CountOtherUserSessions(callerSid, callerSession);
                if (others != 0)
                {
                    return Refuse(others < 0 ? ReasonSessionsUnreadable : ReasonOtherUserSignedIn, "ERROR OtherSessions",
                        "App retry from " + user + " refused: " + (others < 0 ? "sessions could not be checked" : "another user is signed in") + ".", RefusalLog.Rejected);
                }
            }
            // Same pause key as RUN of this script: a user cannot restart the IME every few seconds through the other request.
            string runKey = "RUN|" + LimitKey(user, callerSid) + "|" + AppRetryScript.ToLowerInvariant();
            if (InCooldown(runKey))
            {
                return Refuse(ReasonRunRateLimit, "BUSY", "Rate limit: app retry from " + user + " refused.", RefusalLog.Rejected);
            }
            // Only an ID that the service itself reads from the IME cache reaches the script.
            string appId = FindRetryableApp(requestedId);
            if (appId == null)
            {
                return Refuse(ReasonUnknownApp, "ERROR Unknown app", "App retry from " + user + " refused: app " + requestedId + " is not in the IME cache or does not need a retry.", RefusalLog.Rejected);
            }
            if (!runLock.Wait(0))
            {
                return Refuse(ReasonRunSlotBusy, "BUSY", "Busy: app retry from " + user + " refused.", RefusalLog.Busy);
            }
            try
            {
                Log("App retry for " + appId + " requested by " + user + ".");
                return RunScript(scriptPath, AppRetryScript, timeoutSeconds, user, false, "", callerSid, false, callerIsAdmin, appId);
            }
            finally
            {
                runLock.Release();
                StartCooldown(runKey, RunCooldownSeconds);
            }
        }

        /// <summary>
        /// True for a state that a retry can help: readable (above 0), not installed (1000) and not "not applicable" (3000-3999).
        /// The script decides with its own reading whether the app failed or its download stalled; anything else changes nothing there.
        /// </summary>
        static bool IsRetryableAppState(int state)
        {
            return state > 0 && state != 1000 && !(state >= 3000 && state < 4000);
        }

        /// <summary>Failed installation in the IME cache (EnforcementState 5000-5999).</summary>
        static bool IsFailedAppState(int state)
        {
            return state >= 5000 && state < 6000;
        }

        /// <summary>
        /// The ID as read from the IME cache when the app is listed there with a state that a retry can help, otherwise null.
        /// A cache that cannot be read gives null (fail closed).
        /// </summary>
        string FindRetryableApp(string requestedId)
        {
            if (requestedId == null || !AppIdPattern.IsMatch(requestedId)) return null;
            List<AppState> apps;
            try { apps = ReadAppStates(); }
            catch (Exception ex)
            {
                Log("The IME app cache could not be read (" + ex.GetType().Name + ").");
                return null;
            }
            foreach (AppState app in apps)
            {
                if (string.Equals(app.Id, requestedId, StringComparison.Ordinal) && IsRetryableAppState(app.State)) return app.Id;
            }
            return null;
        }

        /// <summary>
        /// Reads the IME cache Win32Apps\&lt;user&gt;\&lt;app id&gt;[_&lt;revision&gt;] (64-bit view; in tests a key below HKCU), only reading.
        /// An app is the nearest key at or above the entry whose name has the form of an app key and that lies below the user key;
        /// the user key itself is never taken as an app. At most MaxAppKeysRead keys and MaxAppKeyDepth levels are visited.
        /// </summary>
        List<AppState> ReadAppStates()
        {
            List<AppState> apps = new List<AppState>();
            RegistryKey hive = null;
            RegistryKey root = null;
            try
            {
                if (win32AppsKeyForTest != null) root = Registry.CurrentUser.OpenSubKey(win32AppsKeyForTest, false);
                else
                {
                    hive = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64);
                    root = hive.OpenSubKey(Win32AppsKeyPath, false);
                }
                if (root == null) return apps;
                int budget = MaxAppKeysRead;
                ReadAppStates(root, 0, null, apps, ref budget);
            }
            finally
            {
                if (root != null) root.Dispose();
                if (hive != null) hive.Dispose();
            }
            return apps;
        }

        static void ReadAppStates(RegistryKey key, int depth, string appId, List<AppState> apps, ref int budget)
        {
            foreach (string name in key.GetSubKeyNames())
            {
                if (budget <= 0) return;
                budget--;
                using (RegistryKey child = key.OpenSubKey(name, false))
                {
                    if (child == null) continue;
                    string id = appId;
                    // depth 0 = the user key (object ID of the user or 00000000-...): never an app.
                    if (depth >= 1)
                    {
                        Match match = AppKeyPattern.Match(name);
                        if (match.Success) id = match.Groups[1].Value.ToLowerInvariant();
                    }
                    if (id != null)
                    {
                        AppState state = ReadAppState(child, id);
                        if (state != null) apps.Add(state);
                    }
                    if (depth + 1 < MaxAppKeyDepth) ReadAppStates(child, depth + 1, id, apps, ref budget);
                }
            }
        }

        /// <summary>EnforcementState and ErrorCode of the value EnforcementStateMessage (JSON of the IME), or null without a usable value.</summary>
        static AppState ReadAppState(RegistryKey key, string appId)
        {
            string text = key.GetValue("EnforcementStateMessage", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
            if (string.IsNullOrEmpty(text) || text.Length > MaxAppStateLength) return null;
            try
            {
                using (JsonDocument document = JsonDocument.Parse(text, new JsonDocumentOptions { MaxDepth = 4 }))
                {
                    JsonElement top = document.RootElement;
                    if (top.ValueKind != JsonValueKind.Object) return null;
                    JsonElement value;
                    int state = 0;
                    if (top.TryGetProperty("EnforcementState", out value) && value.ValueKind == JsonValueKind.Number) value.TryGetInt32(out state);
                    long code = 0;
                    if (top.TryGetProperty("ErrorCode", out value) && value.ValueKind == JsonValueKind.Number) value.TryGetInt64(out code);
                    return new AppState { Id = appId, State = state, ErrorCode = code };
                }
            }
            catch (JsonException) { return null; }
        }

        /// <summary>An error code of the IME as 0x and eight hex digits (signed 32-bit values as HRESULT), or null for 0 or a value out of range.</summary>
        static string FormatAppErrorCode(long code)
        {
            if (code == 0 || code < int.MinValue || code > uint.MaxValue) return null;
            uint value = unchecked((uint)code);
            return "0x" + value.ToString("X8", CultureInfo.InvariantCulture);
        }

        /// <summary>
        /// The apps that changed to failed since the last reading of this service process, as {app ID, error code, previous state}.
        /// Per app ID a failed entry wins over the others (an app can have entries of several users or revisions). An app seen for the
        /// first time as failed counts as a change (previous state "-"), so the state after a restart is reported once. An entry with an
        /// ID that is not a GUID or without a valid error code is not reported. At most MaxAppsTracked apps are remembered; an app ID that
        /// the reading no longer lists is forgotten first, so the limit counts only apps of the IME cache (the table is kept across a
        /// restart in Apps.reported.json and would otherwise fill up with apps that were removed or superseded).
        /// </summary>
        static List<string[]> FindAppFailureChanges(List<AppState> apps, Dictionary<string, int> lastState)
        {
            List<string[]> changes = new List<string[]>();
            Dictionary<string, AppState> current = new Dictionary<string, AppState>(StringComparer.Ordinal);
            List<string> order = new List<string>();
            foreach (AppState app in apps)
            {
                if (app == null || app.Id == null || !AppIdPattern.IsMatch(app.Id)) continue;
                AppState known;
                if (!current.TryGetValue(app.Id, out known)) { current[app.Id] = app; order.Add(app.Id); }
                else if (IsFailedAppState(app.State) && !IsFailedAppState(known.State)) current[app.Id] = app;
            }
            List<string> gone = new List<string>();
            foreach (string known in lastState.Keys) { if (!current.ContainsKey(known)) gone.Add(known); }
            foreach (string known in gone) lastState.Remove(known);
            foreach (string id in order)
            {
                AppState app = current[id];
                int previous;
                bool seen = lastState.TryGetValue(id, out previous);
                if (!seen && lastState.Count >= MaxAppsTracked) continue;
                lastState[id] = app.State;
                if (!IsFailedAppState(app.State) || (seen && IsFailedAppState(previous))) continue;
                string code = FormatAppErrorCode(app.ErrorCode);
                if (code == null) continue;
                changes.Add(new string[] { id, code, seen ? previous.ToString(CultureInfo.InvariantCulture) : EventNoValue });
            }
            return changes;
        }

        /// <summary>
        /// Writes event 4014 (fields: message, app ID, error code, previous state) for every app that changed to failed. The values come
        /// only from the own reading of the IME cache: no app name, no detail text, nothing from a client.
        /// </summary>
        void ReportAppFailures()
        {
            List<AppState> apps;
            try { apps = ReadAppStates(); }
            catch (Exception ex)
            {
                Log("The IME app cache could not be read for the event log (" + ex.GetType().Name + ").");
                return;
            }
            List<string[]> changes;
            lock (appStateLock) { changes = FindAppFailureChanges(apps, appStates); }
            foreach (string[] change in changes)
            {
                bool written = WriteEventRecord(EventAppInstallFailed, EventLogEntryType.Warning, new string[] {
                    "An Intune app installation failed (local cache of the Intune Management Extension).", change[0], change[1], change[2] });
                if (written) continue;
                // Not reported (rate limit, event log not available): back to the previous state, so the next run reports it.
                lock (appStateLock)
                {
                    int previous;
                    if (change[2] == EventNoValue) appStates.Remove(change[0]);
                    else if (int.TryParse(change[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out previous)) appStates[change[0]] = previous;
                }
            }
            WriteReportedAppStates();
        }

        /// <summary>
        /// Takes the last state per app from Apps.reported.json, the file in which this service recorded the states it used for event
        /// 4014, so a restart does not report an app that is still failed again. The same rules as SeedReportedHealthRows: only when the
        /// data folder passed the safety check, only while no app is known yet, only from a file of at most HealthReportedMaxAgeHours; a
        /// missing, old, future, oversized, empty, invalid or linked file seeds nothing (the first run then reports failed apps as before).
        /// Returns the number of apps taken over.
        /// </summary>
        int SeedReportedAppStates()
        {
            try
            {
                lock (appStateLock) { if (appStates.Count > 0) return 0; }
                string text = ReadReportedFile(appsReportedFile);
                if (text == null) return 0;
                Dictionary<string, int> states = ParseReportedAppStates(text);
                if (states == null)
                {
                    Log("Apps.reported.json is not valid; failed apps are reported again by the first run.");
                    return 0;
                }
                lock (appStateLock)
                {
                    if (appStates.Count > 0) return 0;
                    foreach (KeyValuePair<string, int> state in states) appStates[state.Key] = state.Value;
                    return appStates.Count;
                }
            }
            catch (Exception ex)
            {
                Log("The reported state of the apps could not be read for event 4014 (" + ex.GetType().Name + "); failed apps are reported again by the first run.");
                return 0;
            }
        }

        /// <summary>
        /// The content of Apps.reported.json as app ID and state, or null when anything in it is not as the service writes it (not an
        /// array, an entry that is not {Id, State}, an ID that is not an app ID, a state that is not a whole number, a second entry of
        /// one ID, more than MaxAppsTracked entries): the whole file is then not used.
        /// </summary>
        static Dictionary<string, int> ParseReportedAppStates(string text)
        {
            try
            {
                using (JsonDocument document = JsonDocument.Parse(text, new JsonDocumentOptions { MaxDepth = 4 }))
                {
                    if (document.RootElement.ValueKind != JsonValueKind.Array) return null;
                    Dictionary<string, int> states = new Dictionary<string, int>(StringComparer.Ordinal);
                    foreach (JsonElement item in document.RootElement.EnumerateArray())
                    {
                        JsonElement id;
                        JsonElement state;
                        int number;
                        if (item.ValueKind != JsonValueKind.Object || !item.TryGetProperty("Id", out id) || id.ValueKind != JsonValueKind.String ||
                            !item.TryGetProperty("State", out state) || state.ValueKind != JsonValueKind.Number || !state.TryGetInt32(out number)) return null;
                        string value = id.GetString();
                        if (value == null || !AppIdPattern.IsMatch(value) || states.ContainsKey(value) || states.Count >= MaxAppsTracked) return null;
                        states[value] = number;
                    }
                    return states;
                }
            }
            catch (JsonException) { return null; }
        }

        /// <summary>The states as a JSON array of {Id, State}, sorted by ID (nothing else: no error code, no name).</summary>
        static byte[] BuildReportedAppStates(Dictionary<string, int> states)
        {
            List<string> keys = new List<string>(states.Keys);
            keys.Sort(StringComparer.Ordinal);
            using (MemoryStream buffer = new MemoryStream())
            {
                using (Utf8JsonWriter writer = new Utf8JsonWriter(buffer))
                {
                    writer.WriteStartArray();
                    foreach (string key in keys)
                    {
                        writer.WriteStartObject();
                        writer.WriteString("Id", key);
                        writer.WriteNumber("State", states[key]);
                        writer.WriteEndObject();
                    }
                    writer.WriteEndArray();
                }
                return buffer.ToArray();
            }
        }

        /// <summary>Writes the states of the apps (event 4014) to Apps.reported.json with the rules of WriteReportedFile.</summary>
        void WriteReportedAppStates()
        {
            byte[] bytes;
            lock (appStateLock) { bytes = BuildReportedAppStates(appStates); }
            WriteReportedFile(appsReportedFile, bytes, "Apps.reported.json", "the reported state of the apps (event 4014)");
        }

        /// <summary>Who gets the device status (HEALTH, STATUS) and whether the background checks run.</summary>
        enum HealthAccess { Everyone, AdminOnly, Off }

        /// <summary>
        /// Access to the device status from the mode and TerminalServer_Health of Tool_Config.xml (null = the file cannot be read).
        /// Client: everyone. TerminalServer: AdminOnly only for exactly that value (case is ignored), otherwise Off (default, empty,
        /// any other value, unreadable file): on a terminal server the status describes the server, and every user would see its
        /// security state.
        /// </summary>
        static HealthAccess GetHealthAccess(bool terminalServer, string terminalServerHealth)
        {
            if (!terminalServer) return HealthAccess.Everyone;
            if (terminalServerHealth != null && string.Equals(terminalServerHealth.Trim(), "AdminOnly", StringComparison.OrdinalIgnoreCase)) return HealthAccess.AdminOnly;
            return HealthAccess.Off;
        }

        /// <summary>TerminalServer_Health: empty (element missing), Off or AdminOnly; case is ignored.</summary>
        static bool IsValidTerminalServerHealth(string value)
        {
            string text = (value ?? "").Trim();
            return text.Length == 0 || string.Equals(text, "Off", StringComparison.OrdinalIgnoreCase) || string.Equals(text, "AdminOnly", StringComparison.OrdinalIgnoreCase);
        }

        HealthAccess ReadHealthAccess()
        {
            return GetHealthAccess(IsTerminalServer(), ReadToolConfigValue("TerminalServer_Health"));
        }

        /// <summary>True when the caller gets HEALTH and STATUS; AdminOnly needs an elevated administrator (the same check as for RUN).</summary>
        bool IsHealthAllowed(bool callerIsAdmin)
        {
            HealthAccess access = ReadHealthAccess();
            return access == HealthAccess.Everyone || (access == HealthAccess.AdminOnly && callerIsAdmin);
        }

        /// <summary>
        /// True when the product type and suite mask describe a terminal server or session host for several users: every product type
        /// other than workstation (Windows Server reports 3, a domain controller 2, Windows Enterprise multi-session 3 as well), and a
        /// workstation in application server mode (VER_SUITE_TERMINAL without VER_SUITE_SINGLEUSERTS).
        /// </summary>
        static bool IsSessionHostProduct(byte productType, ushort suiteMask)
        {
            if (productType != VerNtWorkstation) return true;
            return (suiteMask & VerSuiteTerminal) != 0 && (suiteMask & VerSuiteSingleUserTs) == 0;
        }

        /// <summary>Session host check of the running Windows; null when the version data cannot be read.</summary>
        static bool? IsSessionHost()
        {
            try
            {
                OsVersionInfoEx info = new OsVersionInfoEx();
                info.OSVersionInfoSize = Marshal.SizeOf(typeof(OsVersionInfoEx));
                if (RtlGetVersion(ref info) != 0) return null;
                return IsSessionHostProduct(info.ProductType, info.SuiteMask);
            }
            catch { return null; }
        }

        // Tests only (Test-ServicePipe.ps1 sets it through reflection on a test instance): the mode without asking Windows. No request,
        // file, registry value or environment variable reaches this field; in the service it is always null.
        bool? terminalServerForTest;

        /// <summary>
        /// The mode of SelfX, from Windows and never from a setting: Client on Windows 11 (product type workstation), TerminalServer on
        /// Windows Server and every other session host. Version data that cannot be read count as TerminalServer (fail closed).
        /// </summary>
        bool IsTerminalServer()
        {
            if (terminalServerForTest.HasValue) return terminalServerForTest.Value;
            bool? host = IsSessionHost();
            return !host.HasValue || host.Value;
        }

        /// <summary>
        /// Logs the mode at the start (it comes from Windows) and TerminalServer_Health. An Environment_Mode that is still in
        /// Tool_Config.xml (configuration of an earlier build) is ignored and named in the log.
        /// </summary>
        void LogEnvironmentMode()
        {
            try
            {
                bool? host = IsSessionHost();
                if (host == null) Log("Mode: the product type of Windows cannot be read; requests are handled as on a terminal server (TerminalServer).");
                else Log("Mode: " + (host.Value ? "TerminalServer (Windows Server or another session host)" : "Client (Windows 11)") + ", from the product type of Windows.");
                if (IsTerminalServer())
                {
                    string health = ReadToolConfigValue("TerminalServer_Health");
                    if (health != null && !IsValidTerminalServerHealth(health)) Log("TerminalServer_Health in Tool_Config.xml is not Off or AdminOnly; Off is used.");
                    Log("TerminalServer_Health: " + (ReadHealthAccess() == HealthAccess.AdminOnly ? "AdminOnly" : "Off") + ".");
                }
                string old = ReadToolConfigValue("Environment_Mode");
                if (!string.IsNullOrEmpty(old)) Log("Environment_Mode in Tool_Config.xml is not used any more and is ignored: the mode comes from Windows.");
            }
            catch (Exception e) { Log("Mode check failed: " + e.Message); }
        }

        /// <summary>
        /// Check the installed System-action whitelist and resolve a bounded execution timeout.
        /// </summary>
        bool TryGetSystemAction(string scriptName, out int timeoutSeconds, out bool blockOtherSessions, out bool hideOnTerminalServer)
        {
            timeoutSeconds = DefaultTimeoutSeconds;
            blockOtherSessions = false;
            // Not classified = Hide (fail closed): only an explicit TerminalServer Show keeps an action in the mode TerminalServer.
            hideOnTerminalServer = true;
            XmlReaderSettings settings = new XmlReaderSettings();
            // Catalog loading must not resolve external entities or fetch network resources.
            settings.DtdProcessing = DtdProcessing.Prohibit;
            settings.XmlResolver = null;

            XmlDocument catalog = new XmlDocument();
            catalog.XmlResolver = null;
            using (XmlReader reader = XmlReader.Create(catalogPath, settings))
            {
                catalog.Load(reader);
            }

            // scriptName is validated by ScriptNamePattern, so it contains no quotes.
            // One script, one context: a script that any catalog entry lists with another context than System (User) never runs as
            // SYSTEM, neither through a System entry nor as a remediation (fail closed; Test-Catalog.ps1 refuses such a catalog).
            if (catalog.SelectSingleNode("//Action[normalize-space(Script)='" + scriptName + "' and normalize-space(Context)!='System']") != null) return false;
            XmlNode action = catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "']");

            // All remediations of the script in Health_Config.xml. A script can be named by several remediations (Defender and
            // Compliance) and also by a catalog action: the strictest setting of all entries applies, as for several catalog entries.
            XmlNodeList remediations = null;
            string healthConfig = GetConfigFilePath("Health_Config.xml");
            if (File.Exists(healthConfig))
            {
                XmlDocument health = new XmlDocument();
                health.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(healthConfig, settings)) { health.Load(reader); }
                remediations = health.SelectNodes("/HealthConfig/Remediations/Remediation[@Script='" + scriptName + "']");
            }
            int remediationCount = remediations == null ? 0 : remediations.Count;
            if (action == null && remediationCount == 0) return false;

            bool remediationBlock = false;
            bool remediationHide = false;
            int remediationTimeoutSeconds = 0;
            for (int i = 0; i < remediationCount; i++)
            {
                XmlElement remediation = remediations[i] as XmlElement;
                if (remediation == null) { remediationHide = true; remediationBlock = true; continue; }
                if (remediation.GetAttribute("OtherSessions").Trim() == "Block") remediationBlock = true;
                if (!remediation.HasAttribute("TerminalServer") || remediation.GetAttribute("TerminalServer").Trim() != "Show") remediationHide = true;
                // Optional TimeoutSeconds attribute (long repairs such as installing updates), bounded like catalog actions; the first
                // valid value counts (Test-Catalog.ps1 checks the range).
                int remediationConfigured;
                if (remediationTimeoutSeconds == 0 && int.TryParse(remediation.GetAttribute("TimeoutSeconds").Trim(), out remediationConfigured) && remediationConfigured > 0)
                {
                    remediationTimeoutSeconds = Math.Min(remediationConfigured, MaxTimeoutSeconds);
                }
            }

            if (action == null)
            {
                blockOtherSessions = remediationBlock;
                hideOnTerminalServer = remediationHide;
                if (remediationTimeoutSeconds > 0) timeoutSeconds = remediationTimeoutSeconds;
                return true;
            }

            // A script can have several catalog entries: Block applies when any System entry of the script (or any remediation of it)
            // says Block.
            blockOtherSessions = remediationBlock || catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "' and normalize-space(OtherSessions)='Block']") != null;
            // Hide when any System entry of the script is not classified Show by exactly one element (one script, one classification;
            // Test-Catalog.ps1 checks it). A second TerminalServer element must not turn a Hide into the Show of the first one.
            hideOnTerminalServer = remediationHide || catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "' and not(count(TerminalServer)=1 and normalize-space(TerminalServer)='Show')]") != null;

            XmlNode timeoutNode = action.SelectSingleNode("TimeoutSeconds");
            int configured;
            if (timeoutNode != null && int.TryParse(timeoutNode.InnerText.Trim(), out configured) && configured > 0)
            {
                timeoutSeconds = Math.Min(configured, MaxTimeoutSeconds);
            }
            return true;
        }

        /// <summary>
        /// False only for a script that no System action of the catalog lists and whose remediations in Health_Config.xml all say
        /// When="NotOK", while the status cache (written by the service, at most RemediationCacheMaxAgeMinutes old) does not list one
        /// of their rows (Id, and Name when the remediation names one) as not OK. A missing, old or unreadable cache counts as "not
        /// needed" (fail closed): the window runs a check before it offers the repair, and that check writes the cache.
        /// </summary>
        bool IsRemediationNeeded(string scriptName)
        {
            try
            {
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument catalog = new XmlDocument();
                catalog.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(catalogPath, settings)) { catalog.Load(reader); }
                // scriptName is validated by ScriptNamePattern, so it contains no quotes.
                if (catalog.SelectSingleNode("//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "']") != null) return true;
                string healthConfig = GetConfigFilePath("Health_Config.xml");
                if (!File.Exists(healthConfig)) return false;
                XmlDocument health = new XmlDocument();
                health.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(healthConfig, settings)) { health.Load(reader); }
                XmlNodeList remediations = health.SelectNodes("/HealthConfig/Remediations/Remediation[@Script='" + scriptName + "']");
                if (remediations.Count == 0) return false;
                List<string> ids = new List<string>();
                List<string> names = new List<string>();
                foreach (XmlNode node in remediations)
                {
                    XmlElement remediation = node as XmlElement;
                    if (remediation == null) return false;
                    if (remediation.GetAttribute("When").Trim() != "NotOK") return true;
                    ids.Add(remediation.GetAttribute("Id").Trim());
                    names.Add(remediation.HasAttribute("Name") ? remediation.GetAttribute("Name") : null);
                }
                string cached = ReadFreshHealthCache(TimeSpan.FromMinutes(RemediationCacheMaxAgeMinutes));
                return cached != null && AnyHealthRowNotOk(cached, ids.ToArray(), names.ToArray());
            }
            catch (Exception e)
            {
                Log("Repair condition not readable (" + e.GetType().Name + "); the repair is refused for normal users.");
                return false;
            }
        }

        /// <summary>
        /// True when the health JSON (array of rows with Id, Name, Status) has a row whose Id is one of ids (and whose Name is the
        /// name at the same position, when that is not null) and whose Status is not OK; for the row Applications only Error or
        /// Pending counts (ApplicationsRowId). Invalid JSON = false (tested by
        /// Test-ServicePipe.ps1).
        /// </summary>
        static bool AnyHealthRowNotOk(string json, string[] ids, string[] names)
        {
            if (string.IsNullOrEmpty(json) || ids == null || names == null || ids.Length != names.Length) return false;
            try
            {
                using (JsonDocument document = JsonDocument.Parse(json, new JsonDocumentOptions { MaxDepth = 8 }))
                {
                    if (document.RootElement.ValueKind != JsonValueKind.Array) return false;
                    foreach (JsonElement row in document.RootElement.EnumerateArray())
                    {
                        if (row.ValueKind != JsonValueKind.Object) continue;
                        string status = JsonText(row, "Status");
                        if (status.Length == 0 || status == "OK") continue;
                        string id = JsonText(row, "Id");
                        // The app retry fits only a failed or stalled app (Error) or a warning (Pending): Unknown means no IME cache
                        // yet or installations still running, and a restart of the IME would only interrupt them. The window
                        // (HealthStatus.ps1) offers the button under the same rule, so a request through the pipe gets no more.
                        if (string.Equals(id, ApplicationsRowId, StringComparison.Ordinal) && status != "Error" && status != "Pending") continue;
                        string name = JsonText(row, "Name");
                        for (int i = 0; i < ids.Length; i++)
                        {
                            if (!string.Equals(ids[i], id, StringComparison.Ordinal)) continue;
                            if (names[i] != null && !string.Equals(names[i], name, StringComparison.Ordinal)) continue;
                            return true;
                        }
                    }
                }
            }
            catch (JsonException) { return false; }
            return false;
        }

        /// <summary>
        /// The text of the status cache when it was written at most maxAge ago (and not in the future), null otherwise: the data folder
        /// must have passed the safety check of the start, and the size limit of STATUS applies.
        /// </summary>
        string ReadFreshHealthCache(TimeSpan maxAge)
        {
            if (!dataFolderSafe) return null;
            for (int attempt = 0; attempt < 3; attempt++)
            {
                try
                {
                    if (!File.Exists(cacheFile)) return null;
                    TimeSpan age = DateTime.UtcNow - File.GetLastWriteTimeUtc(cacheFile);
                    if (age < TimeSpan.Zero || age > maxAge) return null;
                    byte[] bytes = File.ReadAllBytes(cacheFile);
                    if (bytes.Length == 0 || bytes.Length > MaxCacheLength) return null;
                    return new UTF8Encoding(false, true).GetString(bytes);
                }
                catch (IOException) { Thread.Sleep(100); }
                catch (ArgumentException) { return null; }
            }
            return null;
        }

        /// <summary>
        /// DOMAIN\user of a session, or null when it cannot be read or the session has no user.
        /// </summary>
        static string GetSessionAccount(int sessionId)
        {
            string user = QuerySessionString(sessionId, WtsUserName);
            string domain = QuerySessionString(sessionId, WtsDomainName);
            if (string.IsNullOrEmpty(user)) return null;
            return (domain ?? "") + "\\" + user;
        }

        static string QuerySessionString(int sessionId, int infoClass)
        {
            IntPtr buffer = IntPtr.Zero;
            int bytes;
            if (!WTSQuerySessionInformationW(IntPtr.Zero, sessionId, infoClass, out buffer, out bytes)) return null;
            try { return Marshal.PtrToStringUni(buffer); }
            finally { WTSFreeMemory(buffer); }
        }

        /// <summary>
        /// Number of signed-in sessions of other users, active or disconnected (not the caller's session, not session 0, not
        /// another session of the caller's own account). The accounts are compared by DOMAIN\user as Windows reports it for the sessions, so no
        /// account lookup and no privilege beyond the service's normal rights is needed (works for local, domain and
        /// Entra ID accounts alike). Returns -1 when the sessions cannot be determined, so that the caller fails closed.
        /// </summary>
        static int CountOtherUserSessions(string callerSid, long callerSession)
        {
            if (callerSid == null || callerSession < 0 || callerSession > int.MaxValue) return -1;
            string callerAccount = GetSessionAccount((int)callerSession);
            if (callerAccount == null) return -1;
            IntPtr info = IntPtr.Zero;
            int count;
            if (!WTSEnumerateSessions(IntPtr.Zero, 0, 1, out info, out count)) return -1;
            try
            {
                List<int> states = new List<int>();
                List<string> accounts = new List<string>();
                int size = Marshal.SizeOf(typeof(WtsSessionInfo));
                for (int i = 0; i < count; i++)
                {
                    WtsSessionInfo session = (WtsSessionInfo)Marshal.PtrToStructure(new IntPtr(info.ToInt64() + (long)i * size), typeof(WtsSessionInfo));
                    if (session.SessionId == 0 || session.SessionId == callerSession) continue;
                    if (session.State != WtsActive && session.State != WtsDisconnected) continue;
                    states.Add(session.State);
                    accounts.Add(GetSessionAccount(session.SessionId));
                }
                return CountOtherAccounts(states.ToArray(), accounts.ToArray(), callerAccount);
            }
            catch { return -1; }
            finally { WTSFreeMemory(info); }
        }

        /// <summary>
        /// The counting rule of CountOtherUserSessions, without Windows calls (tested by Test-ServicePipe.ps1): the sessions other
        /// than the caller's and session 0, with their state and DOMAIN\user (null or empty = not readable or no user). An active session
        /// without a readable account fails closed (-1); a disconnected session without a user (the sign-in screen of a closed
        /// remote desktop connection) holds no user's work and is skipped. Other states (listener, idle) are not counted.
        /// </summary>
        static int CountOtherAccounts(int[] states, string[] accounts, string callerAccount)
        {
            if (states == null || accounts == null || states.Length != accounts.Length || string.IsNullOrEmpty(callerAccount)) return -1;
            int others = 0;
            for (int i = 0; i < states.Length; i++)
            {
                if (states[i] != WtsActive && states[i] != WtsDisconnected) continue;
                if (string.IsNullOrEmpty(accounts[i]))
                {
                    if (states[i] == WtsActive) return -1;
                    continue;
                }
                if (!string.Equals(accounts[i], callerAccount, StringComparison.OrdinalIgnoreCase)) others++;
            }
            return others;
        }

        // The two lists written at package build (tools\SelfXPackage.Common.ps1): code (same for every company) and configuration.
        const string CodeListName = "SelfX.Code.json";
        const string ConfigListName = "SelfX.Config.json";
        static readonly string[] FileListNames = { CodeListName, ConfigListName };
        static readonly string[] ConfigFileNames = { "Health_Config.xml", "Issues_List.xml", "Network_Test_Config.xml", "Ticket_Config.xml", "Tool_Config.xml" };
        static readonly Regex ConfigScriptPattern = new Regex(@"^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1\z", RegexOptions.CultureInvariant);
        static readonly Regex ConfigLanguagePattern = new Regex(@"^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z", RegexOptions.CultureInvariant);
        static readonly Regex ConfigTextPattern = new Regex(@"^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z", RegexOptions.CultureInvariant);
        const long MaxFileListBytes = 1048576;
        const int MaxFileProblems = 20;
        // Same rule as the generator (tools\SelfXPackage.Common.ps1): plain relative names with forward slashes.
        static readonly Regex ListedNamePattern = new Regex(@"^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z", RegexOptions.CultureInvariant);
        static readonly Regex Sha256Pattern = new Regex(@"^[0-9A-Fa-f]{64}\z", RegexOptions.CultureInvariant);
        // The generator lists every file of the installation (scripts, configuration, images, the audio libraries, both
        // programs), so no file of any type may exist in the install folder without an entry in the list (a stray .config,
        // .json, .cmd, .manifest or .dll.config next to a checked program would otherwise go unnoticed). Only the two lists
        // themselves are exempt. A replaced SelfXService.exe skips its own check: this detects accidents (broken update); the protection
        // against an attacker is the folder ACL and App Control.
        // Checked first, so that a long list of other problems cannot hide them: the configuration read by CheckInstalledFiles
        // (Service_FileCheck) and the action catalog.
        static readonly string[] PriorityFiles = { "Tool_Config.xml", "Issues_List.xml" };
        // Last entry of the problem list when the check stopped at MaxFileProblems (the list is then incomplete).
        const string TruncatedProblem = "check stopped: more problems may exist";

        /// <summary>
        /// Placement rule (same as Test-SelfXListPlacement in Install.ps1 and tools\SelfXPackage.Common.ps1): SelfX.Code.json may
        /// hold any file that is not a settings file or below Branding; SelfX.Config.json only settings files, files below Branding,
        /// own scripts in Scripts_to_run or HealthChecks, own language files and text overrides (Texts/&lt;culture&gt;.xml). Nothing
        /// below Texts may be in SelfX.Code.json. Both lists are written by the administrator of the package, but a file that does
        /// not belong in a list is refused, so no program or script of the project can be moved into the list that carries the
        /// company's own files.
        /// </summary>
        static bool IsAllowedInList(string name, string listName)
        {
            bool isConfigFile = name.StartsWith("Branding/", StringComparison.Ordinal) && name.Length > "Branding/".Length;
            bool isText = name.StartsWith("Texts/", StringComparison.Ordinal) && name.Length > "Texts/".Length;
            foreach (string known in ConfigFileNames)
            {
                if (string.Equals(known, name, StringComparison.Ordinal)) isConfigFile = true;
            }
            if (listName == CodeListName) return !(isConfigFile || isText);
            return isConfigFile || ConfigScriptPattern.IsMatch(name) || ConfigLanguagePattern.IsMatch(name) || ConfigTextPattern.IsMatch(name);
        }

        static bool HasDotSegment(string name)
        {
            foreach (string segment in name.Split('/'))
            {
                if (segment == "." || segment == "..") return true;
            }
            return false;
        }

        /// <summary>
        /// The configuration folder: the folder Config next to the code folder when the code folder is named App (installation),
        /// otherwise the code folder itself (flat layout of the repository and of tests). Same rule as Get-SelfXConfigRoot in
        /// SelfXPaths.ps1. Nothing that a user can set (environment, registry, request) takes part in it.
        /// </summary>
        static string GetConfigRoot(string codeRoot)
        {
            string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
            if (string.Equals(Path.GetFileName(code), "App", StringComparison.OrdinalIgnoreCase))
            {
                string parent = Path.GetDirectoryName(code);
                if (!string.IsNullOrEmpty(parent)) return Path.Combine(parent, "Config");
            }
            return code;
        }

        /// <summary>
        /// The only way the service builds the path of a settings file: one of the fixed names in the configuration folder.
        /// Any other name throws (no path from a request or a file can reach this method).
        /// </summary>
        string GetConfigFilePath(string name)
        {
            return GetConfigFilePath(configRoot, name);
        }

        static string GetConfigFilePath(string root, string name)
        {
            foreach (string known in ConfigFileNames)
            {
                if (string.Equals(known, name, StringComparison.Ordinal)) return Path.Combine(root, known);
            }
            throw new ArgumentException("Not a configuration file of SelfX.", "name");
        }

        /// <summary>
        /// Full path of a script named in the catalog or in Health_Config.xml, or null when it may not be started. folder is
        /// Scripts_to_run or HealthChecks, fileName a name checked by ScriptNamePattern. The script of the project (code folder)
        /// wins. An own script of the company (configuration folder, only in the layout App/Config) is used only when neither the
        /// script nor a folder below the configuration folder is a link and SelfX.Config.json lists "folder/fileName" with the
        /// SHA256 the file has now. This does not depend on Service_FileCheck, so an unlisted or changed own script never starts.
        /// Same rule as Resolve-SelfXScriptPath in SelfXPaths.ps1.
        /// </summary>
        static string ResolveScriptPath(string codeRoot, string configRoot, string folder, string fileName)
        {
            if (folder != "Scripts_to_run" && folder != "HealthChecks") return null;
            if (fileName == null || !ScriptNamePattern.IsMatch(fileName) || fileName.Contains("..") || fileName.IndexOfAny(new[] { '\\', '/', ':' }) >= 0) return null;
            string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
            string codeFolder = Path.Combine(code, folder);
            string codePath = Path.GetFullPath(Path.Combine(codeFolder, fileName));
            if (codePath.StartsWith(codeFolder + "\\", StringComparison.OrdinalIgnoreCase) && File.Exists(codePath)) return codePath;

            string config = Path.GetFullPath(configRoot).TrimEnd('\\');
            if (string.Equals(config, code, StringComparison.OrdinalIgnoreCase)) return null;
            string configFolder = Path.Combine(config, folder);
            string configPath = Path.GetFullPath(Path.Combine(configFolder, fileName));
            if (!configPath.StartsWith(configFolder + "\\", StringComparison.OrdinalIgnoreCase) || !File.Exists(configPath)) return null;
            try
            {
                if ((new DirectoryInfo(config).Attributes & FileAttributes.ReparsePoint) != 0 || IsLinkBelow(config, configPath)) return null;
                Dictionary<string, ListedFile> listed = new Dictionary<string, ListedFile>(StringComparer.OrdinalIgnoreCase);
                string problem;
                if (!ReadFileList(config, ConfigListName, listed, out problem)) return null;
                ListedFile entry;
                if (!listed.TryGetValue(folder + "/" + fileName, out entry)) return null;
                return string.Equals(HashFile(configPath), entry.Hash, StringComparison.OrdinalIgnoreCase) ? configPath : null;
            }
            catch (Exception)
            {
                // Fail closed: a list or a file that cannot be read starts nothing.
                return null;
            }
        }

        static string HashFile(string path)
        {
            using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (SHA256 sha = SHA256.Create())
            {
                return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "");
            }
        }

        /// <summary>One entry of a file list: the expected SHA256 and the folder the name is relative to.</summary>
        sealed class ListedFile
        {
            public string Hash;
            public string Root;
        }

        /// <summary>
        /// Reads one list (in root) into expected (name -> SHA256 and root, case-insensitive names). A name that is already in
        /// expected (listed twice or in both lists) or that is not allowed in this list is an invalid entry. Returns false and a
        /// problem text when the list is missing, a link, too large or invalid (fail closed).
        /// </summary>
        static bool ReadFileList(string root, string listName, Dictionary<string, ListedFile> expected, out string problem)
        {
            return ReadFileList(root, listName, expected, null, out problem);
        }

        /// <summary>
        /// As above. With pins (trust mode Signature) the list is read through its pinned handle: the bytes are the ones whose
        /// membership in the signed catalog was checked.
        /// </summary>
        static bool ReadFileList(string root, string listName, Dictionary<string, ListedFile> expected, PinnedFiles pins, out string problem)
        {
            problem = null;
            string listPath = Path.Combine(root, listName);
            FileInfo listInfo = new FileInfo(listPath);
            if (!listInfo.Exists) { problem = "file list: " + listName + " missing"; return false; }
            if ((listInfo.Attributes & FileAttributes.ReparsePoint) != 0) { problem = "file list: " + listName + " is a link"; return false; }
            if (listInfo.Length > MaxFileListBytes) { problem = "file list: " + listName + " too large"; return false; }
            byte[] content = pins == null ? File.ReadAllBytes(listPath) : pins.Open(listPath).ReadAll(MaxFileListBytes);
            if (content == null) { problem = "file list: " + listName + " too large"; return false; }
            int count = 0;
            using (JsonDocument document = JsonDocument.Parse(content, new JsonDocumentOptions { MaxDepth = 4 }))
            {
                JsonElement top = document.RootElement;
                JsonElement version, files;
                if (top.ValueKind != JsonValueKind.Object || !top.TryGetProperty("ManifestVersion", out version) ||
                    version.ValueKind != JsonValueKind.Number || version.GetInt32() != 1 ||
                    !top.TryGetProperty("Files", out files) || files.ValueKind != JsonValueKind.Object)
                {
                    problem = "file list: " + listName + " unsupported format";
                    return false;
                }
                foreach (JsonProperty entry in files.EnumerateObject())
                {
                    string hash = entry.Value.ValueKind == JsonValueKind.String ? entry.Value.GetString() : null;
                    if (!ListedNamePattern.IsMatch(entry.Name) || HasDotSegment(entry.Name) ||
                        hash == null || !Sha256Pattern.IsMatch(hash) || expected.ContainsKey(entry.Name) || !IsAllowedInList(entry.Name, listName))
                    {
                        problem = "file list: " + listName + " invalid entry";
                        return false;
                    }
                    expected[entry.Name] = new ListedFile { Hash = hash, Root = root };
                    count++;
                }
            }
            if (count == 0) { problem = "file list: " + listName + " empty"; return false; }
            return true;
        }

        /// <summary>
        /// Flat layout (code and configuration in one folder: repository, tests): see VerifyInstalledLayout.
        /// </summary>
        static bool VerifyInstalledFiles(string root, out List<string> problems)
        {
            return VerifyInstalledLayout(root, root, out problems);
        }

        /// <summary>
        /// Compare the installed files with SelfX.Code.json (in the code folder, names relative to it) and SelfX.Config.json (in the
        /// configuration folder, names relative to it), written at package build and copied by Install.ps1. Every listed file must
        /// exist with the listed SHA256, in exactly one of the two lists; no file in either folder may be missing from its list; no
        /// link (junction, symbolic link) may be in the way. In the layout App/Config the install folder above them may hold only the
        /// two folders (an empty folder left over from an older layout that is still in use is allowed; a file anywhere else is not
        /// listed). Returns false and the problems (at most 20, "kind: name", plus the entry TruncatedProblem when the check stopped
        /// there; Tool_Config.xml and Issues_List.xml are checked first) when anything differs, when a list is missing, too large or
        /// invalid (fail closed).
        /// </summary>
        static bool VerifyInstalledLayout(string codeRoot, string configRoot, out List<string> problems)
        {
            return VerifyLayout(codeRoot, configRoot, null, out problems);
        }

        /// <summary>
        /// As above. With pins (trust mode Signature) every list and every listed file is opened once through pins, hashed from
        /// that handle and stays open (nobody can change or replace it) until pins is disposed; the signed catalogs
        /// SelfX.Code.cat (code folder) and SelfX.Config.cat (configuration folder) are then allowed next to the lists. Without
        /// pins (trust mode Hash) a catalog is a file that is not listed.
        /// </summary>
        static bool VerifyLayout(string codeRoot, string configRoot, PinnedFiles pins, out List<string> problems)
        {
            problems = new List<string>();
            bool truncated = false;
            try
            {
                string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
                string config = Path.GetFullPath(configRoot).TrimEnd('\\');
                bool split = !string.Equals(code, config, StringComparison.OrdinalIgnoreCase);
                if (split)
                {
                    // Both folders must be real folders of the installation, not links to somewhere else.
                    if (!Directory.Exists(config)) { problems.Add("missing: Config"); return false; }
                    if ((new DirectoryInfo(code).Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("link: App"); return false; }
                    if ((new DirectoryInfo(config).Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("link: Config"); return false; }
                }
                Dictionary<string, ListedFile> expected = new Dictionary<string, ListedFile>(StringComparer.OrdinalIgnoreCase);
                string listProblem;
                if (!ReadFileList(code, CodeListName, expected, pins, out listProblem)) { problems.Add(listProblem); return false; }
                if (!ReadFileList(config, ConfigListName, expected, pins, out listProblem)) { problems.Add(listProblem); return false; }

                // Configuration and catalog first, then the rest.
                List<KeyValuePair<string, ListedFile>> ordered = new List<KeyValuePair<string, ListedFile>>();
                foreach (KeyValuePair<string, ListedFile> entry in expected)
                {
                    if (IsPriorityFile(entry.Key)) ordered.Add(entry);
                }
                foreach (KeyValuePair<string, ListedFile> entry in expected)
                {
                    if (!IsPriorityFile(entry.Key)) ordered.Add(entry);
                }
                foreach (KeyValuePair<string, ListedFile> entry in ordered)
                {
                    string root = entry.Value.Root;
                    string full = Path.GetFullPath(Path.Combine(root, entry.Key.Replace('/', '\\')));
                    if (!full.StartsWith(root + "\\", StringComparison.OrdinalIgnoreCase)) { AddProblem(problems, "path: " + entry.Key, ref truncated); continue; }
                    if (!File.Exists(full)) { AddProblem(problems, "missing: " + entry.Key, ref truncated); continue; }
                    if (IsLinkBelow(root, full)) { AddProblem(problems, "link: " + entry.Key, ref truncated); continue; }
                    string actual;
                    try { actual = pins == null ? HashFile(full) : pins.Open(full).Hash; }
                    catch (IOException) { AddProblem(problems, "not readable: " + entry.Key, ref truncated); continue; }
                    if (!string.Equals(actual, entry.Value.Hash, StringComparison.OrdinalIgnoreCase)) AddProblem(problems, "changed: " + entry.Key, ref truncated);
                }
                bool signed = pins != null;
                if (split)
                {
                    FindUnlistedFiles(new DirectoryInfo(code), code, "", expected, signed ? new[] { CodeListName, CodeCatalogName } : new[] { CodeListName }, problems, ref truncated);
                    FindUnlistedFiles(new DirectoryInfo(config), config, "Config/", expected, signed ? new[] { ConfigListName, ConfigCatalogName } : new[] { ConfigListName }, problems, ref truncated);
                    FindForeignEntries(code, config, problems, ref truncated);
                }
                else
                {
                    FindUnlistedFiles(new DirectoryInfo(code), code, "", expected, signed ? new[] { CodeListName, ConfigListName, CodeCatalogName, ConfigCatalogName } : FileListNames, problems, ref truncated);
                }
                if (truncated) problems.Add(TruncatedProblem);
                return problems.Count == 0;
            }
            catch (JsonException)
            {
                problems.Add("file list: invalid JSON");
                return false;
            }
            catch (Exception ex)
            {
                // Fail closed: when a list or the files cannot be read, nothing is started.
                problems.Add("check failed: " + ex.GetType().Name);
                return false;
            }
        }

        /// <summary>
        /// Layout App/Config: the install folder above the two folders may hold nothing else. A file there or in another folder is
        /// "not listed", a link is "link"; an empty folder (left over from an older layout while a process still uses it as working
        /// folder) is allowed.
        /// </summary>
        static void FindForeignEntries(string code, string config, List<string> problems, ref bool truncated)
        {
            string parent = Path.GetDirectoryName(code);
            if (string.IsNullOrEmpty(parent) || !string.Equals(Path.GetDirectoryName(config), parent, StringComparison.OrdinalIgnoreCase)) { AddProblem(problems, "path: Config", ref truncated); return; }
            foreach (FileSystemInfo entry in new DirectoryInfo(parent).EnumerateFileSystemInfos())
            {
                string full = entry.FullName.TrimEnd('\\');
                if (string.Equals(full, code, StringComparison.OrdinalIgnoreCase) || string.Equals(full, config, StringComparison.OrdinalIgnoreCase)) continue;
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: ../" + entry.Name, ref truncated); continue; }
                DirectoryInfo folder = entry as DirectoryInfo;
                if (folder == null) { AddProblem(problems, "not listed: ../" + entry.Name, ref truncated); continue; }
                FindAnyFile(folder, parent, problems, ref truncated);
            }
        }

        static void FindAnyFile(DirectoryInfo folder, string parent, List<string> problems, ref bool truncated)
        {
            foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
            {
                string relative = "../" + entry.FullName.Substring(parent.Length + 1).Replace('\\', '/');
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: " + relative, ref truncated); continue; }
                DirectoryInfo sub = entry as DirectoryInfo;
                if (sub != null) { FindAnyFile(sub, parent, problems, ref truncated); continue; }
                AddProblem(problems, "not listed: " + relative, ref truncated);
            }
        }

        /// <summary>True when the file or one of its folders below the root is a link (junction, symbolic link).</summary>
        static bool IsLinkBelow(string root, string full)
        {
            FileSystemInfo item = new FileInfo(full);
            while (item != null && item.FullName.Length > root.Length)
            {
                if ((item.Attributes & FileAttributes.ReparsePoint) != 0) return true;
                item = item is FileInfo ? ((FileInfo)item).Directory : ((DirectoryInfo)item).Parent;
            }
            return false;
        }

        /// <summary>True for the files that are checked first (name relative to the root, case-insensitive).</summary>
        static bool IsPriorityFile(string relative)
        {
            foreach (string name in PriorityFiles)
            {
                if (string.Equals(relative, name, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>Adds a problem up to MaxFileProblems; a further problem only sets truncated (the check continues, so the flag means that more problems really exist).</summary>
        static void AddProblem(List<string> problems, string problem, ref bool truncated)
        {
            if (problems.Count >= MaxFileProblems) truncated = true;
            else problems.Add(problem);
        }

        /// <summary>
        /// Every file below root must be listed with root as its folder (a file of the code folder is not covered by an entry of the
        /// configuration list and the other way round). shownPrefix is put in front of the name in a problem ("Config/" for the
        /// configuration folder). The names in exempt (the list files of this folder) are skipped at the top of root.
        /// </summary>
        static void FindUnlistedFiles(DirectoryInfo folder, string root, string shownPrefix, Dictionary<string, ListedFile> listed, string[] exempt, List<string> problems, ref bool truncated)
        {
            foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
            {
                string relative = entry.FullName.Substring(root.Length + 1).Replace('\\', '/');
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: " + shownPrefix + relative, ref truncated); continue; }
                DirectoryInfo sub = entry as DirectoryInfo;
                if (sub != null) { FindUnlistedFiles(sub, root, shownPrefix, listed, exempt, problems, ref truncated); continue; }
                // Any file type: the lists are the complete content of the install folder (see the comment at PriorityFiles).
                bool isList = false;
                foreach (string listName in exempt)
                {
                    if (string.Equals(relative, listName, StringComparison.OrdinalIgnoreCase)) isList = true;
                }
                if (isList) continue;
                ListedFile file;
                if (!listed.TryGetValue(relative, out file) || !string.Equals(file.Root, root, StringComparison.OrdinalIgnoreCase)) AddProblem(problems, "not listed: " + shownPrefix + relative, ref truncated);
            }
        }

        /// <summary>
        /// Called before every start of a script. Reads the trust anchor and checks the installation in its mode. Returns false
        /// when nothing may be started. Mode Hash: the file check (CheckInstalledFiles(scriptName)), pinned stays null. Mode
        /// Signature: the signature check (VerifySignedLayout); on success pinned holds the open handles of all checked files and
        /// the caller disposes it after the script has ended, so the files that were checked are the files that run. A failed
        /// signature check never starts anything, also with Service_FileCheck=Audit; the setting only applies to differences
        /// between the files and the two lists, as in the mode Hash. A missing, invalid or unprotected anchor starts nothing.
        /// </summary>
        bool CheckInstalledFiles(string scriptName, string scriptPath, out PinnedFiles pinned)
        {
            pinned = null;
            string anchorProblem;
            TrustAnchor anchor = ReadTrustAnchor(RegistryHive.LocalMachine, TrustKeyPath, TrustAnchorWriterSids, out anchorProblem);
            if (anchor == null)
            {
                Log(ReasonTag(ReasonTrustAnchor) + "The trust anchor HKLM\\" + TrustKeyPath + " cannot be used (" + anchorProblem + "); '" + scriptName + "' was not started.");
                // Fixed text: the reason (it can name the SID of an account) is written to the SelfX log only.
                SecurityEvent(EventTrustAnchor, EventLogEntryType.Error, "The trust anchor HKLM\\" + TrustKeyPath + " is missing, invalid or can be changed by normal users; SelfX actions as SYSTEM are not started. Install SelfX again. See the SelfX log.");
                return false;
            }
            if (!anchor.Signature) return CheckInstalledFiles(scriptName);

            PinnedFiles pins = new PinnedFiles();
            bool keep = false;
            try
            {
                List<string> fileProblems, signatureProblems;
                VerifySignedLayout(installRoot, configRoot, anchor.Signers, signatureCache, pins, out fileProblems, out signatureProblems);
                // The script that is started must itself be one of the files whose signature was accepted.
                if (signatureProblems.Count == 0 && !pins.IsSignatureChecked(scriptPath)) signatureProblems.Add("signature: " + scriptName + " (not checked)");
                if (signatureProblems.Count > 0)
                {
                    string shown = string.Join("; ", signatureProblems.GetRange(0, Math.Min(5, signatureProblems.Count)));
                    Log(ReasonTag(ReasonSignature) + "Trust mode Signature: the signature check failed (" + shown + (signatureProblems.Count > 5 ? "; and " + (signatureProblems.Count - 5) + " more" : "") + "). '" + scriptName + "' was not started.");
                    SecurityEvent(EventSignature, EventLogEntryType.Error, "Trust mode Signature: an installed SelfX file has no valid signature of an allowed signer, or a signed catalog is missing or does not match; SelfX actions as SYSTEM are not started. See the SelfX log.");
                    return false;
                }
                if (fileProblems.Count > 0 && !ReportFileProblems(scriptName, fileProblems)) return false;
                pinned = pins;
                keep = true;
                return true;
            }
            finally
            {
                if (!keep) pins.Dispose();
            }
        }

        /// <summary>
        /// Trust mode Hash. Returns true when the installed files match SelfX.Code.json and SelfX.Config.json. Otherwise
        /// nothing is started (Enforce, default); with Service_FileCheck=Audit in Tool_Config.xml the problem is only logged.
        /// The setting counts only when the file list is intact, Tool_Config.xml itself is not among the problems and the check
        /// was not cut off at the problem limit (Tool_Config.xml is checked first, but a cut-off list cannot prove it).
        /// Event 4005 notes a cut-off check.
        /// </summary>
        bool CheckInstalledFiles(string scriptName)
        {
            List<string> problems;
            if (VerifyInstalledLayout(installRoot, configRoot, out problems)) return true;
            return ReportFileProblems(scriptName, problems);
        }

        /// <summary>Logs the differences between the files and the lists (event 4005). Returns true when the script is started anyway (Audit).</summary>
        bool ReportFileProblems(string scriptName, List<string> problems)
        {
            bool audit = false;
            bool truncated = problems.Contains(TruncatedProblem);
            bool settingTrusted = !truncated && !problems.Exists(delegate(string p) { return p.StartsWith("file list:", StringComparison.Ordinal) || p.StartsWith("check failed:", StringComparison.Ordinal) || p.IndexOf("Tool_Config.xml", StringComparison.OrdinalIgnoreCase) >= 0; });
            if (settingTrusted) audit = string.Equals(ReadToolConfigValue("Service_FileCheck"), "Audit", StringComparison.OrdinalIgnoreCase);
            string shown = string.Join("; ", problems.GetRange(0, Math.Min(5, problems.Count)));
            string cutOff = truncated ? " The check stopped after " + MaxFileProblems + " problems; the list is incomplete." : "";
            Log((audit ? "" : ReasonTag(ReasonFilesDiffer)) + "Installed files do not match " + CodeListName + " and " + ConfigListName + " (" + shown + ")." + cutOff + " '" + scriptName + (audit ? "' is started anyway (Service_FileCheck=Audit)." : "' was not started."));
            SecurityEvent(EventFilesChanged, audit ? EventLogEntryType.Warning : EventLogEntryType.Error,
                (audit ? "Installed SelfX files do not match SelfX.Code.json and SelfX.Config.json (Audit: actions as SYSTEM are still started). See the SelfX log."
                       : "Installed SelfX files do not match SelfX.Code.json and SelfX.Config.json; SelfX actions as SYSTEM are not started. See the SelfX log.") + cutOff);
            return audit;
        }

        // --- R1: debug mode (docs\Configuration.md, section "Debug mode"). Only an administrator switches it on, by writing the value
        // DebugUntilUtc in HKLM\SOFTWARE\SelfX\Diagnostics (for example with an Intune script). No pipe request, no file of the package
        // and no environment variable reaches it. The service reads the key only when it is protected like the trust anchor (owner
        // and every identity that may change it: SYSTEM or Administrators, IsKeyProtected); otherwise debug mode is off and event 4018
        // is written once. The value is a text in the fixed form yyyy-MM-ddTHH:mm:ssZ (UTC). It counts at most MaxDebugDuration after
        // the last change of the key (time of the registry, survives a restart of the service) and never longer than MaxDebugDuration
        // from now; a later time is cut. When the time is over, debug mode ends by itself (checked every DebugCheckInterval).
        // While it is on: SELFX_DEBUG=1 for every started script except the background check (Write-SelfXLog then writes the level
        // Debug), a run file per action in Logs\Runs, one trace line per pipe request and a larger SelfXService.log with more
        // generations (D4). It never changes what is allowed: no limit, no check and no answer of the pipe depends on it.
        const string DiagnosticsKeyPath = @"SOFTWARE\SelfX\Diagnostics";
        const string DebugUntilValueName = "DebugUntilUtc";
        const string DebugUntilFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'";
        static readonly TimeSpan MaxDebugDuration = TimeSpan.FromHours(72);
        // F3: how far the last change of the key may lie after the clock of the service (clock differences); more is invalid.
        static readonly TimeSpan MaxDebugChangeAhead = TimeSpan.FromMinutes(5);
        static readonly TimeSpan DebugCheckInterval = TimeSpan.FromSeconds(15);
        // The variable for the scripts: a fixed value, set after every inherited SELFX_* variable is removed (RemoveServiceVariables).
        const string DebugVariable = "SELFX_DEBUG";
        const string DebugVariableValue = "1";
        // Events of the log SelfX: debug mode on (fields: message, end time UTC, cut True/False), off (fields: message, reason) and the
        // diagnostics key is not protected (one field). 4016 and 4017 count as operational events, 4018 as a security event. 4015 is taken:
        // SelfX_Search_ResetIndex.ps1 writes it itself.
        const int EventDebugOn = 4016;
        const int EventDebugOff = 4017;
        const int EventDiagnosticsUnsafe = 4018;
        // D4: SelfXService.log in debug mode. Normal mode keeps MaxLogBytes (5 MB) and one .old file. A run in the log takes about
        // 1.5 KB (start and end line, about ten output lines); the trace adds at most MaxTraceLogsPerWindow lines of about 130 bytes per
        // minute, that is 2.6 KB per minute, 3.7 MB per day and 11.2 MB in the longest debug time of 72 hours. With 16 MB per file and
        // three older files (SelfXService.log.old, .2.old, .3.old) the log holds 64 MB: the whole debug time with the trace at its
        // limit and about 10,000 runs (650 runs per MB) besides, and the 5 MB from before debug mode are not rotated out by the trace.
        const long MaxDebugLogBytes = 16 * 1024 * 1024;
        const int DebugLogOldFiles = 3;
        // Run files (Logs\Runs\<yyyyMMddTHHmmssZ>-<run id>-<script>.log): one per action (RUN, APPRETRY) in debug mode. Every file is at
        // most MaxRunFileBytes; at most MaxRunFiles files and MaxRunFileDays days are kept (checked before every new file and in the
        // daily housekeeping, link-safe through SafeTree.CleanRunFiles). Worst case on the disk: 200 MB.
        const string RunFolderName = "Runs";
        const int MaxRunFileBytes = 1024 * 1024;
        const int MaxRunFiles = 200;
        const int MaxRunFileDays = 14;
        // One output line in a run file is cut at this length (the service log cuts at MaxOutputLineLength).
        const int MaxRunFileLineLength = 4000;
        // Pipe trace in debug mode: at most MaxTraceLogsPerWindow lines per minute in SelfXService.log; the rest is counted and named
        // in one summary line (like the rejected requests of B60). A trace line holds the kind of request (a fixed word), its
        // length, the kind of answer (a fixed word), the reason code of a refusal and the time; never the text of a request.
        const int MaxTraceLogsPerWindow = 20;
        static readonly TimeSpan TraceLogWindow = TimeSpan.FromMinutes(1);
        static readonly string[] TraceRequestKinds = { "PING", "STATUS", "HEALTH", "RUN", "APPRETRY" };
        static readonly string[] TraceAnswerKinds = { "PONG", "STATUS", "HEALTH", "UNAVAILABLE", "DONE", "TIMEOUT", "BUSY", "ERROR" };
        DateTime traceWindowStart = DateTime.MinValue;
        int traceInWindow;
        int traceSuppressed;
        // The reason code of the last refusal on this thread (Refuse); read by the trace of HandleConnection.
        [ThreadStatic] static string lastRefusalCode;

        readonly object debugLock = new object();
        // R1-A2: serializes RefreshDebugMode (reading the key, comparing and reporting). Never taken under logLock or eventLock.
        readonly object debugRefreshLock = new object();
        volatile bool debugActive;
        DateTime debugUntilUtc = DateTime.MinValue;
        DateTime lastDebugCheck = DateTime.MinValue;
        // The last problem of the key that was logged (null = none), so a lasting problem is logged and reported once.
        string debugProblemLogged;
        // R4: the last problem of DebugUntilUtc of the policy that was logged (null = none).
        string debugPolicyProblemLogged;
        bool debugUnsafeReported;
        // Tests only (Test-ServicePipe.ps1 sets them through reflection on a test instance): a key below HKCU with the current user
        // as a further writer, and a clock. No request, file or environment variable reaches these fields; in the service they are null.
        string diagnosticsKeyForTest;
        string[] diagnosticsWritersForTest;
        DateTime? debugClockForTest;
        // Tests only (R1-R): a pause between the reading of the key and its evaluation in RefreshDebugModeOnce, so a test can let a
        // second reading start while the first one waits (proof that one reading at a time is evaluated). Null in the service.
        ManualResetEventSlim debugReadReachedForTest;
        ManualResetEventSlim debugReadResumeForTest;

        /// <summary>The result of one reading of the diagnostics key (ReadDebugSetting).</summary>
        sealed class DebugSetting
        {
            public bool Active;
            public DateTime UntilUtc;
            // The end time was cut to MaxDebugDuration.
            public bool Capped;
            // The key is not protected (event 4018).
            public bool Unsafe;
            // Why debug mode is off although a value is there (unsafe key, wrong type or form, time over); null when there is no value.
            public string Problem;
        }

        [DllImport("advapi32.dll", CharSet = CharSet.Unicode)]
        static extern int RegQueryInfoKeyW(Microsoft.Win32.SafeHandles.SafeRegistryHandle key, IntPtr className, IntPtr classLength, IntPtr reserved,
            IntPtr subKeys, IntPtr maxSubKeyLength, IntPtr maxClassLength, IntPtr values, IntPtr maxValueNameLength, IntPtr maxValueLength,
            IntPtr securityDescriptorLength, out long lastWriteTime);

        /// <summary>
        /// Reads the diagnostics key (64-bit view). Off without a problem: no key, no value. Off with a problem: the key is not
        /// protected (Unsafe), the value is not a text (REG_SZ), not in the form yyyy-MM-ddTHH:mm:ssZ, the time of the last change cannot
        /// be read or lies more than MaxDebugChangeAhead in the future, or the time is over. On: UntilUtc = the earliest of the value, last change + MaxDebugDuration and now +
        /// MaxDebugDuration (Capped when the value was cut). Anything that cannot be read is off (fail closed). hive, subKey and
        /// writerSids are parameters for the tests only; the service passes HKLM, DiagnosticsKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static DebugSetting ReadDebugSetting(RegistryHive hive, string subKey, string[] writerSids, DateTime nowUtc)
        {
            DebugSetting setting = new DebugSetting();
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) return setting;
                    string problem;
                    if (!IsKeyProtected(key, writerSids, out problem)) { setting.Unsafe = true; setting.Problem = problem; return setting; }
                    object raw = key.GetValue(DebugUntilValueName, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
                    if (raw == null) return setting;
                    if (key.GetValueKind(DebugUntilValueName) != RegistryValueKind.String || !(raw is string))
                    {
                        setting.Problem = DebugUntilValueName + " is not a text (REG_SZ)";
                        return setting;
                    }
                    DateTime until;
                    if (!DateTime.TryParseExact((string)raw, DebugUntilFormat, CultureInfo.InvariantCulture,
                        DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out until))
                    {
                        setting.Problem = DebugUntilValueName + " is not a time in the form yyyy-MM-ddTHH:mm:ssZ";
                        return setting;
                    }
                    long fileTime;
                    if (RegQueryInfoKeyW(key.Handle, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero,
                        IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, out fileTime) != 0 || fileTime <= 0)
                    {
                        setting.Problem = "the time of the last change of the key cannot be read";
                        return setting;
                    }
                    DateTime changed = DateTime.FromFileTimeUtc(fileTime);
                    // F3: a last change in the future (the clock was turned back after the value was set) would let the cut slide with
                    // "now + 72 hours" at every reading. Beyond MaxDebugChangeAhead it is invalid (off); a small difference still counts.
                    if (changed > nowUtc + MaxDebugChangeAhead)
                    {
                        setting.Problem = "the time of the last change of the key is in the future";
                        return setting;
                    }
                    // The end comes from the last change only, so it does not move with the clock (one 4016, not one per reading
                    // while the last change lies up to MaxDebugChangeAhead ahead); at most 72 hours plus that tolerance from now.
                    DateTime limit = changed + MaxDebugDuration;
                    DateTime effective = until <= limit ? until : limit;
                    setting.Capped = until > limit;
                    if (effective <= nowUtc)
                    {
                        setting.Problem = "the time is over";
                        return setting;
                    }
                    setting.Active = true;
                    setting.UntilUtc = effective;
                    return setting;
                }
            }
            catch (Exception ex)
            {
                setting.Active = false;
                setting.Problem = "the key cannot be read (" + ex.GetType().Name + ")";
                return setting;
            }
        }

        /// <summary>True while debug mode is on. Reads the key again when the last reading is DebugCheckInterval old.</summary>
        bool IsDebugActive()
        {
            DateTime now = debugClockForTest ?? DateTime.UtcNow;
            bool due;
            lock (debugLock) { due = now - lastDebugCheck >= DebugCheckInterval || now < lastDebugCheck; }
            if (due) RefreshDebugMode();
            return debugActive;
        }

        /// <summary>
        /// Reads the diagnostics key and reports every change: on (log line and 4016), a new end time (log line and 4016), off (log
        /// line and 4017 with the reason), a key that is not protected (log line and 4018, once until it is protected again) and another
        /// problem of the value (log line, once). Called when the service starts (StartListening), by IsDebugActive (a request, a start
        /// of a script) and by the timer of B50 every 15 s (so the end comes without a request). R1-A2: one reading at a time
        /// (debugRefreshLock), reading, evaluating and reporting together, so the timer and a request can neither report a change twice
        /// nor report an older reading after a newer one.
        /// Lock order: debugRefreshLock, then debugLock only for the comparison. Log lines (logLock) and events (eventLock) are written
        /// after debugLock is released, still under debugRefreshLock. No code takes debugRefreshLock while it holds logLock, eventLock
        /// or debugLock (WriteLogEntry reads only the field debugActive), so the order cannot turn around.
        /// </summary>
        void RefreshDebugMode()
        {
            lock (debugRefreshLock)
            {
                RefreshDebugModeOnce();
            }
        }

        /// <summary>The body of RefreshDebugMode; called only under debugRefreshLock.</summary>
        void RefreshDebugModeOnce()
        {
            DateTime now = debugClockForTest ?? DateTime.UtcNow;
            DebugSetting setting = diagnosticsKeyForTest == null
                ? ReadDebugSetting(RegistryHive.LocalMachine, DiagnosticsKeyPath, TrustAnchorWriterSids, now)
                : ReadDebugSetting(RegistryHive.CurrentUser, diagnosticsKeyForTest, diagnosticsWritersForTest ?? TrustAnchorWriterSids, now);
            // R4: DebugUntilUtc of the policy is a second source with the same limit (72 hours, counted from the first time the service saw the
            // value). Debug mode is on while one of the two is on, until the later end. The policy is read and reported here too: this
            // runs at the start, on requests and every 15 s (timer of B50), so an unprotected policy key is reported without a request.
            PolicySnapshot policy = ReadCurrentPolicy();
            ReportPolicy(policy);
            DebugSetting policySetting = ReadPolicyDebugSetting(policy, now);
            bool fromPolicy = policySetting.Active && (!setting.Active || policySetting.UntilUtc > setting.UntilUtc);
            DebugSetting effective = fromPolicy ? policySetting : setting;
            ManualResetEventSlim reached = debugReadReachedForTest;
            if (reached != null)
            {
                reached.Set();
                ManualResetEventSlim resume = debugReadResumeForTest;
                if (resume != null) resume.Wait(30000);
            }
            List<string> lines = new List<string>();
            bool reportOn = false, reportOff = false, reportUnsafe = false;
            string offReason = null;
            lock (debugLock)
            {
                lastDebugCheck = now;
                if (setting.Unsafe && !debugUnsafeReported)
                {
                    debugUnsafeReported = true;
                    reportUnsafe = true;
                }
                else if (!setting.Unsafe && debugUnsafeReported)
                {
                    debugUnsafeReported = false;
                    lines.Add("The diagnostics key HKLM\\" + DiagnosticsKeyPath + " is protected again.");
                }
                // A problem of the value (not the end of the time, that is the line "off") is logged once.
                string problem = setting.Unsafe || setting.Problem == "the time is over" ? null : setting.Problem;
                if (problem != debugProblemLogged)
                {
                    debugProblemLogged = problem;
                    if (problem != null) lines.Add("Debug mode: " + DebugUntilValueName + " in HKLM\\" + DiagnosticsKeyPath + " is not used (" + problem + ").");
                }
                // R4: the same for DebugUntilUtc of the policy.
                string policyProblem = policySetting.Problem == "the time is over" ? null : policySetting.Problem;
                if (policyProblem != debugPolicyProblemLogged)
                {
                    debugPolicyProblemLogged = policyProblem;
                    if (policyProblem != null) lines.Add("Debug mode: " + DebugUntilValueName + " in HKLM\\" + PolicyKeyPath + " is not used (" + policyProblem + ").");
                }
                if (effective.Active && (!debugActive || effective.UntilUtc != debugUntilUtc))
                {
                    lines.Add("Debug mode is on until " + effective.UntilUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture) + (fromPolicy ? " (policy)" : "") +
                        (effective.Capped ? (fromPolicy ? " (the value was cut to " + (int)MaxDebugDuration.TotalHours + " hours after the service first saw it)" : " (the value was cut to " + (int)MaxDebugDuration.TotalHours + " hours after the last change of the key)") : "") + ".");
                    debugUntilUtc = effective.UntilUtc;
                    debugActive = true;
                    reportOn = true;
                }
                else if (!effective.Active && debugActive)
                {
                    offReason = setting.Unsafe ? "Unsafe" : setting.Problem == "the time is over" || policySetting.Problem == "the time is over" ? "Expired" : setting.Problem != null || policySetting.Problem != null ? "Invalid" : "Removed";
                    lines.Add("Debug mode is off (" + offReason + ").");
                    debugActive = false;
                    debugUntilUtc = DateTime.MinValue;
                    reportOff = true;
                }
            }
            if (reportUnsafe)
            {
                Log("The diagnostics key HKLM\\" + DiagnosticsKeyPath + " is not used (" + setting.Problem + "); debug mode stays off.");
                SecurityEvent(EventDiagnosticsUnsafe, EventLogEntryType.Warning, "The SelfX diagnostics key HKLM\\" + DiagnosticsKeyPath + " can be changed by an account other than SYSTEM or Administrators; debug mode stays off. See the SelfX log.");
            }
            foreach (string line in lines) Log(line);
            if (reportOn)
            {
                WriteEventRecord(EventDebugOn, EventLogEntryType.Information, new string[] {
                    fromPolicy ? "SelfX debug mode is on (policy): more details are logged in the protected log folder." : "SelfX debug mode is on: more details are logged in the protected log folder.",
                    effective.UntilUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture),
                    effective.Capped ? "True" : "False" });
            }
            if (reportOff)
            {
                WriteEventRecord(EventDebugOff, EventLogEntryType.Information, new string[] { "SelfX debug mode is off.", offReason });
            }
        }

        // --- R4: policies of SelfX (docs\Policies.md). A group policy or Intune writes HKLM\SOFTWARE\Policies\SelfX; the service only reads it. ---
        // The key counts only when it is protected like the trust anchor (IsKeyProtected: the owner and every identity that may change it are
        // SYSTEM or Administrators), and so does its sub key BlockedActions; otherwise no policy applies at all and event 4019 is written once.
        // The service reads only the values below; the window and the status icon read the others (Sources\SelfXPolicy.ps1 holds the one
        // list of all values; Test-Policy.ps1 compares the names and the checks). A policy never adds a script, a path or a catalogue entry:
        // it blocks actions (BlockedActions: RUN and APPRETRY refused for every caller, R35), sets the log retention, the SID in the events,
        // the inventory, the debug mode (same 72-hour limit) and TerminalServer_Health only to Off. A value that is not valid is not used
        // (the file applies) and is logged once without its content.
        const string PolicyKeyPath = @"SOFTWARE\Policies\SelfX";
        const string PolicyBlockedKeyName = "BlockedActions";
        const int MaxPolicyBlockedActions = 200;
        // The text values the service reads are short by their form: TerminalServer_Health (Off) and DebugUntilUtc (20 characters). A longer
        // value is not one of them, so it is refused before any parsing.
        const int MaxPolicyServiceTextLength = 100;
        // The record of the first time of DebugUntilUtc is "value\ntime" (two times of 20 characters); a larger file is not a record.
        const int MaxPolicyDebugRecordBytes = 200;
        // Event of the log SelfX: the policy key or BlockedActions is not protected (one field; a security event like 4018).
        const int EventPolicyUnsafe = 4019;
        static readonly Regex PolicyActionIdPattern = new Regex(@"^[A-Za-z0-9_-]{1,64}\z", RegexOptions.CultureInvariant);
        // The values that the service reads (Service = $true in Sources\SelfXPolicy.ps1; Test-Policy.ps1 compares both lists).
        internal static readonly string[] PolicyServiceValueNames = { "Log_Retention_Days", "EventLog_CallerSid", "TerminalServer_Health", "Health_Inventory", "DebugUntilUtc" };
        // The first time the service saw DebugUntilUtc of the policy (Cache, SYSTEM and administrators only, text "<value>\n<time>"). A group
        // policy or Intune writes the key again and again, so the last change of the key cannot bound the debug mode as it does for the
        // diagnostics key. Without this record the debug mode of the policy stays off (fail closed).
        const string PolicyDebugStateFileName = "Policy.debug.txt";
        // Tests only (Test-ServicePipe.ps1 sets them through reflection on a test instance): a key below HKCU with the current user as a
        // further writer, and the record of the first time. No request, file or environment variable reaches these fields; null in the service.
        string policyKeyForTest;
        string[] policyWritersForTest;
        string policyDebugStateFileForTest;
        readonly object policyReportLock = new object();
        bool policyUnsafeReported;
        // R4-R7: 4019 was written for the current unprotected state (false again when the event log or its rate limit left it out).
        bool policyUnsafeEventWritten;
        string policyProblemsLogged;
        // R4-R6: the Ids of BlockedActions that no entry of the installed catalog carries, as last logged (null = none).
        string policyUnknownIdsLogged;
        // At most this many unknown Ids are named in one log line ("and <n> more").
        const int MaxPolicyUnknownIdsLogged = 10;
        // R4-R2: the report runs every 15 s; the catalog is read again only when the list or the file changed. The last result belongs to
        // the key (joined list, time of the last write and length of the file); IsBlockedByPolicy never uses it.
        readonly object policyCatalogLock = new object();
        string policyCatalogKey;
        string policyCatalogUnknown;
        // Number of catalog reads of the report (Test-ServicePipe.ps1 only; never read by the service).
        int policyCatalogReadsForTest;

        /// <summary>The values of the policy that the service uses (ReadPolicy).</summary>
        sealed class PolicySnapshot
        {
            // The key or BlockedActions is not protected: no value applies.
            public bool Unsafe;
            public string Problem;
            // 0 = not set; otherwise 1-3650.
            public int LogRetentionDays;
            // -1 = not set, 0 = False, 1 = True.
            public int EventLogCallerSid = -1;
            public int Inventory = -1;
            public bool TerminalServerHealthOff;
            // null = not set; otherwise a time in the form yyyy-MM-ddTHH:mm:ssZ.
            public string DebugUntil;
            public List<string> Blocked = new List<string>();
            // Values that are not used (name and reason, never the value).
            public List<string> Problems = new List<string>();
        }

        /// <summary>
        /// Reads the policy (64-bit view of the registry). No key: an empty snapshot. A key or a sub key BlockedActions that is not
        /// protected (IsKeyProtected): Unsafe, no value. A value of the wrong type, outside its range or not in the fixed form is not used
        /// (Problems); anything that cannot be read leaves the snapshot empty (fail closed: then the file applies, a policy can only restrict
        /// or set values of the list). hive, subKey and writerSids are parameters for the tests only; the service passes HKLM,
        /// PolicyKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static PolicySnapshot ReadPolicy(RegistryHive hive, string subKey, string[] writerSids)
        {
            PolicySnapshot policy = new PolicySnapshot();
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) return policy;
                    string problem;
                    if (!IsKeyProtected(key, writerSids, out problem)) return new PolicySnapshot { Unsafe = true, Problem = problem };
                    using (RegistryKey blocked = key.OpenSubKey(PolicyBlockedKeyName, false))
                    {
                        if (blocked != null)
                        {
                            if (!IsKeyProtected(blocked, writerSids, out problem)) return new PolicySnapshot { Unsafe = true, Problem = PolicyBlockedKeyName + ": " + problem };
                            foreach (string name in blocked.GetValueNames())
                            {
                                if (blocked.GetValueKind(name) != RegistryValueKind.String) { policy.Problems.Add(PolicyBlockedKeyName + ": an entry is not a text (REG_SZ)"); continue; }
                                string id = ((blocked.GetValue(name, "", RegistryValueOptions.DoNotExpandEnvironmentNames) as string) ?? "").Trim();
                                if (!PolicyActionIdPattern.IsMatch(id)) { policy.Problems.Add(PolicyBlockedKeyName + ": an entry is not an action Id"); continue; }
                                if (policy.Blocked.Count >= MaxPolicyBlockedActions) { policy.Problems.Add(PolicyBlockedKeyName + ": more than " + MaxPolicyBlockedActions + " entries, the rest is not used"); break; }
                                // Ids without case (ordinal), as the window: D_X and d_x are one entry (the first written form stays).
                                if (!policy.Blocked.Exists(b => string.Equals(b, id, StringComparison.OrdinalIgnoreCase))) policy.Blocked.Add(id);
                            }
                        }
                    }
                    int number;
                    if (TryReadPolicyNumber(key, "Log_Retention_Days", 1, 3650, policy.Problems, out number)) policy.LogRetentionDays = number;
                    if (TryReadPolicyNumber(key, EventCallerSidSetting, 0, 1, policy.Problems, out number)) policy.EventLogCallerSid = number;
                    if (TryReadPolicyNumber(key, "Health_Inventory", 0, 1, policy.Problems, out number)) policy.Inventory = number;
                    string text;
                    if (TryReadPolicyText(key, "TerminalServer_Health", policy.Problems, out text))
                    {
                        if (string.Equals(text, "Off", StringComparison.OrdinalIgnoreCase)) policy.TerminalServerHealthOff = true;
                        else policy.Problems.Add("TerminalServer_Health: only Off is accepted");
                    }
                    if (TryReadPolicyText(key, DebugUntilValueName, policy.Problems, out text))
                    {
                        DateTime until;
                        if (DateTime.TryParseExact(text, DebugUntilFormat, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out until)) policy.DebugUntil = text;
                        else policy.Problems.Add(DebugUntilValueName + ": not a time in the form yyyy-MM-ddTHH:mm:ssZ");
                    }
                }
            }
            catch (Exception ex)
            {
                policy = new PolicySnapshot();
                policy.Problems.Add("the key cannot be read (" + ex.GetType().Name + "), no value is used");
            }
            return policy;
        }

        /// <summary>A REG_DWORD value of the policy in min-max; false (and a problem) for another type or range, false without a problem when it is not set.</summary>
        static bool TryReadPolicyNumber(RegistryKey key, string name, int min, int max, List<string> problems, out int value)
        {
            value = 0;
            object raw = key.GetValue(name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
            if (raw == null) return false;
            if (key.GetValueKind(name) != RegistryValueKind.DWord || !(raw is int)) { problems.Add(name + ": not a number (REG_DWORD)"); return false; }
            int number = (int)raw;
            if (number < min || number > max) { problems.Add(name + ": outside " + min + "-" + max); return false; }
            value = number;
            return true;
        }

        /// <summary>A REG_SZ value of the policy (trimmed, without control characters, at most MaxPolicyServiceTextLength characters); false without a problem when it is not set.</summary>
        static bool TryReadPolicyText(RegistryKey key, string name, List<string> problems, out string value)
        {
            value = null;
            object raw = key.GetValue(name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
            if (raw == null) return false;
            string text = raw as string;
            if (key.GetValueKind(name) != RegistryValueKind.String || text == null) { problems.Add(name + ": not a text (REG_SZ)"); return false; }
            text = text.Trim();
            if (text.Length == 0 || text.Length > MaxPolicyServiceTextLength) { problems.Add(name + ": empty or too long"); return false; }
            foreach (char c in text) { if (char.IsControl(c)) { problems.Add(name + ": contains control characters"); return false; } }
            value = text;
            return true;
        }

        /// <summary>The policy as the service reads it now (the test key while a test sets one). Reports nothing; see ReportPolicy.</summary>
        PolicySnapshot ReadCurrentPolicy()
        {
            return policyKeyForTest == null
                ? ReadPolicy(RegistryHive.LocalMachine, PolicyKeyPath, TrustAnchorWriterSids)
                : ReadPolicy(RegistryHive.CurrentUser, policyKeyForTest, policyWritersForTest ?? TrustAnchorWriterSids);
        }

        /// <summary>
        /// Reports the state of the policy: an unprotected key once (log line and event 4019, again only after it was protected in between;
        /// R4-R7: a 4019 that was not written, because of the rate limit or the event log, is tried again at the next report, the log line
        /// stays once), the values that are not used once per change (one log line, names and reasons only), and (R4-R6) the Ids of
        /// BlockedActions that no entry of the installed catalog carries, once per change of that set (one log line, at most
        /// MaxPolicyUnknownIdsLogged Ids; the Ids match the Id pattern, so they can be logged). The catalog is read only when the list is not
        /// empty, and again only after the list or the file changed (GetPolicyUnknownIds); a catalog that cannot be read gives no line and
        /// no error and is tried again at the next report. Called by RefreshDebugModeOnce (start, requests, every 15 s).
        /// Takes policyReportLock only for the comparison; log lines and events are written after it is released.
        /// </summary>
        void ReportPolicy(PolicySnapshot policy)
        {
            bool reportUnsafe = false, writeUnsafeEvent = false, protectedAgain = false;
            string problems = null;
            string unknown = (!policy.Unsafe && policy.Blocked.Count > 0) ? GetPolicyUnknownIds(policy) : null;
            bool reportUnknown = false;
            lock (policyReportLock)
            {
                if (policy.Unsafe && !policyUnsafeReported) { policyUnsafeReported = true; reportUnsafe = true; }
                else if (!policy.Unsafe && policyUnsafeReported) { policyUnsafeReported = false; policyUnsafeEventWritten = false; protectedAgain = true; }
                if (policy.Unsafe && !policyUnsafeEventWritten) { policyUnsafeEventWritten = true; writeUnsafeEvent = true; }
                string joined = policy.Problems.Count == 0 ? null : string.Join("; ", policy.Problems);
                if (joined != policyProblemsLogged) { policyProblemsLogged = joined; problems = joined; }
                if (unknown != policyUnknownIdsLogged) { policyUnknownIdsLogged = unknown; reportUnknown = unknown != null; }
            }
            if (reportUnsafe) Log("The policy key HKLM\\" + PolicyKeyPath + " is not used (" + policy.Problem + "); no policy applies.");
            if (writeUnsafeEvent &&
                !SecurityEvent(EventPolicyUnsafe, EventLogEntryType.Warning, "The SelfX policy key HKLM\\" + PolicyKeyPath + " can be changed by an account other than SYSTEM or Administrators; no policy applies. See the SelfX log."))
            {
                // Not written: the next report tries again (only while the key is still unprotected).
                lock (policyReportLock) { policyUnsafeEventWritten = false; }
            }
            if (protectedAgain) Log("The policy key HKLM\\" + PolicyKeyPath + " is protected again.");
            if (problems != null) Log("Policy: values not used: " + problems + ".");
            if (reportUnknown) Log("Policy: BlockedActions names Ids that no entry of the catalog carries (they block nothing): " + unknown + ".");
        }

        /// <summary>
        /// The Ids of BlockedActions that no entry of the installed catalog carries (compared without case), joined for the log, at most
        /// MaxPolicyUnknownIdsLogged and then "and n more"; null when there is none or the catalog cannot be read.
        /// </summary>
        string GetPolicyUnknownIds(PolicySnapshot policy)
        {
            string key = GetPolicyCatalogKey(policy);
            lock (policyCatalogLock)
            {
                if (key != null && key == policyCatalogKey) return policyCatalogUnknown;
            }
            Interlocked.Increment(ref policyCatalogReadsForTest);
            XmlDocument catalog = LoadCatalogForPolicy();
            if (catalog == null)
            {
                // Not kept: the next report tries again.
                lock (policyCatalogLock) { policyCatalogKey = null; policyCatalogUnknown = null; }
                return null;
            }
            string result = FindPolicyUnknownIds(policy, catalog);
            lock (policyCatalogLock) { policyCatalogKey = key; policyCatalogUnknown = result; }
            return result;
        }

        /// <summary>
        /// Key of the last result of GetPolicyUnknownIds: the joined list and the time of the last write and the length of the catalog, both
        /// from one read of the file attributes (FileInfo). Null when the file cannot be read; then nothing is kept.
        /// </summary>
        string GetPolicyCatalogKey(PolicySnapshot policy)
        {
            try
            {
                FileInfo file = new FileInfo(catalogPath);
                if (!file.Exists) return null;
                return string.Join("\n", policy.Blocked) + "|" + file.LastWriteTimeUtc.Ticks.ToString(CultureInfo.InvariantCulture) + "|" +
                    file.Length.ToString(CultureInfo.InvariantCulture);
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException || ex is System.Security.SecurityException) { return null; }
        }

        /// <summary>The Ids of the list that no Action of the catalog carries (compared without case), joined as for GetPolicyUnknownIds.</summary>
        static string FindPolicyUnknownIds(PolicySnapshot policy, XmlDocument catalog)
        {
            HashSet<string> known = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (XmlNode node in catalog.SelectNodes("//Action"))
            {
                XmlElement action = node as XmlElement;
                if (action != null) known.Add(action.GetAttribute("Id"));
            }
            List<string> unknown = policy.Blocked.FindAll(id => !known.Contains(id));
            if (unknown.Count == 0) return null;
            string shown = string.Join(", ", unknown.GetRange(0, Math.Min(unknown.Count, MaxPolicyUnknownIdsLogged)));
            return unknown.Count > MaxPolicyUnknownIdsLogged ? shown + " and " + (unknown.Count - MaxPolicyUnknownIdsLogged) + " more" : shown;
        }

        /// <summary>The installed catalog (Issues_List.xml) without DTD, or null when it cannot be read (only for the report of unknown Ids).</summary>
        XmlDocument LoadCatalogForPolicy()
        {
            try { return LoadPolicyCatalog(); }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException || ex is XmlException || ex is System.Security.SecurityException) { return null; }
        }

        /// <summary>The installed catalog (Issues_List.xml), read once without DTD.</summary>
        XmlDocument LoadPolicyCatalog()
        {
            XmlReaderSettings settings = new XmlReaderSettings();
            settings.DtdProcessing = DtdProcessing.Prohibit;
            settings.XmlResolver = null;
            XmlDocument catalog = new XmlDocument();
            catalog.XmlResolver = null;
            using (XmlReader reader = XmlReader.Create(catalogPath, settings)) { catalog.Load(reader); }
            return catalog;
        }

        /// <summary>
        /// True when the policy blocks the script: an entry of the installed catalog whose Id is in BlockedActions (compared without case,
        /// ordinal) names it. A script is blocked as a whole (every entry of it); an unprotected policy blocks nothing (no policy applies).
        /// The catalog is read without DTD.
        /// </summary>
        bool IsBlockedByPolicy(string scriptName, PolicySnapshot policy)
        {
            if (policy.Unsafe || policy.Blocked.Count == 0) return false;
            HashSet<string> blocked = new HashSet<string>(policy.Blocked, StringComparer.OrdinalIgnoreCase);
            XmlDocument catalog = LoadPolicyCatalog();
            foreach (XmlNode node in catalog.SelectNodes("//Action"))
            {
                XmlElement action = node as XmlElement;
                if (action == null || !blocked.Contains(action.GetAttribute("Id"))) continue;
                XmlNode script = action.SelectSingleNode("Script");
                if (script != null && string.Equals(script.InnerText.Trim(), scriptName, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>
        /// DebugUntilUtc of the policy as a debug setting: on until the earliest of the value and the first time the service saw this value
        /// plus MaxDebugDuration (Capped when the value was cut). Off without a problem: no value or an unprotected key. Off with a problem:
        /// the first time cannot be read or stored, lies in the future (more than MaxDebugChangeAhead), or the time is over.
        /// </summary>
        DebugSetting ReadPolicyDebugSetting(PolicySnapshot policy, DateTime nowUtc)
        {
            DebugSetting setting = new DebugSetting();
            if (policy.Unsafe || policy.DebugUntil == null) return setting;
            DateTime until;
            if (!DateTime.TryParseExact(policy.DebugUntil, DebugUntilFormat, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out until)) return setting;
            DateTime firstSeen;
            string problem = GetPolicyDebugFirstSeen(policy.DebugUntil, nowUtc, out firstSeen);
            if (problem != null) { setting.Problem = problem; return setting; }
            DateTime limit = firstSeen + MaxDebugDuration;
            DateTime effective = until <= limit ? until : limit;
            setting.Capped = until > limit;
            if (effective <= nowUtc) { setting.Problem = "the time is over"; return setting; }
            setting.Active = true;
            setting.UntilUtc = effective;
            return setting;
        }

        /// <summary>
        /// The first time the service saw the value (Cache\Policy.debug.txt). No record, or a record of another value: a new record with "now".
        /// A record that exists but cannot be read (data folder not safe, a link or a folder in its place, an error while it is opened or
        /// read) or that is not in the fixed form (too long, not UTF-8, not "value\ntime") is never replaced: the debug mode of the policy
        /// stays off with a problem until an administrator deletes the file. Returns null and the time, or the problem.
        /// </summary>
        string GetPolicyDebugFirstSeen(string value, DateTime nowUtc, out DateTime firstSeen)
        {
            firstSeen = DateTime.MinValue;
            string path = policyDebugStateFileForTest ?? Path.Combine(Path.GetDirectoryName(cacheFile), PolicyDebugStateFileName);
            string stored;
            PolicyDebugRecord state = ReadPolicyDebugState(path, out stored);
            if (state == PolicyDebugRecord.Unreadable) return "the first time of the value cannot be read";
            if (state == PolicyDebugRecord.Malformed) return "the record of the first time of the value is not in the fixed form";
            if (state == PolicyDebugRecord.Present)
            {
                string[] parts = stored.Split('\n');
                DateTime seen;
                if (parts.Length != 2 || parts[0].Length == 0 || !DateTime.TryParseExact(parts[1], DebugUntilFormat, CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out seen))
                {
                    return "the record of the first time of the value is not in the fixed form";
                }
                if (parts[0] == value)
                {
                    if (seen > nowUtc + MaxDebugChangeAhead) return "the first time of the value is in the future";
                    firstSeen = seen;
                    return null;
                }
            }
            string record = value + "\n" + nowUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture);
            WriteReportedFile(path, new UTF8Encoding(false).GetBytes(record), PolicyDebugStateFileName, "the first time of " + DebugUntilValueName + " of the policy");
            string written;
            if (ReadPolicyDebugState(path, out written) != PolicyDebugRecord.Present || written != record) return "the first time of the value cannot be stored";
            firstSeen = DateTime.ParseExact(nowUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture), DebugUntilFormat, CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);
            return null;
        }

        /// <summary>State of Cache\Policy.debug.txt (ReadPolicyDebugState).</summary>
        enum PolicyDebugRecord { Missing, Present, Unreadable, Malformed }

        /// <summary>Reads Cache\Policy.debug.txt once through one handle. Missing: no file or an empty file. Unreadable: the data folder is not safe, a link or a
        /// folder is in its place, or opening or reading fails. Malformed: more than MaxPolicyDebugRecordBytes bytes or not valid UTF-8. Present: the text. No
        /// age limit: the record must outlive a restart of the service.</summary>
        PolicyDebugRecord ReadPolicyDebugState(string path, out string text)
        {
            text = null;
            try
            {
                if (!dataFolderSafe) return PolicyDebugRecord.Unreadable;
                if (IsLinkOrFolder(path)) return PolicyDebugRecord.Unreadable;
                if (!File.Exists(path)) return PolicyDebugRecord.Missing;
                using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    // R4-R2: an empty file carries nothing (for example a write that stopped before its data reached the disk): it counts as
                    // missing, so the value gets a new record "now". Everything else that is not in the fixed form stays Malformed.
                    if (stream.Length == 0) return PolicyDebugRecord.Missing;
                    if (stream.Length > MaxPolicyDebugRecordBytes) return PolicyDebugRecord.Malformed;
                    byte[] bytes = new byte[stream.Length];
                    stream.ReadExactly(bytes, 0, bytes.Length);
                    text = new UTF8Encoding(false, true).GetString(bytes);
                    return PolicyDebugRecord.Present;
                }
            }
            catch (FileNotFoundException) { return PolicyDebugRecord.Missing; }
            catch (DirectoryNotFoundException) { return PolicyDebugRecord.Missing; }
            catch (DecoderFallbackException) { return PolicyDebugRecord.Malformed; }
            catch (IOException) { return PolicyDebugRecord.Unreadable; }
            catch (UnauthorizedAccessException) { return PolicyDebugRecord.Unreadable; }
        }

        // --- Trust mode (docs\Architecture.md). Install.ps1 writes the anchor; the service only reads it. ---
        const string TrustKeyPath = @"SOFTWARE\SelfX\Trust";
        const string CodeCatalogName = "SelfX.Code.cat";
        const string ConfigCatalogName = "SelfX.Config.cat";
        const int MaxTrustedSigners = 10;
        const long MaxCatalogBytes = 4 * 1048576;
        // The only identities that may own or change the anchor (same rule as Test-SelfXTrustAnchorState in Install.ps1).
        static readonly string[] TrustAnchorWriterSids = { "S-1-5-18", "S-1-5-32-544" };
        static readonly Regex ThumbprintPattern = new Regex(@"^[0-9A-Fa-f]{40}\z", RegexOptions.CultureInvariant);
        // Files of the lists that carry an embedded signature and are loaded by a script that the service starts. The two
        // programs (.exe) are not loaded by a script; they stay bound by their SHA256 in the signed list.
        static readonly string[] SignedExtensions = { ".ps1", ".psm1", ".psd1", ".dll" };
        static readonly TimeSpan SignatureCacheLifetime = TimeSpan.FromMinutes(60);
        const int MaxSignatureCacheEntries = 2000;

        /// <summary>The trust anchor as Install.ps1 wrote it.</summary>
        sealed class TrustAnchor
        {
            public bool Signature;
            public string[] Signers = new string[0];
        }

        /// <summary>
        /// Reads the trust anchor (64-bit view of the registry). Returns null and the problem when the key is missing, when it is
        /// owned by an identity outside writerSids, when any other identity may change it (set a value, create a sub key or a
        /// link, delete, change rights, take ownership; generic write and generic all count too), when Mode is not the text Hash
        /// or Signature, or when the mode Signature has no valid list of signers (REG_MULTI_SZ, 1 to 10 SHA1 thumbprints of 40
        /// hexadecimal characters). Anything that cannot be read is a problem (fail closed). hive, subKey and writerSids are
        /// parameters for the tests only; the service passes HKLM, TrustKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static TrustAnchor ReadTrustAnchor(RegistryHive hive, string subKey, string[] writerSids, out string problem)
        {
            problem = null;
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) { problem = "the key is missing"; return null; }
                    if (!IsKeyProtected(key, writerSids, out problem)) return null;
                    string mode = key.GetValue("Mode", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
                    if (mode == null || key.GetValueKind("Mode") != RegistryValueKind.String) { problem = "Mode is missing or not a text"; return null; }
                    TrustAnchor anchor = new TrustAnchor();
                    if (mode == "Hash") return anchor;
                    if (mode != "Signature") { problem = "Mode is neither Hash nor Signature"; return null; }
                    string[] signers = key.GetValue("Signers", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string[];
                    if (signers == null || key.GetValueKind("Signers") != RegistryValueKind.MultiString || signers.Length == 0 || signers.Length > MaxTrustedSigners) { problem = "Signers is missing or not a list of 1 to " + MaxTrustedSigners + " thumbprints"; return null; }
                    List<string> list = new List<string>();
                    foreach (string signer in signers)
                    {
                        if (signer == null || !ThumbprintPattern.IsMatch(signer)) { problem = "Signers holds an entry that is not a SHA1 thumbprint"; return null; }
                        list.Add(signer.ToUpperInvariant());
                    }
                    anchor.Signature = true;
                    anchor.Signers = list.ToArray();
                    return anchor;
                }
            }
            catch (Exception ex)
            {
                problem = "the key cannot be read (" + ex.GetType().Name + ")";
                return null;
            }
        }

        /// <summary>
        /// The rights check of a registry key that the service trusts (the trust anchor and, R1, the diagnostics key): the owner is
        /// one of writerSids and no other identity has an Allow rule that may change the key (set a value, create a sub key or a link,
        /// delete, change rights, take ownership; generic write and generic all count too). Deny rules and read rights do not matter.
        /// problem names the owner or the identity that may change the key. Throws when the rights cannot be read (the callers catch
        /// it and fail closed).
        /// </summary>
        static bool IsKeyProtected(RegistryKey key, string[] writerSids, out string problem)
        {
            problem = null;
            RegistrySecurity security = key.GetAccessControl(AccessControlSections.Owner | AccessControlSections.Access);
            SecurityIdentifier owner = security.GetOwner(typeof(SecurityIdentifier)) as SecurityIdentifier;
            if (owner == null || Array.IndexOf(writerSids, owner.Value) < 0) { problem = "the key is owned by " + (owner == null ? "an unknown identity" : owner.Value); return false; }
            const int write = (int)(RegistryRights.SetValue | RegistryRights.CreateSubKey | RegistryRights.CreateLink | RegistryRights.Delete | RegistryRights.ChangePermissions | RegistryRights.TakeOwnership) | 0x10000000 | 0x40000000;
            foreach (RegistryAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
            {
                if (rule.AccessControlType != AccessControlType.Allow) continue;
                if (((int)rule.RegistryRights & write) == 0) continue;
                if (Array.IndexOf(writerSids, rule.IdentityReference.Value) >= 0) continue;
                problem = "the key can be changed by " + rule.IdentityReference.Value;
                return false;
            }
            return true;
        }

        /// <summary>
        /// The files of one check, each opened once: others may read the file, nobody may write, replace, rename or delete it
        /// while the handle is open (FileShare.Read). The SHA256, the size and the write time are read from that handle. The
        /// handles stay open until Dispose, which the service calls after the started script has ended: what was checked is what
        /// runs, without a second look at the file by path that could find other content.
        /// </summary>
        internal sealed class PinnedFiles : IDisposable
        {
            internal sealed class Entry
            {
                public FileStream Stream;
                public string Hash;
                public long Length;
                public DateTime WriteTimeUtc;
                public bool SignatureChecked;

                /// <summary>The whole file from the handle, or null when it is larger than max.</summary>
                public byte[] ReadAll(long max)
                {
                    if (Length > max) return null;
                    byte[] content = new byte[(int)Length];
                    Stream.Position = 0;
                    int done = 0;
                    while (done < content.Length)
                    {
                        int read = Stream.Read(content, done, content.Length - done);
                        if (read <= 0) throw new IOException("The file ended early.");
                        done += read;
                    }
                    return content;
                }
            }

            readonly Dictionary<string, Entry> entries = new Dictionary<string, Entry>(StringComparer.OrdinalIgnoreCase);

            public int Count { get { return entries.Count; } }
            public IEnumerable<KeyValuePair<string, Entry>> Entries { get { return entries; } }

            /// <summary>Opens the file (full path) once and hashes it; a second call returns the same entry. Throws when it cannot be opened.</summary>
            public Entry Open(string fullPath)
            {
                Entry entry;
                if (entries.TryGetValue(fullPath, out entry)) return entry;
                FileStream stream = new FileStream(fullPath, FileMode.Open, FileAccess.Read, FileShare.Read);
                try
                {
                    entry = new Entry();
                    entry.Stream = stream;
                    entry.Length = stream.Length;
                    entry.WriteTimeUtc = File.GetLastWriteTimeUtc(stream.SafeFileHandle);
                    using (SHA256 sha = SHA256.Create()) { entry.Hash = BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", ""); }
                }
                catch
                {
                    stream.Dispose();
                    throw;
                }
                entries[fullPath] = entry;
                return entry;
            }

            public Entry Find(string fullPath)
            {
                Entry entry;
                return fullPath != null && entries.TryGetValue(fullPath, out entry) ? entry : null;
            }

            public bool IsSignatureChecked(string fullPath)
            {
                Entry entry = Find(fullPath);
                return entry != null && entry.SignatureChecked;
            }

            public void Dispose()
            {
                foreach (Entry entry in entries.Values)
                {
                    try { entry.Stream.Dispose(); } catch { }
                }
                entries.Clear();
            }
        }

        /// <summary>
        /// Positive results of the signature check, kept for SignatureCacheLifetime. An entry is used only when the path, the
        /// write time, the size and the SHA256 read from the open handle are the same (and, for a member of a catalog, the SHA256
        /// of the catalog, which is part of the key). The stored value is the thumbprint of the signer; whether that signer is
        /// allowed is decided at every start from the anchor. Negative results are never kept. The lifetime bounds what can change
        /// without the file changing: a certificate that expires, is revoked or is no longer trusted.
        /// </summary>
        internal sealed class SignatureCache
        {
            sealed class Item
            {
                public string Hash;
                public long Length;
                public DateTime WriteTimeUtc;
                public string Thumbprint;
                public DateTime Expires;
            }

            readonly Dictionary<string, Item> items = new Dictionary<string, Item>(StringComparer.OrdinalIgnoreCase);
            readonly object gate = new object();
            public int Hits;
            public int Misses;

            public string Find(string key, PinnedFiles.Entry file, DateTime now)
            {
                lock (gate)
                {
                    Item item;
                    if (items.TryGetValue(key, out item) && now < item.Expires && item.Length == file.Length && item.WriteTimeUtc == file.WriteTimeUtc &&
                        string.Equals(item.Hash, file.Hash, StringComparison.Ordinal))
                    {
                        Hits++;
                        return item.Thumbprint;
                    }
                    Misses++;
                    return null;
                }
            }

            public void Store(string key, PinnedFiles.Entry file, string thumbprint, DateTime now)
            {
                lock (gate)
                {
                    if (items.Count >= MaxSignatureCacheEntries) items.Clear();
                    items[key] = new Item { Hash = file.Hash, Length = file.Length, WriteTimeUtc = file.WriteTimeUtc, Thumbprint = thumbprint, Expires = now + SignatureCacheLifetime };
                }
            }
        }

        static bool IsAllowedSigner(string thumbprint, string[] signers)
        {
            if (thumbprint == null || signers == null) return false;
            foreach (string signer in signers)
            {
                if (string.Equals(signer, thumbprint, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>
        /// Embedded Authenticode signature of a pinned file. Returns null when Windows accepts the signature and the signer is
        /// allowed, otherwise the reason (NoSignature, BadDigest, UntrustedRoot, Expired, Revoked, SignerNotAllowed, ...).
        /// </summary>
        static string CheckEmbeddedSignature(string fullPath, PinnedFiles.Entry file, string[] signers, SignatureCache cache)
        {
            DateTime now = DateTime.UtcNow;
            string key = "E|" + fullPath;
            string thumbprint = cache == null ? null : cache.Find(key, file, now);
            if (thumbprint == null)
            {
                SelfXTrust.Verdict verdict = SelfXTrust.VerifyEmbedded(fullPath, file.Stream);
                if (verdict.Reason != "Ok") return verdict.Reason;
                if (!ThumbprintPattern.IsMatch(verdict.Thumbprint)) return "SignerUnknown";
                thumbprint = verdict.Thumbprint;
                if (cache != null) cache.Store(key, file, thumbprint, now);
            }
            if (!IsAllowedSigner(thumbprint, signers)) return "SignerNotAllowed";
            file.SignatureChecked = true;
            return null;
        }

        /// <summary>
        /// A pinned file as a member of a pinned, signed catalog: the catalog hash of the file (SHA256, from its handle) is in the
        /// catalog, Windows accepts the signature of the catalog and its signer is allowed. Returns null or the reason.
        /// </summary>
        static string CheckCatalogMember(string catalogPath, PinnedFiles.Entry catalog, string fullPath, PinnedFiles.Entry file, string[] signers, SignatureCache cache)
        {
            DateTime now = DateTime.UtcNow;
            string key = "C|" + catalog.Hash + "|" + fullPath;
            string thumbprint = cache == null ? null : cache.Find(key, file, now);
            if (thumbprint == null)
            {
                SelfXTrust.Verdict verdict = SelfXTrust.VerifyCatalogMember(catalogPath, fullPath, file.Stream);
                if (verdict.Reason != "Ok") return verdict.Reason == "NoSignature" ? "NotInCatalogOrCatalogUnsigned" : verdict.Reason;
                if (!ThumbprintPattern.IsMatch(verdict.Thumbprint)) return "SignerUnknown";
                thumbprint = verdict.Thumbprint;
                if (cache != null) cache.Store(key, file, thumbprint, now);
            }
            if (!IsAllowedSigner(thumbprint, signers)) return "SignerNotAllowed";
            file.SignatureChecked = true;
            return null;
        }

        /// <summary>Pins a list and its catalog and checks that the list is a member of the signed catalog. Returns the catalog entry or null (problem added).</summary>
        static PinnedFiles.Entry CheckSignedList(string root, string listName, string catalogName, string[] signers, SignatureCache cache, PinnedFiles pins, List<string> problems)
        {
            string catalogPath = Path.Combine(root, catalogName);
            string listPath = Path.Combine(root, listName);
            PinnedFiles.Entry catalog = null, list = null;
            foreach (string name in new[] { catalogName, listName })
            {
                string path = Path.Combine(root, name);
                try
                {
                    FileInfo info = new FileInfo(path);
                    if (!info.Exists) { problems.Add("signature: " + name + " (missing)"); return null; }
                    if ((info.Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("signature: " + name + " (link)"); return null; }
                    if (info.Length > MaxCatalogBytes) { problems.Add("signature: " + name + " (too large)"); return null; }
                    PinnedFiles.Entry entry = pins.Open(path);
                    if (name == catalogName) catalog = entry; else list = entry;
                }
                catch (Exception ex)
                {
                    if (!(ex is IOException) && !(ex is UnauthorizedAccessException)) throw;
                    problems.Add("signature: " + name + " (not readable)");
                    return null;
                }
            }
            string reason = CheckCatalogMember(catalogPath, catalog, listPath, list, signers, cache);
            if (reason != null) { problems.Add("signature: " + listName + " against " + catalogName + " (" + reason + ")"); return null; }
            return catalog;
        }

        /// <summary>
        /// Trust mode Signature, the whole check of one start. Every file is opened through pins and stays open:
        ///  1. SelfX.Code.json is a member of the signed catalog SelfX.Code.cat next to it (code folder), SelfX.Config.json a member
        ///     of SelfX.Config.cat (configuration folder); both catalogs are signed by an allowed signer. The names in SelfX.Code.cat
        ///     are paths of the package, so the list is found by its hash, and the list binds the installed names.
        ///  2. The file check (VerifyLayout) on the pinned handles: every listed file exists with the listed SHA256, no file
        ///     without an entry, no link. Differences go to fileProblems (Service_FileCheck decides, as in the mode Hash).
        ///  3. Every listed .ps1, .psm1, .psd1 and .dll that could be opened has an embedded signature of an allowed signer.
        ///  4. Every settings file of the configuration folder (Issues_List.xml, Health_Config.xml, Tool_Config.xml, ...) is a member
        ///     of SelfX.Config.cat.
        /// Everything of 1, 3 and 4 that fails goes to signatureProblems (at most 20). Returns true when both lists are empty.
        /// Anything unexpected is a signature problem (fail closed).
        /// </summary>
        static bool VerifySignedLayout(string codeRoot, string configRoot, string[] signers, SignatureCache cache, PinnedFiles pins, out List<string> fileProblems, out List<string> signatureProblems)
        {
            fileProblems = new List<string>();
            signatureProblems = new List<string>();
            try
            {
                if (signers == null || signers.Length == 0) { signatureProblems.Add("signature: no allowed signer"); return false; }
                string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
                string config = Path.GetFullPath(configRoot).TrimEnd('\\');
                PinnedFiles.Entry codeCatalog = CheckSignedList(code, CodeListName, CodeCatalogName, signers, cache, pins, signatureProblems);
                PinnedFiles.Entry configCatalog = CheckSignedList(config, ConfigListName, ConfigCatalogName, signers, cache, pins, signatureProblems);
                if (codeCatalog == null || configCatalog == null) return false;

                VerifyLayout(code, config, pins, out fileProblems);

                bool truncated = false;
                List<KeyValuePair<string, PinnedFiles.Entry>> files = new List<KeyValuePair<string, PinnedFiles.Entry>>(pins.Entries);
                foreach (KeyValuePair<string, PinnedFiles.Entry> file in files)
                {
                    string extension = Path.GetExtension(file.Key);
                    bool signedType = false;
                    foreach (string known in SignedExtensions)
                    {
                        if (string.Equals(known, extension, StringComparison.OrdinalIgnoreCase)) signedType = true;
                    }
                    if (!signedType) continue;
                    string reason = CheckEmbeddedSignature(file.Key, file.Value, signers, cache);
                    if (reason != null) AddProblem(signatureProblems, "signature: " + ShownName(code, config, file.Key) + " (" + reason + ")", ref truncated);
                }
                string configCatalogPath = Path.Combine(config, ConfigCatalogName);
                foreach (string name in ConfigFileNames)
                {
                    string full = Path.Combine(config, name);
                    PinnedFiles.Entry entry = pins.Find(full);
                    // A settings file that is not listed or could not be opened is a problem of the file check (step 2).
                    if (entry == null) continue;
                    string reason = CheckCatalogMember(configCatalogPath, configCatalog, full, entry, signers, cache);
                    if (reason != null) AddProblem(signatureProblems, "signature: " + name + " against " + ConfigCatalogName + " (" + reason + ")", ref truncated);
                }
                if (truncated) signatureProblems.Add(TruncatedProblem);
                return fileProblems.Count == 0 && signatureProblems.Count == 0;
            }
            catch (Exception ex)
            {
                signatureProblems.Add("signature: check failed (" + ex.GetType().Name + ")");
                return false;
            }
        }

        /// <summary>Name of an installed file for the log: relative to the code folder, or Config/... for the configuration folder.</summary>
        static string ShownName(string code, string config, string full)
        {
            if (full.StartsWith(code + "\\", StringComparison.OrdinalIgnoreCase)) return full.Substring(code.Length + 1).Replace('\\', '/');
            if (full.StartsWith(config + "\\", StringComparison.OrdinalIgnoreCase)) return "Config/" + full.Substring(config.Length + 1).Replace('\\', '/');
            return Path.GetFileName(full);
        }

        string ReadToolConfigValue(string name)
        {
            // R4: the two settings of Tool_Config.xml that the policy may set for the service come before the file: EventLog_CallerSid
            // and TerminalServer_Health (only Off, a policy can only restrict there).
            PolicySnapshot policy = ReadCurrentPolicy();
            if (name == EventCallerSidSetting && policy.EventLogCallerSid >= 0) return policy.EventLogCallerSid == 1 ? "True" : "False";
            if (name == "TerminalServer_Health" && policy.TerminalServerHealthOff) return "Off";
            try
            {
                string toolConfig = GetConfigFilePath("Tool_Config.xml");
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(toolConfig, settings)) { document.Load(reader); }
                XmlNode node = document.SelectSingleNode("/GUI_Config/" + name);
                return node == null ? "" : node.InnerText.Trim();
            }
            // null = the file cannot be read; each caller decides how to fail closed.
            catch { return null; }
        }

        /// <summary>
        /// Minimum version of PowerShell 7 for every start: the first release on .NET 10 LTS. An older pwsh.exe starts nothing as SYSTEM.
        /// The only place of this value in the service; Install.ps1 has its own ($MinimumVersion) for the warning of the installation.
        /// </summary>
        const int MinimumPowerShellMajor = 7;
        const int MinimumPowerShellMinor = 6;

        /// <summary>Fixed path of PowerShell 7 (machine-wide installation, writable only by administrators).</summary>
        static string PowerShellPath
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"PowerShell\7\pwsh.exe"); }
        }

        // The only identities that may change PowerShell 7 or the folders above it: SYSTEM, Administrators and TrustedInstaller
        // (NT SERVICE\TrustedInstaller). Everything else (Everyone, Users, Authenticated Users, Interactive, CREATOR OWNER,
        // a domain or local group, a single account) counts as "normal users".
        static readonly string[] TrustedWriterSids =
        {
            "S-1-5-18", "S-1-5-32-544", "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464"
        };

        /// <summary>
        /// The installer checks the rights of PowerShell 7 only when SelfX is installed. PowerShell 7 can arrive later
        /// (Autopilot installs apps in any order), so the service checks it again before every start: pwsh.exe and its folder
        /// may only be changed by SYSTEM, Administrators and TrustedInstaller (any other identity with write, delete,
        /// permission or ownership rights is refused), and so may the folders above it up to the drive root (nobody else may
        /// delete or take over the folder that contains pwsh.exe). The owner is not compared (a device where another
        /// account owns the folder must keep working); what counts is who may change it. A SYSTEM process must never run a program that normal users can replace.
        /// </summary>
        static bool IsPowerShellProtected(string executable, out string reason)
        {
            return IsPathChainProtected(executable, null, null, out reason);
        }

        /// <summary>
        /// The check behind IsPowerShellProtected. Tests only: stopBefore (null = whole chain) is the first folder above the
        /// file that is no longer checked, so a test folder below %TEMP% is not judged by the rights of the user profile;
        /// trustedSids (null = TrustedWriterSids) lets a test that runs as a normal user trust its own account.
        /// </summary>
        // A file that SelfX runs and its own folder (pwsh.exe, the installation): any right that changes, replaces or adds code.
        const FileSystemRights DirectChangeRights = FileSystemRights.WriteData | FileSystemRights.AppendData | FileSystemRights.Delete |
            FileSystemRights.DeleteSubdirectoriesAndFiles | FileSystemRights.ChangePermissions | FileSystemRights.TakeOwnership;
        // Folders above it: rights that remove or take over the folder below them. Creating new entries (drive root: normal
        // users may create folders) does not replace an existing folder; rules that only apply to children are skipped.
        const FileSystemRights ParentChangeRights = FileSystemRights.DeleteSubdirectoriesAndFiles | FileSystemRights.ChangePermissions | FileSystemRights.TakeOwnership;

        static bool IsPathChainProtected(string executable, string stopBefore, string[] trustedSids, out string reason)
        {
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                FileInfo file = new FileInfo(executable);
                if (!IsProtectedAgainstChange(file.GetAccessControl(), executable, DirectChangeRights, trustedSids, out reason)) return false;
                DirectoryInfo folder = file.Directory;
                if (folder == null) { reason = "'" + executable + "' has no folder"; return false; }
                if (!IsProtectedAgainstChange(folder.GetAccessControl(), folder.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                return AreParentsProtected(folder, stopBefore, trustedSids, out reason);
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, nothing is started.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        /// <summary>
        /// The folders above start, up to the drive root (tests only: up to stopBefore, see IsPathChainProtected), with
        /// ParentChangeRights. Throws when rights cannot be read; the callers fail closed.
        /// </summary>
        static bool AreParentsProtected(DirectoryInfo start, string stopBefore, string[] trustedSids, out string reason)
        {
            reason = "";
            string limit = stopBefore == null ? null : Path.GetFullPath(stopBefore).TrimEnd('\\');
            for (DirectoryInfo parent = start.Parent; parent != null; parent = parent.Parent)
            {
                if (limit != null && string.Equals(parent.FullName.TrimEnd('\\'), limit, StringComparison.OrdinalIgnoreCase)) break;
                if (!IsProtectedAgainstChange(parent.GetAccessControl(), parent.FullName, ParentChangeRights, trustedSids, out reason)) return false;
            }
            return true;
        }

        /// <summary>
        /// S1: the second line of defense behind the rights that Install.ps1 sets. In the trust mode Hash a script and the lists that
        /// bind it (SelfX.Code.json, SelfX.Config.json) are in the same folders: a normal user who may change them could exchange a
        /// script together with its entry, and the file check would accept it. So before every start (RUN, APPRETRY, HEALTH,
        /// background check) only SYSTEM, Administrators and TrustedInstaller may change the install folder that holds App and Config,
        /// the two folders and every file and folder below them (DirectChangeRights); the folders above the install folder up to
        /// the drive root are checked as the folders above pwsh.exe (ParentChangeRights). Every entry is checked, not only the
        /// folders: a right added to one file or subfolder is not visible on its folder. Links below the roots are neither read
        /// nor followed (the file check refuses them, event 4005); a root that is a link is refused. The owner is not compared (same
        /// rule as IsPathChainProtected). Returns false with missing = true when a folder or an entry is not there (an update
        /// exchanges Config by two renames), with missing = false when another identity may change something or the rights cannot
        /// be read. Both start nothing. Flat layout (code folder = configuration folder, tests): that folder and the folders above.
        /// Tests only: stopBefore and trustedSids as in IsPathChainProtected.
        /// </summary>
        static bool IsInstallationProtected(string codeRoot, string configRoot, string stopBefore, string[] trustedSids, out bool missing, out string reason)
        {
            missing = false;
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                DirectoryInfo code = new DirectoryInfo(Path.GetFullPath(codeRoot).TrimEnd('\\'));
                DirectoryInfo config = new DirectoryInfo(Path.GetFullPath(configRoot).TrimEnd('\\'));
                bool flat = string.Equals(code.FullName, config.FullName, StringComparison.OrdinalIgnoreCase);
                DirectoryInfo top = code;
                if (!flat)
                {
                    // Layout App/Config: the install folder holds both and is checked like them.
                    top = code.Parent;
                    if (top == null || config.Parent == null || !string.Equals(top.FullName, config.Parent.FullName, StringComparison.OrdinalIgnoreCase))
                    {
                        reason = "the code and configuration folders are not in one install folder";
                        return false;
                    }
                    if (!IsProtectedAgainstChange(top.GetAccessControl(), top.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                }
                // The folders above first: a user who may take over one of them could replace everything below it.
                if (!AreParentsProtected(top, stopBefore, trustedSids, out reason)) return false;
                foreach (DirectoryInfo root in flat ? new DirectoryInfo[] { code } : new DirectoryInfo[] { code, config })
                {
                    if (!root.Exists)
                    {
                        missing = true;
                        reason = "'" + root.FullName + "' is missing";
                        return false;
                    }
                    if (!IsTreeProtected(root, trustedSids, out reason)) return false;
                }
                return true;
            }
            catch (DirectoryNotFoundException)
            {
                missing = true;
                reason = "a folder disappeared during the check";
                return false;
            }
            catch (FileNotFoundException)
            {
                missing = true;
                reason = "a file disappeared during the check";
                return false;
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, nothing is started.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        // Tests only: stop folder and trusted identities of the installation check of a test instance (null = the whole chain and
        // TrustedWriterSids, as on a device).
        string installationStopForTest;
        string[] installationTrustedForTest;

        /// <summary>
        /// Called by RunScript before every start, before the file check (IsInstallationProtected). Returns false when nothing may be
        /// started. Applies in both trust modes; Service_FileCheck=Audit is not read here, so it cannot let a start through. A finding
        /// or unreadable rights: log with the reason, event 4005 (Error) with a fixed text. A missing folder or entry (Config during
        /// an update with -ConfigOnly): log only, no security event, so the short moment of the exchange does not flood the event log.
        /// </summary>
        bool CheckInstallationRights(string scriptName)
        {
            bool missing;
            string reason;
            if (IsInstallationProtected(installRoot, configRoot, installationStopForTest, installationTrustedForTest, out missing, out reason)) return true;
            if (missing)
            {
                Log(ReasonTag(ReasonInstallationIncomplete) + "The installation is incomplete (" + reason + "; an update may be running); '" + scriptName + "' was not started.");
                return false;
            }
            Log(ReasonTag(ReasonInstallationUnprotected) + "The installation is not protected: " + reason + "; '" + scriptName + "' was not started.");
            // Fixed text: the reason (it can name the SID of an account and a path) is written to the SelfX log only.
            SecurityEvent(EventFilesChanged, EventLogEntryType.Error, "The SelfX installation folder or a file in it can be changed by normal users, or its rights cannot be read; SelfX actions as SYSTEM are not started (also with Service_FileCheck=Audit). Install SelfX again. See the SelfX log.");
            return false;
        }

        /// <summary>
        /// The root and every file and folder below it with DirectChangeRights. Entries that are links (reparse points) are neither
        /// read nor followed; a root that is a link is refused. Throws when rights or entries cannot be read.
        /// </summary>
        static bool IsTreeProtected(DirectoryInfo root, string[] trustedSids, out string reason)
        {
            reason = "";
            if ((root.Attributes & FileAttributes.ReparsePoint) != 0)
            {
                reason = "'" + root.FullName + "' is a link";
                return false;
            }
            if (!IsProtectedAgainstChange(root.GetAccessControl(), root.FullName, DirectChangeRights, trustedSids, out reason)) return false;
            Stack<DirectoryInfo> folders = new Stack<DirectoryInfo>();
            folders.Push(root);
            while (folders.Count > 0)
            {
                DirectoryInfo folder = folders.Pop();
                foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
                {
                    if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                    DirectoryInfo subfolder = entry as DirectoryInfo;
                    FileSystemSecurity security = subfolder != null ? (FileSystemSecurity)subfolder.GetAccessControl() : ((FileInfo)entry).GetAccessControl();
                    if (!IsProtectedAgainstChange(security, entry.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                    if (subfolder != null) folders.Push(subfolder);
                }
            }
            return true;
        }

        static bool IsProtectedAgainstChange(FileSystemSecurity security, string path, FileSystemRights dangerous, string[] trustedSids, out string reason)
        {
            reason = "";
            foreach (FileSystemAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
            {
                if (rule.AccessControlType != AccessControlType.Allow) continue;
                // A rule that only applies to child items (for example CREATOR OWNER in Program Files) says nothing about this item;
                // the children are checked with their own rights.
                if ((rule.PropagationFlags & PropagationFlags.InheritOnly) != 0) continue;
                if ((rule.FileSystemRights & dangerous) == 0) continue;
                if (Array.IndexOf(trustedSids, rule.IdentityReference.Value) >= 0) continue;
                reason = "'" + path + "' can be changed by normal users (" + rule.IdentityReference.Value + ")";
                return false;
            }
            return true;
        }

        /// <summary>
        /// Run PowerShell under the service identity and log bounded output and completion.
        /// </summary>
        string RunScript(string scriptPath, string scriptName, int timeoutSeconds, string user, bool health = false, string healthFilter = "", string callerSid = null, bool background = false, bool callerIsAdmin = false, string appId = null)
        {
            // N6: no new process while the service stops (it would outlive the job object that was just ended).
            if (stopping)
            {
                Log(ReasonTag(ReasonServiceStopping) + "The service is stopping; '" + scriptName + "' was not started.");
                return "ERROR Service is stopping";
            }
            // PowerShell 7 at its fixed machine-wide location (no PATH search, no user-writable folder). A missing
            // installation fails the action with a clear text instead of running anything else.
            if (health && !dataFolderSafe)
            {
                // Log writes nothing while the data folder is not protected (event 4004 reports it); the line is kept for the list of codes.
                Log(ReasonTag(ReasonDataFolderUnsafe) + "The data folder is not protected; '" + scriptName + "' was not started.");
                return "ERROR Data folder is not protected";
            }
            string powershell = PowerShellPath;
            if (!File.Exists(powershell))
            {
                Log(ReasonTag(ReasonPowerShellMissing) + "PowerShell 7 not found at '" + powershell + "'; '" + scriptName + "' was not started.");
                return "ERROR PowerShell 7 is not installed";
            }
            string unprotectedReason;
            if (!IsPowerShellProtected(powershell, out unprotectedReason))
            {
                Log(ReasonTag(ReasonPowerShellUnprotected) + "PowerShell 7 is not protected: " + unprotectedReason + "; '" + scriptName + "' was not started.");
                SecurityEvent(EventPowerShellUnprotected, EventLogEntryType.Warning, "PowerShell 7 is not protected against changes by normal users: " + unprotectedReason + ". SelfX actions as SYSTEM are not started.");
                return "ERROR PowerShell 7 is not protected";
            }
            FileVersionInfo version = FileVersionInfo.GetVersionInfo(powershell);
            if (version.FileMajorPart < MinimumPowerShellMajor || (version.FileMajorPart == MinimumPowerShellMajor && version.FileMinorPart < MinimumPowerShellMinor))
            {
                Log(ReasonTag(ReasonPowerShellTooOld) + "PowerShell " + version.FileMajorPart + "." + version.FileMinorPart + " found; " + MinimumPowerShellMajor + "." +
                    MinimumPowerShellMinor + " or newer is required; '" + scriptName + "' was not started.");
                return "ERROR Your PowerShell 7 is too old";
            }
            // Time of the rights and file check (trust mode Hash) or the rights and signature check (Signature), for the start line.
            Stopwatch checkWatch = Stopwatch.StartNew();
            // S1: only SYSTEM, Administrators and TrustedInstaller may change the installation. The file check below cannot tell a
            // script that a user exchanged together with its entry in the list from the one of the package.
            if (!CheckInstallationRights(scriptName))
            {
                return "ERROR Installed files are not intact";
            }
            // Scripts and configuration must be exactly what the package contained (trust mode Hash) or what the allowed signer
            // signed (trust mode Signature; the checked files then stay open until the script has ended).
            PinnedFiles pinned;
            if (!CheckInstalledFiles(scriptName, scriptPath, out pinned))
            {
                return "ERROR Installed files are not intact";
            }
            // pinned is set only in trust mode Signature (the checked files stay open), so it tells which check ran.
            string checkNote = (pinned != null ? "signature check " : "file check ") + checkWatch.ElapsedMilliseconds.ToString(CultureInfo.InvariantCulture) + " ms";
            try
            {
                return StartScript(powershell, scriptPath, scriptName, timeoutSeconds, user, health, healthFilter, callerSid, background, callerIsAdmin, appId, checkNote);
            }
            finally
            {
                if (pinned != null) pinned.Dispose();
            }
        }

        /// <summary>
        /// B51: variables of the service environment that change how PowerShell colours or draws its output. They are removed from
        /// every child; NO_COLOR is then set to 1.
        /// </summary>
        static readonly string[] ChildColorVariables = { "TERM", "COLORTERM", "FORCE_COLOR", "CLICOLOR_FORCE", "NO_COLOR" };

        /// <summary>
        /// B48: removes every variable whose name starts with ServiceVariablePrefix (any case; names of the environment are not case
        /// sensitive on Windows) from the environment of a child. Names are collected first: the dictionary must not change while it
        /// is read.
        /// </summary>
        static void RemoveServiceVariables(System.Collections.Specialized.StringDictionary variables)
        {
            List<string> names = new List<string>();
            foreach (string name in variables.Keys)
            {
                if (name != null && name.StartsWith(ServiceVariablePrefix, StringComparison.OrdinalIgnoreCase)) names.Add(name);
            }
            foreach (string name in names)
            {
                variables.Remove(name);
            }
        }

        /// <summary>
        /// The second half of RunScript: starts PowerShell with the checked script, waits for the end or the timeout and
        /// returns the protocol answer. Every run gets a new run ID (NewRunId); it is in the start and end line of the log, in the
        /// events 4010-4012 and, for an action (not HEALTH, not the background check), in the answer: "DONE <code> <run id>" or
        /// "TIMEOUT <run id>". checkNote is the time of the checks of RunScript ("file check 12 ms"), null when there was none.
        /// </summary>
        string StartScript(string powershell, string scriptPath, string scriptName, int timeoutSeconds, string user, bool health, string healthFilter, string callerSid, bool background, bool callerIsAdmin, string appId, string checkNote)
        {
            string runId = NewRunId();
            // R6a: the job object of this run, before anything starts. Without it nothing starts (fail closed): processes of the
            // script could not be ended at a timeout or a stop.
            bool refusedStopping;
            ChildJob runJob = OpenRunJob(out refusedStopping);
            if (runJob == null)
            {
                if (refusedStopping)
                {
                    Log(ReasonTag(ReasonServiceStopping) + "The service is stopping; '" + scriptName + "' was not started (run " + runId + ").");
                    return "ERROR Service is stopping";
                }
                Log(ReasonTag(ReasonJobUnavailable) + "The job object for run " + runId + " could not be created; '" + scriptName + "' was not started.");
                return JobUnavailableAnswer;
            }
            try
            {
                return StartScriptInJob(runJob, runId, powershell, scriptPath, scriptName, timeoutSeconds, user, health, healthFilter, callerSid, background, callerIsAdmin, appId, checkNote);
            }
            finally
            {
                // Removes the job from the list and closes it; KILL_ON_JOB_CLOSE ends whatever might still be in it.
                CloseRunJob(runJob);
            }
        }

        /// <summary>
        /// StartScript after the job object of the run exists: starts PowerShell, puts it into the job, waits for the end or the
        /// timeout and returns the protocol answer.
        /// </summary>
        string StartScriptInJob(ChildJob runJob, string runId, string powershell, string scriptPath, string scriptName, int timeoutSeconds, string user, bool health, string healthFilter, string callerSid, bool background, bool callerIsAdmin, string appId, string checkNote)
        {
            // Health runs also update the status cache; the path contains no quotes.
            ProcessStartInfo startInfo = new ProcessStartInfo(powershell,
                "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + scriptPath + "\"" +
                (health ? " -Collect" + healthFilter + " -CacheFile \"" + cacheFile + "\"" : ""));
            startInfo.UseShellExecute = false;
            startInfo.CreateNoWindow = true;
            startInfo.RedirectStandardOutput = true;
            startInfo.RedirectStandardError = true;
            if (health)
            {
                startInfo.StandardOutputEncoding = Encoding.UTF8;
                startInfo.StandardErrorEncoding = Encoding.UTF8;
            }
            startInfo.WorkingDirectory = health ? installRoot : scriptsRoot;
            // Only machine-wide module folders: the module path of the service environment is not trusted for SYSTEM.
            startInfo.EnvironmentVariables["PSModulePath"] = Path.Combine(Path.GetDirectoryName(powershell), "Modules") + ";" +
                Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\Modules");
            startInfo.EnvironmentVariables["POWERSHELL_TELEMETRY_OPTOUT"] = "1";
            startInfo.EnvironmentVariables["POWERSHELL_UPDATECHECK"] = "Off";
            // B51: plain text in the log. PowerShell 7 colours its own output (errors, warnings, formatting) with ANSI sequences;
            // NO_COLOR makes it render as PlainText (about_ANSI_Terminals). This does not cover a native program that a script
            // starts: it inherits NO_COLOR, and only one that respects it writes without colour. Colour variables of the service
            // environment are not trusted and removed first. The escape character of any output is still replaced in the log
            // (CleanLogLine): this only makes the text readable, it is not the protection.
            foreach (string colorVariable in ChildColorVariables)
            {
                startInfo.EnvironmentVariables.Remove(colorVariable);
            }
            startInfo.EnvironmentVariables["NO_COLOR"] = "1";
            // Remove every inherited SELFX_* value (B48), so only values set below reach the script: a SID read from the client token,
            // the app ID of the own reading of the IME cache and the run ID of this start.
            RemoveServiceVariables(startInfo.EnvironmentVariables);
            // B48: the run ID of this start for the script log, for every start (RUN, APPRETRY, HEALTH, background check). It comes
            // from NewRunId above; the check of its form only guards this place against a later change. Without the fixed form the
            // script log gets no run ID; the start goes on (the ID grants nothing), and one line without the value says why.
            if (RunIdPattern.IsMatch(runId))
            {
                startInfo.EnvironmentVariables[RunIdVariable] = runId;
            }
            else
            {
                Log("Warning: the run ID does not have the fixed form; the script log gets none.");
            }
            // The app of APPRETRY: only the ID that the service read itself from the IME cache, and only for an action; every other start
            // (RUN, health, background) has no value, also not an inherited one.
            if (!health && appId != null && AppIdPattern.IsMatch(appId))
            {
                startInfo.EnvironmentVariables[AppIdVariable] = appId;
            }
            // R1: debug mode is decided once at the start of a run: its end during the run changes neither SELFX_DEBUG nor the run file
            // of this run. The fixed value 1, set after every inherited SELFX_* variable was removed above, so a SELFX_DEBUG of the service
            // environment never reaches a script. The background check never gets it (it runs every interval and would fill the logs).
            bool debug = !background && IsDebugActive();
            if (debug)
            {
                startInfo.EnvironmentVariables[DebugVariable] = DebugVariableValue;
            }
            // A run file only for an action (RUN, APPRETRY), not for HEALTH: the answer of HEALTH is the status JSON.
            StringBuilder runOutput = debug && !health ? new StringBuilder() : null;
            bool runOutputCut = false;
            if (!health && callerSid != null)
            {
                startInfo.EnvironmentVariables["SELFX_CALLER_SID"] = callerSid;
                // 1 only for an elevated administrator (read from the client token); scripts treat anything else as a normal user.
                startInfo.EnvironmentVariables["SELFX_CALLER_ADMIN"] = callerIsAdmin ? "1" : "0";
            }

            StringBuilder output = new StringBuilder();
            bool outputOverflow = false;
            object outputLock = new object();
            // S2: each redirected stream sends a null line when it is closed (all write handles, also inherited ones, are gone).
            // Both nulls set streamsClosed; after readingStopped nothing is added or signalled any more.
            bool outputClosed = false;
            bool errorClosed = false;
            bool readingStopped = false;
            ManualResetEventSlim streamsClosed = new ManualResetEventSlim(false);
            Action<string, bool> collectLine = delegate(string data, bool isError)
            {
                lock (outputLock)
                {
                    if (readingStopped) return;
                    if (data == null)
                    {
                        if (isError) errorClosed = true; else outputClosed = true;
                        if (outputClosed && errorClosed) streamsClosed.Set();
                        return;
                    }
                    if (output.Length + data.Length + Environment.NewLine.Length <= MaxOutputLength)
                    {
                        output.AppendLine(data);
                    }
                    else { outputOverflow = true; }
                    // R1: the run file keeps both streams apart (out / err) and in their order, up to the size of a run file.
                    if (runOutput != null)
                    {
                        if (runOutput.Length + data.Length + 5 <= MaxRunFileBytes) runOutput.Append(isError ? "err " : "out ").Append(data).Append('\n');
                        else runOutputCut = true;
                    }
                }
            };
            DataReceivedEventHandler collectOutput = delegate(object sender, DataReceivedEventArgs e) { collectLine(e.Data, false); };
            DataReceivedEventHandler collectError = delegate(object sender, DataReceivedEventArgs e) { collectLine(e.Data, true); };
            bool outputStillOpen = false;

            if (!background)
            {
                Log("Start '" + scriptName + "' for " + LogSid(callerSid) + " requested by " + user + " (timeout " + timeoutSeconds + " s, run " + runId +
                    (string.IsNullOrEmpty(checkNote) ? "" : ", " + checkNote) + ").");
            }
            // Events 4010-4012 for System actions (RUN, also a remediation); health runs only report rows that changed to Error (4013).
            // The script name is the checked file name of the catalog; the SID only with EventLog_CallerSid = True.
            string eventSid = health ? EventNoValue : EventCallerSid(callerSid);
            if (!health)
            {
                WriteEventRecord(EventActionStarted, EventLogEntryType.Information,
                    ActionEventFields(EventActionStarted, scriptName, null, null, 0, eventSid, callerIsAdmin, runId));
            }
            Stopwatch watch = Stopwatch.StartNew();
            DateTime runStartedUtc = DateTime.UtcNow;
            // R1: writes the run file of this run once (debug mode, action only); never throws.
            // R6a: processes of the run that the service ended after PowerShell had ended (R33); 0 = none.
            int descendantsEnded = 0;
            Action<string, long, long> finishRunFile = delegate(string runResult, long startMs, long timeMs)
            {
                if (runOutput == null) return;
                string collected;
                bool cut;
                lock (outputLock) { readingStopped = true; collected = runOutput.ToString(); cut = runOutputCut; }
                WriteRunFile(runId, scriptName, callerSid, callerIsAdmin, runStartedUtc, runResult, checkNote, startMs, timeMs, collected, cut, descendantsEnded);
                runOutput = null;
            };
            // Time of Process.Start (creating the process) and run time from the start to the end of PowerShell, in milliseconds.
            long processStartMs = 0;
            long runTimeMs = 0;
            string result;
            using (Process process = new Process())
            {
                process.StartInfo = startInfo;
                process.OutputDataReceived += collectOutput;
                process.ErrorDataReceived += collectError;
                try
                {
                    process.Start();
                }
                catch (Exception)
                {
                    if (!health)
                    {
                        WriteEventRecord(EventActionFailed, EventLogEntryType.Error,
                            ActionEventFields(EventActionFailed, scriptName, "StartError", EventNoValue, (long)watch.Elapsed.TotalSeconds, eventSid, callerIsAdmin, runId));
                    }
                    Log("Run " + runId + " of '" + scriptName + "': PowerShell could not be started (after " + watch.ElapsedMilliseconds.ToString(CultureInfo.InvariantCulture) + " ms).");
                    finishRunFile("StartError", watch.ElapsedMilliseconds, 0);
                    throw;
                }
                processStartMs = watch.ElapsedMilliseconds;
                // R6a: into the job of the run first, before anything else. Until this call a process that PowerShell starts would not
                // be in the job; PowerShell needs far longer before the first line of the script runs (measured, docs\Architecture.md,
                // section "Job object per run"). A PowerShell that cannot join is ended and the run fails (fail closed).
                if (!AttachToJob(runJob, process))
                {
                    bool joinStopping = stopping;
                    bool joinEnded = HasEnded(process);
                    if (!EndChild(process, null))
                    {
                        Log("Run " + runId + " of '" + scriptName + "': PowerShell could not be ended after it could not join the job object; it may still run (process " + process.Id.ToString(CultureInfo.InvariantCulture) + ").");
                    }
                    if (!health)
                    {
                        WriteEventRecord(EventActionFailed, EventLogEntryType.Error,
                            ActionEventFields(EventActionFailed, scriptName, "StartError", EventNoValue, (long)watch.Elapsed.TotalSeconds, eventSid, callerIsAdmin, runId));
                    }
                    Log(joinStopping
                        ? ReasonTag(ReasonServiceStopping) + "Run " + runId + " of '" + scriptName + "' was ended because the service is stopping."
                        : ReasonTag(ReasonJobUnavailable) + "Run " + runId + " of '" + scriptName + "': PowerShell could not join the job object" + (joinEnded ? " (it had already ended)" : "") + "; the run was ended.");
                    finishRunFile("StartError", watch.ElapsedMilliseconds, 0);
                    return joinStopping ? "ERROR Service is stopping" : JobUnavailableAnswer;
                }
                // B47: only the network script keeps SeLoadDriverPrivilege. Removed right after the start (and the join). The privilege
                // is present but disabled in the token of the service and therefore of the child (measured on Windows 11 26H2,
                // attributes 0): until the removal, pwsh would have to enable it itself, and no line of the checked script runs that early.
                if (!ApplyChildPrivilegeRule(process, scriptName, health, LoadDriverPrivilege))
                {
                    bool ended = HasEnded(process);
                    if (!EndChild(process, runJob))
                    {
                        Log("Run " + runId + " of '" + scriptName + "': PowerShell could not be ended after the failed removal of " + LoadDriverPrivilege + "; it may still run (process " + process.Id.ToString(CultureInfo.InvariantCulture) + ").");
                    }
                    if (!health)
                    {
                        WriteEventRecord(EventActionFailed, EventLogEntryType.Error,
                            ActionEventFields(EventActionFailed, scriptName, ended ? "StartError" : PrivilegeErrorResult, EventNoValue, (long)watch.Elapsed.TotalSeconds, eventSid, callerIsAdmin, runId));
                    }
                    Log(ended
                        ? "Run " + runId + " of '" + scriptName + "': PowerShell ended before " + LoadDriverPrivilege + " could be removed; the run failed."
                        : "Run " + runId + " of '" + scriptName + "': " + LoadDriverPrivilege + " could not be removed from PowerShell; the run was ended.");
                    finishRunFile(ended ? "StartError" : PrivilegeErrorResult, watch.ElapsedMilliseconds, 0);
                    throw new InvalidOperationException(LoadDriverPrivilege + " could not be removed from the child process.");
                }
                if (background)
                {
                    // Background checks must not slow down the user's work.
                    try { process.PriorityClass = ProcessPriorityClass.BelowNormal; } catch { }
                }
                // Drain both redirected streams asynchronously to avoid pipe-buffer deadlocks.
                process.BeginOutputReadLine();
                process.BeginErrorReadLine();

                if (!process.WaitForExit(timeoutSeconds * 1000))
                {
                    runTimeMs = watch.ElapsedMilliseconds - processStartMs;
                    // R6a: the job ends PowerShell and every process it started, also one whose parent has already ended.
                    if (!EndChild(process, runJob))
                    {
                        Log("Run " + runId + " of '" + scriptName + "': PowerShell did not end after the timeout (process " + process.Id.ToString(CultureInfo.InvariantCulture) + ").");
                    }
                    result = "TIMEOUT";
                }
                else
                {
                    runTimeMs = watch.ElapsedMilliseconds - processStartMs;
                    // R6a: no project script leaves a process running as SYSTEM (a service or a scheduled task it starts belongs to the
                    // Service Control Manager or the Task Scheduler, not to the job). What still runs in the job after the short settle
                    // time is ended. The result stays the exit code; the log line has R33 and the run ID, the end line the number.
                    int left = CountAfterSettle(runJob);
                    if (left > 0)
                    {
                        runJob.Terminate();
                        descendantsEnded = left;
                        Log(ReasonTag(ReasonDescendantsEnded) + "Run " + runId + " of '" + scriptName + "': " + left.ToString(CultureInfo.InvariantCulture) +
                            " process(es) of the run still ran after PowerShell had ended; the service ended them (job object).");
                    }
                    else if (left < 0 && stopping)
                    {
                        // R6a-R: the stop ended the job (EndRunJobs) and with it PowerShell. Answer, result and event stay as they are.
                        Log(ReasonTag(ReasonServiceStopping) + "Run " + runId + " of '" + scriptName + "' was ended because the service is stopping.");
                    }
                    else if (left < 0)
                    {
                        // The count cannot be read: end the job anyway (fail closed); nothing is claimed about processes.
                        runJob.Terminate();
                        Log("Run " + runId + " of '" + scriptName + "': the processes of the job object could not be counted after PowerShell had ended; the job was ended.");
                    }
                    // Finish the asynchronous output callbacks before the captured output is read. WaitForExit() without a limit
                    // would wait for the end of both streams, which a process started by the script can delay without end (S2).
                    // The null line of each stream is its last callback, so streamsClosed means all output has been handled.
                    if (!streamsClosed.Wait(OutputDrainTimeoutMs))
                    {
                        outputStillOpen = true;
                        try { process.CancelOutputRead(); } catch (InvalidOperationException) { }
                        try { process.CancelErrorRead(); } catch (InvalidOperationException) { }
                    }
                    result = "DONE " + process.ExitCode;
                }
                // Late callbacks (after a timeout or a stopped read) change nothing any more.
                lock (outputLock) { readingStopped = true; }
            }
            if (outputStillOpen)
            {
                Log("Output of '" + scriptName + "' is still open " + (OutputDrainTimeoutMs / 1000) + " s after PowerShell ended (a process started by the script may hold it); reading stopped, the output collected until then is used and the exit code is the result.");
            }

            string text;
            lock (outputLock)
            {
                text = output.ToString().Trim();
            }
            long seconds = (long)watch.Elapsed.TotalSeconds;
            if (health)
            {
                if (result == "DONE 0" && !outputOverflow)
                {
                    ReportHealthChanges(text);
                    // Event 4014 from the own reading of the IME cache (not from the JSON of the script).
                    ReportAppFailures();
                    // Only a full collection describes the whole device (a single check has only its own rows).
                    if (string.IsNullOrEmpty(healthFilter))
                    {
                        WriteInventory(text);
                        Interlocked.Exchange(ref lastFullHealthTicks, DateTime.UtcNow.Ticks);
                    }
                }
            }
            else if (result == "DONE 0")
            {
                WriteEventRecord(EventActionSucceeded, EventLogEntryType.Information,
                    ActionEventFields(EventActionSucceeded, scriptName, "ExitCode", "0", seconds, eventSid, callerIsAdmin, runId));
            }
            else
            {
                bool timeout = result == "TIMEOUT";
                WriteEventRecord(EventActionFailed, timeout ? EventLogEntryType.Error : EventLogEntryType.Warning,
                    ActionEventFields(EventActionFailed, scriptName, timeout ? "Timeout" : "ExitCode",
                        timeout ? EventNoValue : result.Substring("DONE ".Length), seconds, eventSid, callerIsAdmin, runId));
            }
            // Times of the run in milliseconds: the checks of RunScript (in the start line), process start, run time.
            string times = "run " + runId + (string.IsNullOrEmpty(checkNote) ? "" : ", " + checkNote) +
                ", process start " + processStartMs.ToString(CultureInfo.InvariantCulture) + " ms, run time " + runTimeMs.ToString(CultureInfo.InvariantCulture) + " ms" +
                // R6a-R: the end line (and the summary of the background check) names R33 with the number, so a reader of the end
                // line alone (the report of the own actions) sees it too.
                (descendantsEnded > 0 ? ", " + ReasonDescendantsEnded + ": " + descendantsEnded.ToString(CultureInfo.InvariantCulture) + " processes ended" : "");
            finishRunFile(result, processStartMs, runTimeMs);
            if (background)
            {
                // Only a summary: the result is in the status cache and would fill the log every interval.
                Log("Background health check: " + result + " after " + (int)watch.Elapsed.TotalSeconds + " s (" + times + ").");
                return result;
            }
            // D1: the output follows the end line, one cleaned and indented line per output line. The JSON of a successful health run is
            // the answer and the status cache; it is not copied into the log.
            string endLine = "End '" + scriptName + "' for " + LogSid(callerSid) + " requested by " + user + ": " + result + " after " + (int)watch.Elapsed.TotalSeconds + " s (" + times + ").";
            if (health && result == "DONE 0" && !outputOverflow)
            {
                Log(endLine + (text.Length > 0 ? " Status data: " + text.Length + " characters." : ""));
            }
            else
            {
                LogWithOutput(endLine, text, outputOverflow);
            }
            if (health && result == "DONE 0")
            {
                if (outputOverflow) return "ERROR Health response exceeds size limit";
                return "HEALTH " + Convert.ToBase64String(Encoding.UTF8.GetBytes(text));
            }
            // HEALTH answers stay as they were (the run ID is in the log only); an action answer carries the run ID at the end.
            if (health) return result;
            return result + " " + runId;
        }

        /// <summary>
        /// Return the cached health result: STATUS &lt;time UTC|NONE&gt; &lt;interval minutes&gt; &lt;state&gt; &lt;base64 JSON|-&gt;.
        /// </summary>
        string GetStatusResponse()
        {
            string state = backgroundState;
            string prefix = "STATUS ";
            string suffix = " " + backgroundInterval.ToString(CultureInfo.InvariantCulture) + " " + state + " ";
            if (!dataFolderSafe) return prefix + "NONE" + suffix + "-";
            for (int attempt = 0; attempt < 3; attempt++)
            {
                try
                {
                    if (!File.Exists(cacheFile)) return prefix + "NONE" + suffix + "-";
                    DateTime written = File.GetLastWriteTimeUtc(cacheFile);
                    byte[] bytes = File.ReadAllBytes(cacheFile);
                    if (bytes.Length == 0 || bytes.Length > MaxCacheLength) return prefix + "NONE" + suffix + "-";
                    return prefix + written.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture) + suffix + Convert.ToBase64String(bytes);
                }
                catch (IOException)
                {
                    // The cache is replaced by a rename; retry once it is complete.
                    Thread.Sleep(100);
                }
            }
            return "ERROR Status cache not readable";
        }

        /// <summary>
        /// Read the Background element of Health_Config.xml; missing or invalid values use the defaults.
        /// </summary>
        BackgroundSettings ReadBackgroundSettings()
        {
            BackgroundSettings result = new BackgroundSettings();
            try
            {
                string healthConfig = GetConfigFilePath("Health_Config.xml");
                if (!File.Exists(healthConfig)) return result;
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(healthConfig, settings)) { document.Load(reader); }
                XmlElement node = document.SelectSingleNode("/HealthConfig/Background") as XmlElement;
                if (node == null) return result;
                int value;
                if (node.HasAttribute("Enabled")) result.Enabled = !string.Equals(node.GetAttribute("Enabled"), "false", StringComparison.OrdinalIgnoreCase);
                if (node.HasAttribute("PauseOnBattery")) result.PauseOnBattery = !string.Equals(node.GetAttribute("PauseOnBattery"), "false", StringComparison.OrdinalIgnoreCase);
                if (int.TryParse(node.GetAttribute("IntervalMinutes"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 5 && value <= 1440) result.IntervalMinutes = value;
                if (int.TryParse(node.GetAttribute("MaxCpuPercent"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 10 && value <= 100) result.MaxCpuPercent = value;
                if (int.TryParse(node.GetAttribute("StartDelaySeconds"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 0 && value <= 3600) result.StartDelaySeconds = value;
            }
            catch (Exception ex)
            {
                LogBackgroundNote("Background settings not readable, defaults are used: " + ex.Message);
            }
            return result;
        }

        /// <summary>
        /// True when the device runs on battery (AC line offline).
        /// </summary>
        static bool IsOnBattery()
        {
            SystemPowerStatus status;
            return GetSystemPowerStatus(out status) && status.ACLineStatus == 0;
        }

        /// <summary>
        /// Processor load in percent over one second, or 0 when it cannot be measured.
        /// </summary>
        int GetCpuPercent()
        {
            long idle1, kernel1, user1, idle2, kernel2, user2;
            if (!GetSystemTimes(out idle1, out kernel1, out user1)) return 0;
            if (stopEvent.WaitOne(1000)) return 0;
            if (!GetSystemTimes(out idle2, out kernel2, out user2)) return 0;
            // Kernel time includes idle time.
            long total = (kernel2 - kernel1) + (user2 - user1);
            if (total <= 0) return 0;
            return (int)Math.Round(100.0 * (total - (idle2 - idle1)) / total);
        }

        /// <summary>
        /// Log a background note only when it differs from the previous one (no repeated lines every minute).
        /// </summary>
        void LogBackgroundNote(string note)
        {
            if (note == lastBackgroundNote) return;
            lastBackgroundNote = note;
            Log(note);
        }

        /// <summary>
        /// The time from which the interval of the background check counts: the latest of the last background start, the end of the last
        /// full health run of this process (background or a full HEALTH request) and the time of the status cache at the start of the
        /// service. A single check is not among them. A time of the cache in the future counts as now (the check is then due one interval
        /// later, not only at that time).
        /// </summary>
        static DateTime GetLastFullCheck(DateTime lastBackgroundAttempt, DateTime lastFullRun, DateTime cacheAtStart, DateTime now)
        {
            if (cacheAtStart > now) cacheAtStart = now;
            DateTime last = lastBackgroundAttempt;
            if (lastFullRun > last) last = lastFullRun;
            if (cacheAtStart > last) last = cacheAtStart;
            return last;
        }

        /// <summary>R6b-R6: the background check is due one interval after the last full check (GetLastFullCheck).</summary>
        static bool IsBackgroundCheckDue(DateTime last, DateTime now, int intervalMinutes)
        {
            return now - last >= TimeSpan.FromMinutes(intervalMinutes);
        }

        /// <summary>
        /// R6b-R6: says once after the start of the service why the background check does not run yet, with the time of the next check. Only
        /// until the first background run of this service process; afterwards the interval is normal and the line is not written again.
        /// "last" is the last full check (GetLastFullCheck): a full run of this process or, after the start, the time of the status cache.
        /// </summary>
        void NoteBackgroundNotDue(DateTime last, int intervalMinutes)
        {
            if (backgroundRunStarted) return;
            LogBackgroundNote("Background health check not due yet: last full check " + last.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture) +
                " UTC (a full check of a user or the status cache at the start), next check at the earliest " + last.AddMinutes(intervalMinutes).ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture) +
                " UTC (every " + intervalMinutes + " minutes).");
        }

        /// <summary>
        /// Run the full health collection at the configured interval while the device is idle enough.
        /// </summary>
        void BackgroundLoop()
        {
            BackgroundSettings settings = ReadBackgroundSettings();
            // STATUS reports the configured interval and state already before the first run.
            backgroundInterval = settings.Enabled ? settings.IntervalMinutes : 0;
            backgroundState = !settings.Enabled ? "Disabled" : (settings.PauseOnBattery && IsOnBattery() ? "Battery" : "Active");
            // The time of the status cache counts once, as the last full check before the start: a restart does not start a check at
            // once when the last one is recent. After that only full runs count (a single check of a user would otherwise delay the
            // background check for as long as users check single rows).
            DateTime cacheAtStart = DateTime.MinValue;
            try { if (dataFolderSafe && !IsLinkOrFolder(cacheFile) && File.Exists(cacheFile)) cacheAtStart = File.GetLastWriteTimeUtc(cacheFile); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            if (stopEvent.WaitOne(TimeSpan.FromSeconds(settings.StartDelaySeconds))) return;
            while (!stopping)
            {
                TimeSpan wait = TimeSpan.FromSeconds(60);
                // Log housekeeping once a day, also when the background checks are disabled or paused.
                if (DateTime.UtcNow - lastHousekeeping >= TimeSpan.FromHours(24))
                {
                    lastHousekeeping = DateTime.UtcNow;
                    VerifyDataFolder();
                    CleanupLogs();
                    CleanupReports();
                    // R1: run files of debug mode (14 days, 200 files), also after debug mode has ended.
                    CleanupRunFiles(MaxRunFiles);
                }
                try
                {
                    settings = ReadBackgroundSettings();
                    bool healthOff = ReadHealthAccess() == HealthAccess.Off;
                    backgroundInterval = settings.Enabled && !healthOff ? settings.IntervalMinutes : 0;
                    if (healthOff)
                    {
                        // Mode TerminalServer with TerminalServer_Health Off: no checks and no status cache; Background Enabled
                        // is ignored. The housekeeping above still runs.
                        backgroundState = "Disabled";
                        LogBackgroundNote("Background health checks are off: terminal server (mode TerminalServer) with TerminalServer_Health Off.");
                    }
                    else if (!settings.Enabled)
                    {
                        backgroundState = "Disabled";
                        LogBackgroundNote("Background health checks are disabled in Health_Config.xml.");
                    }
                    else if (settings.PauseOnBattery && IsOnBattery())
                    {
                        backgroundState = "Battery";
                        LogBackgroundNote("Background health checks paused: the device runs on battery.");
                    }
                    else
                    {
                        backgroundState = "Active";
                        DateTime last = GetLastFullCheck(lastBackgroundAttempt, new DateTime(Interlocked.Read(ref lastFullHealthTicks), DateTimeKind.Utc), cacheAtStart, DateTime.UtcNow);
                        if (!IsBackgroundCheckDue(last, DateTime.UtcNow, settings.IntervalMinutes))
                        {
                            // R6b: say once why nothing runs after a start (the status cache is younger than the interval); R6b-R6: only until
                            // the first background run of this process.
                            NoteBackgroundNotDue(last, settings.IntervalMinutes);
                        }
                        else
                        {
                            string postpone = null;
                            int cpu = settings.MaxCpuPercent < 100 ? GetCpuPercent() : 0;
                            if (stopping) return;
                            if (cpu > settings.MaxCpuPercent) postpone = "processor load " + cpu + " %";
                            else if (runLock.CurrentCount == 0) postpone = "a repair is running";
                            else if (!healthLock.Wait(0)) postpone = "a health check is running";
                            if (postpone == null)
                            {
                                try
                                {
                                    lastBackgroundAttempt = DateTime.UtcNow;
                                    backgroundRunStarted = true;
                                    string healthScript = Path.Combine(installRoot, "HealthStatus.ps1");
                                    if (File.Exists(healthScript))
                                    {
                                        LogBackgroundNote("Background health checks active (every " + settings.IntervalMinutes + " minutes).");
                                        RunScript(healthScript, "HealthStatus.ps1", HealthTimeoutSeconds, "background", true, "", null, true);
                                    }
                                }
                                finally { healthLock.Release(); }
                            }
                            else
                            {
                                LogBackgroundNote("Background health check postponed: " + postpone + ".");
                                wait = TimeSpan.FromSeconds(120);
                            }
                        }
                    }
                }
                catch (Exception ex)
                {
                    Log("Background health check error: " + ex.Message);
                }
                if (stopEvent.WaitOne(wait)) return;
            }
        }

        /// <summary>
        /// Days to keep log files: Log_Retention_Days of Tool_Config.xml (1-3650), default 90.
        /// </summary>
        int ReadLogRetentionDays()
        {
            // R4: Log_Retention_Days of the policy (1-3650, checked when it is read) comes before the file.
            int policyDays = ReadCurrentPolicy().LogRetentionDays;
            if (policyDays > 0) return policyDays;
            try
            {
                string toolConfig = GetConfigFilePath("Tool_Config.xml");
                if (!File.Exists(toolConfig)) return DefaultLogRetentionDays;
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(toolConfig, settings)) { document.Load(reader); }
                XmlNode node = document.SelectSingleNode("/GUI_Config/Log_Retention_Days");
                int value;
                if (node != null && int.TryParse(node.InnerText.Trim(), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 1 && value <= 3650) return value;
            }
            catch (Exception ex)
            {
                Log("Log retention not readable, " + DefaultLogRetentionDays + " days are used: " + ex.Message);
            }
            return DefaultLogRetentionDays;
        }

        // R1: the identities that may hold rights on Logs\Runs (the rights of Logs: SYSTEM and Administrators only, inherited).
        static readonly string[] RunFolderSids = { "S-1-5-18", "S-1-5-32-544" };
        static readonly Regex RunFileNamePattern = new Regex(@"^[0-9]{8}T[0-9]{6}Z-[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}-[A-Za-z0-9_\-\.]{1,100}\.log\z", RegexOptions.CultureInvariant);
        /// <summary>
        /// R2-R: the SID of the caller for a log line of an action, written BEFORE the account name so that no name and no text of a
        /// request can stand in front of it; "-" when the token gave no SID in the fixed form. The report of "Send device logs" assigns
        /// the own actions of a user only by this SID (never by the name, which another account can carry later).
        /// </summary>
        static string LogSid(string callerSid)
        {
            return callerSid != null && SidFormPattern.IsMatch(callerSid) ? callerSid : EventNoValue;
        }

        static readonly Regex SidFormPattern = new Regex(@"^S-1-[0-9]+(-[0-9]+){1,14}\z", RegexOptions.CultureInvariant);
        // The last problem of Logs\Runs that was logged, so a lasting problem is logged once.
        string runFolderProblemLogged;

        /// <summary>
        /// R1: Logs\Runs, created when missing (it inherits the rights of Logs). Returns null when the data folder is not safe or the
        /// folder is a link, has an owner outside SYSTEM, Administrators and the service account, or gives any other identity a right
        /// (also read: run files hold the output of SYSTEM scripts and the SID of the caller). Nothing is written then.
        /// </summary>
        string PrepareRunFolder(bool create)
        {
            if (!dataFolderSafe) return null;
            string folder = Path.Combine(logDirectory, RunFolderName);
            string problem = null;
            try
            {
                if (create) Directory.CreateDirectory(folder);
                DirectoryInfo info = new DirectoryInfo(folder);
                if (!info.Exists) return null;
                if ((info.Attributes & FileAttributes.ReparsePoint) != 0) problem = "the folder is a link";
                else
                {
                    DirectorySecurity security = info.GetAccessControl(AccessControlSections.Owner | AccessControlSections.Access);
                    SecurityIdentifier owner = security.GetOwner(typeof(SecurityIdentifier)) as SecurityIdentifier;
                    string current = WindowsIdentity.GetCurrent().User.Value;
                    if (owner == null || (owner.Value != current && Array.IndexOf(TrustedOwnerSids, owner.Value) < 0)) problem = "the folder is owned by an account that is not trusted";
                    else
                    {
                        foreach (FileSystemAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
                        {
                            if (rule.AccessControlType != AccessControlType.Allow) continue;
                            string sid = rule.IdentityReference.Value;
                            if (sid == current || Array.IndexOf(RunFolderSids, sid) >= 0) continue;
                            problem = "the folder gives " + sid + " a right";
                            break;
                        }
                    }
                }
            }
            catch (Exception ex)
            {
                problem = "the folder cannot be checked (" + ex.GetType().Name + ")";
            }
            if (problem != runFolderProblemLogged)
            {
                runFolderProblemLogged = problem;
                if (problem != null) Log("Debug mode: no run file is written to Logs\\" + RunFolderName + " (" + problem + ").");
            }
            return problem == null ? folder : null;
        }

        /// <summary>
        /// R1: deletes run files older than MaxRunFileDays and the oldest beyond keep (SafeTree.CleanRunFiles, link-safe). Called before
        /// every new run file (keep = MaxRunFiles - 1) and by the daily housekeeping (keep = MaxRunFiles), also when debug mode is off.
        /// </summary>
        public int CleanupRunFiles(int keep)
        {
            string folder = PrepareRunFolder(false);
            if (folder == null) return 0;
            DateTime now = debugClockForTest ?? DateTime.UtcNow;
            int removed = SafeTree.CleanRunFiles(folder, now.AddDays(-MaxRunFileDays), keep);
            if (removed < 0) Log("Debug mode: Logs\\" + RunFolderName + " could not be cleaned (not a real folder at its path).");
            return removed;
        }

        /// <summary>
        /// R1: cuts text so that its UTF-8 form has at most maxBytes bytes (never inside a surrogate pair). Returns the text unchanged
        /// when it fits.
        /// </summary>
        static string CutToUtf8Bytes(string text, int maxBytes)
        {
            if (Encoding.UTF8.GetByteCount(text) <= maxBytes) return text;
            int bytes = 0;
            int index = 0;
            while (index < text.Length)
            {
                int length = char.IsHighSurrogate(text[index]) && index + 1 < text.Length && char.IsLowSurrogate(text[index + 1]) ? 2 : 1;
                int size = Encoding.UTF8.GetByteCount(text.ToCharArray(index, length));
                if (bytes + size > maxBytes) break;
                bytes += size;
                index += length;
            }
            return text.Substring(0, index);
        }

        /// <summary>
        /// R1: the run file of one action in debug mode: Logs\Runs\&lt;start yyyyMMddTHHmmssZ&gt;-&lt;run id&gt;-&lt;script&gt;.log. The name
        /// comes from values of the service only (start time, run ID of NewRunId, the checked script name of the catalog); it is checked
        /// against RunFileNamePattern before use. Content: run ID, script, caller SID (only in the form of a SID), elevated, times,
        /// result, the checks of RunScript, and every output line with "out" or "err", each line cleaned like the service log
        /// (CleanLogLine: control characters, ESC, U+0085, U+2028 and U+2029 become '?') and indented, so no output can fake a line of
        /// the header. At most MaxRunFileBytes (UTF-8 with byte order mark); a cut file says so in its last line. FileMode.CreateNew
        /// (an existing file or link is never opened). Never throws; a failure is one log line.
        /// </summary>
        void WriteRunFile(string runId, string scriptName, string callerSid, bool callerIsAdmin, DateTime startedUtc, string result, string checkNote,
            long processStartMs, long runTimeMs, string output, bool outputCut, int descendantsEnded = 0)
        {
            try
            {
                string script = Path.GetFileNameWithoutExtension(scriptName ?? "");
                string name = startedUtc.ToString("yyyyMMdd'T'HHmmss'Z'", CultureInfo.InvariantCulture) + "-" + runId + "-" + script + ".log";
                if (!RunFileNamePattern.IsMatch(name)) { Log("Debug mode: run " + runId + " has no run file (the name does not have the fixed form)."); return; }
                string folder = PrepareRunFolder(true);
                if (folder == null) return;
                CleanupRunFiles(MaxRunFiles - 1);
                DateTime ended = DateTime.UtcNow;
                StringBuilder text = new StringBuilder();
                text.Append("SelfX run file (debug mode)\r\n");
                text.Append("Run ID: ").Append(runId).Append("\r\n");
                text.Append("Script: ").Append(scriptName).Append("\r\n");
                text.Append("Caller SID: ").Append(callerSid != null && SidFormPattern.IsMatch(callerSid) ? callerSid : EventNoValue).Append("\r\n");
                text.Append("Caller elevated: ").Append(callerIsAdmin ? "True" : "False").Append("\r\n");
                text.Append("Started (UTC): ").Append(startedUtc.ToString("yyyy-MM-dd HH:mm:ss.fff", CultureInfo.InvariantCulture)).Append("\r\n");
                text.Append("Ended (UTC): ").Append(ended.ToString("yyyy-MM-dd HH:mm:ss.fff", CultureInfo.InvariantCulture)).Append("\r\n");
                text.Append("Result: ").Append(CleanLogLine(result, 64)).Append("\r\n");
                text.Append("Checks: ").Append(string.IsNullOrEmpty(checkNote) ? EventNoValue : CleanLogLine(checkNote, 200)).Append("\r\n");
                text.Append("Process start: ").Append(processStartMs.ToString(CultureInfo.InvariantCulture)).Append(" ms\r\n");
                text.Append("Run time: ").Append(runTimeMs.ToString(CultureInfo.InvariantCulture)).Append(" ms\r\n");
                // R6a: only when the service had to end processes of the script after PowerShell ended.
                if (descendantsEnded > 0) text.Append("Processes ended: ").Append(descendantsEnded.ToString(CultureInfo.InvariantCulture)).Append(" (").Append(ReasonDescendantsEnded).Append(", process(es) of the run still running after PowerShell ended)\r\n");
                text.Append("Output (out = standard output, err = error output):\r\n");
                foreach (string line in (output ?? "").Split('\n'))
                {
                    if (line.Length < 4) continue;
                    text.Append("    ").Append(line, 0, 4).Append("| ").Append(CleanLogLine(line.Substring(4), MaxRunFileLineLength)).Append("\r\n");
                }
                const string cutLine = "[run file cut at its size limit]\r\n";
                string content = text.ToString();
                // The byte order mark (3 bytes) and the cut line count against the limit.
                int room = MaxRunFileBytes - 3 - Encoding.UTF8.GetByteCount(cutLine);
                if (outputCut || Encoding.UTF8.GetByteCount(content) > MaxRunFileBytes - 3)
                {
                    content = CutToUtf8Bytes(content, room);
                    int lastBreak = content.LastIndexOf('\n');
                    if (lastBreak >= 0) content = content.Substring(0, lastBreak + 1);
                    content += cutLine;
                }
                byte[] bytes = new UTF8Encoding(true).GetPreamble();
                byte[] body = Encoding.UTF8.GetBytes(content);
                using (FileStream stream = new FileStream(Path.Combine(folder, name), FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    stream.Write(bytes, 0, bytes.Length);
                    stream.Write(body, 0, body.Length);
                }
                Log("Debug mode: run file of run " + runId + " written (" + (bytes.Length + body.Length).ToString(CultureInfo.InvariantCulture) + " bytes).");
            }
            catch (Exception ex)
            {
                Log("Debug mode: the run file of run " + runId + " was not written (" + ex.GetType().Name + ").");
            }
        }

        /// <summary>
        /// Delete *.log and *.old files older than the retention in the log folder (not in subfolders).
        /// The user folders under Logs\Users are cleaned by the users themselves (SelfXLog.ps1): users can
        /// create folders there, so SYSTEM never deletes in them (no junction or link can redirect a deletion).
        /// </summary>
        public int CleanupLogs()
        {
            if (!dataFolderSafe) return 0;
            int days = ReadLogRetentionDays();
            DateTime limit = DateTime.UtcNow.AddDays(-days);
            int deleted = 0;
            try
            {
                DirectoryInfo root = new DirectoryInfo(logDirectory);
                if (!root.Exists || (root.Attributes & FileAttributes.ReparsePoint) != 0) return 0;
                foreach (FileInfo file in root.GetFiles())
                {
                    string extension = file.Extension.ToLowerInvariant();
                    if (extension != ".log" && extension != ".old") continue;
                    if ((file.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                    if (file.LastWriteTimeUtc >= limit) continue;
                    try
                    {
                        file.Delete();
                        deleted++;
                    }
                    catch { }
                }
                if (deleted > 0) Log("Log housekeeping: " + deleted + " log file(s) older than " + days + " days deleted.");
                deleted += CleanupDebugLogFiles();
            }
            catch (Exception ex)
            {
                Log("Log housekeeping error: " + ex.Message);
            }
            return deleted;
        }

        /// <summary>
        /// R1-A1: the older files that only debug mode makes (SelfXService.log.2.old up to the number DebugLogOldFiles) are deleted
        /// MaxRunFileDays after their last change once debug mode is off, like the run files; the normal rotation never touches them
        /// and Log_Retention_Days (default 90) would keep them much longer. SelfXService.log.old is the file of the normal mode and
        /// stays with the retention. Only plain files (no link), under logLock (no rotation meanwhile). Returns the number deleted.
        /// </summary>
        int CleanupDebugLogFiles()
        {
            if (!dataFolderSafe || debugActive) return 0;
            DateTime limit = (debugClockForTest ?? DateTime.UtcNow).AddDays(-MaxRunFileDays);
            string path = Path.Combine(logDirectory, "SelfXService.log");
            int deleted = 0;
            lock (logLock)
            {
                for (int number = 2; number <= DebugLogOldFiles; number++)
                {
                    try
                    {
                        FileInfo file = new FileInfo(DebugLogOldName(path, number));
                        if (!file.Exists || (file.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                        if (file.LastWriteTimeUtc >= limit) continue;
                        file.Delete();
                        deleted++;
                    }
                    catch (IOException) { }
                    catch (UnauthorizedAccessException) { }
                }
            }
            if (deleted > 0) Log("Log housekeeping: " + deleted + " older file(s) of the debug mode deleted (" + MaxRunFileDays + " days after their last change).");
            return deleted;
        }

        /// <summary>
        /// Delete old device log reports: ProgramData\SelfX\Reports\(user SID)\DeviceLogs-*.txt and .zip older than
        /// ReportRetentionDays, then empty user folders. Only folders named like a SID, only files named like a report, no links,
        /// and only folders owned by SYSTEM or administrators (the collect action creates them with a protected ACL), so
        /// a manipulated folder can never make SYSTEM delete other files.
        /// </summary>
        public int CleanupReports()
        {
            if (!dataFolderSafe) return 0;
            int deleted = 0;
            try
            {
                string dataRoot = Path.GetDirectoryName(logDirectory.TrimEnd('\\'));
                if (string.IsNullOrEmpty(dataRoot)) return 0;
                DirectoryInfo root = new DirectoryInfo(Path.Combine(dataRoot, "Reports"));
                if (!root.Exists || !IsTrustedFolder(root)) return 0;
                DateTime limit = DateTime.UtcNow.AddDays(-ReportRetentionDays);
                foreach (DirectoryInfo folder in root.GetDirectories())
                {
                    if (!Regex.IsMatch(folder.Name, @"\AS-1-[0-9]+(-[0-9]+)+\z") || !IsTrustedFolder(folder)) continue;
                    foreach (FileInfo file in folder.GetFiles())
                    {
                        string extension = file.Extension.ToLowerInvariant();
                        if (!file.Name.StartsWith("DeviceLogs-", StringComparison.Ordinal) || (extension != ".txt" && extension != ".zip")) continue;
                        if ((file.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                        if (file.LastWriteTimeUtc >= limit) continue;
                        try
                        {
                            file.Delete();
                            deleted++;
                        }
                        catch { }
                    }
                    try
                    {
                        // Directory.Delete without recursion fails while the folder still has content.
                        if (folder.GetFileSystemInfos().Length == 0) folder.Delete();
                    }
                    catch { }
                }
                if (deleted > 0) Log("Report housekeeping: " + deleted + " report file(s) older than " + ReportRetentionDays + " days deleted.");
            }
            catch (Exception ex)
            {
                Log("Report housekeeping error: " + ex.Message);
            }
            return deleted;
        }

        /// <summary>
        /// True when the folder is no link and owned by SYSTEM, an administrator group or the service account.
        /// </summary>
        bool IsTrustedFolder(DirectoryInfo directory)
        {
            try
            {
                if ((directory.Attributes & FileAttributes.ReparsePoint) != 0) return false;
                SecurityIdentifier owner = (SecurityIdentifier)directory.GetAccessControl().GetOwner(typeof(SecurityIdentifier));
                string ownerSid = owner == null ? "" : owner.Value;
                return ownerSid == WindowsIdentity.GetCurrent().User.Value || Array.IndexOf(TrustedOwnerSids, ownerSid) >= 0;
            }
            catch
            {
                return false;
            }
        }

        /// <summary>
        /// B47: true only for an action run (not a health run) of the network script, which needs SeLoadDriverPrivilege for
        /// MSFT_NetAdapter.Restart. The name is the checked file name of the whitelist; the comparison ignores case like the whitelist.
        /// </summary>
        internal static bool KeepsDriverPrivilege(string scriptName, bool health)
        {
            return !health && string.Equals(scriptName, DriverPrivilegeScript, StringComparison.OrdinalIgnoreCase);
        }

        /// <summary>
        /// B47: the rule for one privilege of a started child: true when the child may run (it keeps the privilege by
        /// KeepsDriverPrivilege, or the privilege is no longer in its token); false on every failure, also for a process that has
        /// already ended (the caller ends the run, fail closed).
        /// </summary>
        internal static bool ApplyChildPrivilegeRule(Process process, string scriptName, bool health, string privilege)
        {
            if (KeepsDriverPrivilege(scriptName, health)) return true;
            return ChildPrivileges.Remove(process, privilege);
        }

        /// <summary>
        /// Ends a started child and every process of its run and waits for the end; true when the child has ended. With the job of
        /// the run (R6a) the job is ended (TerminateJobObject), which also ends a process whose parent has already ended. Without a
        /// job (the child could not join it) Kill(true) ends the child and the descendants that Windows still lists below it. No
        /// taskkill: the job covers every case it covered.
        /// </summary>
        static bool EndChild(Process process, ChildJob job)
        {
            if (job != null && job.Terminate())
            {
                try { if (process.WaitForExit(ChildEndWaitMs)) return true; }
                catch (InvalidOperationException) { return true; }
                catch (System.ComponentModel.Win32Exception) { }
            }
            // Kill(true) throws AggregateException when not every process of the tree could be ended; the wait below decides.
            try { process.Kill(true); }
            catch (AggregateException) { }
            catch (InvalidOperationException) { }
            catch (System.ComponentModel.Win32Exception) { }
            catch (NotSupportedException) { }
            try { return process.WaitForExit(ChildEndWaitMs); }
            catch (InvalidOperationException) { return true; }
            catch (System.ComponentModel.Win32Exception) { return false; }
        }

        /// <summary>True when the process has ended or its state cannot be read.</summary>
        static bool HasEnded(Process process)
        {
            try { return process.HasExited; }
            catch (InvalidOperationException) { return true; }
            catch (System.ComponentModel.Win32Exception) { return true; }
        }

        /// <summary>
        /// B47: removes one privilege for good from the primary token of a child process (AdjustTokenPrivileges with
        /// SE_PRIVILEGE_REMOVED; it cannot be enabled again). The service runs as SYSTEM and started the child itself, so it may open
        /// the token of the child. Every failure counts as "not removed" (fail closed); a privilege the token never had is the wanted
        /// state. Has reads the privileges of the token (GetTokenInformation, TokenPrivileges), also for the check after the removal.
        /// </summary>
        internal static class ChildPrivileges
        {
            const uint TokenQuery = 0x0008;
            const uint TokenAdjustPrivileges = 0x0020;
            const uint SePrivilegeRemoved = 0x00000004;
            const int TokenPrivilegesClass = 3;
            const int ErrorNotAllAssigned = 1300;
            const int ErrorInsufficientBuffer = 122;
            // TOKEN_PRIVILEGES: a DWORD count, then LUID_AND_ATTRIBUTES entries of 12 bytes (LUID 8, attributes 4).
            const int PrivilegeEntrySize = 12;

            [StructLayout(LayoutKind.Sequential)]
            struct Luid
            {
                public uint LowPart;
                public int HighPart;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct SinglePrivilege
            {
                public uint PrivilegeCount;
                public Luid Luid;
                public uint Attributes;
            }

            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool OpenProcessToken(IntPtr process, uint desiredAccess, out IntPtr token);
            [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
            static extern bool LookupPrivilegeValueW(string systemName, string name, out Luid luid);
            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAllPrivileges, ref SinglePrivilege newState, uint bufferLength, IntPtr previousState, IntPtr returnLength);
            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool GetTokenInformation(IntPtr token, int infoClass, IntPtr info, uint infoLength, out uint returnLength);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool CloseHandle(IntPtr handle);

            /// <summary>True when the privilege is no longer in the token of the running process (removed now or never there).</summary>
            public static bool Remove(Process process, string privilege)
            {
                Luid luid;
                if (!TryLookup(privilege, out luid)) return false;
                IntPtr token;
                if (!TryOpen(process, TokenAdjustPrivileges | TokenQuery, out token)) return false;
                try
                {
                    SinglePrivilege state = new SinglePrivilege();
                    state.PrivilegeCount = 1;
                    state.Luid = luid;
                    state.Attributes = SePrivilegeRemoved;
                    if (!AdjustTokenPrivileges(token, false, ref state, 0, IntPtr.Zero, IntPtr.Zero)) return false;
                    int error = Marshal.GetLastWin32Error();
                    if (error != 0 && error != ErrorNotAllAssigned) return false;
                    // Read back: only a token without the privilege counts.
                    bool present;
                    return TryContains(token, luid, out present) && !present;
                }
                finally { CloseHandle(token); }
            }

            /// <summary>True when the token of the running process has the privilege (enabled or not); false also when it cannot be read.</summary>
            public static bool Has(Process process, string privilege)
            {
                Luid luid;
                if (!TryLookup(privilege, out luid)) return false;
                IntPtr token;
                if (!TryOpen(process, TokenQuery, out token)) return false;
                try
                {
                    bool present;
                    return TryContains(token, luid, out present) && present;
                }
                finally { CloseHandle(token); }
            }

            static bool TryLookup(string privilege, out Luid luid)
            {
                luid = new Luid();
                return !string.IsNullOrEmpty(privilege) && LookupPrivilegeValueW(null, privilege, out luid);
            }

            static bool TryOpen(Process process, uint access, out IntPtr token)
            {
                token = IntPtr.Zero;
                try
                {
                    if (process == null || process.HasExited) return false;
                    return OpenProcessToken(process.Handle, access, out token) && token != IntPtr.Zero;
                }
                catch (InvalidOperationException) { return false; }
                catch (System.ComponentModel.Win32Exception) { return false; }
            }

            static bool TryContains(IntPtr token, Luid luid, out bool present)
            {
                present = false;
                uint length;
                GetTokenInformation(token, TokenPrivilegesClass, IntPtr.Zero, 0, out length);
                if (Marshal.GetLastWin32Error() != ErrorInsufficientBuffer || length < 4) return false;
                IntPtr buffer = Marshal.AllocHGlobal((int)length);
                try
                {
                    if (!GetTokenInformation(token, TokenPrivilegesClass, buffer, length, out length)) return false;
                    uint count = (uint)Marshal.ReadInt32(buffer);
                    if (4 + (long)count * PrivilegeEntrySize > length) return false;
                    for (int i = 0; i < count; i++)
                    {
                        int offset = 4 + i * PrivilegeEntrySize;
                        if ((uint)Marshal.ReadInt32(buffer, offset) == luid.LowPart && Marshal.ReadInt32(buffer, offset + 4) == luid.HighPart)
                        {
                            present = true;
                            break;
                        }
                    }
                    return true;
                }
                finally { Marshal.FreeHGlobal(buffer); }
            }
        }

        /// <summary>
        /// Job object of one run (N6, R6a: one per run). The job ends all its processes when it is terminated or when its last
        /// handle is closed (KILL_ON_JOB_CLOSE, also if the service process itself dies). Processes started by a process of the job
        /// belong to it automatically; breakaway is not allowed (neither BREAKAWAY_OK nor SILENT_BREAKAWAY_OK): CreateProcess with
        /// CREATE_BREAKAWAY_FROM_JOB in a run fails with ERROR_ACCESS_DENIED (5, measured on Windows 11), and a job of its own below it cannot take a child out of this job
        /// (Nested Jobs). Processes that another component starts for the script (Win32_Process.Create, Task Scheduler, services,
        /// COM servers out of process) or that are started with another parent process are not in the job: the job cleans up after a
        /// checked script, it is no boundary against code that already runs as SYSTEM. The job has no name (nothing to open or squat) and no UI limits (a script may nest its own
        /// job below it, as Start-Process -Wait of PowerShell 7 does; AssignProcessToJobObject allows that since Windows 8).
        /// The only gap is the time between the start of PowerShell and AssignProcessToJobObject: a process that PowerShell
        /// started before would not be in the job. StartScript joins first, before anything else; PowerShell needs far longer
        /// before the first line of a script runs (measured, docs\Architecture.md).
        /// </summary>
        internal sealed class ChildJob
        {
            const int JobObjectExtendedLimitInformationClass = 9;
            const uint JobObjectLimitKillOnJobClose = 0x00002000;

            [StructLayout(LayoutKind.Sequential)]
            struct IoCounters
            {
                public ulong ReadOperationCount;
                public ulong WriteOperationCount;
                public ulong OtherOperationCount;
                public ulong ReadTransferCount;
                public ulong WriteTransferCount;
                public ulong OtherTransferCount;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct BasicLimitInformation
            {
                public long PerProcessUserTimeLimit;
                public long PerJobUserTimeLimit;
                public uint LimitFlags;
                public UIntPtr MinimumWorkingSetSize;
                public UIntPtr MaximumWorkingSetSize;
                public uint ActiveProcessLimit;
                public UIntPtr Affinity;
                public uint PriorityClass;
                public uint SchedulingClass;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct ExtendedLimitInformation
            {
                public BasicLimitInformation BasicLimitInformation;
                public IoCounters IoInfo;
                public UIntPtr ProcessMemoryLimit;
                public UIntPtr JobMemoryLimit;
                public UIntPtr PeakProcessMemoryUsed;
                public UIntPtr PeakJobMemoryUsed;
            }

            [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
            static extern IntPtr CreateJobObjectW(IntPtr attributes, string name);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool SetInformationJobObject(IntPtr job, int infoClass, IntPtr info, uint infoLength);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool TerminateJobObject(IntPtr job, uint exitCode);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool QueryInformationJobObject(IntPtr job, int infoClass, IntPtr info, uint infoLength, IntPtr returnLength);
            const int JobObjectBasicAccountingInformationClass = 1;
            // JOBOBJECT_BASIC_ACCOUNTING_INFORMATION: four LARGE_INTEGER times (32 bytes), then TotalPageFaultCount,
            // TotalProcesses, ActiveProcesses and TotalTerminatedProcesses (DWORD each).
            const int AccountingInformationLength = 48;
            const int ActiveProcessesOffset = 40;
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool CloseHandle(IntPtr handle);

            readonly object sync = new object();
            IntPtr handle;

            ChildJob(IntPtr jobHandle) { handle = jobHandle; }

            /// <summary>
            /// Create the job with KILL_ON_JOB_CLOSE as its only limit (no breakaway). Returns null when Windows refuses; the run
            /// then does not start (R32).
            /// </summary>
            public static ChildJob Create()
            {
                IntPtr job = CreateJobObjectW(IntPtr.Zero, null);
                if (job == IntPtr.Zero) return null;
                ExtendedLimitInformation limits = new ExtendedLimitInformation();
                limits.BasicLimitInformation.LimitFlags = JobObjectLimitKillOnJobClose;
                int length = Marshal.SizeOf(typeof(ExtendedLimitInformation));
                IntPtr buffer = Marshal.AllocHGlobal(length);
                try
                {
                    Marshal.StructureToPtr(limits, buffer, false);
                    if (!SetInformationJobObject(job, JobObjectExtendedLimitInformationClass, buffer, (uint)length))
                    {
                        CloseHandle(job);
                        return null;
                    }
                }
                finally { Marshal.FreeHGlobal(buffer); }
                return new ChildJob(job);
            }

            /// <summary>
            /// Put a started process into the job. False when the job is already ended or Windows refuses.
            /// </summary>
            public bool Add(Process process)
            {
                lock (sync)
                {
                    if (handle == IntPtr.Zero) return false;
                    try { return AssignProcessToJobObject(handle, process.Handle); }
                    catch (InvalidOperationException) { return false; }
                }
            }

            /// <summary>
            /// Number of processes in the job now (ActiveProcesses of JobObjectBasicAccountingInformation); -1 when the job is
            /// closed or the number cannot be read.
            /// </summary>
            public int ActiveProcesses()
            {
                lock (sync)
                {
                    if (handle == IntPtr.Zero) return -1;
                    IntPtr buffer = Marshal.AllocHGlobal(AccountingInformationLength);
                    try
                    {
                        if (!QueryInformationJobObject(handle, JobObjectBasicAccountingInformationClass, buffer, AccountingInformationLength, IntPtr.Zero)) return -1;
                        return Marshal.ReadInt32(buffer, ActiveProcessesOffset);
                    }
                    finally { Marshal.FreeHGlobal(buffer); }
                }
            }

            /// <summary>
            /// End all processes of the job at once and close the handle. Safe to call more than once. True when this call ended
            /// the job (TerminateJobObject succeeded); false when it was already closed or Windows refused (the handle is closed in
            /// both cases, so KILL_ON_JOB_CLOSE still applies).
            /// </summary>
            public bool Terminate()
            {
                lock (sync)
                {
                    if (handle == IntPtr.Zero) return false;
                    bool ended = TerminateJobObject(handle, 1);
                    CloseHandle(handle);
                    handle = IntPtr.Zero;
                    return ended;
                }
            }
        }

        /// <summary>
        /// R6a-R: the number of processes in the job of a run right after PowerShell ended. When it is above 0, counts again every
        /// DescendantSettleStepMs until it is 0 or DescendantSettleMs are over; returns the last count (-1 when the job is closed or the
        /// count cannot be read). No wait while the service stops.
        /// </summary>
        int CountAfterSettle(ChildJob job)
        {
            int left = job.ActiveProcesses();
            if (left <= 0 || stopping) return left;
            Stopwatch settle = Stopwatch.StartNew();
            while (left > 0 && settle.ElapsedMilliseconds < DescendantSettleMs && !stopping)
            {
                Thread.Sleep(DescendantSettleStepMs);
                left = job.ActiveProcesses();
            }
            return left;
        }

        /// <summary>
        /// R6a: creates the job object of a run and lists it for StopListening. Null when the job cannot be created (stoppingRefused =
        /// false) or the service is stopping (stoppingRefused = true; a job is never listed after EndRunJobs ended the list).
        /// </summary>
        ChildJob OpenRunJob(out bool stoppingRefused)
        {
            stoppingRefused = false;
            ChildJob job = jobFailureForTest == 1 ? null : ChildJob.Create();
            if (job == null) return null;
            lock (runJobsLock)
            {
                if (!stopping)
                {
                    runJobs.Add(job);
                    return job;
                }
            }
            job.Terminate();
            stoppingRefused = true;
            return null;
        }

        /// <summary>R6a: takes the job of a finished run off the list and closes it (KILL_ON_JOB_CLOSE ends what is left).</summary>
        void CloseRunJob(ChildJob job)
        {
            lock (runJobsLock)
            {
                runJobs.Remove(job);
            }
            job.Terminate();
        }

        /// <summary>
        /// R6a: ends the job of every run in progress (StopListening, after stopping = true). The thread of each run sees its
        /// PowerShell end, logs the end of the run and takes its job off the list.
        /// </summary>
        void EndRunJobs()
        {
            List<ChildJob> jobs;
            lock (runJobsLock)
            {
                jobs = new List<ChildJob>(runJobs);
            }
            foreach (ChildJob job in jobs)
            {
                job.Terminate();
            }
        }

        /// <summary>Number of runs whose job is open (tests: no job stays listed after a run).</summary>
        int OpenRunJobCount()
        {
            lock (runJobsLock)
            {
                return runJobs.Count;
            }
        }

        /// <summary>
        /// R6a: puts a started PowerShell into the job of its run. False when the job is already ended (service stopping) or Windows
        /// refuses; the caller then ends the child and the run fails (fail closed).
        /// </summary>
        bool AttachToJob(ChildJob job, Process process)
        {
            if (jobFailureForTest == 2) return false;
            if (jobFailureForTest == 3)
            {
                stopping = true;
                EndRunJobs();
            }
            return job.Add(process);
        }

        /// <summary>
        /// Make text from a request safe for one log line: control characters and Unicode line or
        /// paragraph separators become '?', and the text is shortened.
        /// </summary>
        static string CleanLogText(string text)
        {
            return CleanLogLine(text, MaxLogMessageLength);
        }

        /// <summary>
        /// Clean text for one log line and cut it at maxLength characters (then "..." is added).
        /// </summary>
        static string CleanLogLine(string text, int maxLength)
        {
            if (text == null)
            {
                return "";
            }
            StringBuilder clean = new StringBuilder(Math.Min(text.Length, maxLength + 3));
            foreach (char c in text)
            {
                if (clean.Length >= maxLength)
                {
                    clean.Append("...");
                    break;
                }
                bool unsafeChar = char.IsControl(c) || c == '\u2028' || c == '\u2029' || c == '\u0085';
                clean.Append(unsafeChar ? '?' : c);
            }
            return clean.ToString();
        }

        /// <summary>
        /// Log a rejected request, at most MaxRejectedLogsPerWindow per minute; the rest is only counted and named in one summary
        /// line: by the next rejection after the minute, by the timer (ReportRejectedLogs) or when the service stops. B60: the event
        /// (eventId other than 0) is written for every rejection, also when its line is left out; the rate limit of the event log
        /// (MaxSecurityEventsPerWindow per ID, then 4099 with the count) is the only limit of the log SelfX, so 4099 names every
        /// rejection and no more entries are written than before. eventId 0 writes no event (Quiet refusals).
        /// </summary>
        void LogRejected(string message, int eventId = EventRejected, string eventText = null)
        {
            string summary = null;
            bool write = false;
            lock (logLock)
            {
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                if (now - rejectedWindowStart >= RejectedLogWindow)
                {
                    if (rejectedSuppressed > 0)
                    {
                        summary = RejectedSummary(rejectedSuppressed);
                    }
                    rejectedWindowStart = now;
                    rejectedInWindow = 0;
                    rejectedSuppressed = 0;
                }
                if (rejectedInWindow < MaxRejectedLogsPerWindow)
                {
                    rejectedInWindow++;
                    write = true;
                }
                else
                {
                    rejectedSuppressed++;
                }
            }
            if (summary != null)
            {
                Log(summary);
            }
            if (write)
            {
                Log(message);
            }
            // The text of the event is fixed (nothing from the request); WriteEventRecord applies the limit of the event log.
            if (eventId != 0) SecurityEvent(eventId, EventLogEntryType.Warning, eventText ?? "A request or connection to the SelfX service was rejected. Details are in SelfXService.log in the protected log folder.");
        }

        /// <summary>
        /// R1: one trace line of a pipe request in debug mode. Only fixed words go into it: the kind of request (the first word when it
        /// is a known command, otherwise "other"), the length of the request, the kind of answer (the first word when it is a known
        /// answer, otherwise "other"), the reason code of a refusal and the time in milliseconds. Never the text of a request (also
        /// not of an accepted one: the script name of RUN is in the start line of the run).
        /// </summary>
        static string TraceLine(string request, string response, string reasonCode, long milliseconds)
        {
            string requestKind = FirstWordOf(request, TraceRequestKinds);
            string answerKind = FirstWordOf(response, TraceAnswerKinds);
            return "Trace: request " + requestKind + ", " + (request == null ? 0 : request.Length).ToString(CultureInfo.InvariantCulture) +
                " characters, answer " + answerKind + (string.IsNullOrEmpty(reasonCode) ? "" : ", reason " + reasonCode) + ", " +
                milliseconds.ToString(CultureInfo.InvariantCulture) + " ms.";
        }

        /// <summary>The first word of text when it is one of the known words (exact case), otherwise "other".</summary>
        static string FirstWordOf(string text, string[] known)
        {
            if (string.IsNullOrEmpty(text)) return "other";
            int space = text.IndexOf(' ');
            string word = space < 0 ? text : text.Substring(0, space);
            return Array.IndexOf(known, word) >= 0 ? word : "other";
        }

        /// <summary>
        /// R1: write a trace line, at most MaxTraceLogsPerWindow per minute (own window, so the trace neither uses up nor goes around
        /// the limit of the rejected requests of B60); the rest is counted and named in one summary line by the next trace line after
        /// the minute, by the timer (ReportTraceLogs) or when the service stops.
        /// </summary>
        void LogTrace(string line)
        {
            string summary = null;
            bool write = false;
            lock (logLock)
            {
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                if (now - traceWindowStart >= TraceLogWindow)
                {
                    if (traceSuppressed > 0) summary = TraceSummary(traceSuppressed);
                    traceWindowStart = now;
                    traceInWindow = 0;
                    traceSuppressed = 0;
                }
                if (traceInWindow < MaxTraceLogsPerWindow)
                {
                    traceInWindow++;
                    write = true;
                }
                else
                {
                    traceSuppressed++;
                }
            }
            if (summary != null) Log(summary);
            if (write) Log(line);
        }

        /// <summary>The summary line for the trace lines that SelfXService.log left out.</summary>
        static string TraceSummary(int count)
        {
            return "Trace: " + count.ToString(CultureInfo.InvariantCulture) + " further request(s) in the last minute were not traced (limit).";
        }

        /// <summary>R1: the summary line of LogTrace without a further request (as ReportRejectedLogs). Returns true when a line was written.</summary>
        bool ReportTraceLogs(bool all)
        {
            string summary;
            lock (logLock)
            {
                if (traceSuppressed <= 0) return false;
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                if (!all && now - traceWindowStart < TraceLogWindow) return false;
                summary = TraceSummary(traceSuppressed);
                traceSuppressed = 0;
            }
            Log(summary);
            return true;
        }

        /// <summary>The summary line for the rejected requests that SelfXService.log left out.</summary>
        static string RejectedSummary(int count)
        {
            return "Rate limit: " + count.ToString(CultureInfo.InvariantCulture) + " further rejected request(s) in the last minute were not logged.";
        }

        /// <summary>
        /// B60: write the summary line of LogRejected without a further rejection. all = false (timer): only when the minute of the
        /// log is over. all = true (service stop): also for the minute that is still open. The count is taken and set to 0 under
        /// logLock, so it is written exactly once: here or by the next LogRejected after the minute. The window itself is not
        /// changed, so the limit of 20 lines stays as it is. Returns true when a line was written. Independent of the event log
        /// (also in console mode).
        /// </summary>
        bool ReportRejectedLogs(bool all)
        {
            string summary;
            lock (logLock)
            {
                if (rejectedSuppressed <= 0) return false;
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                if (!all && now - rejectedWindowStart < RejectedLogWindow) return false;
                summary = RejectedSummary(rejectedSuppressed);
                rejectedSuppressed = 0;
            }
            Log(summary);
            return true;
        }

        /// <summary>
        /// Check ProgramData\SelfX: no link, and an owner that only administrators can set. The installer prepares
        /// the folder; this check is the second line of defense when a user changed it later or created it before an update.
        /// </summary>
        bool CheckDataFolder(out string reason)
        {
            reason = "";
            string dataRoot = Path.GetDirectoryName(logDirectory.TrimEnd('\\'));
            string current = WindowsIdentity.GetCurrent().User.Value;
            foreach (string path in new string[] { dataRoot, logDirectory, Path.GetDirectoryName(cacheFile), Path.GetDirectoryName(inventoryFile) })
            {
                if (string.IsNullOrEmpty(path)) continue;
                try
                {
                    DirectoryInfo directory = new DirectoryInfo(path);
                    if (!directory.Exists) continue;
                    if ((directory.Attributes & FileAttributes.ReparsePoint) != 0)
                    {
                        reason = "'" + path + "' is a link";
                        return false;
                    }
                    SecurityIdentifier owner = (SecurityIdentifier)directory.GetAccessControl().GetOwner(typeof(SecurityIdentifier));
                    string ownerSid = owner == null ? "" : owner.Value;
                    if (ownerSid != current && Array.IndexOf(TrustedOwnerSids, ownerSid) < 0)
                    {
                        reason = "'" + path + "' is owned by an account that is not trusted";
                        return false;
                    }
                }
                catch (Exception ex)
                {
                    // Fail closed: a folder that cannot be checked is not used.
                    reason = "'" + path + "' could not be checked (" + ex.GetType().Name + ")";
                    return false;
                }
            }
            return true;
        }

        void VerifyDataFolder()
        {
            string reason;
            bool safe = CheckDataFolder(out reason);
            bool was = dataFolderSafe;
            dataFolderSafe = safe;
            if (!safe && was)
            {
                // Nothing is written to the folder while it is not safe, so this goes to the Windows event log only.
                SecurityEvent(EventDataFolderUnsafe, EventLogEntryType.Error, "The SelfX data folder is not protected: " + reason + ". The service writes no log, cache or report there until an administrator repairs it (reinstall SelfX).");
            }
            else if (safe && !was)
            {
                Log("The data folder is protected again.");
            }
        }

        /// <summary>
        /// Enable the Windows event log entries (called only when running under the Service Control Manager).
        /// </summary>
        public void EnableSecurityEvents()
        {
            securityEventsEnabled = true;
        }

        /// <summary>
        /// Write a security-relevant event (4001-4008, 4018, 4019) to the log SelfX: one field, a fixed text. Returns true only when the
        /// entry was written (see WriteEventRecord).
        /// </summary>
        bool SecurityEvent(int id, EventLogEntryType type, string message)
        {
            return WriteEventRecord(id, type, new string[] { message });
        }

        /// <summary>True for the operational events 4010-4014 and (R1) 4016-4017 (own rate limit), false for the security events
        /// (4001-4008, 4018, 4019).</summary>
        static bool IsOperationalEvent(int id)
        {
            return (id >= EventActionStarted && id <= EventAppInstallFailed) || id == EventDebugOn || id == EventDebugOff;
        }

        /// <summary>
        /// Make one insertion string safe for the event log: control characters and Unicode line or paragraph separators are
        /// removed, '%' becomes '_' (Event Viewer would read "%%n" as a reference to a parameter message), the text is trimmed
        /// and shortened to maxLength characters. An empty result becomes "-", so every field has a value and the field count
        /// never changes.
        /// </summary>
        static string CleanEventField(string value, int maxLength)
        {
            if (value == null) return EventNoValue;
            StringBuilder clean = new StringBuilder(Math.Min(value.Length, maxLength));
            foreach (char c in value)
            {
                if (clean.Length >= maxLength) break;
                if (char.IsControl(c) || c == '\u2028' || c == '\u2029' || c == '\u0085') continue;
                clean.Append(c == '%' ? '_' : c);
            }
            string text = clean.ToString().Trim();
            return text.Length == 0 ? EventNoValue : text;
        }

        /// <summary>Cleans all fields: the first (the message) up to MaxEventMessageLength, the others up to MaxEventFieldLength.</summary>
        static string[] CleanEventFields(string[] fields)
        {
            string[] clean = new string[fields == null ? 0 : fields.Length];
            for (int i = 0; i < clean.Length; i++)
            {
                clean[i] = CleanEventField(fields[i], i == 0 ? MaxEventMessageLength : MaxEventFieldLength);
            }
            return clean;
        }

        /// <summary>
        /// Write one entry to the log SelfX with its fields as separate insertion strings (EventInstance). Rate limit per event ID:
        /// security events at most MaxSecurityEventsPerWindow in SecurityEventWindow, operational events at most
        /// MaxOperationalEventsPerWindow in OperationalEventWindow; the number of entries that were left out is reported as
        /// event 4099 (fields: message, event ID, count) once the window is over: by the next event of the ID, by the timer
        /// (ReportSuppressedEvents) or, for a window that is still open, when the service stops.
        /// </summary>
        bool WriteEventRecord(int id, EventLogEntryType type, string[] fields)
        {
            // R6b-R2: returns true only when the entry was written (not left out by the rate limit, not failed); 4013 needs it.
            if (!securityEventsEnabled && eventsForTest == null) return false;
            bool operational = IsOperationalEvent(id);
            int limit = operational ? MaxOperationalEventsPerWindow : MaxSecurityEventsPerWindow;
            TimeSpan length = operational ? OperationalEventWindow : SecurityEventWindow;
            int suppressedBefore = 0;
            bool write = false;
            lock (eventLock)
            {
                EventWindow window;
                if (!eventWindows.TryGetValue(id, out window))
                {
                    window = new EventWindow();
                    eventWindows[id] = window;
                }
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                if (now - window.Start >= length)
                {
                    suppressedBefore = window.Suppressed;
                    window.Start = now;
                    window.Count = 0;
                    window.Suppressed = 0;
                }
                if (window.Count < limit)
                {
                    window.Count++;
                    write = true;
                }
                else
                {
                    window.Suppressed++;
                }
            }
            if (suppressedBefore > 0)
            {
                EmitSuppressed(id, suppressedBefore);
            }
            if (write)
            {
                return EmitEvent(id, type, CleanEventFields(fields));
            }
            return false;
        }

        /// <summary>
        /// B50: write 4099 (fields: message, event ID, count) for every event ID whose left-out count was not reported yet.
        /// all = false (timer): only windows that are over. all = true (service stop): every window, also an open one. Each count
        /// is taken and set to 0 under eventLock, so it is reported exactly once: by this method or by WriteEventRecord when the
        /// next event of the ID opens a new window. The window itself is not changed, so the limits stay as they are. Returns the
        /// number of 4099 entries written. StopListening calls it twice (at once and after the threads); an entry limited after the
        /// last call, or a count held when the process ends hard (crash, power loss, end of a shutdown), is not reported.
        /// </summary>
        int ReportSuppressedEvents(bool all)
        {
            if (!securityEventsEnabled && eventsForTest == null) return 0;
            List<KeyValuePair<int, int>> due = new List<KeyValuePair<int, int>>();
            lock (eventLock)
            {
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                foreach (KeyValuePair<int, EventWindow> entry in eventWindows)
                {
                    EventWindow window = entry.Value;
                    if (window.Suppressed <= 0) continue;
                    TimeSpan length = IsOperationalEvent(entry.Key) ? OperationalEventWindow : SecurityEventWindow;
                    if (!all && now - window.Start < length) continue;
                    due.Add(new KeyValuePair<int, int>(entry.Key, window.Suppressed));
                    window.Suppressed = 0;
                }
            }
            due.Sort((a, b) => a.Key.CompareTo(b.Key));
            foreach (KeyValuePair<int, int> item in due)
            {
                EmitSuppressed(item.Key, item.Value);
            }
            return due.Count;
        }

        /// <summary>Event 4099 for one event ID with the number of entries that were left out (not rate limited itself).</summary>
        void EmitSuppressed(int id, int count)
        {
            EmitEvent(EventSuppressed, EventLogEntryType.Warning, CleanEventFields(new string[] {
                "Further events of one ID were not written (rate limit).",
                id.ToString(CultureInfo.InvariantCulture),
                count.ToString(CultureInfo.InvariantCulture) }));
        }

        /// <summary>
        /// Callback of the timer (thread pool): reports windows that are over, of the event log and (B60) of the rejected lines of
        /// SelfXService.log. Never throws (it would end the process).
        /// </summary>
        void OnSuppressedEventTimer(object state)
        {
            if (stopping) return;
            try
            {
                ReportSuppressedEvents(false);
            }
            catch (Exception ex)
            {
                Log("Warning: the rate limit report of the event log failed (" + ex.GetType().Name + ").");
            }
            try
            {
                ReportRejectedLogs(false);
                ReportTraceLogs(false);
            }
            catch (Exception ex)
            {
                Log("Warning: the rate limit report of the rejected requests failed (" + ex.GetType().Name + ").");
            }
            // R1: the end of debug mode (time over, value removed) is noticed without a request.
            try
            {
                IsDebugActive();
            }
            catch (Exception ex)
            {
                Log("Warning: the debug mode check failed (" + ex.GetType().Name + ").");
            }
        }

        /// <summary>Stops the timer of ReportSuppressedEvents (no new callbacks).</summary>
        void StopSuppressedEventTimer()
        {
            Timer timer = suppressedEventTimer;
            suppressedEventTimer = null;
            if (timer != null)
            {
                timer.Dispose();
            }
        }

        /// <summary>The sink of WriteEventRecord: the test list, otherwise the log SelfX. A failure is noted once in the service log.</summary>
        bool EmitEvent(int id, EventLogEntryType type, string[] fields)
        {
            if (eventsForTest != null)
            {
                lock (eventLock) { eventsForTest.Add(new object[] { id, type, fields }); }
                return true;
            }
            try
            {
                lock (eventLock)
                {
                    if (eventLog == null) eventLog = new EventLog(EventLogName, ".", EventSourceName);
                }
                eventLog.WriteEvent(new EventInstance(id, 0, type), fields);
                return true;
            }
            catch (Exception ex)
            {
                // For example the source is still registered in the Application log (installation not finished): the service keeps
                // running; the problem is noted once (no loop: Log does not write events).
                if (!eventLogWriteFailed)
                {
                    eventLogWriteFailed = true;
                    Log("Warning: an entry could not be written to the event log " + EventLogName + " (" + ex.GetType().Name + "). Install SelfX again.");
                }
                return false;
            }
        }

        /// <summary>The SID for the events 4010-4012: only with EventLog_CallerSid = True in Tool_Config.xml, otherwise "-".</summary>
        string EventCallerSid(string callerSid)
        {
            if (string.IsNullOrEmpty(callerSid)) return EventNoValue;
            string setting = ReadToolConfigValue(EventCallerSidSetting);
            if (setting == null || !string.Equals(setting.Trim(), "True", StringComparison.OrdinalIgnoreCase)) return EventNoValue;
            // Only a value in the form of a SID is written.
            return Regex.IsMatch(callerSid, @"^S-1-[0-9]+(-[0-9]+){1,14}$") ? callerSid : EventNoValue;
        }

        /// <summary>
        /// Fields of 4010 (started): message, script, caller SID, caller elevated (True/False), run ID.
        /// Fields of 4011 (succeeded) and 4012 (failed): message, script, result (ExitCode, Timeout, StartError, PrivilegeError), exit code
        /// ("-" without one), duration in whole seconds, caller SID, run ID. The run ID is the last field (added in protocol 1.3.0),
        /// so the order of the older fields stays; a value that is not a run ID becomes "-".
        /// </summary>
        static string[] ActionEventFields(int id, string scriptName, string result, string exitCode, long durationSeconds, string sid, bool callerIsAdmin, string runId)
        {
            string runField = runId != null && RunIdPattern.IsMatch(runId) ? runId : EventNoValue;
            if (id == EventActionStarted)
            {
                return new string[] { "A SelfX action was started as SYSTEM.", scriptName, sid, callerIsAdmin ? "True" : "False", runField };
            }
            string message = id == EventActionSucceeded ? "A SelfX action as SYSTEM ended successfully." : "A SelfX action as SYSTEM failed.";
            return new string[] { message, scriptName, result, exitCode, durationSeconds.ToString(CultureInfo.InvariantCulture), sid, runField };
        }

        /// <summary>
        /// Reads the JSON answer of HealthStatus.ps1 (array of rows with Id, Name, Status) and returns the rows that changed to
        /// Error since the last answer seen by this service process, as {Id, Name, previous status}. A row seen for the first time
        /// with Error counts as a change (previous status "-"). At the start the table holds what Health.reported.json says was
        /// reported (SeedReportedHealthRows); without that file the first run reports the state once. Only the fields Id, Name and
        /// Status are read, never Detail (it can name apps, files or accounts). The rows of a single check update only their own
        /// entries. Invalid JSON changes nothing.
        /// </summary>
        static List<string[]> FindHealthErrorChanges(string json, Dictionary<string, string> lastStatus)
        {
            List<string[]> changes = new List<string[]>();
            if (string.IsNullOrEmpty(json)) return changes;
            try
            {
                using (JsonDocument document = JsonDocument.Parse(json, new JsonDocumentOptions { MaxDepth = 8 }))
                {
                    JsonElement top = document.RootElement;
                    List<JsonElement> rows = new List<JsonElement>();
                    // ConvertTo-Json writes a single row as an object, several rows as an array.
                    if (top.ValueKind == JsonValueKind.Object) rows.Add(top);
                    else if (top.ValueKind == JsonValueKind.Array) { foreach (JsonElement item in top.EnumerateArray()) rows.Add(item); }
                    foreach (JsonElement row in rows)
                    {
                        if (row.ValueKind != JsonValueKind.Object) continue;
                        string id = JsonText(row, "Id");
                        string name = JsonText(row, "Name");
                        string status = JsonText(row, "Status");
                        if (id.Length == 0 || id == "Collection" || status.Length == 0) continue;
                        string key = id + "\n" + name;
                        string previous;
                        bool known = lastStatus.TryGetValue(key, out previous);
                        if (!known && lastStatus.Count >= MaxHealthRowsTracked) continue;
                        lastStatus[key] = status;
                        if (status == "Error" && (!known || previous != "Error"))
                        {
                            changes.Add(new string[] { id, name, known ? previous : EventNoValue });
                        }
                    }
                }
            }
            catch (JsonException) { }
            return changes;
        }

        /// <summary>A string property of a JSON object, or "" when it is missing or not a string.</summary>
        static string JsonText(JsonElement element, string name)
        {
            JsonElement value;
            if (element.TryGetProperty(name, out value) && value.ValueKind == JsonValueKind.String) return value.GetString() ?? "";
            return "";
        }

        /// <summary>
        /// R6b-R2: takes the status of the rows from Health.reported.json, the file in which this service recorded what it reported with
        /// event 4013, so a restart does not report the same errors again and an error that was never reported (the run ended before
        /// the event, the event was left out by the rate limit or could not be written) is still reported. The status cache Health.json
        /// is not used: the script writes it before the service reports. Only when the data folder passed the safety check (the folder is
        /// writable by SYSTEM and administrators only), only while no row is known yet and only from a file of at most
        /// HealthReportedMaxAgeHours. A missing, old, future, oversized, empty, invalid or linked file seeds nothing (the first run then
        /// reports its errors as before). Returns the number of rows taken over.
        /// </summary>
        int SeedReportedHealthRows()
        {
            try
            {
                lock (healthRowLock) { if (healthRowStatus.Count > 0) return 0; }
                string text = ReadReportedHealthRows();
                if (text == null) return 0;
                lock (healthRowLock)
                {
                    // The result list of changes is dropped on purpose: the call only fills the table.
                    FindHealthErrorChanges(text, healthRowStatus);
                    return healthRowStatus.Count;
                }
            }
            catch (Exception ex)
            {
                Log("The reported status of the health rows could not be read for event 4013 (" + ex.GetType().Name + "); known errors are reported again by the first run.");
                return 0;
            }
        }

        /// <summary>R6b-R2: true when the path is a link or a folder (it is then never read or replaced as Health.reported.json).</summary>
        static bool IsLinkOrFolder(string path)
        {
            try { return (File.GetAttributes(path) & (FileAttributes.ReparsePoint | FileAttributes.Directory)) != 0; }
            catch (FileNotFoundException) { return false; }
            catch (DirectoryNotFoundException) { return false; }
        }

        /// <summary>R6b-R2: the text of Health.reported.json when it may be used (see SeedReportedHealthRows), null otherwise. Read once
        /// through one handle: the age and the length are those of the bytes that are read.</summary>
        string ReadReportedHealthRows()
        {
            return ReadReportedFile(healthReportedFile);
        }

        /// <summary>The text of a file of reported states (Health.reported.json, Apps.reported.json) when it may be used, null otherwise:
        /// only while the data folder is safe, never through a link or a folder, at most HealthReportedMaxAgeHours old and not from the
        /// future, not empty, at most MaxCacheLength bytes, valid UTF-8. Read once through one handle.</summary>
        string ReadReportedFile(string path)
        {
            if (!dataFolderSafe) return null;
            if (IsLinkOrFolder(path) || !File.Exists(path)) return null;
            using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                TimeSpan age = DateTime.UtcNow - File.GetLastWriteTimeUtc(stream.SafeFileHandle);
                if (age < TimeSpan.Zero || age > TimeSpan.FromHours(HealthReportedMaxAgeHours)) return null;
                if (stream.Length == 0 || stream.Length > MaxCacheLength) return null;
                byte[] bytes = new byte[stream.Length];
                stream.ReadExactly(bytes, 0, bytes.Length);
                return new UTF8Encoding(false, true).GetString(bytes);
            }
        }

        /// <summary>R6b-R2: the rows of the table as a JSON array of {Id, Name, Status}, sorted (never a detail text).</summary>
        static byte[] BuildReportedHealthRows(Dictionary<string, string> rows)
        {
            List<string> keys = new List<string>(rows.Keys);
            keys.Sort(StringComparer.Ordinal);
            using (MemoryStream buffer = new MemoryStream())
            {
                using (Utf8JsonWriter writer = new Utf8JsonWriter(buffer))
                {
                    writer.WriteStartArray();
                    foreach (string key in keys)
                    {
                        int split = key.IndexOf('\n');
                        writer.WriteStartObject();
                        writer.WriteString("Id", split < 0 ? key : key.Substring(0, split));
                        writer.WriteString("Name", split < 0 ? "" : key.Substring(split + 1));
                        writer.WriteString("Status", rows[key]);
                        writer.WriteEndObject();
                    }
                    writer.WriteEndArray();
                }
                return buffer.ToArray();
            }
        }

        /// <summary>
        /// R6b-R2: writes the table of the rows (what was reported with 4013) to Health.reported.json: only while the data folder is safe,
        /// through a temporary file and a rename, never through a link or into a linked folder, at most MaxCacheLength bytes and
        /// MaxHealthRowsTracked rows (the limit of the table). A failure is a log line; the run itself is not affected.
        /// </summary>
        void WriteReportedHealthRows()
        {
            byte[] bytes;
            lock (healthRowLock) { bytes = BuildReportedHealthRows(healthRowStatus); }
            WriteReportedFile(healthReportedFile, bytes, "Health.reported.json", "the reported status of the health rows (event 4013)");
        }

        /// <summary>
        /// Writes a file of reported states: only while the data folder is safe, through a temporary file and a rename, never through a
        /// link or into a linked folder, at most MaxCacheLength bytes. A failure is a log line; the run itself is not affected.
        /// </summary>
        void WriteReportedFile(string path, byte[] bytes, string name, string what)
        {
            if (!dataFolderSafe) return;
            string temp = path + ".tmp";
            try
            {
                if (bytes.Length > MaxCacheLength)
                {
                    Log(name + " would be larger than " + MaxCacheLength + " bytes; " + what + " is not written.");
                    return;
                }
                string folder = Path.GetDirectoryName(path);
                Directory.CreateDirectory(folder);
                if ((File.GetAttributes(folder) & FileAttributes.ReparsePoint) != 0 || IsLinkOrFolder(path) || IsLinkOrFolder(temp))
                {
                    Log(name + ", its temporary file or its folder is a link or a folder; " + what + " is not written.");
                    return;
                }
                // The data reaches the disk before the rename: after a power loss the file is the old one or the new one, never empty.
                using (FileStream stream = new FileStream(temp, FileMode.Create, FileAccess.Write, FileShare.None))
                {
                    stream.Write(bytes, 0, bytes.Length);
                    stream.Flush(true);
                }
                File.Move(temp, path, true);
            }
            catch (Exception ex)
            {
                Log(name + ": " + what + " was not written (" + ex.GetType().Name + ").");
                try { if (!IsLinkOrFolder(temp) && File.Exists(temp)) File.Delete(temp); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        /// <summary>
        /// Writes event 4013 (fields: message, check type, row name, previous status) for every row that changed to Error. R6b-R2: a row
        /// whose event was not written (rate limit, event log not available) does not count as reported: it goes back to its previous
        /// status (or is removed when it was new), so the next run, also after a restart, reports it. Then the table is written to
        /// Health.reported.json.
        /// </summary>
        void ReportHealthChanges(string json)
        {
            List<string[]> changes;
            lock (healthRowLock) { changes = FindHealthErrorChanges(json, healthRowStatus); }
            foreach (string[] change in changes)
            {
                bool written = WriteEventRecord(EventHealthError, EventLogEntryType.Warning, new string[] {
                    "A SelfX health check changed to the status Error.", change[0], change[1], change[2] });
                if (written) continue;
                lock (healthRowLock)
                {
                    string key = change[0] + "\n" + change[1];
                    string current;
                    if (!healthRowStatus.TryGetValue(key, out current) || current != "Error") continue;
                    if (change[2] == EventNoValue) healthRowStatus.Remove(key);
                    else healthRowStatus[key] = change[2];
                }
            }
            WriteReportedHealthRows();
        }

        /// <summary>
        /// MaxSizeKB of the inventory file in bytes, or 0 when the inventory is off. Health_Config.xml, element Inventory: only
        /// Enabled="true" (case is ignored) switches it on; a missing element, any other value and an unreadable file mean off.
        /// MaxSizeKB outside 64-10240 uses the default 1024.
        /// </summary>
        long ReadInventoryMaxBytes()
        {
            try
            {
                string healthConfig = GetConfigFilePath("Health_Config.xml");
                if (!File.Exists(healthConfig)) return 0;
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(healthConfig, settings)) { document.Load(reader); }
                XmlElement node = document.SelectSingleNode("/HealthConfig/Inventory") as XmlElement;
                // R4: Health_Inventory of the policy (0 or 1) comes before Enabled of the file; MaxSizeKB stays the value of the file.
                int policyInventory = ReadCurrentPolicy().Inventory;
                bool enabled = policyInventory >= 0 ? policyInventory == 1 : node != null && string.Equals(node.GetAttribute("Enabled").Trim(), "true", StringComparison.OrdinalIgnoreCase);
                if (!enabled) return 0;
                int kb;
                if (node == null || !int.TryParse(node.GetAttribute("MaxSizeKB"), NumberStyles.Integer, CultureInfo.InvariantCulture, out kb) || kb < MinInventoryMaxKB || kb > MaxInventoryMaxKB) kb = DefaultInventoryMaxKB;
                return kb * 1024L;
            }
            catch (Exception ex)
            {
                // Fail closed: settings that cannot be read write nothing.
                Log("Inventory settings not readable, the inventory file is not written (" + ex.GetType().Name + ").");
                return 0;
            }
        }

        /// <summary>Order of the status values for "worst of": OK, Unknown, Pending, Error; -1 for any other text.</summary>
        static int InventoryStatusRank(string status)
        {
            switch (status)
            {
                case "OK": return 0;
                case "Unknown": return 1;
                case "Pending": return 2;
                case "Error": return 3;
                default: return -1;
            }
        }

        static readonly string[] InventoryStatusNames = { "OK", "Unknown", "Pending", "Error" };

        /// <summary>
        /// One line of the inventory file from the JSON answer of HealthStatus.ps1, or null when the answer has no rows or is not JSON.
        /// Fixed schema (version 1), always all fields in this order: SchemaVersion, TimeGenerated (UTC, ISO 8601), Mode (Client or
        /// TerminalServer), Overall (worst status of all rows; a Collection row counts as Error), one field per check type of
        /// InventoryTypes with the worst status of its rows ("" = not checked), FailedApps (app ID:error code, app ID:Stalled or
        /// app ID:- without a valid code; separated by ";", at most MaxInventoryApps). Only Id, Status and the list Apps (Id, Problem,
        /// Code) are read, never Name or Detail: no user name, no path and no app name reaches the file. A status other than OK, Pending,
        /// Error or Unknown counts as Unknown; an app ID that is not a GUID and an unknown problem are left out.
        /// </summary>
        static string BuildInventoryLine(string json, bool terminalServer, DateTime utcNow)
        {
            if (string.IsNullOrEmpty(json)) return null;
            Dictionary<string, int> worst = new Dictionary<string, int>(StringComparer.Ordinal);
            List<string> apps = new List<string>();
            int overall = -1;
            try
            {
                using (JsonDocument document = JsonDocument.Parse(json, new JsonDocumentOptions { MaxDepth = 8 }))
                {
                    JsonElement top = document.RootElement;
                    List<JsonElement> rows = new List<JsonElement>();
                    // ConvertTo-Json writes a single row as an object, several rows as an array.
                    if (top.ValueKind == JsonValueKind.Object) rows.Add(top);
                    else if (top.ValueKind == JsonValueKind.Array) { foreach (JsonElement item in top.EnumerateArray()) rows.Add(item); }
                    else return null;
                    foreach (JsonElement row in rows)
                    {
                        if (row.ValueKind != JsonValueKind.Object) continue;
                        string id = JsonText(row, "Id");
                        int rank = InventoryStatusRank(JsonText(row, "Status"));
                        if (rank < 0) rank = 1;
                        if (id == "Collection") rank = 3;
                        if (rank > overall) overall = rank;
                        if (Array.IndexOf(InventoryTypes, id) < 0) continue;
                        int known;
                        if (!worst.TryGetValue(id, out known) || rank > known) worst[id] = rank;
                        JsonElement list;
                        if (id != "Applications" || !row.TryGetProperty("Apps", out list)) continue;
                        List<JsonElement> entries = new List<JsonElement>();
                        if (list.ValueKind == JsonValueKind.Object) entries.Add(list);
                        else if (list.ValueKind == JsonValueKind.Array) { foreach (JsonElement item in list.EnumerateArray()) entries.Add(item); }
                        foreach (JsonElement entry in entries)
                        {
                            if (apps.Count >= MaxInventoryApps) break;
                            if (entry.ValueKind != JsonValueKind.Object) continue;
                            string appId = JsonText(entry, "Id");
                            if (!AppIdPattern.IsMatch(appId)) continue;
                            string problem = JsonText(entry, "Problem");
                            string value;
                            if (problem == "Stalled") value = "Stalled";
                            else if (problem == "Failed")
                            {
                                string code = JsonText(entry, "Code");
                                value = InventoryAppCodePattern.IsMatch(code) ? code : EventNoValue;
                            }
                            else continue;
                            string text = appId + ":" + value;
                            if (!apps.Contains(text)) apps.Add(text);
                        }
                    }
                }
            }
            catch (JsonException) { return null; }
            if (overall < 0) return null;
            using (MemoryStream stream = new MemoryStream())
            {
                using (Utf8JsonWriter writer = new Utf8JsonWriter(stream))
                {
                    writer.WriteStartObject();
                    writer.WriteNumber("SchemaVersion", InventorySchemaVersion);
                    writer.WriteString("TimeGenerated", utcNow.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture));
                    writer.WriteString("Mode", terminalServer ? "TerminalServer" : "Client");
                    writer.WriteString("Overall", InventoryStatusNames[overall]);
                    foreach (string type in InventoryTypes)
                    {
                        int rank;
                        writer.WriteString(type, worst.TryGetValue(type, out rank) ? InventoryStatusNames[rank] : "");
                    }
                    writer.WriteString("FailedApps", string.Join(";", apps));
                    writer.WriteEndObject();
                }
                return Encoding.UTF8.GetString(stream.ToArray());
            }
        }

        /// <summary>
        /// Appends one line (BuildInventoryLine) to ProgramData\SelfX\Inventory\SelfX.Inventory.json after a full health run, when
        /// Health_Config.xml switches the inventory on. Nothing is written while the data folder is not safe or the device status is
        /// off (mode TerminalServer with TerminalServer_Health Off). The folder inherits the rights of ProgramData\SelfX (SYSTEM and
        /// administrators), like the cache. A folder or file that is a link is not used. When the file would grow above MaxSizeKB,
        /// it is renamed to SelfX.Inventory.json.old (an older .old is deleted first): the name does not match the file pattern
        /// SelfX.Inventory.json of a collector, so no line is read twice. UTF-8 without byte order mark, one line per run.
        /// </summary>
        void WriteInventory(string json)
        {
            long maxBytes = ReadInventoryMaxBytes();
            if (maxBytes <= 0 || !dataFolderSafe) return;
            if (ReadHealthAccess() == HealthAccess.Off) return;
            string line = BuildInventoryLine(json, IsTerminalServer(), DateTime.UtcNow);
            if (line == null)
            {
                Log("Inventory file: the health answer has no rows; no line written.");
                return;
            }
            byte[] bytes = new UTF8Encoding(false).GetBytes(line + "\n");
            try
            {
                lock (inventoryLock)
                {
                    string folder = Path.GetDirectoryName(inventoryFile);
                    Directory.CreateDirectory(folder);
                    if ((File.GetAttributes(folder) & FileAttributes.ReparsePoint) != 0)
                    {
                        Log("Inventory folder is a link; the inventory file is not written.");
                        return;
                    }
                    FileInfo info = new FileInfo(inventoryFile);
                    if (info.Exists)
                    {
                        if ((info.Attributes & FileAttributes.ReparsePoint) != 0)
                        {
                            Log("Inventory file is a link; it is not written.");
                            return;
                        }
                        if (info.Length + bytes.Length > maxBytes)
                        {
                            string old = inventoryFile + ".old";
                            if (File.Exists(old)) File.Delete(old);
                            File.Move(inventoryFile, old);
                        }
                    }
                    using (FileStream stream = new FileStream(inventoryFile, FileMode.Append, FileAccess.Write, FileShare.Read))
                    {
                        stream.Write(bytes, 0, bytes.Length);
                    }
                }
            }
            catch (Exception ex)
            {
                Log("Inventory file not written (" + ex.GetType().Name + ").");
            }
        }

        /// <summary>
        /// Log one timestamped line: the text is cleaned and cut at MaxLogMessageLength (text from requests, user names, errors).
        /// </summary>
        void Log(string message)
        {
            WriteLogEntry(CleanLogText(message));
        }

        /// <summary>
        /// D1: log one line (cleaned, at most MaxLogMessageLength) and below it the output of a script. Every output line is cleaned on
        /// its own (control characters, U+2028, U+2029 and U+0085 become '?'), cut at MaxOutputLineLength and indented by four spaces,
        /// so no output can start a line that looks like an entry with a time stamp. Empty lines are left out; cut output is marked.
        /// </summary>
        void LogWithOutput(string message, string output, bool outputCut)
        {
            StringBuilder entry = new StringBuilder(CleanLogText(message));
            if (!string.IsNullOrEmpty(output))
            {
                foreach (string line in output.Split(new string[] { "\r\n", "\n", "\r" }, StringSplitOptions.None))
                {
                    if (line.Trim().Length == 0) continue;
                    entry.Append(Environment.NewLine).Append("    ").Append(CleanLogLine(line, MaxOutputLineLength));
                }
            }
            if (outputCut)
            {
                entry.Append(Environment.NewLine).Append("    [output cut at ").Append(MaxOutputLength).Append(" characters]");
            }
            WriteLogEntry(entry.ToString());
        }

        /// <summary>
        /// D4: the name of the older file number n of SelfXService.log: 1 = SelfXService.log.old, n = SelfXService.log.n.old. Every name
        /// ends in .old, so the housekeeping (CleanupLogs, Log_Retention_Days) deletes them like the .old of the normal mode.
        /// </summary>
        static string DebugLogOldName(string path, int number)
        {
            return number <= 1 ? path + ".old" : path + "." + number.ToString(CultureInfo.InvariantCulture) + ".old";
        }

        /// <summary>
        /// D4: rotation in debug mode, called under logLock: the oldest file (number DebugLogOldFiles) is deleted, every other older file
        /// moves one number up, the current file becomes SelfXService.log.old. A link is never followed: File.Move and File.Delete act
        /// on the name, and the log folder is checked before (dataFolderSafe).
        /// </summary>
        static void RotateDebugLog(string path)
        {
            string oldest = DebugLogOldName(path, DebugLogOldFiles);
            if (File.Exists(oldest)) File.Delete(oldest);
            for (int number = DebugLogOldFiles - 1; number >= 1; number--)
            {
                string from = DebugLogOldName(path, number);
                if (File.Exists(from)) File.Move(from, DebugLogOldName(path, number + 1));
            }
            File.Move(path, DebugLogOldName(path, 1));
        }

        /// <summary>
        /// Append a timestamped entry (already cleaned by the caller) with serialized size-based log rotation.
        /// </summary>
        void WriteLogEntry(string message)
        {
            if (!dataFolderSafe) return;
            try
            {
                lock (logLock)
                {
                    Directory.CreateDirectory(logDirectory);
                    string path = Path.Combine(logDirectory, "SelfXService.log");
                    FileInfo info = new FileInfo(path);
                    // D4: in debug mode a larger file and DebugLogOldFiles older files; otherwise one .old as before.
                    bool debug = debugActive;
                    if (info.Exists && info.Length > (debug ? MaxDebugLogBytes : MaxLogBytes))
                    {
                        if (debug)
                        {
                            RotateDebugLog(path);
                        }
                        else
                        {
                            string old = path + ".old";
                            if (File.Exists(old))
                            {
                                File.Delete(old);
                            }
                            File.Move(path, old);
                        }
                    }
                    // The service runs for days: refresh the cached time zone (for example after the automatic
                    // time zone change during the OOBE) so the log shows the current local time of the device.
                    TimeZoneInfo.ClearCachedData();
                    File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + message + Environment.NewLine, Encoding.UTF8);
                }
            }
            catch { }
        }
    }

    /// <summary>
    /// Delete folder trees as SYSTEM without following junctions or symbolic links and without a time window
    /// between check and delete (installer helper: /removetree: and /cleandata: of SelfXService.exe).
    /// Every entry is opened once with FILE_FLAG_OPEN_REPARSE_POINT (a link is opened itself, never its target), is
    /// judged on that handle (link, folder, owner) and is deleted through the same handle. A folder is held open
    /// (no share-delete) while its content is processed, so it cannot be renamed or replaced meanwhile.
    /// </summary>
    public static class SafeTree
    {
        const uint DELETE = 0x00010000;
        const uint READ_CONTROL = 0x00020000;
        const uint FILE_READ_ATTRIBUTES = 0x00000080;
        const uint SHARE_READ_WRITE = 0x00000003;
        const uint OPEN_EXISTING = 3;
        const uint FILE_FLAG_BACKUP_SEMANTICS = 0x02000000;
        const uint FILE_FLAG_OPEN_REPARSE_POINT = 0x00200000;
        const uint FILE_ATTRIBUTE_DIRECTORY = 0x10;
        const uint FILE_ATTRIBUTE_REPARSE_POINT = 0x400;
        const int FileBasicInfo = 0;
        const int FileStandardInfo = 1;
        const int FileAttributeTagInfo = 9;
        const int FileDispositionInfoEx = 21;
        // /cleanold: limits. The age is checked on the handle (newest of creation, write and change time); the depth limit
        // only protects the stack against a deeply nested folder that a user created in Windows\Temp.
        const int CleanOldMinDays = 1;
        const int CleanOldMaxDays = 365;
        const int CleanOldMaxDepth = 64;
        const uint DISPOSITION_DELETE_POSIX_IGNORE_READONLY = 0x13;
        const int ERROR_FILE_NOT_FOUND = 2;
        const int ERROR_PATH_NOT_FOUND = 3;
        const int ERROR_ACCESS_DENIED = 5;
        const int ERROR_SHARING_VIOLATION = 32;
        const int ERROR_DIR_NOT_EMPTY = 145;
        // Reported for an entry whose handle names another path than expected (a parent folder became a link after it was opened).
        const int ERROR_CANT_RESOLVE_FILENAME = 1921;
        // Entries below the root are listed through the handle of their folder and opened relative to that handle (NtCreateFile with
        // RootDirectory), never by a path string: a folder that becomes a link after it was opened then yields nothing outside.
        const uint FILE_LIST_DIRECTORY = 0x00000001;
        const uint SYNCHRONIZE = 0x00100000;
        const uint FILE_OPEN = 1;
        const uint FILE_DIRECTORY_FILE = 0x00000001;
        const uint FILE_SYNCHRONOUS_IO_NONALERT = 0x00000020;
        const uint FILE_OPEN_FOR_BACKUP_INTENT = 0x00004000;
        const uint FILE_OPEN_REPARSE_POINT_OPTION = 0x00200000;
        const int FileFullDirectoryInfo = 14;
        const int FileFullDirectoryRestartInfo = 15;
        const int ERROR_INVALID_DATA = 13;
        const int ERROR_NO_MORE_FILES = 18;
        const int ERROR_INVALID_NAME = 123;
        // Reported for an entry whose type changed between listing and opening (a file became a folder): it is not entered.
        const int ERROR_DIRECTORY = 267;
        // One component of a local path (NTFS: 255 UTF-16 units). A longer or empty name, or one with a separator, is refused.
        const int MaxNameLength = 255;
        // Buffer for one call of GetFileInformationByHandleEx(FileFullDirectoryInfo); the listing repeats until ERROR_NO_MORE_FILES.
        const int ListBufferSize = 65536;
        // Offsets in FILE_FULL_DIR_INFO (winbase.h): NextEntryOffset 0, FileAttributes 56, FileNameLength 60, FileName 68.
        const int DirInfoAttributes = 56;
        const int DirInfoNameLength = 60;
        const int DirInfoName = 68;

        [StructLayout(LayoutKind.Sequential)]
        struct FILE_ATTRIBUTE_TAG_INFO { public uint FileAttributes; public uint ReparseTag; }

        [StructLayout(LayoutKind.Sequential)]
        struct FILE_DISPOSITION_INFO_EX { public uint Flags; }

        // FILE_BASIC_INFO (winbase.h): times as FILETIME (UTC, 100-ns intervals since 1601).
        [StructLayout(LayoutKind.Sequential)]
        struct FILE_BASIC_INFO { public long CreationTime; public long LastAccessTime; public long LastWriteTime; public long ChangeTime; public uint FileAttributes; }

        // FILE_STANDARD_INFO (winbase.h).
        [StructLayout(LayoutKind.Sequential)]
        struct FILE_STANDARD_INFO { public long AllocationSize; public long EndOfFile; public uint NumberOfLinks; public byte DeletePending; public byte Directory; }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_ATTRIBUTE_TAG_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_BASIC_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_STANDARD_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool SetFileInformationByHandle(SafeFileHandle handle, int infoClass, ref FILE_DISPOSITION_INFO_EX info, uint size);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern uint GetFinalPathNameByHandleW(SafeFileHandle handle, StringBuilder path, uint size, uint flags);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, IntPtr buffer, uint size);

        // UNICODE_STRING, OBJECT_ATTRIBUTES and IO_STATUS_BLOCK of NtCreateFile (winternl.h); Length and MaximumLength in bytes.
        [StructLayout(LayoutKind.Sequential)]
        struct UNICODE_STRING { public ushort Length; public ushort MaximumLength; public IntPtr Buffer; }

        [StructLayout(LayoutKind.Sequential)]
        struct OBJECT_ATTRIBUTES { public int Length; public IntPtr RootDirectory; public IntPtr ObjectName; public uint Attributes; public IntPtr SecurityDescriptor; public IntPtr SecurityQualityOfService; }

        [StructLayout(LayoutKind.Sequential)]
        struct IO_STATUS_BLOCK { public IntPtr Status; public UIntPtr Information; }

        [DllImport("ntdll.dll", ExactSpelling = true)]
        static extern int NtCreateFile(out IntPtr handle, uint access, ref OBJECT_ATTRIBUTES attributes, out IO_STATUS_BLOCK status, IntPtr allocationSize,
            uint fileAttributes, uint share, uint disposition, uint options, IntPtr eaBuffer, uint eaLength);

        [DllImport("ntdll.dll", ExactSpelling = true)]
        static extern int RtlNtStatusToDosError(int status);

        [DllImport("advapi32.dll")]
        static extern uint GetSecurityInfo(SafeFileHandle handle, int objectType, uint info, out IntPtr owner, out IntPtr group, out IntPtr dacl, out IntPtr sacl, out IntPtr descriptor);

        [DllImport("kernel32.dll")]
        static extern IntPtr LocalFree(IntPtr memory);

        sealed class Result
        {
            public int Failed;
            public readonly List<string> Messages = new List<string>();
            public void Fail(string path, int error)
            {
                Failed++;
                if (Messages.Count < 20) Messages.Add("SELFX-SAFEDELETE-ERROR: " + path + " (Windows error " + error + ")");
            }
        }

        static string Extended(string fullPath)
        {
            return fullPath.StartsWith(@"\\?\", StringComparison.Ordinal) ? fullPath : @"\\?\" + fullPath;
        }

        static SafeFileHandle Open(string path, uint access)
        {
            return CreateFileW(Extended(path), access, SHARE_READ_WRITE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT, IntPtr.Zero);
        }

        static bool GetAttributes(SafeFileHandle handle, out uint attributes)
        {
            FILE_ATTRIBUTE_TAG_INFO info;
            attributes = 0;
            if (!GetFileInformationByHandleEx(handle, FileAttributeTagInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_ATTRIBUTE_TAG_INFO)))) return false;
            attributes = info.FileAttributes;
            return true;
        }

        static string GetOwnerSid(SafeFileHandle handle)
        {
            IntPtr owner, group, dacl, sacl, descriptor;
            if (GetSecurityInfo(handle, 1, 1, out owner, out group, out dacl, out sacl, out descriptor) != 0) return null;
            try { return new SecurityIdentifier(owner).Value; }
            finally { if (descriptor != IntPtr.Zero) LocalFree(descriptor); }
        }

        // The handle must name exactly the expected path: a link in a parent folder would show a different final path.
        static bool PathMatches(SafeFileHandle handle, string fullPath)
        {
            StringBuilder builder = new StringBuilder(1024);
            uint length = GetFinalPathNameByHandleW(handle, builder, (uint)builder.Capacity, 0);
            if (length == 0 || length >= builder.Capacity) return false;
            return string.Equals(builder.ToString().TrimEnd('\\'), Extended(fullPath).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase);
        }

        sealed class Entry
        {
            public string Name;
            public uint Attributes;
        }

        // A plain name of one directory entry: not empty, at most MaxNameLength, no separator, no colon and no control character.
        static bool IsPlainName(string name)
        {
            if (string.IsNullOrEmpty(name) || name.Length > MaxNameLength) return false;
            foreach (char c in name) { if (c == '\\' || c == '/' || c == ':' || c < ' ') return false; }
            return name != "." && name != "..";
        }

        // Lists the entries of the folder behind the handle (opened with FILE_LIST_DIRECTORY): what the folder object holds, not what
        // a path names now. "." and ".." are skipped; a malformed record or name stops the listing (fail closed).
        static bool ListChildren(SafeFileHandle folder, List<Entry> entries, out int error)
        {
            error = 0;
            IntPtr buffer = Marshal.AllocHGlobal(ListBufferSize);
            try
            {
                int infoClass = FileFullDirectoryRestartInfo;
                while (true)
                {
                    if (!GetFileInformationByHandleEx(folder, infoClass, buffer, (uint)ListBufferSize))
                    {
                        error = Marshal.GetLastWin32Error();
                        if (error == ERROR_NO_MORE_FILES) { error = 0; return true; }
                        return false;
                    }
                    infoClass = FileFullDirectoryInfo;
                    int offset = 0;
                    while (true)
                    {
                        if (offset + DirInfoName > ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        IntPtr record = IntPtr.Add(buffer, offset);
                        int next = Marshal.ReadInt32(record, 0);
                        uint attributes = unchecked((uint)Marshal.ReadInt32(record, DirInfoAttributes));
                        int nameBytes = Marshal.ReadInt32(record, DirInfoNameLength);
                        if (nameBytes <= 0 || nameBytes % 2 != 0 || offset + DirInfoName + nameBytes > ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        string name = Marshal.PtrToStringUni(IntPtr.Add(record, DirInfoName), nameBytes / 2);
                        if (name != "." && name != "..")
                        {
                            if (!IsPlainName(name)) { error = ERROR_INVALID_NAME; return false; }
                            entries.Add(new Entry { Name = name, Attributes = attributes });
                        }
                        if (next == 0) break;
                        if (next < DirInfoName || next % 8 != 0 || offset + next >= ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        offset += next;
                    }
                }
            }
            finally { Marshal.FreeHGlobal(buffer); }
        }

        // Opens one entry relative to the open handle of its folder (NtCreateFile with RootDirectory), without following a link in the
        // entry itself (FILE_OPEN_REPARSE_POINT) and for backup intent like CreateFile with FILE_FLAG_BACKUP_SEMANTICS. Synchronous
        // handle, so a folder can be listed through it. error is a Windows error code.
        static SafeFileHandle OpenRelative(SafeFileHandle folder, string name, uint access, uint options, out int error)
        {
            error = 0;
            IntPtr nameBuffer = Marshal.StringToHGlobalUni(name);
            bool added = false;
            try
            {
                folder.DangerousAddRef(ref added);
                UNICODE_STRING objectName = new UNICODE_STRING { Length = (ushort)(name.Length * 2), MaximumLength = (ushort)(name.Length * 2 + 2), Buffer = nameBuffer };
                IntPtr namePointer = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(UNICODE_STRING)));
                try
                {
                    Marshal.StructureToPtr(objectName, namePointer, false);
                    // No OBJ_CASE_INSENSITIVE: the exact name from the listing is opened, also in a case-sensitive folder.
                    OBJECT_ATTRIBUTES attributes = new OBJECT_ATTRIBUTES { Length = Marshal.SizeOf(typeof(OBJECT_ATTRIBUTES)), RootDirectory = folder.DangerousGetHandle(), ObjectName = namePointer };
                    IntPtr raw;
                    IO_STATUS_BLOCK status;
                    int result = NtCreateFile(out raw, access | SYNCHRONIZE, ref attributes, out status, IntPtr.Zero, 0, SHARE_READ_WRITE, FILE_OPEN,
                        options | FILE_SYNCHRONOUS_IO_NONALERT | FILE_OPEN_FOR_BACKUP_INTENT | FILE_OPEN_REPARSE_POINT_OPTION, IntPtr.Zero, 0);
                    if (result < 0) { error = RtlNtStatusToDosError(result); return new SafeFileHandle(IntPtr.Zero, false); }
                    return new SafeFileHandle(raw, true);
                }
                finally { Marshal.FreeHGlobal(namePointer); }
            }
            finally
            {
                if (added) folder.DangerousRelease();
                Marshal.FreeHGlobal(nameBuffer);
            }
        }

        // Opens a listed entry relative to its folder. A real folder of the listing is opened as a folder and with FILE_LIST_DIRECTORY
        // (listable); anything else without, so a file in use keeps the sharing rules of before. The handle is kept only when it names
        // exactly parent path + name (defense in depth: the relative open already ignores what the parent path names now).
        static SafeFileHandle OpenChild(SafeFileHandle folder, string folderPath, Entry entry, uint access, out string path, out bool listable, out bool redirected, out int error)
        {
            path = folderPath + "\\" + entry.Name;
            redirected = false;
            listable = (entry.Attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (entry.Attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
            SafeFileHandle handle = OpenRelative(folder, entry.Name, access | (listable ? FILE_LIST_DIRECTORY : 0), listable ? FILE_DIRECTORY_FILE : 0, out error);
            if (handle.IsInvalid || PathMatches(handle, path)) return handle;
            redirected = true;
            handle.Dispose();
            return new SafeFileHandle(IntPtr.Zero, false);
        }

        static bool DeleteByHandle(SafeFileHandle handle, out int error)
        {
            FILE_DISPOSITION_INFO_EX info = new FILE_DISPOSITION_INFO_EX();
            info.Flags = DISPOSITION_DELETE_POSIX_IGNORE_READONLY;
            error = 0;
            if (SetFileInformationByHandle(handle, FileDispositionInfoEx, ref info, (uint)Marshal.SizeOf(typeof(FILE_DISPOSITION_INFO_EX)))) return true;
            error = Marshal.GetLastWin32Error();
            return false;
        }

        // Deletes the object behind the open handle: a link or file directly, a folder after its content. list is a handle of the same
        // object with FILE_LIST_DIRECTORY, or null when the entry was not listed as a folder.
        static void RemoveOpen(SafeFileHandle handle, SafeFileHandle list, string path, Result result)
        {
            uint attributes;
            int error;
            if (!GetAttributes(handle, out attributes)) { result.Fail(path, Marshal.GetLastWin32Error()); return; }
            bool isFolder = (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
            // A file of the listing that is a folder now is not entered (its type changed meanwhile).
            if (isFolder && list == null) { result.Fail(path, ERROR_DIRECTORY); return; }
            for (int attempt = 0; attempt < 5; attempt++)
            {
                if (isFolder)
                {
                    List<Entry> children = new List<Entry>();
                    int listError;
                    if (!ListChildren(list, children, out listError)) { result.Fail(path, listError); return; }
                    foreach (Entry child in children) RemoveEntry(list, path, child, result);
                }
                if (DeleteByHandle(handle, out error)) return;
                // Someone added entries meanwhile: go through the folder again (bounded).
                if (!(isFolder && error == ERROR_DIR_NOT_EMPTY && result.Failed == 0)) { result.Fail(path, error); return; }
            }
            result.Fail(path, ERROR_DIR_NOT_EMPTY);
        }

        static void RemoveEntry(SafeFileHandle folder, string folderPath, Entry entry, Result result)
        {
            string path;
            bool listable, redirected;
            int error;
            using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out path, out listable, out redirected, out error))
            {
                if (redirected) { result.Fail(path, ERROR_CANT_RESOLVE_FILENAME); return; }
                if (handle.IsInvalid)
                {
                    if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Fail(path, error);
                    return;
                }
                RemoveOpen(handle, listable ? handle : null, path, result);
            }
        }

        // Folders and files that belong to a trusted owner are kept; links and entries of other owners are deleted. folder is a handle
        // of folderPath with FILE_LIST_DIRECTORY.
        static void CleanFolder(SafeFileHandle folder, string folderPath, HashSet<string> trusted, string skipFolder, Result result)
        {
            List<Entry> children = new List<Entry>();
            int listError;
            if (!ListChildren(folder, children, out listError)) { result.Fail(folderPath, listError); return; }
            foreach (Entry entry in children)
            {
                string child;
                bool listable, redirected;
                int error;
                using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | READ_CONTROL | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error))
                {
                    if (redirected) { result.Fail(child, ERROR_CANT_RESOLVE_FILENAME); continue; }
                    if (handle.IsInvalid)
                    {
                        if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Fail(child, error);
                        continue;
                    }
                    uint attributes;
                    if (!GetAttributes(handle, out attributes)) { result.Fail(child, Marshal.GetLastWin32Error()); continue; }
                    string owner = GetOwnerSid(handle);
                    bool isLink = (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                    if (isLink || owner == null || !trusted.Contains(owner)) { RemoveOpen(handle, listable ? handle : null, child, result); continue; }
                    if ((attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && !string.Equals(child.TrimEnd('\\'), skipFolder, StringComparison.OrdinalIgnoreCase))
                    {
                        if (!listable) { result.Fail(child, ERROR_DIRECTORY); continue; }
                        CleanFolder(handle, child, trusted, skipFolder, result);
                    }
                }
            }
        }

        sealed class OldResult
        {
            public int Removed;
            public int Kept;
            public long Bytes;
        }

        // Newest of creation, write and change time (UTC): a file copied or renamed into the folder counts as new.
        static bool GetNewestTime(SafeFileHandle handle, out DateTime newest, out uint attributes)
        {
            FILE_BASIC_INFO info;
            newest = DateTime.MaxValue;
            attributes = 0;
            if (!GetFileInformationByHandleEx(handle, FileBasicInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_BASIC_INFO)))) return false;
            long ticks = Math.Max(info.CreationTime, Math.Max(info.LastWriteTime, info.ChangeTime));
            if (ticks < 0) return false;
            newest = DateTime.FromFileTimeUtc(ticks);
            attributes = info.FileAttributes;
            return true;
        }

        // Size of a file with one name only; a hard link frees nothing when it is deleted.
        static long FreedBytes(SafeFileHandle handle)
        {
            FILE_STANDARD_INFO info;
            if (!GetFileInformationByHandleEx(handle, FileStandardInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_STANDARD_INFO)))) return 0;
            return info.NumberOfLinks == 1 && info.EndOfFile > 0 ? info.EndOfFile : 0;
        }

        // Deletes every entry below the (open) folder whose newest time is before the cutoff. A link is deleted itself and never
        // followed; a real folder is held open while its content is processed and is deleted afterwards when it is old and empty.
        // An entry that is in use or denied is kept and counted: that is normal in Windows\Temp and not an error. folder is a handle
        // of folderPath with FILE_LIST_DIRECTORY.
        static void CleanOld(SafeFileHandle folder, string folderPath, DateTime cutoff, int depth, OldResult result)
        {
            if (depth > CleanOldMaxDepth) { result.Kept++; return; }
            List<Entry> children = new List<Entry>();
            int listError;
            if (!ListChildren(folder, children, out listError)) { result.Kept++; return; }
            foreach (Entry entry in children)
            {
                string child;
                bool listable, redirected;
                int error;
                using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error))
                {
                    if (redirected) { result.Kept++; continue; }
                    if (handle.IsInvalid)
                    {
                        if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Kept++;
                        continue;
                    }
                    DateTime newest;
                    uint attributes;
                    if (!GetNewestTime(handle, out newest, out attributes)) { result.Kept++; continue; }
                    bool isLink = (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                    bool isFolder = !isLink && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
                    bool old = newest < cutoff;
                    if (isFolder)
                    {
                        if (!listable) { result.Kept++; continue; }
                        CleanOld(handle, child, cutoff, depth + 1, result);
                        if (!old) continue;
                        // Fails with ERROR_DIR_NOT_EMPTY when a newer entry is left: the folder then stays.
                        int folderError;
                        if (DeleteByHandle(handle, out folderError)) result.Removed++;
                        else result.Kept++;
                        continue;
                    }
                    if (!old) continue;
                    long size = isLink ? 0 : FreedBytes(handle);
                    int fileError;
                    if (DeleteByHandle(handle, out fileError)) { result.Removed++; result.Bytes += size; }
                    else result.Kept++;
                }
            }
        }

        /// <summary>
        /// R1: cleans the folder of the run files (Logs\Runs) in the service process: every file whose newest time is before cutoff is
        /// deleted, then the oldest files until at most keep files are left. A link (to a file or a folder) is deleted itself and never
        /// followed; a real folder in it is left alone (the service creates none). Every entry is opened once relative to the handle of
        /// the root (OpenChild) and deleted through that handle; all handles of one cleaning stay open until the end, so no entry can be
        /// replaced between the decision and the delete. The root must be a real folder at its path (no link in the path). Returns the
        /// number of deleted entries, -1 when the root is not usable; a missing root is 0.
        /// </summary>
        internal static int CleanRunFiles(string root, DateTime cutoff, int keep)
        {
            int removed = 0;
            List<KeyValuePair<DateTime, SafeFileHandle>> files = new List<KeyValuePair<DateTime, SafeFileHandle>>();
            try
            {
                using (SafeFileHandle folder = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                {
                    uint attributes;
                    if (folder.IsInvalid)
                    {
                        int error = Marshal.GetLastWin32Error();
                        return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? 0 : -1;
                    }
                    if (!PathMatches(folder, root)) return -1;
                    if (!GetAttributes(folder, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0) return -1;
                    List<Entry> children = new List<Entry>();
                    int listError;
                    if (!ListChildren(folder, children, out listError)) return -1;
                    foreach (Entry entry in children)
                    {
                        string child;
                        bool listable, redirected;
                        int error;
                        SafeFileHandle handle = OpenChild(folder, root, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error);
                        if (redirected || handle.IsInvalid) { handle.Dispose(); continue; }
                        DateTime newest;
                        uint childAttributes;
                        if (!GetNewestTime(handle, out newest, out childAttributes)) { handle.Dispose(); continue; }
                        bool isLink = (childAttributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                        if (isLink)
                        {
                            int linkError;
                            if (DeleteByHandle(handle, out linkError)) removed++;
                            handle.Dispose();
                            continue;
                        }
                        if ((childAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) { handle.Dispose(); continue; }
                        files.Add(new KeyValuePair<DateTime, SafeFileHandle>(newest, handle));
                    }
                    // Oldest first: the old ones go, then the oldest until keep files are left.
                    files.Sort((a, b) => a.Key.CompareTo(b.Key));
                    int left = files.Count;
                    foreach (KeyValuePair<DateTime, SafeFileHandle> file in files)
                    {
                        if (file.Key >= cutoff && left <= keep) break;
                        int deleteError;
                        if (DeleteByHandle(file.Value, out deleteError)) { removed++; left--; }
                    }
                }
            }
            catch (Exception)
            {
                return -1;
            }
            finally
            {
                foreach (KeyValuePair<DateTime, SafeFileHandle> file in files) file.Value.Dispose();
            }
            return removed;
        }

        /// <summary>The fixed folders of /cleanold:, resolved through known folders of Windows (never from an argument, an
        /// environment variable or the registry). Content\Incoming, Content\Staging and IMECache: Microsoft Learn, "Understanding
        /// the flow behind deployment, delivery, and processing of a Win32 application through Intune". null for an unknown key.</summary>
        internal static string CleanOldRoot(string key)
        {
            string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
            string ime = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Microsoft Intune Management Extension", "Content");
            switch (key)
            {
                case "WindowsTemp": return string.IsNullOrEmpty(windows) ? null : Path.Combine(windows, "Temp");
                case "ImeIncoming": return Path.Combine(ime, "Incoming");
                case "ImeStaging": return Path.Combine(ime, "Staging");
                case "ImeCache": return string.IsNullOrEmpty(windows) ? null : Path.Combine(windows, "IMECache");
                default: return null;
            }
        }

        /// <summary>/cleanold:&lt;key&gt; /minage:&lt;days&gt;: deletes entries older than the given number of days below one fixed
        /// folder (CleanOldRoot). /cleanoldpath:&lt;absolute path&gt; does the same below any local folder for the tests and is
        /// refused when the process runs as SYSTEM, so the service account only ever cleans the fixed folders. A missing folder
        /// is not an error. Prints SELFX-CLEANOLD-OK removed=&lt;n&gt; kept=&lt;n&gt; bytes=&lt;n&gt;. Exit 0 = done (entries in use are
        /// kept), 1 = the folder is a link, lies behind a link or is not a folder, 2 = invalid arguments.</summary>
        public static int RunCleanOld(string key, string testPath, string minAge)
        {
            int days;
            if (string.IsNullOrEmpty(minAge) || !Regex.IsMatch(minAge, @"^[0-9]{1,3}\z") || !int.TryParse(minAge, NumberStyles.None, CultureInfo.InvariantCulture, out days) ||
                days < CleanOldMinDays || days > CleanOldMaxDays)
            {
                Console.WriteLine("SELFX-CLEANOLD-ERROR: /minage: must be a number of days from " + CleanOldMinDays + " to " + CleanOldMaxDays + ".");
                return 2;
            }
            string root;
            if (testPath != null)
            {
                if (key != null) { Console.WriteLine("SELFX-CLEANOLD-ERROR: use either /cleanold: or /cleanoldpath:."); return 2; }
                using (WindowsIdentity identity = WindowsIdentity.GetCurrent())
                {
                    if (identity.IsSystem) { Console.WriteLine("SELFX-CLEANOLD-ERROR: /cleanoldpath: is refused for SYSTEM."); return 2; }
                }
                root = FullPathOrNull(testPath);
            }
            else root = key == null ? null : CleanOldRoot(key);
            if (root == null) { Console.WriteLine("SELFX-CLEANOLD-ERROR: unknown folder."); return 2; }
            root = Path.GetFullPath(root).TrimEnd('\\');

            OldResult result = new OldResult();
            try
            {
                using (SafeFileHandle handle = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                {
                    uint attributes;
                    if (handle.IsInvalid)
                    {
                        int error = Marshal.GetLastWin32Error();
                        if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) { Console.WriteLine("SELFX-CLEANOLD-OK removed=0 kept=0 bytes=0"); return 0; }
                        Console.WriteLine("SELFX-CLEANOLD-ERROR: the folder cannot be opened (Windows error " + error + ").");
                        return 1;
                    }
                    if (!PathMatches(handle, root)) { Console.WriteLine("SELFX-CLEANOLD-ERROR: a link lies in the path of the folder."); return 1; }
                    if (!GetAttributes(handle, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0)
                    {
                        Console.WriteLine("SELFX-CLEANOLD-ERROR: the folder is not a real folder.");
                        return 1;
                    }
                    // The root stays open (no share-delete) until the end, so it cannot be renamed or replaced by a link meanwhile.
                    CleanOld(handle, root, DateTime.UtcNow.AddDays(-days), 0, result);
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine("SELFX-CLEANOLD-ERROR: " + ex.GetType().Name);
                return 1;
            }
            Console.WriteLine(string.Format(CultureInfo.InvariantCulture, "SELFX-CLEANOLD-OK removed={0} kept={1} bytes={2}", result.Removed, result.Kept, result.Bytes));
            return 0;
        }

        static string FullPathOrNull(string path)
        {
            if (string.IsNullOrWhiteSpace(path) || path.StartsWith(@"\\", StringComparison.Ordinal) || !Path.IsPathRooted(path)) return null;
            string full = Path.GetFullPath(path).TrimEnd('\\');
            return full.Length > 3 ? full : null;
        }

        /// <summary>mode "removetree": delete the path itself and everything below it; mode "cleandata": delete links and
        /// foreign-owned entries below the path (the path itself is kept). Returns 0 only when everything worked.</summary>
        public static int Run(string mode, string path, string trustedSids, string skipRelative)
        {
            string full = FullPathOrNull(path);
            if (full == null) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: the path must be an absolute local path."); return 2; }
            Result result = new Result();
            try
            {
                if (mode == "removetree")
                {
                    // The root is opened with FILE_LIST_DIRECTORY, so a folder can be listed through this handle. A file that denies
                    // reading (sharing or rights) is opened again without it, as before: it is then deleted itself, a folder is not entered.
                    bool listable = true;
                    SafeFileHandle opened = Open(full, DELETE | FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY);
                    int firstError = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                    if (firstError == ERROR_SHARING_VIOLATION || firstError == ERROR_ACCESS_DENIED)
                    {
                        opened.Dispose();
                        listable = false;
                        opened = Open(full, DELETE | FILE_READ_ATTRIBUTES);
                    }
                    using (SafeFileHandle handle = opened)
                    {
                        if (handle.IsInvalid)
                        {
                            int error = listable ? firstError : Marshal.GetLastWin32Error();
                            if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) { Console.WriteLine("SELFX-SAFEDELETE-OK"); return 0; }
                            result.Fail(full, error);
                        }
                        else if (!PathMatches(handle, full)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: a link lies in the path of " + full); return 1; }
                        else RemoveOpen(handle, listable ? handle : null, full, result);
                    }
                }
                else
                {
                    HashSet<string> trusted = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                    foreach (string sid in (trustedSids ?? "").Split(new char[] { ';' }, StringSplitOptions.RemoveEmptyEntries))
                    {
                        if (!Regex.IsMatch(sid, @"^S-1-[0-9]+(-[0-9]+)+\z")) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: invalid SID in /trusted:."); return 2; }
                        trusted.Add(sid);
                    }
                    string skip = null;
                    if (!string.IsNullOrEmpty(skipRelative))
                    {
                        if (skipRelative.Contains("..") || Path.IsPathRooted(skipRelative)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: invalid /skip:."); return 2; }
                        skip = Path.GetFullPath(Path.Combine(full, skipRelative)).TrimEnd('\\');
                    }
                    using (SafeFileHandle handle = Open(full, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                    {
                        uint attributes;
                        if (handle.IsInvalid) { result.Fail(full, Marshal.GetLastWin32Error()); }
                        else if (!PathMatches(handle, full)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: a link lies in the path of " + full); return 1; }
                        else if (!GetAttributes(handle, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0)
                        {
                            Console.WriteLine("SELFX-SAFEDELETE-ERROR: " + full + " is not a real folder.");
                            return 1;
                        }
                        else CleanFolder(handle, full, trusted, skip, result);
                    }
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine("SELFX-SAFEDELETE-ERROR: " + ex.GetType().Name);
                return 1;
            }
            foreach (string message in result.Messages) Console.WriteLine(message);
            if (result.Failed > 0) { Console.WriteLine("SELFX-SAFEDELETE-FAILED: " + result.Failed); return 1; }
            Console.WriteLine("SELFX-SAFEDELETE-OK");
            return 0;
        }
    }

    /// <summary>
    /// Authenticode checks of Windows (WinVerifyTrust) for the trust mode Signature. Every check works on a handle that the
    /// caller keeps open, never shows a window and never asks the network: revocation is checked for the chain without the
    /// root from the local cache only (WTD_CACHE_ONLY_URL_RETRIEVAL), so a device without a network does not wait. A revocation
    /// list that is not in the cache does not make a signature invalid (the rule of Windows for Authenticode); a certificate that
    /// is known as revoked does. The thumbprint (SHA1) of the signer is read from the state data of the same call.
    /// </summary>
    internal static class SelfXTrust
    {
        internal sealed class Verdict
        {
            public string Reason = "Error";
            public string Thumbprint = "";
        }

        static readonly Guid GenericVerifyV2 = new Guid("00AAC56B-CD44-11d0-8CC2-00C04FC295EE");
        const uint WTD_UI_NONE = 2;
        const uint WTD_REVOKE_WHOLECHAIN = 1;
        const uint WTD_CHOICE_FILE = 1;
        const uint WTD_CHOICE_CATALOG = 2;
        const uint WTD_STATEACTION_VERIFY = 1;
        const uint WTD_STATEACTION_CLOSE = 2;
        const uint WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT = 0x80;
        const uint WTD_CACHE_ONLY_URL_RETRIEVAL = 0x1000;
        const uint WTD_DISABLE_MD2_MD4 = 0x2000;

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_FILE_INFO
        {
            public uint cbStruct;
            public IntPtr pcwszFilePath;
            public IntPtr hFile;
            public IntPtr pgKnownSubject;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_CATALOG_INFO
        {
            public uint cbStruct;
            public uint dwCatalogVersion;
            public IntPtr pcwszCatalogFilePath;
            public IntPtr pcwszMemberTag;
            public IntPtr pcwszMemberFilePath;
            public IntPtr hMemberFile;
            public IntPtr pbCalculatedFileHash;
            public uint cbCalculatedFileHash;
            public IntPtr pcCatalogContext;
            public IntPtr hCatAdmin;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_DATA
        {
            public uint cbStruct;
            public IntPtr pPolicyCallbackData;
            public IntPtr pSIPClientData;
            public uint dwUIChoice;
            public uint fdwRevocationChecks;
            public uint dwUnionChoice;
            public IntPtr pInfo;
            public uint dwStateAction;
            public IntPtr hWVTStateData;
            public IntPtr pwszURLReference;
            public uint dwProvFlags;
            public uint dwUIContext;
            public IntPtr pSignatureSettings;
        }

        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern int WinVerifyTrust(IntPtr window, ref Guid action, ref WINTRUST_DATA data);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperProvDataFromStateData(IntPtr stateData);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperGetProvSignerFromChain(IntPtr providerData, uint signerIndex, [MarshalAs(UnmanagedType.Bool)] bool counterSigner, uint counterSignerIndex);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperGetProvCertFromChain(IntPtr signer, uint certificateIndex);
        [DllImport("wintrust.dll", ExactSpelling = true, SetLastError = true, CharSet = CharSet.Unicode)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminAcquireContext2(out IntPtr catAdmin, IntPtr subsystem, string hashAlgorithm, IntPtr strongHashPolicy, uint flags);
        [DllImport("wintrust.dll", ExactSpelling = true, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminCalcHashFromFileHandle2(IntPtr catAdmin, SafeFileHandle file, ref uint hashSize, byte[] hash, uint flags);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminReleaseContext(IntPtr catAdmin, uint flags);

        /// <summary>Fixed text for a result of WinVerifyTrust (for the log; no text of the system is passed on).</summary>
        static string ReasonOf(int code)
        {
            switch (unchecked((uint)code))
            {
                case 0: return "Ok";
                case 0x800B0100: return "NoSignature";
                case 0x80096010: return "BadDigest";
                case 0x800B0109: return "UntrustedRoot";
                case 0x800B010A: return "Chaining";
                case 0x800B0101: return "Expired";
                case 0x800B010C: return "Revoked";
                case 0x800B0111: return "ExplicitDistrust";
                case 0x800B0004: return "SubjectNotTrusted";
                case 0x800B0003: return "SubjectFormUnknown";
                case 0x800B0001: return "ProviderUnknown";
                case 0x80092026: return "SecuritySettings";
                default: return "Error 0x" + code.ToString("X8", CultureInfo.InvariantCulture);
            }
        }

        /// <summary>WinVerifyTrust with the state data kept, the thumbprint of the signer read, the state data closed.</summary>
        static void Verify(uint choice, IntPtr info, Verdict verdict)
        {
            Guid action = GenericVerifyV2;
            WINTRUST_DATA data = new WINTRUST_DATA();
            data.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_DATA));
            data.dwUIChoice = WTD_UI_NONE;
            data.fdwRevocationChecks = WTD_REVOKE_WHOLECHAIN;
            data.dwUnionChoice = choice;
            data.pInfo = info;
            data.dwStateAction = WTD_STATEACTION_VERIFY;
            data.dwProvFlags = WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT | WTD_CACHE_ONLY_URL_RETRIEVAL | WTD_DISABLE_MD2_MD4;
            IntPtr noWindow = new IntPtr(-1);
            try
            {
                int code = WinVerifyTrust(noWindow, ref action, ref data);
                string thumbprint = "";
                if (data.hWVTStateData != IntPtr.Zero)
                {
                    IntPtr provider = WTHelperProvDataFromStateData(data.hWVTStateData);
                    IntPtr signer = provider == IntPtr.Zero ? IntPtr.Zero : WTHelperGetProvSignerFromChain(provider, 0, false, 0);
                    IntPtr providerCert = signer == IntPtr.Zero ? IntPtr.Zero : WTHelperGetProvCertFromChain(signer, 0);
                    if (providerCert != IntPtr.Zero)
                    {
                        // CRYPT_PROVIDER_CERT: DWORD cbStruct, then (aligned to the pointer size) PCCERT_CONTEXT pCert.
                        IntPtr context = Marshal.ReadIntPtr(providerCert, IntPtr.Size);
                        if (context != IntPtr.Zero)
                        {
                            using (X509Certificate2 certificate = new X509Certificate2(context)) { thumbprint = certificate.Thumbprint.ToUpperInvariant(); }
                        }
                    }
                }
                verdict.Thumbprint = thumbprint;
                verdict.Reason = ReasonOf(code);
            }
            finally
            {
                data.dwStateAction = WTD_STATEACTION_CLOSE;
                WinVerifyTrust(noWindow, ref action, ref data);
            }
        }

        /// <summary>
        /// Embedded signature of the file behind the open handle. The path names the file type (Windows chooses the reader for
        /// .ps1 or .dll by the extension); the content is the one of the handle, which the caller keeps open without write and
        /// delete sharing. Never throws: anything unexpected is the reason "Error".
        /// </summary>
        internal static Verdict VerifyEmbedded(string path, FileStream pinned)
        {
            Verdict verdict = new Verdict();
            IntPtr pathText = IntPtr.Zero, info = IntPtr.Zero;
            try
            {
                pinned.Position = 0;
                pathText = Marshal.StringToHGlobalUni(path);
                info = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WINTRUST_FILE_INFO)));
                WINTRUST_FILE_INFO file = new WINTRUST_FILE_INFO();
                file.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_FILE_INFO));
                file.pcwszFilePath = pathText;
                file.hFile = pinned.SafeFileHandle.DangerousGetHandle();
                Marshal.StructureToPtr(file, info, false);
                Verify(WTD_CHOICE_FILE, info, verdict);
            }
            catch (Exception)
            {
                verdict.Reason = "Error";
                verdict.Thumbprint = "";
            }
            finally
            {
                if (info != IntPtr.Zero) Marshal.FreeHGlobal(info);
                if (pathText != IntPtr.Zero) Marshal.FreeHGlobal(pathText);
                GC.KeepAlive(pinned);
            }
            return verdict;
        }

        /// <summary>
        /// The file behind the open handle is a member of the given catalog, and the catalog is signed: the catalog hash of the
        /// handle (CryptCATAdminCalcHashFromFileHandle2, SHA256; for XML and JSON the SHA256 of the bytes) is looked up in the
        /// catalog (WINTRUST_CATALOG_INFO with the calculated hash; the member tag is the hash as text, as New-FileCatalog writes
        /// it). The thumbprint is the one of the signer of the catalog. The caller keeps the catalog file pinned too. Never
        /// throws. A file that is not in the catalog and an unsigned catalog both give NoSignature.
        /// </summary>
        internal static Verdict VerifyCatalogMember(string catalogPath, string memberPath, FileStream pinned)
        {
            Verdict verdict = new Verdict();
            IntPtr admin = IntPtr.Zero, catalogText = IntPtr.Zero, memberText = IntPtr.Zero, tagText = IntPtr.Zero, hashMemory = IntPtr.Zero, info = IntPtr.Zero;
            try
            {
                if (!CryptCATAdminAcquireContext2(out admin, IntPtr.Zero, "SHA256", IntPtr.Zero, 0)) { admin = IntPtr.Zero; return verdict; }
                pinned.Position = 0;
                byte[] buffer = new byte[64];
                uint size = (uint)buffer.Length;
                if (!CryptCATAdminCalcHashFromFileHandle2(admin, pinned.SafeFileHandle, ref size, buffer, 0) || size != 32) return verdict;
                StringBuilder tag = new StringBuilder(64);
                for (int i = 0; i < 32; i++) tag.Append(buffer[i].ToString("X2", CultureInfo.InvariantCulture));
                pinned.Position = 0;
                catalogText = Marshal.StringToHGlobalUni(catalogPath);
                memberText = Marshal.StringToHGlobalUni(memberPath);
                tagText = Marshal.StringToHGlobalUni(tag.ToString());
                hashMemory = Marshal.AllocHGlobal(32);
                Marshal.Copy(buffer, 0, hashMemory, 32);
                WINTRUST_CATALOG_INFO catalog = new WINTRUST_CATALOG_INFO();
                catalog.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_CATALOG_INFO));
                catalog.pcwszCatalogFilePath = catalogText;
                catalog.pcwszMemberTag = tagText;
                catalog.pcwszMemberFilePath = memberText;
                catalog.hMemberFile = pinned.SafeFileHandle.DangerousGetHandle();
                catalog.pbCalculatedFileHash = hashMemory;
                catalog.cbCalculatedFileHash = 32;
                catalog.hCatAdmin = admin;
                info = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WINTRUST_CATALOG_INFO)));
                Marshal.StructureToPtr(catalog, info, false);
                Verify(WTD_CHOICE_CATALOG, info, verdict);
            }
            catch (Exception)
            {
                verdict.Reason = "Error";
                verdict.Thumbprint = "";
            }
            finally
            {
                if (info != IntPtr.Zero) Marshal.FreeHGlobal(info);
                if (hashMemory != IntPtr.Zero) Marshal.FreeHGlobal(hashMemory);
                if (tagText != IntPtr.Zero) Marshal.FreeHGlobal(tagText);
                if (memberText != IntPtr.Zero) Marshal.FreeHGlobal(memberText);
                if (catalogText != IntPtr.Zero) Marshal.FreeHGlobal(catalogText);
                if (admin != IntPtr.Zero) CryptCATAdminReleaseContext(admin, 0);
                GC.KeepAlive(pinned);
            }
            return verdict;
        }
    }

    /// <summary>
    /// Provide service-host and interactive troubleshooting entry points.
    /// </summary>
    public static class Program
    {
        /// <summary>
        /// Run under the Service Control Manager or wait for Ctrl+C in console mode.
        /// </summary>
        public static int Main(string[] args)
        {
            string pipeName = SelfXService.DefaultPipeName;
            string logDirectory = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), @"SelfX\Logs");
            bool console = false;

            // Installer helper (Install.ps1, Uninstall.ps1): delete folders without following links. No service is started.
            string treeMode = null, treePath = null, treeTrusted = null, treeSkip = null;
            foreach (string arg in args)
            {
                if (arg.StartsWith("/removetree:", StringComparison.OrdinalIgnoreCase)) { treeMode = "removetree"; treePath = arg.Substring(12); }
                else if (arg.StartsWith("/cleandata:", StringComparison.OrdinalIgnoreCase)) { treeMode = "cleandata"; treePath = arg.Substring(11); }
                else if (arg.StartsWith("/trusted:", StringComparison.OrdinalIgnoreCase)) { treeTrusted = arg.Substring(9); }
                else if (arg.StartsWith("/skip:", StringComparison.OrdinalIgnoreCase)) { treeSkip = arg.Substring(6); }
            }
            if (treeMode != null) return SafeTree.Run(treeMode, treePath, treeTrusted, treeSkip);

            // Free disk space (SelfX_Device_FreeSpace.ps1): delete old entries below one fixed folder. No service is started.
            string oldKey = null, oldPath = null, oldAge = null;
            bool oldMode = false;
            foreach (string arg in args)
            {
                if (arg.StartsWith("/cleanold:", StringComparison.OrdinalIgnoreCase)) { oldMode = true; oldKey = arg.Substring(10); }
                else if (arg.StartsWith("/cleanoldpath:", StringComparison.OrdinalIgnoreCase)) { oldMode = true; oldPath = arg.Substring(14); }
                else if (arg.StartsWith("/minage:", StringComparison.OrdinalIgnoreCase)) { oldAge = arg.Substring(8); }
            }
            if (oldMode) return SafeTree.RunCleanOld(oldKey, oldPath, oldAge);

            foreach (string arg in args)
            {
                if (arg.Equals("/console", StringComparison.OrdinalIgnoreCase))
                {
                    console = true;
                }
                else if (arg.StartsWith("/pipe:", StringComparison.OrdinalIgnoreCase))
                {
                    pipeName = arg.Substring(6);
                }
                else if (arg.StartsWith("/logdir:", StringComparison.OrdinalIgnoreCase))
                {
                    logDirectory = arg.Substring(8);
                }
            }

            SelfXService service = new SelfXService(pipeName, logDirectory);
            if (!console)
            {
                service.EnableSecurityEvents();
                ServiceBase.Run(service);
                return 0;
            }

            // Console mode for troubleshooting: runs with the rights of the current user.
            ManualResetEvent done = new ManualResetEvent(false);
            Console.CancelKeyPress += delegate(object sender, ConsoleCancelEventArgs e)
            {
                e.Cancel = true;
                done.Set();
            };
            service.StartListening();
            Console.WriteLine("SelfX service " + SelfXService.Version + " listening on pipe '" + pipeName + "'. Press Ctrl+C to stop.");
            done.WaitOne();
            service.StopListening();
            return 0;
        }
    }
}
