/*
Summary:
    Host the local named-pipe endpoint for approved SelfX System actions.

Description:
    Installed by Install.ps1 as SelfXService running as LOCAL SYSTEM. Accepts local
    authenticated users through the default named pipe "SelfX.Service"; network clients
    are denied and users cannot create additional server instances through its ACL.
    When another process already holds that name (it was created while the service was stopped), the service listens on a
    fallback name "SelfX.Service.<32 hexadecimal characters>" (random, created with FirstPipeInstance like the fixed name) and
    publishes its current name in HKLM\SOFTWARE\SelfX\Service, value PipeName, only while that key of Install.ps1 is protected
    like the trust anchor (event 4001 for the taken name, 4020 for a key that is not protected or cannot be written).
    PING returns PONG with the service protocol version. RUN accepts only a validated
    script filename listed with Context=System in the installed Issues_List.xml and
    present under the installed Scripts_to_run folder; user actions are not elevated.
    Layout: the service runs from the code folder App; the configuration (Tool_Config.xml,
    Issues_List.xml, Health_Config.xml, Branding, own scripts, language files and text
    overrides of the company) is in the folder Config next to it (GetConfigRoot). Users read App and Config. The service
    reads, checks and starts only the private copy System\App and System\Config (GetSystemCodeRoot; the names below are
    relative to it), which Install.ps1 writes with the same files and lists and which only SYSTEM and Administrators can
    open: anyone who can read a file can lock it, so nothing that SYSTEM reads may be readable by users. A script of the project is
    started from App\Scripts_to_run; an own script of the company from Config\Scripts_to_run
    only when it is listed in Config\SelfX.Config.json with its current SHA256 (also with
    Service_FileCheck=Audit). The file check compares App with SelfX.Code.json and Config with
    SelfX.Config.json; the folder above them (System) may hold nothing but App and Config. Before the file check only SYSTEM,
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
    that user. A caller whose SID cannot be read gets no answer but to PING and STATUS (R36).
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
    Every health run also updates the status cache ProgramData\SelfXService\Cache\Health.json; after it the service writes the status of
    the rows that it reported with event 4013 to Cache\Health.reported.json (Id, Name, Status only; R6b-R2) and reads only that file
    at its next start, when it is at most 24 hours old
    (readable by SYSTEM and administrators only). With <Inventory Enabled="true"> in Health_Config.xml (default off) every full
    health run also appends one JSON line with a fixed schema (SchemaVersion, time, mode, status per check type, failed apps with
    their error code; no names, no detail texts) to ProgramFiles\SelfXService.Inventory\SelfX.Inventory.json (same rights as the cache;
    rotated to SelfX.Inventory.json.old at MaxSizeKB), for a log collector such as the Azure Monitor Agent. Not written while
    the device status is off (mode TerminalServer with TerminalServer_Health Off). A background thread runs the full health
    collection at the interval of <Background> in Health_Config.xml (default every 15 minutes,
    first run 120 seconds after the start). It pauses on battery power, postpones while the
    processor load is above MaxCpuPercent or a repair is running, and runs PowerShell with
    below-normal priority. STATUS returns the cached result with its time, the interval and
    the background state without running anything, so the GUI and the tray icon show the
    status immediately.
    Starts non-interactive PowerShell 7 (pwsh.exe) with the service identity and captures
    bounded output in ProgramData\SelfXService\Logs by default, in two rotating logs: SelfXService.log (audit trail: service,
    start and end of every action, problems of the checks before a start) and SelfXService.Requests.log (what a request
    can cause at will: refusals, busy, errors, HEALTH runs, trace, the whole output of the actions). The output of an
    action is written below its end line, one cleaned and indented line per output line, so it cannot look like an entry
    of its own; the audit log keeps a short part of it (MaxAuditOutputChars). After PowerShell has ended, the service waits at most OutputDrainTimeoutMs for the rest of the output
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
    Runs one action and one health run at a time; concurrent requests return BUSY. An action runs next to a health run only
    while no other caller waits in the queue for an action. A caller refused because the slot is busy waits
    in a queue (one entry per SID, at most 16, an entry ends 20 s after the last request of its caller); the free slot is kept
    for the first caller of the queue for 20 s, and the caller that held it comes after every waiting caller. The background
    check joins the queue after three busy tries in a row. Every refusal at the slot is logged through the rate limit of the
    rejected requests. The default timeout is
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
    changed to Error 4013, an Intune app that changed to failed 4014, a Windows update that failed repeatedly 4024 and Secure Boot
    certificates that are not renewed 4025 (at most 20 per ID and minute), 4099 = entries left out
    (written about 15 s after the window is over, also without a further event of the ID, and for open windows at once when the
    service stops; at a shutdown of Windows only when Windows leaves the time and the event log still runs). No user names, no paths, no detail texts; the
    SID of the caller only with EventLog_CallerSid = True in Tool_Config.xml. Fields are cleaned (control characters) and shortened.
    Built with the .NET 10 SDK (Projects\SelfXService\SelfXService.csproj) from all files of the folder Service\SelfXService
    (one partial class); no remote API is used.

Notes:
    Name    : SelfXService.cs
    Package : SelfX Service
    Context : System (LOCAL SYSTEM service; current user in /console mode)
    Version : 3.1.16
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
    3.1.1    2026-12-05  fubu2k               R7: the service is split into partial files in the folder Service\SelfXService (one class, same
                                              members, same behaviour); SafeTree, SelfXTrust and Program are files of their own there
    3.1.1    2026-12-05  fubu2k               R7 (Q2): during one request Issues_List.xml, Health_Config.xml and Tool_Config.xml are read at most once
                                              (LoadSettingsDocument); every check of the request sees the same state and decides as before; nothing
                                              is kept for the next request; outside a request every reader reads the file itself; Service_FileCheck
                                              (ReportFileProblems) and TerminalServer_Health of the inventory (WriteInventory) run after the file
                                              check and read Tool_Config.xml themselves (ReadToolConfigValueFromFile)
    3.1.1    2026-12-06  fubu2k               F1: SafeTree /securedata:<path> /trusted:<SIDs> /skip:<relative> (Install.ps1, ProgramData\SelfX): one handle
                                              that does not follow a link decides; a missing folder is created with its final owner and rules in one
                                              call; a real folder of a trusted owner that only trusted SIDs may change gets owner Administrators and
                                              protected rules on that handle and is then cleaned like /cleandata:; a link, a file, a folder of another
                                              owner or one that another account may change is deleted through that handle and created again; a folder
                                              in use that cannot be deleted is an error. An empty /trusted: is refused
    3.1.1    2026-12-06  fubu2k               F15/F16/F24: the service reads, checks and starts only the private copy that Install.ps1 writes for SYSTEM
                                              (InstallFolder\System\App and System\Config, GetSystemCodeRoot). A user who can read a file can lock it
                                              (share mode 0, byte-range lock) and so stopped every action as SYSTEM for all users; users cannot open
                                              the private copy. Before every start every entry of the copy must be owned by SYSTEM or Administrators
                                              and give no other account any right; a link is refused (IsSystemCopyPrivate). App and Config of the
                                              users are only checked as folders (their rights, read without opening their data; never listed)
    3.1.1    2026-12-06  fubu2k               F14: When="NotOK" for a normal user counts a not-OK row of the status cache only while its own time
                                              (CheckedAt, UTC, written by HealthStatus.ps1 for every row) is at most RemediationCacheMaxAgeMinutes
                                              old and not in the future (IsHealthRowFresh); a missing or unreadable time counts as old. Before, the
                                              write time of the whole file decided, and a single check of another row gave old rows a new time
    3.1.1    2026-12-06  fubu2k               F9: a process that holds the fixed pipe name no longer keeps the service unavailable: when the first
                                              instance under SelfX.Service fails (FirstPipeInstance), the service creates it under a fallback name
                                              (SelfX.Service.<32 hex>, RandomNumberGenerator, FirstPipeInstance, same ACL; a collision takes a new
                                              name) and, once the instance exists, writes the current name (also the fixed one) to the value PipeName
                                              of HKLM\SOFTWARE\SelfX\Service, only into the key of Install.ps1 and only while it is protected
                                              (IsKeyProtected on the handle it writes through; otherwise a log line, and event 4020 when the key is
                                              not protected or cannot be written). Event 4001 keeps its meaning (the fixed name is taken). A further
                                              instance is created only while an own instance still exists, otherwise again as a first instance.
                                              StopListening wakes the listener only on its own name and with the impersonation level Anonymous (before:
                                              the fixed name without a level, that is full impersonation). Protocol, answers and limits unchanged
    3.1.1    2026-12-06  fubu2k               F8: two logs. SelfXService.log is the audit trail: lines of the service, the start and end line of
                                              every RUN and APPRETRY (end line with at most MaxAuditOutputChars of the output in at most
                                              MaxAuditOutputLines lines) and the problem lines of the checks before a start. SelfXService.Requests.log
                                              (RequestLogName, same folder and same checks) takes what a request causes at will: every refusal
                                              (also BUSY R19), request errors (R31), connection and listener errors, "no complete request", the
                                              lines of HEALTH runs, the pipe trace and the full output of every action. Refusals keep 20 lines a
                                              minute; R11 shows at most MaxRequestTextLogLength (64) characters of the text and its length. The
                                              routing follows the run (LogScope, [ThreadStatic]); a problem of the checks before a start (R21 to
                                              R30, R32) reaches the audit log once per reason code and CheckProblemRepeatInterval in every scope
                                              (keyed by the fixed code, never by the text; further lines rate limited in the request log). A file
                                              of the check that another program holds (sharing or lock violation) is R38: one fixed line through
                                              the rate limit, never in the audit log. At most MaxActionStartsPerUserPerHour (20) RUN and APPRETRY
                                              starts per caller SID in a sliding hour (BUSY, R36). Both limits are kept over a restart in
                                              Cache\AuditLimits.json (SeedAuditLimits at the start, written after every start and every check
                                              problem in the audit log). A caller without a readable SID is refused for RUN, APPRETRY and HEALTH
                                              (R37); no per-user key falls back to the user name. Both files rotate at MaxLogBytes (5 MB) in every
                                              mode and keep LogOldFiles (3) older files (.old, .2.old, .3.old); the debug mode no longer enlarges
                                              the log, and .2.old and .3.old stay with Log_Retention_Days. Answers that windows compare, event IDs
                                              and the meaning of the codes unchanged
    3.1.1    2026-12-06  fubu2k               F10: one slot with a queue for RUN, APPRETRY, HEALTH and the background check (TryEnterSlot, LeaveSlot,
                                              FinishHealthWait): RUN and APPRETRY are refused while an action holds the slot (R19), and while a
                                              health run holds it only when another caller waits in the queue for an action before them (R38;
                                              otherwise the action runs next to the check, as before); HEALTH is refused while an action holds the
                                              slot (R06); a refused caller is put at the end of the queue (key = SID,
                                              one entry per SID, TurnQueueMaxLength 16, an entry ends TurnEntryExpirySeconds 20 after the last
                                              request) and the free slot is kept for the first caller for TurnReservationSeconds 20 (others get BUSY
                                              with R37, no event); a holder of the action slot or the health slot (actionHolder, healthHolder) is
                                              never put in the queue by its own requests; check and
                                              take in one step under limitLock, the reservation is set before the slot is released and ends only
                                              with the take. The HEALTH waiting place goes only to the first caller of the queue (otherwise R34).
                                              Every refusal at the slot (R06, R07, R19, R34, R37, R38) goes through the rate limit of the rejected
                                              requests: R19 is no longer written without a limit (its unlimited log kind is removed), so a client that asks
                                              again while it waits cannot rotate SelfXService.log.
                                              The background check joins the queue after BackgroundTurnAfterPostponements (3) busy tries in a row,
                                              is woken for its turn and starts on it without the check of the processor load; after
                                              BackgroundMaxLoadPostponements (5) postponements for the processor load in a row it starts without
                                              that check. A request other than PING and STATUS from a caller whose SID cannot be read is refused
                                              (R36, ERROR Action is not allowed, rate limited, event 4002); LimitKey has no fallback by name
    3.1.1    2026-12-06  fubu2k               F8/F10 together: one refusal for a caller without a readable SID (R36, every request but PING and
                                              STATUS, also a SID of another form); the hourly start limit of F8 is R39 (checked before the gate of
                                              the slot, taken inside the try block of the start, so the slot is always freed), a file of the check
                                              that another program holds is R40
    3.1.1    2026-12-06  fubu2k               F7: a client that connects and closes before the listener waits on the instance (ERROR_NO_DATA) no
                                              longer costs a pause of 1 s: the instance is reset with DisconnectNamedPipe and waits again at once
                                              (log line rate limited with the rejected requests, no event). Together with F9 the listener always
                                              holds an instance of its own; a client that connected early (ERROR_PIPE_CONNECTED) is served
    3.1.1    2026-12-06  fubu2k               F22: a remediation of a check that is switched off (policy Health_IME, Health_Defender, Health_BitLocker = 0,
                                              a policy value that is not valid or cannot be read, or <IME|Defender|BitLocker Enabled="false" /> in
                                              Health_Config.xml) no longer makes its script a System action (IsHealthCheckSwitchedOff in
                                              TryGetSystemAction and IsRemediationNeeded); PolicyServiceValueNames names the three values
    3.1.1    2026-12-06  fubu2k               F17: the clean-up of the data folder (/securedata:, /cleandata:, SafeTree.CleanFolder) opens every entry first
                                              without DELETE and keeps an entry of a trusted owner without asking for DELETE, so a report that a
                                              user holds open without share-delete no longer stops every installation and update; an entry to remove
                                              is opened again with DELETE and judged again on that handle; when it is in use in a folder that a user
                                              may change anyway (Reports\<SID>) it is kept and named (SELFX-SAFEDELETE-INUSE), elsewhere an error
    3.1.1    2026-12-06  fubu2k               F20: BlockedActions no longer lifts its block while group policy writes the list again (it deletes every
                                              value first, also with gpupdate /force without a change) or while the key cannot be read. A protected
                                              reading is settled only when BlockedActions was last written at least PolicyListSettleSeconds (60 s)
                                              before it (RegQueryInfoKeyW on the open key, read after the values; a time in the future is not
                                              settled), or, without the sub key or the key, when the readings found it missing without a break for
                                              the window (TickCount64; without the sub key the policy key must also be written before the window).
                                              A settled reading replaces the kept Ids; any other reading adds its Ids, and RUN and APPRETRY of a
                                              script of a kept Id are refused with R41 (rate limited, event 4002) for every caller. An unprotected
                                              key still blocks nothing; an Id that the administrator removed is allowed at the first settled reading
    3.1.1    2026-12-06  fubu2k               The job object of a run is held in a SafeHandle (SafeJobHandle): closed exactly once, never used after the
                                              close and never while its number could belong to another handle; AssignProcessToJobObject takes the
                                              SafeHandle of the process. A run that the stop of the service ended (EndRunJobs, TerminateForStop) gives
                                              event 4012 with the result ServiceStopped and no exit code (a run that ended with 0 before stays a success);
                                              the answer stays DONE with the exit code. PowerShell 7 is checked for its signature before every start, as
                                              Install.ps1 does: a valid embedded Authenticode signature, a chain that ends in one of the two Microsoft roots
                                              and the signer Microsoft Corporation (CN and O, exact), read through a handle that stays open without write
                                              and delete sharing until the script has ended (no revocation check, offline); otherwise nothing starts (R42,
                                              event 4003, answer ERROR PowerShell 7 is not trusted)
    3.1.1    2026-12-06  fubu2k               Event 4003 also when pwsh.exe cannot be opened for the signature check (R42, OpenPinnedPowerShell); before,
                                              only the log line. The file is opened before its version is read: a file that another program holds without
                                              sharing has the version 0.0 for Windows and was reported as too old (R25) without an event
    3.1.1    2026-12-08  fubu2k               Data folder ProgramData\SelfXService (Program.cs, default of the log folder)
    3.1.3    2026-12-08  fubu2k               F9: SafeTree /cleanspool (SelfX_Printer_ClearQueue.ps1): deletes the files *.SPL and *.SHD directly in
                                              System32\spool\PRINTERS, only while the service Spooler is stopped, through handles and without following
                                              a link; folders, links and other files stay; output only numbers. No change of the pipe or of a request
    3.1.4    2026-12-08  fubu2k               SafeTree /cleanold: (SelfX_Device_FreeSpace.ps1): an entry held with an oplock counts as in use instead of
                                              making the helper wait, and after 240 seconds the rest is kept for the next run
    3.1.4    2026-12-08  fubu2k               CheckDataFolder also refuses a data folder, Logs, Cache or Inventory that another account may change (same mask
                                              as Sources\SelfXLog.ps1): no log, cache or health check (R22), event 4004
    3.1.5    2026-12-09  fubu2k               VerifyDataFolder also every minute in the background loop and before every run, under a lock: a right given
                                              later is found at once, and a repaired folder is used again without a restart (before: start and once a day)
    3.1.6    2026-12-09  fubu2k               The program uses the .NET 10 runtime of the device (SelfXRuntime.cs): it runs only on a stable 10.0.x from the
                                              minimum version on, loads all assemblies at the start (an update of .NET removes the old files) and
                                              logs the version. /runtimeprobe (Install.ps1, Uninstall.ps1) changes nothing. After an update of .NET
                                              the service restarts through the service control manager (SelfXService.Runtime.cs, /restartservice),
                                              only without a run and without a waiting caller, at most once per version and day. DOTNET_*, CORECLR_*
                                              and COMPlus_* never reach a script. No change of the pipe or of a request
    3.1.7    2026-12-09  fubu2k               Review of the .NET runtime: the rights of the runtime the service runs with are checked at the start and every
                                              5 minutes (R43, event 4021: nothing starts as SYSTEM while users may change it); the service reads the exit
                                              code of the restart helper (2 = nothing done: slots free at once, the record of the restart is removed); the
                                              helper writes event 4022 when the service does not start again and takes a left-over lock file once; a start
                                              on a runtime that is not accepted writes event 4023; no restart while a DOTNET_ROLL_FORWARD* variable of the
                                              machine or the service is set; every exception of the check is caught; the folders above the runtime count
                                              also with Delete and GENERIC_ALL
    3.1.8    2026-12-09  fubu2k               Comments: a file that another program holds is R40 (not R38) in the parts FileCheck, Trust and Log
    3.1.9    2026-12-09  fubu2k               T7: every log line and every read of the status cache checks the data folder again just before (DataFolderStillSafe):
                                              a right given since the last check stops the write or read at once (event 4004) instead of up to a minute later;
                                              only the change to unsafe is taken there. No change of the pipe or of a request
    3.1.10   2026-12-13  fubu2k               F27: the daily report housekeeping runs on a thread of its own (StartReportHousekeeping), no longer on the
                                              background loop, and cleans every folder Reports\<SID> on a further thread with a time limit of 60 s
                                              (ReportFolderTimeLimitSeconds). A folder whose clean-up still waits (an oplock of its user that is never
                                              acknowledged) is left, the other folders are cleaned, and later runs leave only that folder while the
                                              earlier thread still waits; one log line per run names the number of such folders. Folders and reports
                                              are opened through handles without following a link (SafeTree.ListReportFolders, CleanReportFolder,
                                              FILE_COMPLETE_IF_OPLOCKED): a folder or report in use is left instead of ending the run; a read-only report
                                              stays as before. No change of the pipe or of a request
    3.1.11   2026-12-13  fubu2k               F24: SafeTree.Run (/removetree:, /cleandata:, /securedata:) ends itself after SafeDeleteTimeLimitSeconds
                                              with exit 4 and the line SELFX-SAFEDELETE-TIMEOUT (an entry held with an oplock no longer keeps the
                                              install lock for good)
    3.1.12   2026-12-13  fubu2k               F34: ResolveDataFolder (SelfXService.Pipe.cs): the data folder is ProgramData\SelfXService or the
                                              fallback named in the value DataFolder of the protected service key; Program.cs takes the log folder
                                              from it
    3.1.13   2026-12-25  fubu2k               Files that users may read are opened, and their rights read, without waiting for a user who holds them with an
                                              oplock (SafeTree.OpenReadNoWait, ReadSecurityNoWait): pwsh.exe, the folders above it, App and Config, the
                                              .NET runtime. Before, one user could keep the slot of all users or the start of the service waiting
    3.1.13   2026-12-25  fubu2k               SafeTree /cleanold: deletes an old file only through a handle that shares it with nobody and cancels a deletion
                                              that waits longer than 2 s (DeleteByHandleLimited); a root held without share-read is tried again for 10 s
                                              and then named in the output. PathMatches also judges paths longer than 1023 characters
    3.1.13   2026-12-25  fubu2k               HEALTH: a name with control characters or line breaks is refused (R04); a full check is answered from the
                                              cache only when a full check ran in the last minute (a check of one row no longer counts)
    3.1.13   2026-12-25  fubu2k               The folders above the installation and PowerShell 7: Delete and GENERIC_ALL count too (the mask of the .NET
                                              runtime); Delete does not count on the root of the drive; the install folder that holds the private copy is
                                              checked itself
    3.1.13   2026-12-25  fubu2k               The inventory file is written to ProgramFiles\SelfXService.Inventory (InventoryFolderSuffix), created with its
                                              final rights in one step; a standard user can create a folder in ProgramData, but not there
    3.1.14   2026-12-26  fubu2k               R42: the service holds every file and folder of PowerShell 7 open for reading while it runs
                                              (SelfXService.PowerShell.cs, SafeTree.HoldTree), so a user can no longer lock pwsh.exe or one of its
                                              libraries and stop the actions of all users, neither by an open without sharing nor by a lock on
                                              bytes (shared lock). The first pass waits while Windows Installer works (at most 5 minutes). No
                                              change of the pipe or of a request
    3.1.15   2026-12-28  fubu2k               Inventory type SecureBoot (row Secure Boot certificates of the device status); a
                                              remediation of the switched-off check SecureBoot is no System action (HealthFileSwitchIds)
    3.1.16   2026-12-28  fubu2k               Events 4024 (a Windows update failed at least twice: KB number, error code, attempts, update ID) and 4025
                                              (Secure Boot certificates of 2023 not in place: status, error code, event of Windows, status before)
                                              after a health run, only on a change; what was reported is kept over a restart in
                                              Cache\Windows.reported.json (rules of Health.reported.json). No change of the pipe or of a request
                                              Policy value Health_SecureBoot, with the rules of Health_BitLocker; without the row there is no event 4025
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
    public partial class SelfXService : ServiceBase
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
        // PowerShell 7 has no valid signature of Microsoft Corporation under a fixed Microsoft root, or it cannot be opened for the check.
        const string ReasonPowerShellUntrusted = "R42";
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
        // F10 (F8): a request other than PING and STATUS from a caller whose SID cannot be read from its token, or is not of the form
        // of a SID (for example a client that connects at the impersonation level Anonymous). Every limit per user and the queue of
        // the slot are keyed by that SID; there is no shared key by name.
        const string ReasonCallerWithoutSid = "R36";
        // F10: RUN, APPRETRY or HEALTH while the free slot is kept for the next caller in the queue (turn of another caller).
        const string ReasonTurnOfAnother = "R37";
        // F10: RUN or APPRETRY while a health run (of a user or the background check) is in progress and another caller waits in the queue
        // for an action before this one; without such a caller the action runs next to the check, as before.
        const string ReasonActionWaitsForHealth = "R38";
        // F20: the policy as read now does not block the script, but BlockedActions is not settled (changed or missing less than
        // PolicyListSettle ago, written in the future, or it cannot be read) and an Id of a protected reading blocks it; refused for every caller.
        const string ReasonPolicyHeld = "R41";

        // F8: the caller already started MaxActionStartsPerUserPerHour System actions (RUN and APPRETRY together) in the last
        // ActionStartWindow. The answer is BUSY (the window waits and tries again, as with R18 and R19).
        const string ReasonActionStartLimit = "R39";
        // F8: a file of the check before a start is in use: another program holds it open without read sharing or locks a part of it
        // (sharing or lock violation), so it cannot be read. Every user who may read the file can cause that. One line of fixed text
        // (no file name) through the rate limit of the rejected requests in SelfXService.Requests.log, never in the audit log, no
        // event of its own. The start is decided as before (refused; Service_FileCheck=Audit as before for a listed file).
        const string ReasonFileInUse = "R40";
        // The .NET runtime that the service runs with can be changed by normal users or its rights cannot be read (checked at the start and
        // every RuntimeCheckInterval, SelfXService.Runtime.cs); nothing starts as SYSTEM until it is protected again (event 4021).
        const string ReasonRuntimeUnprotected = "R43";

        /// <summary>F10: the kind of a request at the slot (TryEnterSlot): RUN and APPRETRY, HEALTH of a user, the background check.</summary>
        enum SlotKind
        {
            Action,
            Health,
            Background
        }

        /// <summary>F10: the result of TryEnterSlot.</summary>
        enum SlotResult
        {
            // The caller holds the slot now (runLock for an action, healthLock for a check); free it with LeaveSlot.
            Taken,
            // An action holds the slot (R19 for RUN and APPRETRY, R06 for HEALTH).
            ActionRunning,
            // A health run holds the slot (R34 for a HEALTH request that cannot wait); for RUN and APPRETRY only while another caller waits
            // in the queue for an action before them (R38).
            HealthRunning,
            // The free slot is kept for another caller (R37).
            TurnOfAnother,
            // HEALTH only: a health run holds the slot, the caller is the first in the queue and has the waiting place; it waits for
            // healthLock and then calls FinishHealthWait.
            WaitForHealth
        }

        /// <summary>
        /// How a refusal is logged (Refuse). Every refusal goes through the rate limit of LogRejected: a request can cause no log line
        /// without a limit (F10: the busy run slot R19 was written without one; a client that asks again every 5 s while it waits for its
        /// turn could otherwise rotate SelfXService.log).
        /// </summary>
        enum RefusalLog
        {
            // Rate limited (LogRejected) with a security event (4002 or the given ID).
            Rejected,
            // Rate limited (LogRejected) without an event: refusals that were not logged before this list of codes, and the refusals of a
            // busy or kept slot (the caller did nothing wrong).
            Quiet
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
        // F8: the two log files of the service, both in logDirectory (ProgramData\SelfXService\Logs) with the same checks. AuditLogName is
        // the audit trail (service lines, start and end of every action, problems of the checks before a start); RequestLogName takes
        // everything a request can cause at will (refusals, busy, request and connection errors, HEALTH runs, the pipe trace and the
        // full output of the actions). Each file rotates at MaxLogBytes and keeps LogOldFiles older files (.old, .2.old, .3.old), so
        // the files of the service use at most 2 x (1 + LogOldFiles) x MaxLogBytes = 40 MB (plus one entry over the size per file).
        const string AuditLogName = "SelfXService.log";
        const string RequestLogName = "SelfXService.Requests.log";
        const int LogOldFiles = 3;
        // Log hardening: text from requests is shortened and cleaned; rejected requests are rate limited so that a user
        // cannot flood the log and rotate older entries out.
        const int MaxLogMessageLength = 600;
        const int MaxRejectedLogsPerWindow = 20;
        static readonly TimeSpan RejectedLogWindow = TimeSpan.FromMinutes(1);
        DateTime rejectedWindowStart = DateTime.MinValue;
        int rejectedInWindow = 0;
        int rejectedSuppressed = 0;
        // F8: an invalid script name (R11) shows at most this many characters of the request text and its length.
        const int MaxRequestTextLogLength = 64;
        // F8: the end line of an action in the audit log carries at most this much of the script output (cleaned), in at most
        // MaxAuditOutputLines lines; the full output goes to RequestLogName. One action so adds at most about 1 KB (1.5 KB with
        // characters outside ASCII) to the audit log.
        const int MaxAuditOutputChars = 256;
        const int MaxAuditOutputLines = 8;
        // F8: at most this many System actions (RUN and APPRETRY together) start for one caller SID in ActionStartWindow (sliding);
        // a further request is BUSY (R36). The start times are kept over a restart (AuditLimitsFileName). What one user can add to the
        // audit log in an hour: 20 actions of about 1 KB (1.5 KB with output outside ASCII) = 20 KB; the check problems of all users
        // together (CheckProblemReasons) at most about 8 KB (24 KB); HEALTH, refusals and errors nothing. That is at most about 28 KB an
        // hour, 670 KB a day (52 KB, 1.25 MB): a line of the audit log is pushed out only after at least 15 MB of later lines (the audit
        // log and its three older files hold 20 MB), after about 23 days at the earliest (about 12 days). A restart of the device adds
        // the start and stop lines of the service, about 1 KB, and resets neither limit; a restart takes about a minute, so a user who
        // also restarts the device without a pause adds at most about 60 KB more an hour: about 2 MB a day in all, about 7 days at the
        // earliest (about 6 days).
        const int MaxActionStartsPerUserPerHour = 20;
        static readonly TimeSpan ActionStartWindow = TimeSpan.FromHours(1);
        // Above this number of SIDs the start times that left the window are removed (under limitLock).
        const int MaxActionStartKeys = 500;
        readonly Dictionary<string, Queue<DateTime>> actionStarts = new Dictionary<string, Queue<DateTime>>(StringComparer.Ordinal);
        // F8: a problem of the checks before a start (R21 to R30, R32) reaches the audit log at most once per reason code in
        // CheckProblemRepeatInterval, whoever caused it (RUN, APPRETRY, HEALTH, background check); every further line of that code goes
        // to RequestLogName through the rate limit. The key is the fixed code, never the text, so the table holds at most
        // CheckProblemReasons.Length entries and is never cleared; the times are kept over a restart (AuditLimitsFileName). Bound:
        // 13 codes x 1 line an hour x at most MaxLogMessageLength (600) characters = at most about 8 KB an hour (about 24 KB with text
        // outside ASCII). A file in use (R40) is never a line of the audit log.
        static readonly TimeSpan CheckProblemRepeatInterval = TimeSpan.FromHours(1);
        static readonly string[] CheckProblemReasons = { ReasonServiceStopping, ReasonDataFolderUnsafe, ReasonPowerShellMissing, ReasonPowerShellUnprotected,
            ReasonPowerShellTooOld, ReasonPowerShellUntrusted, ReasonInstallationUnprotected, ReasonInstallationIncomplete, ReasonTrustAnchor, ReasonSignature, ReasonFilesDiffer, ReasonJobUnavailable, ReasonRuntimeUnprotected };
        readonly Dictionary<string, DateTime> checkProblemLogged = new Dictionary<string, DateTime>(StringComparer.Ordinal);
        // F8: the record of both limits of the audit log (the start times of actionStarts and the times of checkProblemLogged), so a
        // restart of the service or the device gives nobody new starts or new lines: Cache\AuditLimits.json (SYSTEM and administrators
        // only), written by the service only (WriteReportedFile: temporary file and rename, no link) after every start of an action and
        // every check problem in the audit log, read once at the start (SeedAuditLimits). Unreadable or invalid: both limits start
        // empty, one log line.
        const string AuditLimitsFileName = "AuditLimits.json";
        readonly string auditLimitsFile;
        // Serializes the writes of the record (RUN and APPRETRY under runLock, health runs under healthLock, the background check).
        readonly object auditLimitsWriteLock = new object();
        const int DefaultLogRetentionDays = 90;
        // Device log reports (Reports\<SID>) are kept for 7 days at most; the collect action applies the same limit.
        const int ReportRetentionDays = 7;
        // F27: the report housekeeping waits at most this long for the clean-up of one folder Reports\<SID>. A user can make a delete in
        // the own folder wait for good (an oplock that is never acknowledged): that folder is then left for a later day.
        const int ReportFolderTimeLimitSeconds = 60;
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
        // F10: the waiting place goes only to the first caller of the queue of the slot (TryEnterSlot), so it never jumps ahead of a caller
        // that waits for its turn.
        const int MaxWaitingHealthRequests = 1;
        // R6b-R1: at most this many HEALTH requests of one user are in progress (running or waiting) at a time; every further request of that
        // user is BUSY at once (R05). Without it one account could hold the run and the waiting place without a gap (the pause per user
        // starts only at the end of a run) and every other user would get BUSY (R34). Counted under limitLock in healthRequestsPerUser.
        const int MaxHealthRequestsPerUser = 1;
        // F10: one slot for System actions and checks, with a queue. One System action runs at a time (runLock) and one health run
        // (healthLock); a user could otherwise start the next long action milliseconds after the last one ended and keep the slot for
        // good, while every other RUN, APPRETRY and HEALTH got BUSY and the background check was postponed. Now RUN, APPRETRY and HEALTH
        // pass one gate (TryEnterSlot): RUN and APPRETRY are refused while an action holds the slot (R19); while a health run holds it
        // they run next to it as before (R6b: checks never push a repair out), unless another caller waits in the queue for an action
        // before them (R38): the free run slot would otherwise go to the caller that asks fastest, not to the one that waits. HEALTH is
        // refused while an action holds the slot (it waits behind a health run as before, in the one waiting place). A caller refused
        // because the slot is busy is put in a queue in the order of arrival (key: the SID of its token, at most one entry per SID), or
        // its entry is renewed; the answer stays BUSY. A caller that holds the action slot or the health slot is never put in the queue
        // by its own requests, so it cannot get ahead of a caller that arrives after it. When both slots are free the free slot is kept
        // for the first caller in the queue for TurnReservationSeconds;
        // every other request is BUSY then (R37). The window and the status icon ask again every 5 s while they get BUSY
        // (SelfXServiceClient.ps1), so a waiting user takes its turn long before the reservation or its entry runs out.
        // At most this many callers wait in the queue. A device has few signed-in users and every SID has at most one entry; a caller
        // that finds the queue full is refused as before (BUSY) and logged with the note, so one account cannot grow the list.
        const int TurnQueueMaxLength = 16;
        // An entry of the queue ends when its caller did not ask again for this long (the window asks every 5 s), so a caller that gave up
        // or closed the window does not block the others.
        const int TurnEntryExpirySeconds = 20;
        // The free slot is kept for the first caller of the queue for at most this long; an unused reservation goes to the next caller.
        const int TurnReservationSeconds = 20;
        // After this many background checks in a row that found the slot busy (one try every 120 s), the background check joins the
        // queue like a refused request (key BackgroundTurnKey; its entry does not expire) and is woken when the slot is kept for it.
        const int BackgroundTurnAfterPostponements = 3;
        // After this many background checks in a row that were postponed because of the processor load (MaxCpuPercent of
        // Health_Config.xml; one try every 120 s, so about 10 minutes), the next one starts without the check of the load: a busy loop
        // of a user above the limit cannot postpone the check of the device for good. A check that starts on its turn of the queue does
        // not check the load either: it already waited behind the actions of the queue.
        const int BackgroundMaxLoadPostponements = 5;
        // The key of the background check in the queue; no SID has this form (a SID starts with "S-1-").
        const string BackgroundTurnKey = "background";
        // A repair with When="NotOK" starts for a normal user only while a status cache of at most this age lists its row as not OK and
        // that row was checked at most this long ago (its own time CheckedAt, F14; not the write time of the file).
        const int RemediationCacheMaxAgeMinutes = 60;
        // The row of the Intune apps: When="NotOK" counts only its states Error and Pending (AnyHealthRowNotOk).
        const string ApplicationsRowId = "Applications";
        readonly object limitLock = new object();
        readonly Dictionary<string, int> connectionsPerUser = new Dictionary<string, int>();
        readonly Dictionary<string, DateTime> cooldowns = new Dictionary<string, DateTime>();
        readonly Dictionary<string, int> healthRequestsPerUser = new Dictionary<string, int>(StringComparer.Ordinal);
        // F10, all under limitLock: the queue of the slot (in the order of arrival; Action = the caller was refused a RUN or APPRETRY), the
        // keys that hold the action slot (runLock) and the health slot (healthLock) through the gate (null when free or taken outside the
        // gate; an action may run next to a health run, so there are two), the key for which the free slot is kept and until when (UTC),
        // and the background checks in a row that found the slot busy.
        sealed class TurnEntry { public string Key; public DateTime LastSeenUtc; public bool Pinned; public bool Action; }
        readonly List<TurnEntry> turnQueue = new List<TurnEntry>();
        string actionHolder;
        string healthHolder;
        string turnReservedFor;
        DateTime turnReservedUntil;
        int backgroundBusyPostponements;
        // F10: background checks in a row postponed because of the processor load (only the background thread uses it).
        int backgroundLoadPostponements;
        // F10: set when the free slot is kept for the background check; wakes BackgroundLoop, so it uses its turn in time.
        readonly AutoResetEvent backgroundTurn = new AutoResetEvent(false);
        int activeConnections;

        // Grace period after CancelIoEx until the cancelled operation has completed; afterwards the handle is closed.
        const int CancelGraceMs = 2000;
        // Connections whose client process owner cannot be read share one bucket with the per-user limit.
        const string UnknownClientKey = "client:unknown";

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
        // Result field of event 4012 when the stop of the service ended the run (EndRunJobs); the exit code field is "-".
        const string ServiceStoppedResult = "ServiceStopped";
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

        // installRoot is the code folder that the service reads (System\App on a device: the private copy, GetSystemCodeRoot), configRoot
        // the configuration folder (System\Config next to it). The program itself runs from App, which users can read.
        readonly string installRoot;
        // True when installRoot is the private copy of an installation (the program runs from a folder named App): the copy must then be
        // private before every start (IsSystemCopyPrivate). False in the flat layout of tests (code folder = program folder).
        readonly bool systemCopy;
        readonly string configRoot;
        readonly string scriptsRoot;
        readonly string catalogPath;
        readonly string logDirectory;
        readonly string cacheFile;
        // R6b-R2: the status of the health rows as reported with event 4013 (Cache\Health.reported.json, written by the service only).
        readonly string healthReportedFile;
        // The last state per Intune app as used for event 4014 (Cache\Apps.reported.json, written by the service only).
        readonly string appsReportedFile;
        // What was reported with the events 4024 and 4025 (Cache\Windows.reported.json, written by the service only).
        readonly string windowsReportedFile;
        // Inventory file for a log collector (Health_Config.xml, element Inventory; default off): one JSON line per full health run.
        const string InventoryFolderSuffix = ".Inventory";
        readonly string inventoryFile;
        readonly object inventoryLock = new object();
        const int InventorySchemaVersion = 1;
        const int DefaultInventoryMaxKB = 1024;
        const int MinInventoryMaxKB = 64;
        const int MaxInventoryMaxKB = 10240;
        const int MaxInventoryApps = 20;
        // The check types of HealthStatus.ps1 in the fixed order of the schema (Service and Custom can have several rows).
        static readonly string[] InventoryTypes = { "IME", "Defender", "Compliance", "Applications", "Disk", "BitLocker", "SecureBoot", "PendingReboot", "Updates", "SearchIndex", "Service", "Custom" };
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
        // Defense in depth: ProgramData\SelfXService is checked when the service starts, every minute in the background loop and
        // before every run (VerifyDataFolder), and again just before every log line and every read of the status cache (DataFolderStillSafe,
        // T7: only the change to unsafe). While it is not safe (link, an owner other than SYSTEM, administrators, TrustedInstaller
        // or the service account, or a right of another account to change it) nothing is written there and no status cache is read or
        // produced. dataFolderLock keeps two checks from reporting the same change twice.
        volatile bool dataFolderSafe = true;
        readonly object dataFolderLock = new object();
        static readonly string[] TrustedOwnerSids = { "S-1-5-18", "S-1-5-32-544", "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464" };
        // The first pipe instance is created with FirstPipeInstance: the service never joins a name that another process already owns.
        // F9: when another process holds the fixed name (pipeName), the first instance gets a fallback name instead (NewFallbackPipeName:
        // the fixed name, a dot and FallbackPipeNameRandomLength lower-case hexadecimal characters, 128 bits from the cryptographic random
        // number generator), again with FirstPipeInstance; a collision takes a new name, at most MaxFallbackPipeNameAttempts per round,
        // then the round is repeated after one second. currentPipeName is the name of the own instances (the listener sets it; StopListening
        // reads it); it never comes from a request, a file, the environment or the registry.
        volatile bool firstPipeInstanceCreated;
        volatile string currentPipeName;
        int pipeInUseFailures;
        const int FallbackPipeNameRandomLength = 32;
        const int MaxFallbackPipeNameAttempts = 3;
        // Windows event log: only when running under the Service Control Manager, fixed texts, rate limited per
        // event ID (the event log can be read by every user, so no request text and no user names go there).
        // Own classic log "SelfX" (Applications and Services Logs), source SelfXService; Install.ps1 creates both and moves
        // the source of older versions out of the Application log. Every entry has its fields as separate insertion strings
        // (EventInstance): field 1 is a fixed English text, the other fields follow in a fixed order (docs\Installation.md).
        // Internal: SelfXRuntime writes its few entries itself (restart helper, start on a runtime that is not accepted).
        internal const string EventLogName = "SelfX";
        internal const string EventSourceName = "SelfXService";
        bool securityEventsEnabled;
        EventLog eventLog;
        bool eventLogWriteFailed;
        readonly object eventLock = new object();
        readonly Dictionary<int, EventWindow> eventWindows = new Dictionary<int, EventWindow>();
        // Security events (4001-4008): at most 10 per event ID in 10 minutes. Operational events (4010-4014): at most 20 per
        // event ID and minute, so a busy device (several users, terminal server) does not lose them after a few actions. The same for 4024 and 4025.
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
        // .NET runtime of the device (SelfXService.Runtime.cs): the runtime the service runs with can be changed by normal users (security
        // event, rate limited like the others, written when the state changes). Written by the program itself, at most once per start:
        // the restart helper stopped the service for a new patch and could not start it again (4022); the service was started on a runtime
        // that it does not accept and ends with exit code 3 (4023).
        const int EventRuntimeUnprotected = 4021;
        internal const int EventRuntimeRestartFailed = 4022;
        internal const int EventRuntimeUnsupported = 4023;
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
        // After a health run, from the fields FailedUpdates and Certificates of the rows Updates and SecureBoot: a Windows update that failed
        // repeatedly, and Secure Boot certificates of 2023 that are not in place. These rows are Pending, never Error, so 4013 does not name them.
        const int EventUpdateFailed = 4024;
        const int EventSecureBootCertificates = 4025;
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
        // B60: the same timer writes the summary line of rejected requests that SelfXService.Requests.log left out (ReportRejectedLogs).
        static readonly TimeSpan SuppressedEventTimerInterval = TimeSpan.FromSeconds(15);
        Timer suppressedEventTimer;
        // For the events 4024 and 4025: update ID -> error codes that were reported (separated by a space), and WindowsSecureBootKey -> "<status> <error code>".
        readonly Dictionary<string, string> windowsStates = new Dictionary<string, string>(StringComparer.Ordinal);
        readonly object windowsStateLock = new object();
        const string WindowsSecureBootKey = "SecureBoot";
        const string WindowsNoErrorCode = "0x00000000";
        // The most updates HealthStatus.ps1 lists in FailedUpdates (few, because the whole health answer has to fit into MaxOutputLength); further
        // ones are ignored. Per update at most MaxCodesPerUpdate different error codes are reported.
        const int MaxFailedUpdatesTracked = 10;
        const int MaxCodesPerUpdate = 5;
        static readonly Regex UpdateCodesPattern = new Regex(@"^0x[0-9A-F]{8}( 0x[0-9A-F]{8}){0,4}\z", RegexOptions.CultureInvariant);
        static readonly Regex UpdateKbPattern = new Regex(@"^KB[0-9]{6,8}\z", RegexOptions.CultureInvariant);
        static readonly Regex SecureBootStatePattern = new Regex(@"^(NotStarted|InProgress|Updated) 0x[0-9A-F]{8}\z", RegexOptions.CultureInvariant);
        // Last status per health row (Id + name) seen by this service process, for event 4013 (change to Error).
        readonly Dictionary<string, string> healthRowStatus = new Dictionary<string, string>(StringComparer.Ordinal);
        readonly object healthRowLock = new object();
        const int MaxHealthRowsTracked = 200;
        // R6b-R2: the file of the reported row status is taken over at the start only when it was written at most this long ago; an older
        // file (the service did not run a check for a day) is ignored and the first run reports its errors again. The same limit holds
        // for Apps.reported.json (event 4014) and Windows.reported.json (events 4024 and 4025).
        const int HealthReportedMaxAgeHours = 24;
        const string HealthReportedFileName = "Health.reported.json";
        const string AppsReportedFileName = "Apps.reported.json";
        const string WindowsReportedFileName = "Windows.reported.json";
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

            string programRoot = Path.GetFullPath(AppContext.BaseDirectory).TrimEnd('\\');
            installRoot = GetSystemCodeRoot(programRoot);
            systemCopy = !string.Equals(installRoot, programRoot, StringComparison.OrdinalIgnoreCase);
            configRoot = GetConfigRoot(installRoot);
            scriptsRoot = Path.Combine(installRoot, "Scripts_to_run");
            catalogPath = GetConfigFilePath("Issues_List.xml");
            this.pipeName = pipeName;
            this.logDirectory = logDirectory;
            // The cache folder is a sibling of the log folder (default ProgramData\SelfXService\Cache).
            string dataRoot = Path.GetDirectoryName(logDirectory.TrimEnd('\\'));
            cacheFile = Path.Combine(Path.Combine(string.IsNullOrEmpty(dataRoot) ? logDirectory : dataRoot, "Cache"), "Health.json");
            healthReportedFile = Path.Combine(Path.GetDirectoryName(cacheFile), HealthReportedFileName);
            appsReportedFile = Path.Combine(Path.GetDirectoryName(cacheFile), AppsReportedFileName);
            windowsReportedFile = Path.Combine(Path.GetDirectoryName(cacheFile), WindowsReportedFileName);
            auditLimitsFile = Path.Combine(Path.GetDirectoryName(cacheFile), AuditLimitsFileName);
            // F12: a log collector reads the inventory by its fixed path and does not check who wrote it. The installed service therefore keeps
            // it next to the install folder (ProgramFiles\SelfXService.Inventory), where only administrators can create a folder, never in
            // ProgramData, where a standard user can create the folder before the installation. In a build folder: next to the cache.
            string inventoryFolder = systemCopy ? Path.GetDirectoryName(Path.GetDirectoryName(installRoot)) + InventoryFolderSuffix
                : Path.Combine(string.IsNullOrEmpty(dataRoot) ? logDirectory : dataRoot, "Inventory");
            inventoryFile = Path.Combine(inventoryFolder, "SelfX.Inventory.json");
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
            currentPipeName = pipeName;
            pipeInUseFailures = 0;
            VerifyDataFolder();
            VerifyRuntime(true);
            StartPowerShellHold();
            if (dataFolderSafe)
            {
                try { Directory.CreateDirectory(Path.GetDirectoryName(cacheFile)); } catch { }
            }
            // R6b-R2: before any request or check, so the first health run after a restart does not report again what was reported (4013).
            SeedReportedHealthRows();
            // The same for the apps of event 4014.
            SeedReportedAppStates();
            // And for the updates and the Secure Boot certificates of the events 4024 and 4025.
            SeedReportedWindowsStates();
            SeedAuditLimits(); // F8: the hourly limits of the audit log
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
            LogRuntime();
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
            // B60: the same for the rejected requests that SelfXService.Requests.log left out (summary line, each count once).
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
            // Unblock WaitForConnection. F9: only when the listener has created an own instance, and on its name (currentPipeName: the fixed
            // or the fallback name), never on a name that another process may hold. Impersonation level Anonymous (SECURITY_SQOS_PRESENT
            // with SECURITY_ANONYMOUS): without a level the client allows full impersonation, so a server of another process under that
            // name could act with the token of the service (SYSTEM).
            if (firstPipeInstanceCreated)
            {
                try
                {
                    using (NamedPipeClientStream client = new NamedPipeClientStream(".", currentPipeName, PipeDirection.InOut, PipeOptions.None, TokenImpersonationLevel.Anonymous))
                    {
                        client.Connect(1000);
                    }
                }
                catch { }
            }
            if (listener != null)
            {
                listener.Join(5000);
            }
            if (background != null)
            {
                background.Join(5000);
            }
            // Ends with the stop event and releases the files of PowerShell 7.
            if (powerShellHolder != null)
            {
                powerShellHolder.Join(5000);
                powerShellHolder = null;
            }
            // B50: second report, only for entries that were rate limited while the service stopped (a request that was already
            // being handled). Two 4099 of one ID at a stop are possible; their sum is the number left out. Limit: connection
            // threads (HandleConnection) are not awaited and both Join calls have a time limit, so an entry limited after this
            // report is not reported (SelfXService.Requests.log keeps rejected requests with its own limit).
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
    }
}
