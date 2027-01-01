<#
.SYNOPSIS
    Tests the limits of the service pipe with the real service code (deadlines and connection limits).

.DESCRIPTION
    Builds the service (all files of Service\SelfXService) and starts only its pipe listener in this process, under a test
    pipe name of its own ("SelfX.Test.<guid>"). Nothing is installed, no service is registered, no action of the catalog and no
    health check is run (the background checks start after 120 seconds; the test stops the listener before). The event log
    checks start three small scripts of their own (exit 0, exit 3, a timeout) from a temporary folder through the start path of
    the service; their entries are collected in the test instance, nothing is written to the Windows event log.
    Checked:
      - PING answers PONG.
      - A5: the per-user limit (8 open connections) applies before any data is read: a 9th connection of the
        same user is closed without an answer while 8 silent connections are open.
      - A4: silent connections are closed by the service after the read deadline (5 s), and PING answers again.
      - A4: a client that sends slowly cannot extend the deadline (one deadline for the whole request).
      - An oversized request without a line end is cut and rejected, not answered with PONG.
      - N3, F9: when another process already owns the pipe name, the service does not join it (FirstPipeInstance): it serves
        on a fallback name (128 random bits, FirstPipeInstance), publishes it in the service key (a test key below HKCU) only
        while the key is protected, logs it and writes 4001; the stop wakes the listener on its own name with the impersonation
        level Anonymous and never connects to the other process.
      - F7: once its first instance exists the service always holds a pipe instance (no other pipe can be created under its
        name), also after a client closed before it was accepted (ERROR_NO_DATA: no pause, no listener error); a client that
        connected early is served; while two loops connect and close, every PING is answered within the client timeout.
      - Trust mode: the service reads the anchor (tested in a key of the current user) only when it is valid and no
        normal account owns or may change it; files stay pinned (not writable, not replaceable) while they are checked;
        embedded signatures and the signed catalogs SelfX.Code.cat and SelfX.Config.cat are checked with test certificates
        (wrong signer, changed XML, missing catalog, unsigned or changed script, unsigned library); the cache of positive
        results. The cases that need a signature accepted by Windows run with administrator rights in CI or with
        SELFX_TEST_ALLOW_ROOT_IMPORT=1 (two test certificates become trusted roots until the end of the test).
    Runs as a normal user, needs no administrator rights. Duration about 30 seconds. Windows PowerShell 5.1:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-ServicePipe.ps1

.NOTES
    Name    : Test-ServicePipe.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI before building the package; not installed)
    Version : 3.1.53
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Layout App/Config: configuration folder, fixed names of the settings files, file check of App, Config and the
                                              install folder above them, scripts of the company only with their entry in SelfX.Config.json.
    3.1.0    2026-11-27  fubu2k               Text overrides: Texts/<culture>.xml in the configuration list, nothing below Texts in the code list.
    3.1.0    2026-11-27  fubu2k               Trust mode: the anchor (missing, invalid, unsafe rights), pinned files, signatures and signed catalogs with
                                              test certificates (wrong signer, changed XML, missing catalog, unsigned script and library), the cache.
    3.1.0    2026-11-27  fubu2k               Environment_Mode: RUN in both modes through ProcessRequest of a test instance (Hide, not classified,
                                              different values per script, remediation, administrator, invalid or missing value, unreadable
                                              Tool_Config.xml), the check of other sessions in both modes, session host detection; nothing is started.
    3.1.0    2026-11-28  fubu2k               TerminalServer_Health: access table, HEALTH and STATUS as user and as administrator with Off,
                                              AdminOnly, an invalid value, Client and an unreadable Tool_Config.xml; background loop.
    3.1.0    2026-11-28  fubu2k               The mode comes from Windows: test instances set it through the field terminalServerForTest; an old
                                              Environment_Mode in Tool_Config.xml (Client or TerminalServer) and an unreadable file do not change it;
                                              no check of the setting and no event 4009 any more.
    3.1.0    2026-11-28  fubu2k               Event log SelfX: fields per event ID (4002, 4010-4013, 4099), cleaning of fields, EventLog_CallerSid, health
                                              rows that change to Error, rate limits of security and operational events; actions run through the real
                                              start path with small scripts in a temporary folder (exit 0, exit 3, timeout, start error).
    3.1.0    2026-11-28  fubu2k               APPRETRY (retry of one Intune app) through ProcessRequest of a test instance with an IME cache in a key of
                                              the current user: invalid forms (path, braces, extra text, special characters), a foreign ID, an installed or
                                              not applicable app, the user key, broken JSON, an app removed between display and request, mode
                                              TerminalServer, missing remediation, other sessions, the shared pause with RUN; SELFX_APP_ID only for the app
                                              of the service (an inherited value is removed); event 4014 (fields, only on a change, invalid ID or code not
                                              written, rate limit).
    3.1.0    2026-11-28  fubu2k               Whitelist: every remediation of a script counts (Block or Hide of a second entry), a remediation together
                                              with a catalog action of the script (Block of the remediation), and a User action that is also named as a
                                              remediation is refused.
    3.1.0    2026-11-28  fubu2k               OtherSessions: the counting rule (CountOtherAccounts) counts disconnected sessions of other users (fast user
                                              switching), skips a disconnected session without a user and fails closed for an active session without one.
    3.1.0    2026-11-28  fubu2k               When="NotOK" in the service (status rows, cache age, broken cache, administrators, catalog actions, two
                                              remediations of one script) and HEALTH from a status cache of the last 60 seconds.
    3.1.0    2026-11-29  fubu2k               Assist_Config.xml is no longer a configuration file (on-premises AI interface removed).
    3.1.0    2026-11-29  fubu2k               Measurement 2f: five settings files (Assist_Config.xml removed).
    3.1.0    2026-11-29  fubu2k               Rebuild of the Windows search with the shipped settings: refused on a terminal server (also for an
                                              administrator) and while other sessions cannot be ruled out; no argument; similar name refused.
    3.1.0    2026-11-29  fubu2k               D1 and S2: script output in SelfXService.log line by line (all lines, the error at the end, injection
                                              with line breaks, a time stamp, Unicode separators and control characters, cut output and long lines);
                                              a process of the script that keeps the output open: the start path returns after OutputDrainTimeoutMs
                                              with the exit code, the run slot is free (RUN, HEALTH, background check); HEALTH gives valid JSON.
    3.1.0    2026-11-29  fubu2k               S1: rights of the installation with a test layout (Users may change App, Config, the install folder, one
                                              file, one subfolder; delete or create in the folder above; inherit-only rules; a folder that cannot be
                                              listed; Config missing; links), event 4005 also with Service_FileCheck=Audit, rate limit, no event
                                              while Config is missing; RunScript checks after PowerShell 7 and before the file check.
    3.1.0    2026-11-29  fubu2k               Run ID (protocol 1.3.0): answers DONE <code> <run id> and TIMEOUT <run id> (HEALTH and the background
                                              check without), the same run ID in the start and end line of the log, in the last field of 4010-4012
                                              (old fields keep count and order) and in the ticket; two runs have different IDs; the generator gives
                                              only the fixed alphabet and length; the client understands answers with and without a run ID and
                                              refuses a wrong length, foreign or lower-case characters and extra text. Reason codes: a fixed list
                                              without doubles, every refusal of ProcessRequest and ProcessAppRetry goes through Refuse with a code,
                                              the answers to the client are unchanged, the code is in the log line. Times of the checks, the
                                              process start and the run time are in the log.
    3.1.1    2026-12-02  fubu2k               B47: KeepsDriverPrivilege, ChildPrivileges and ApplyChildPrivilegeRule on real child processes;
                                              order and fail-closed path of StartScript (result PrivilegeError of 4012); EndChild ends a
                                              child and waits for its end.
    3.1.1    2026-12-02  fubu2k               N6: waits until the ID file of the grandchild holds a number, not only until it exists
                                              (the test failed on a fast runner when it read the empty file).
    3.1.1    2026-12-02  fubu2k               B50: 4099 by the timer after the window without a further event, at the stop for open windows,
                                              no double 4099; the timer and the stop report in StartListening and StopListening (source text).
    3.1.1    2026-12-02  fubu2k               B50 review: stop from start to end on a test pipe (4099 before the wait for the run slot, a second
                                              stop writes nothing), early and late report, timer while stopping, mixed windows, events off;
                                              order of the two stop reports and CanShutdown (source text).
    3.1.1    2026-12-02  fubu2k               B51: the output of a failing child (Get-Service, Write-Error) has no ANSI sequence in the log; the
                                              child gets NO_COLOR=1, no inherited TERM or COLORTERM, and renders as PlainText.
    3.1.1    2026-12-02  fubu2k               B51 review: the test sets all five colour variables before the call (FORCE_COLOR, CLICOLOR_FORCE and
                                              a foreign NO_COLOR too) and reads them back in the child; the escape checks are marked as
                                              guards (CleanLogLine, regression), the COLORENV line is the proof of the fix
    3.1.1    2026-12-03  fubu2k               B48: SELFX_RUN_ID for every start, set after every inherited SELFX_* variable is removed
                                              (RemoveServiceVariables, any case); Write-SelfXLog writes [Run <id>] into every line of a
                                              log in the machine folder; a value in another form and every value in a user log are
                                              ignored; end to end with an inherited ID and a foreign SELFX_* variable
    3.1.1    2026-12-03  fubu2k               B48 review: number of warning lines per case, start with health, environment restored
    3.1.1    2026-12-03  fubu2k               B48 CI: the logger cases read the file the logger chose (an elevated runner writes the user log
                                              to the LOCALAPPDATA fallback); LOCALAPPDATA points into the test folder during these cases
    3.1.2    2026-12-03  fubu2k               B54 review: two HEALTH of the same user within the pause (HealthCooldownSeconds): the second is BUSY
                                              with R05 and event 4002, also a full request with an old cache; after the pause it runs again
    3.1.3    2026-12-03  fubu2k               W1: the minimum version of PowerShell 7 is the pair of constants (7, 6) and the only one in the
                                              check; answer "ERROR Your PowerShell 7 is too old"; the log line names the minimum from the constants
    3.1.4    2026-12-03  fubu2k               B60: every rejected request counts for 4002 and 4099 also above the limit of SelfXService.log (25 give
                                              4099 with 15, 60 give 10 x 4002 and 50); the summary line of the log comes through the timer and at the
                                              stop without a further rejection, once; Quiet refusals and rejected connections unchanged
    3.1.5    2026-12-03  fubu2k               B62: When="NotOK" of the row Applications counts only Error or Pending (Unknown is refused with
                                              ERROR NotNeeded), the same rule as the window; other rows keep "not OK"
    3.1.6    2026-12-03  fubu2k               R1: debug mode: the diagnostics key (protected like the trust anchor, one rights check, values, 72 hours
                                              after the last change, unsafe key), events 4016-4018, SELFX_DEBUG only in debug mode (an inherited value
                                              never), run files (name, content, cleaning of control characters, 1 MB, Logs\Runs as a link or readable
                                              by Users, end during a run), SafeTree.CleanRunFiles (200 files, 14 days, links), pipe trace (no request
                                              text, 20 lines per minute), rotation with three older files; events 4016-4018 (4015 belongs to SelfX_Search_ResetIndex.ps1)
    3.1.7    2026-12-03  fubu2k               R1-A1: older debug files .2.old and .3.old go 14 days after debug mode; R1-A2: eight parallel readings
                                              of the key give one 4016 and one 4017 in order
    3.1.8    2026-12-03  fubu2k               R1-R: a last change of the key in the future is invalid (F3, red before the fix); an older reading is
                                              never evaluated after a newer one (forced order); the key of Install.ps1 with only the value switches on
                                              without 4018 (F2)
    3.1.9    2026-12-03  fubu2k               R1-R review: within the 5 minutes of F3 the end does not slide with the clock (one 4016)
    3.1.10   2026-12-04  fubu2k               R6a (S3): one job object per run. A grandchild whose parent has ended is ended at the timeout,
                                              after the normal end (R33, log line and run file, the result stays the exit code) and at the
                                              stop of the service; Start-Process -Wait (nested job) works in a run; two runs in a row; a run
                                              whose job cannot be created does not start, a PowerShell that cannot join is ended (R32, fail
                                              closed); no job and no handle stays after 30 runs; only KILL_ON_JOB_CLOSE, no breakaway; no
                                              taskkill. S2 adapted: the process that holds the output is now ended with the job.
    3.1.11   2026-12-04  fubu2k               R6a-R: a process that ends by itself shortly after PowerShell gets no R33 (settle time, named
                                              constants); no R33 over 35 clean runs; end line and background summary with ", R33: <n> processes
                                              ended" and the same number as the R33 line and the run file; R21 line for a run that the stop ends
                                              (EndRunJobs, join path, real StopListening); CREATE_BREAKAWAY_FROM_JOB refused (error 5); a process
                                              started through Win32_Process.Create is not in the job; CI: timeout case with 20 s after the ID of
                                              the grandchild, "returns without the wait" measured after the end of PowerShell
    3.1.12   2026-12-04  fubu2k               R6b (S5): HEALTH has its own slot (healthLock) and does not take the run slot: a RUN is not BUSY
                                              while HEALTH requests wait or run; one waiting place (MaxWaitingHealthRequests, R34), a repair that
                                              runs still keeps HEALTH away (R06); a single check is never answered from the cache
    3.1.13   2026-12-04  fubu2k               R6b (B-15, Block 2): a single check of an unknown row is not BUSY; event 4013 does not report known errors again after a restart
                                              (SeedHealthRowsFromCache: seeded from the status cache, no seed for a missing, corrupt or unsafe cache); the background check says once why it
                                              does not run yet.
    3.1.14   2026-12-04  fubu2k               R6b-R1: one HEALTH request per user in progress: a second request of the same user while the first runs or waits
                                              is BUSY at once with R05 and event 4002, a request of another user gets the waiting place, the entry ends after the
                                              run and after an exception
    3.1.15   2026-12-04  fubu2k               R6b-R2: 4013 after a restart from Health.reported.json: file without detail, no event for a reported row, one for
                                              a changed one, an error only in Health.json is reported, a 25 hours old or future file, a row left out by
                                              the rate limit, corrupt, empty or oversized file, unsafe data folder, junction in place of the file; each case
                                              in its own window of the event limit (replaces the three clock corrections of R6b)
    3.1.16   2026-12-04  fubu2k               R6b-R3: B-15 with a real single check: HEALTH Custom <unknown name> answers Collection/Unknown (copy of the
                                              sources, no log), the full check of the same user within the pause is BUSY with R05 and after it not;
                                              C17: the repair of Applications (Error, Pending) is not BUSY while a HEALTH request of another user waits
    3.1.17   2026-12-04  fubu2k               R6b-R6: IsBackgroundCheckDue (one second before, exactly at, after the interval, no result); the line "not due yet"
                                              once after the start with the time of the last change of the status cache, not again after the first
                                              background run (replaces the text search)
    3.1.18   2026-12-04  fubu2k               R6b-R9: HEALTH and RUN at the same time with real processes: a five-second health run in its slot, a repair of
                                              another user in the run slot ends with DONE 0, both jobs listed at the same time, both slots free, cache valid
    3.1.19   2026-12-04  fubu2k               R6b-R (code review): a HEALTH request that waits is refused with R06 when a repair starts during the wait; slots
                                              and the entry of the user are free afterwards
    3.1.20   2026-12-04  fubu2k               Background check: GetLastFullCheck (cases), the loop reads the status cache once before the loop, a single
                                              check does not count as a full check, a full run does
    3.1.21   2026-12-04  fubu2k               Event 4014 after a restart: Apps.reported.json (Id and State only), rate limited apps come with the next
                                              run, a still failed app is not reported again after a restart; negative cases (corrupt, empty, too
                                              large, not an array, wrong ID, state as text or not whole, an ID twice, more than 200 apps, old, future,
                                              unsafe data folder, link); apps that the cache no longer lists are forgotten (200 old apps
                                              in the file do not block a new one)
    3.1.22   2026-12-04  fubu2k               R4: policies of SelfX (test key below HKCU): ReadPolicy with valid, invalid (type, range, form, too many
                                              entries) and unknown values, an unprotected key and an unprotected BlockedActions (no value applies); a
                                              blocked script is refused with R35 also for an administrator, the answer stays; the app retry too;
                                              Log_Retention_Days, EventLog_CallerSid and TerminalServer_Health (only Off) of the policy before the file;
                                              DebugUntilUtc of the policy: on, the 72-hour limit from the first time seen (also when the key is written
                                              again), off without the record, event 4019 once; the list of the service equals Service = $true of
                                              SelfXPolicy.ps1; reason codes R01 to R35; HealthStatus.ps1 needs SelfXPolicy.ps1 in its folder
    3.1.23   2026-12-04  fubu2k               R4-R: one table of key rights through IsKeyProtected and Get-SelfXPolicyKeyProblem (same result, the
                                              expected one); Ids without case (doubled entry, R35 for d_defender_quickscan); the repair of the row
                                              IME (SelfX_Intune_RestartService.ps1) is refused with R35 while D_Intune_Sync is blocked, also for an
                                              administrator; an unknown Id is logged once per change; the record of the first time of DebugUntilUtc:
                                              locked or not in the fixed form = off and unchanged, deleted = a new 72 hours; 4019 that the rate limit
                                              left out comes once after the window; the limits of a policy text and of the debug record are
                                              constants
    3.1.24   2026-12-04  fubu2k               R4-R2: an empty record of the first time is a missing one (new record, 72 hours from now); a blank, a
                                              value without time and a wrong time stay off and unchanged; the catalog for unknown Ids is loaded
                                              again only after a change of the list or of the file (test counter), a catalog that cannot be read
                                              is tried again; the record is written to the disk before it is renamed (Flush(true))
    3.1.25   2026-12-05  fubu2k               R7: the service is the folder Service\SelfXService (partial files); it is built from its project as
                                              before, and the static checks read all its files together (Get-SelfXServiceSourceText)
    3.1.26   2026-12-05  fubu2k               R7 (Q2): one request reads Issues_List.xml, Health_Config.xml and Tool_Config.xml at most once (read
                                              counter of the service); a changed catalog counts at the next request; unreadable or missing files end
                                              as before; outside a request every reader reads the file; ReportFileProblems and the inventory read
                                              Tool_Config.xml themselves inside a request (Audit and Enforce changed after the first read, lists
                                              with Tool_Config.xml, a list error or a cut-off read nothing); no scope after a request that threw;
                                              HEALTH reads Tool_Config.xml once up to its first refusal
    3.1.27   2026-12-06  fubu2k               F15/F16/F24: private copy System: GetSystemCodeRoot, IsSystemCopyPrivate (owner, every allow rule of
                                              another identity also inherit only, link, unreadable rights, change rights of the users' App and
                                              Config, missing folders), event 4005 before a start; share mode 0 handles and byte range locks of a
                                              user on the users' copy block its reads but not the rights check, the file check, the path of the
                                              script and the read of the catalog of the private copy
    3.1.28   2026-12-06  fubu2k               F14: When="NotOK" uses the own time of the row (CheckedAt): rows of the cases carry it; an old row in a new
                                              file (single check of another row), a row of 60 minutes and 1 second, a future, missing, empty,
                                              unreadable, number or null time, a time without zone or with an offset are refused; exactly 60
                                              minutes and a fresh row of a second remediation count; administrators are not restricted
    3.1.29   2026-12-06  fubu2k               F9: the fixed name held by another pipe (network denied, test names): fallback name of the form of the client,
                                              published in a test key below HKCU (stale name replaced, the fixed name when it is free), log line and 4001;
                                              a client of the fixed name reaches only the other pipe; the stop never connects to it; WritePipeName on a
                                              missing, protected, unprotected and foreign-owned key; PublishPipeName with 4020; the key of Install.ps1;
                                              the wake-up allows only the anonymous token (control with Impersonation); static checks of the order of the
                                              instances; the client rule of the service key in the table of key rights; N3 runs on its own instance
    3.1.30   2026-12-06  fubu2k               F8: two logs: refusals, BUSY, request, connection and listener errors, HEALTH runs and the whole output in
                                              SelfXService.Requests.log (20 lines a minute: floods of R11, BUSY and connection errors), the audit log
                                              SelfXService.log does not grow from requests; R11 with 64 characters and the length; the end line of an
                                              action with at most 8 lines / 256 characters and the marker; the hourly limit of 20 System actions per
                                              caller SID (R36, also administrators, sliding, another SID free, removal above 500 SIDs); a caller without
                                              SID refused for RUN, APPRETRY and HEALTH (R37), LimitKey without a fallback; a check problem (R21 to R30,
                                              R32) once per code and hour in the audit log in every scope and whatever its text (1056 lines of an hour
                                              give 11 lines, at most 11 x 626 bytes), the rest in the request log; both limits kept over a restart in
                                              Cache\AuditLimits.json (a new instance over the same log folder refuses the 21st start of the hour with
                                              R36, another SID free, sliding; invalid, oversized, non-UTF-8 record or a folder: both limits empty and one
                                              line; future and old times not taken; more callers than fit: the latest kept); a file held by another
                                              program (sharing violation) is R38: one fixed line in the request log (20 a minute), nothing in the audit
                                              log, nothing starts, 4005 as before, a real difference next to it keeps R30; both logs rotate with three
                                              older files in every mode
    3.1.31   2026-12-06  fubu2k               F10: one slot with a queue for RUN, APPRETRY, HEALTH and the background check (own instance): a refused
                                              caller waits in the queue in the order of arrival, the holder never; the freed slot is kept 20 s for the
                                              first caller, every other caller gets R37 (no event, form of the report, never names that caller); an
                                              attacker who asks again at once after its action gets no turn before the waiting users (A, B, C
                                              alternate); HEALTH has its turn in the same queue; with an empty queue a RUN runs next to a health run
                                              as before, R38 only while another caller waits for an action before it (an attacker that asks again
                                              while a check runs gets no turn before the waiting user); the
                                              waiting place of HEALTH only for the first caller of the queue; the background check joins after 3 busy
                                              tries, is woken, keeps its turn against a HEALTH right after DONE and ends it only with the take;
                                              WithdrawBackgroundTurn passes the turn on, to a caller whose entry did not run out; entries and turns
                                              run out (pinned background entry stays);
                                              queue of 16 with a note in the line; cap of the postponements for the processor load; the app retry has
                                              the same turn; a caller without a SID gets R36 for every request but PING and STATUS (event 4002, 20
                                              lines a minute), also a real client at the level Anonymous; the window client uses Identification and
                                              asks again within the times of the service; 100 requests of a waiting caller add 20 lines and one count
                                              line for R19, R06, R37, R38 and R34 (no refusal without the rate limit, no RefusalLog.Busy), no event;
                                              R6b, R6b-R1 and C17 keep their expectations (a repair is not BUSY while a HEALTH request waits); reason
                                              codes R01 to R38 and 31 refusals; source checks of the locking
    3.1.32   2026-12-06  fubu2k               F8/F10 together: reason codes R01 to R40 (R36 caller without a SID for every request but PING and
                                              STATUS, R37 turn of another caller, R38 action waits for a check, R39 hourly start limit, R40 file in
                                              use) and 35 refusals; a caller without a SID is logged in SelfXService.Requests.log with R36
    3.1.33   2026-12-06  fubu2k               F7: a test instance with a pipe of its own: the HResult of ERROR_NO_DATA (constant of the service
                                              and .NET); with the listener held at EnterUser (limitLock) a second client connects to the next
                                              instance and closes; for 1.5 s afterwards no pipe can be created under the name with
                                              FirstPipeInstance, PING answers, no listener error; a client that connected early is served; two
                                              loops of connect and close, 5 of 5 PING answered, the log line is rate limited; static order of
                                              the listener (next instance first, FirstPipeInstance once, no pause after ERROR_NO_DATA)
    3.1.34   2026-12-06  fubu2k               F9: the key of another owner is unsafe also when the test runs elevated (the owner is then Administrators
                                              and the rule of the own account makes the key unsafe): either reason, nothing is written
    3.1.35   2026-12-06  fubu2k               F22: a remediation of a check that is switched off (Enabled="false", policy Health_IME = 0, a value that is not
                                              valid, a key that cannot be read) is no System action and not needed; policy 1 before the file; an
                                              unprotected key and the window rules (Enabled="False", two elements) leave the check on; RUN is refused
    3.1.38   2026-12-06  fubu2k               R42: a pwsh.exe that cannot be opened (held without sharing, missing) gives one log line and event 4003,
                                              at most 10 events in a window; a file that can be opened stays locked against write and delete; the open
                                              comes before the version check (a held file has the version 0.0)
    3.1.37   2026-12-06  fubu2k               Job handle as SafeHandle (static); 4012 with ServiceStopped for a run that the stop ended (runtime and
                                              static); signature of PowerShell 7 in the service (R42): the real pwsh.exe passes, an unsigned copy,
                                              a verdict under another root, another signer and a subject with quotation marks fail; the roots and the
                                              signer equal Install.ps1; the handle stays open until the start; reason codes R01 to R42, 12 codes in
                                              the budget of the audit log
    3.1.36   2026-12-06  fubu2k               F20: a blocked Id stays blocked while BlockedActions is not settled (test clock policyClockForTest
                                              against the real last write time of the test key, policyTicksForTest for the clock that only goes
                                              forward): an empty list, a list written only in part, no sub key, no key and a key that cannot be
                                              read give R41 for a normal user and an administrator; a last write time in the future gives R41; a
                                              stable reading (60 s and more after the last write) without the Id allows the script at once and
                                              drops the Id, also for later recent writes; 1 tick before the window ends R41, at its end allowed;
                                              no sub key or no key is settled only when found without a break for the window (1 ms before R41, a
                                              reading of the list in between starts it again, a policy key written just now keeps it); a loop of
                                              deleting and writing the list never allows it; deleting a value moves the last write time of its
                                              key; a script of no kept Id and an unprotected key are not blocked; static: Ids only from a reading,
                                              the time read after the values, R41 in RUN and APPRETRY through Refuse; reason codes R01 to R41, 37
                                              refusals
    3.1.39   2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.40   2026-12-08  fubu2k               F9: RUN of SelfX_Printer_ClearQueue.ps1 refused on a terminal server, with other sessions and by BlockedActions
    3.1.41   2026-12-08  fubu2k               CheckDataFolder: write rules for Users on the data folder, Logs, Cache and Inventory, also only for entries
    3.1.42   2026-12-09  fubu2k               VerifyDataFolder: a right given while the service runs and its removal change the state at the next check;
                                              the check runs every minute in the background loop and before every run, under a lock
    3.1.43   2026-12-09  fubu2k               .NET runtime of the device: versions, when a restart is due, hold of both slots, rights, variables
    3.1.44   2026-12-09  fubu2k               Review of the .NET runtime: rights of the running runtime (R43, event 4021), Delete on a folder above, a version
                                              folder that is gone, record removed after exit code 2, lock file of the helper, DOTNET_ROLL_FORWARD*,
                                              13 codes of the checks before a start
    3.1.45   2026-12-09  fubu2k               T7: a log line and a read of the status cache check the data folder again just before; only the way to unsafe
    3.1.46   2026-12-09  fubu2k               Settings pages: RUN for a script that a Settings entry of the catalogue names is refused (also for an administrator
                                              and next to a System entry of the same script); a page name or an Id is no script
    3.1.47   2026-12-13  fubu2k               F27: report housekeeping with a time limit per folder (reportFolderLimitForTest): an old report held with
                                              a read-handle oplock and a folder held without sharing do not stop the run; the folders after them are
                                              cleaned, a later run while the holds are in place leaves the waiting folder at once and cleans the others,
                                              the waiting thread ends with the oplock; a read-only report stays; the background loop only starts it
    3.1.48   2026-12-25  fubu2k               HEALTH: an answer from the cache only after a full check in the last minute; names with control
                                              characters or line breaks and invalid UTF-8 are refused
    3.1.48   2026-12-25  fubu2k               R42: a file held with an oplock does not make the open wait; S1: Delete on a folder above the
                                              installation is refused; place of the inventory file
    3.1.49   2026-12-26  fubu2k               R42: the service holds the files of PowerShell 7 open (HoldPowerShell on a folder of the test): no lock by a
                                              later open or a lock on bytes, links, files that are held already, new files, a running Windows
                                              Installer (IsInstallerRunning), release at the stop
    3.1.50   2026-12-28  fubu2k               F22: SecureBoot is switched off by the file only (no policy value)
    3.1.51   2026-12-28  fubu2k               Events 4024 and 4025: fields, only on a change, invalid and missing fields, rate limit, restart with
                                              Cache\Windows.reported.json (negative cases as for 4014)
    3.1.52   2026-12-28  fubu2k               F22: SecureBoot has the policy value Health_SecureBoot (0, 1, not valid, unreadable, unprotected key)
    3.1.53   2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-True($Condition, $Message) {
	$script:checks++
	if (-not $Condition) { $script:errors.Add($Message) }
}

# Makes the service type available: loads the program built from the real project file (same compiler settings and
# packages as the release build). Runs in PowerShell 7 and needs the .NET SDK 10.
function Add-SelfXServiceType {
	param([string]$Path)
	$project = Join-Path (Split-Path -Parent $Path) 'Projects\SelfXService\SelfXService.csproj'
	$output = Join-Path ([IO.Path]::GetTempPath()) ('SelfXServiceBuild_' + [guid]::NewGuid().ToString('N'))
	# global.json in the repository root selects the SDK.
	Push-Location (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $Path)))
	try { $log = @(& dotnet build $project -c Release -o $output --nologo -v q 2>&1); $code = $LASTEXITCODE } finally { Pop-Location }
	if ($code -ne 0) { throw ("dotnet build of the service failed:`n" + (($log | Select-Object -Last 15) -join "`n")) }
	# The folder of the build: the trust tests sign a copy of the built library.
	$script:serviceBuildFolder = $output
	[void][Reflection.Assembly]::LoadFrom((Join-Path $output 'SelfXService.dll'))
}

# R7: the service is one partial class in all .cs files of this folder. The project file is found from the folder (same depth as the
# single file before); the static checks below read all files together, so no check misses a part.
$source = Join-Path $PSScriptRoot 'Service\SelfXService'
function Get-SelfXServiceSourceText {
	$parts = @(Get-ChildItem -LiteralPath $source -Filter '*.cs' -File | Sort-Object Name)
	if ($parts.Count -lt 2 -or -not ($parts.Name -contains 'SelfXService.cs')) { throw "The sources of the service were not found in $source." }
	return (@($parts | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
}
Add-SelfXServiceType -Path $source

# --- PowerShell 7 must not be replaceable by normal users: the service checks the rights before every start ---
# The test calls the check behind IsPowerShellProtected with a stop folder (so the rights of %TEMP% and the user profile
# do not count) and with its own account added to the trusted identities (so that it runs without administrator rights).
$protectionMethod = [SelfX.SelfXService].GetMethod('IsPathChainProtected', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $protectionMethod) 'The service has the rights check for PowerShell 7'
Assert-True ($null -ne [SelfX.SelfXService].GetMethod('IsPowerShellProtected', [Reflection.BindingFlags]'NonPublic,Static')) 'The service still has IsPowerShellProtected (used before every start)'
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$defaultTrusted = [string[]]@('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
$testTrusted = [string[]]($defaultTrusted + $currentSid)
$tempFolder = [IO.Path]::GetTempPath().TrimEnd('\')
function Test-ProtectionResult([string]$Path, [string[]]$Trusted = $testTrusted) {
	$arguments = [object[]]@($Path, $tempFolder, $Trusted, $null)
	return [bool]$protectionMethod.Invoke($null, $arguments)
}
$fakeFolder = Join-Path ([IO.Path]::GetTempPath()) ('SelfXPwshTest_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fakeFolder -Force | Out-Null
$fakeExe = Join-Path $fakeFolder 'pwsh.exe'
Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\cmd.exe') -Destination $fakeExe
& icacls.exe $fakeFolder /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($currentSid):(OI)(CI)F" | Out-Null
Assert-True (Test-ProtectionResult $fakeExe) 'Folder for administrators only: protected'
# N3: every identity outside SYSTEM, Administrators and TrustedInstaller counts as normal users.
Assert-True (-not (Test-ProtectionResult $fakeExe $defaultTrusted)) 'N3: an account outside the trusted identities with full control is refused'
& icacls.exe $fakeFolder /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
Assert-True (-not (Test-ProtectionResult $fakeExe)) 'Users can modify the folder: not protected (nothing is started)'
& icacls.exe $fakeFolder /remove:g '*S-1-5-32-545' | Out-Null
& icacls.exe $fakeFolder /grant '*S-1-1-0:(OI)(CI)W' | Out-Null
Assert-True (-not (Test-ProtectionResult $fakeExe)) 'Everyone can write: not protected'
& icacls.exe $fakeFolder /remove:g '*S-1-1-0' | Out-Null
& icacls.exe $fakeFolder /grant '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
Assert-True (Test-ProtectionResult $fakeExe) 'Users can read and run: protected'
# CREATOR OWNER rules that only apply to child items (inherit only, as in Program Files) say nothing about the folder itself.
& icacls.exe $fakeFolder /grant '*S-1-3-0:(OI)(CI)(IO)F' | Out-Null
Assert-True (Test-ProtectionResult $fakeExe) 'N3: CREATOR OWNER rule for child items only (inherit only): protected'
& icacls.exe $fakeFolder /remove:g '*S-1-3-0' | Out-Null
Assert-True (-not (Test-ProtectionResult (Join-Path $fakeFolder 'missing.exe'))) 'Rights cannot be read: not protected (fail closed)'

# --- PowerShell 7 must be signed by Microsoft: the service checks the signature at the open handle before every start (R42) ---
$sigFlags = [Reflection.BindingFlags]'NonPublic,Static'
$psSignedMethod = [SelfX.SelfXService].GetMethod('IsPowerShellSigned', $sigFlags)
$psVerdictMethod = [SelfX.SelfXService].GetMethod('IsPowerShellVerdictAccepted', $sigFlags)
$verdictType = [SelfX.SelfXService].Assembly.GetType('SelfX.SelfXTrust+Verdict')
Assert-True ($null -ne $psSignedMethod -and $null -ne $psVerdictMethod -and $null -ne $verdictType) 'PowerShell 7 signature: the service has the check'
function Test-PwshFile([string]$Path) {
	$stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
	try {
		$arguments = [object[]]@($Path, $stream, $null)
		$ok = [bool]$psSignedMethod.Invoke($null, $arguments)
		return [pscustomobject]@{ Ok = $ok; Reason = [string]$arguments[2] }
	} finally { $stream.Dispose() }
}
$realPwsh = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
if (Test-Path -LiteralPath $realPwsh -PathType Leaf) {
	$real = Test-PwshFile $realPwsh
	Assert-True $real.Ok "PowerShell 7 signature: the installed pwsh.exe passes ($($real.Reason))"
} else { Write-Host "PowerShell 7 signature: no pwsh.exe at '$realPwsh'; the positive case is skipped." }
$copy = Test-PwshFile $fakeExe
Assert-True (-not $copy.Ok -and $copy.Reason -like 'it has no valid signature (*') "PowerShell 7 signature: a file without an embedded signature fails ($($copy.Reason))"
function Test-PwshVerdict([string]$Reason, [string]$Root, [string]$Subject) {
	$verdict = [Activator]::CreateInstance($verdictType)
	$verdict.GetType().GetField('Reason').SetValue($verdict, $Reason)
	$verdict.GetType().GetField('RootThumbprint').SetValue($verdict, $Root)
	$verdict.GetType().GetField('SignerSubject').SetValue($verdict, $Subject)
	$arguments = [object[]]@($verdict, $null)
	$ok = [bool]$psVerdictMethod.Invoke($null, $arguments)
	return [pscustomobject]@{ Ok = $ok; Reason = [string]$arguments[1] }
}
$msRoot = '8F43288AD272F3103B6FB1428485EA3014C0BCFE'
$msSubject = "CN=Microsoft Corporation`r`nO=Microsoft Corporation`r`nL=Redmond`r`nS=Washington`r`nC=US"
Assert-True (Test-PwshVerdict 'Ok' $msRoot $msSubject).Ok 'PowerShell 7 signature: Microsoft Corporation under a Microsoft root passes'
Assert-True (Test-PwshVerdict 'Ok' '3B1EFD3A66EA28B16697394703A72CA340A05BD5' $msSubject).Ok 'PowerShell 7 signature: the second Microsoft root passes'
Assert-True (-not (Test-PwshVerdict 'Ok' ('A' * 40) $msSubject).Ok) 'PowerShell 7 signature: another root fails'
Assert-True (-not (Test-PwshVerdict 'Ok' '' $msSubject).Ok) 'PowerShell 7 signature: an unknown root fails'
Assert-True (-not (Test-PwshVerdict 'Revoked' $msRoot $msSubject).Ok) 'PowerShell 7 signature: a signature that Windows does not accept fails'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot "CN=Contoso`r`nO=Microsoft Corporation").Ok) 'PowerShell 7 signature: another signer name fails'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot "CN=Microsoft Corporation`r`nO=Contoso").Ok) 'PowerShell 7 signature: another organization fails'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot "CN=Microsoft Corporation`r`nCN=Microsoft Corporation`r`nO=Microsoft Corporation").Ok) 'PowerShell 7 signature: two names fail'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot "CN=`"Contoso`nCN=Microsoft Corporation`"`r`nO=Microsoft Corporation").Ok) 'PowerShell 7 signature: a subject with quotation marks fails'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot "CN=microsoft corporation`r`nO=Microsoft Corporation").Ok) 'PowerShell 7 signature: the name is compared with case'
Assert-True (-not (Test-PwshVerdict 'Ok' $msRoot $null).Ok) 'PowerShell 7 signature: a missing subject fails'
# The roots and the signer are those of Install.ps1 (Test-SelfXPowerShell7Signature).
$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
$installRoots = [regex]::Match($installText, "\[string\[\]\]\`$RootThumbprint = @\((?<list>[^)]*)\)").Groups['list'].Value
$serviceRoots = @([string[]][SelfX.SelfXService].GetField('PowerShellRootThumbprints', $sigFlags).GetValue($null))
Assert-True ((@([regex]::Matches($installRoots, "'([0-9A-F]{40})'") | ForEach-Object { $_.Groups[1].Value }) -join ',') -ceq ($serviceRoots -join ',')) "PowerShell 7 signature: the roots of the service are those of Install.ps1 ($($serviceRoots -join ', '))"
Assert-True ($installText.Contains("[string]`$SignerName = 'Microsoft Corporation'") -and [string][SelfX.SelfXService].GetField('PowerShellSignerName', $sigFlags).GetRawConstantValue() -ceq 'Microsoft Corporation') 'PowerShell 7 signature: the signer of the service is the one of Install.ps1'

# N3: the folders above pwsh.exe count too: a normal user who may delete items in a parent folder could replace the folder below it.
$fakeParent = Join-Path ([IO.Path]::GetTempPath()) ('SelfXPwshParent_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fakeParent -Force | Out-Null
& icacls.exe $fakeParent /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($currentSid):(OI)(CI)F" | Out-Null
$fakeInner = Join-Path $fakeParent 'Inner'
New-Item -ItemType Directory -Path $fakeInner -Force | Out-Null
$fakeInnerExe = Join-Path $fakeInner 'pwsh.exe'
Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\cmd.exe') -Destination $fakeInnerExe
Assert-True (Test-ProtectionResult $fakeInnerExe) 'N3: parent folder for administrators only: protected'
& icacls.exe $fakeParent /grant '*S-1-5-32-545:(DC)' | Out-Null
Assert-True (-not (Test-ProtectionResult $fakeInnerExe)) 'N3: Users may delete items in the parent folder: not protected'
& icacls.exe $fakeParent /remove:g '*S-1-5-32-545' | Out-Null
& icacls.exe $fakeParent /grant '*S-1-5-32-545:(RX)' '*S-1-5-11:(AD)' | Out-Null
Assert-True (Test-ProtectionResult $fakeInnerExe) 'N3: Users may only read and create folders in the parent folder: protected'
Remove-Item -LiteralPath $fakeFolder, $fakeParent -Recurse -Force -ErrorAction SilentlyContinue

# --- N4: the service checks the installed files against SelfX.Code.json and SelfX.Config.json before every start ---
$verifyMethod = [SelfX.SelfXService].GetMethod('VerifyInstalledFiles', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $verifyMethod) 'N4: the service has the file list check'
if ($verifyMethod) {
	function Test-FileList([string]$Root) {
		$arguments = [object[]]@($Root, $null)
		$ok = [bool]$verifyMethod.Invoke($null, $arguments)
		return [pscustomobject]@{ Ok = $ok; Problems = @($arguments[1]) -join '; ' }
	}
	# Same placement as the package build: settings files and Branding go to SelfX.Config.json, everything else to SelfX.Code.json.
	function Get-ListOf([string]$Relative) {
		if ($Relative -in 'Tool_Config.xml', 'Issues_List.xml', 'Health_Config.xml', 'Ticket_Config.xml', 'Network_Test_Config.xml' -or $Relative -like 'Branding/*' -or $Relative -like 'Texts/*' -or $Relative -like 'Scripts_to_run/Own_*') { return 'SelfX.Config.json' }
		return 'SelfX.Code.json'
	}
	function Write-ListFile([string]$Root, [string]$ListName, $Files) {
		$json = [ordered]@{ ManifestVersion = 1; ToolVersion = '9.9.9'; Files = $Files } | ConvertTo-Json -Depth 4
		[IO.File]::WriteAllText((Join-Path $Root $ListName), $json, (New-Object Text.UTF8Encoding($false)))
	}
	function New-FileList([string]$Root, [hashtable]$Overrides = @{}, [string]$OverrideList = 'SelfX.Code.json') {
		$lists = @{ 'SelfX.Code.json' = [ordered]@{}; 'SelfX.Config.json' = [ordered]@{} }
		foreach ($file in Get-ChildItem -LiteralPath $Root -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.xml', '.exe', '.png' -and $_.Name -notin 'SelfX.Code.json', 'SelfX.Config.json' }) {
			$relative = $file.FullName.Substring($Root.Length + 1).Replace('\', '/')
			$lists[(Get-ListOf $relative)][$relative] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
		}
		foreach ($key in $Overrides.Keys) { $lists[$OverrideList][$key] = $Overrides[$key] }
		foreach ($listName in $lists.Keys) { Write-ListFile $Root $listName $lists[$listName] }
	}
	$fileRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFilesTest_' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path (Join-Path $fileRoot 'Scripts_to_run') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $fileRoot 'HealthStatus.ps1') -Value 'Write-Output 1'
	Set-Content -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_Test.ps1') -Value 'Write-Output 2'
	Set-Content -LiteralPath (Join-Path $fileRoot 'Issues_List.xml') -Value '<Issues />'
	Set-Content -LiteralPath (Join-Path $fileRoot 'SelfXService.exe') -Value 'binary of the service'
	New-Item -ItemType Directory -Path (Join-Path $fileRoot 'Branding') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $fileRoot 'Branding\company_logo.png') -Value 'logo of the company'
	New-FileList $fileRoot
	$result = Test-FileList $fileRoot
	Assert-True $result.Ok "N4: unchanged files are accepted ($($result.Problems))"
	# The programs are part of the list: a changed program and an unlisted program are refused.
	Set-Content -LiteralPath (Join-Path $fileRoot 'SelfXService.exe') -Value 'another binary'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: SelfXService.exe') "N4: a changed program is refused ($($result.Problems))"
	New-FileList $fileRoot
	Assert-True (Test-FileList $fileRoot).Ok 'N4: the changed program is accepted again after the list is rewritten'
	Set-Content -LiteralPath (Join-Path $fileRoot 'Extra.exe') -Value 'planted'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: Extra.exe') "N4: an unlisted program is refused ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Extra.exe')
	Add-Content -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_Test.ps1') -Value 'Write-Output 3'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: Scripts_to_run/SelfX_Test.ps1') "N4: a changed script is refused ($($result.Problems))"
	New-FileList $fileRoot
	Set-Content -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_New.ps1') -Value 'Write-Output 4'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: Scripts_to_run/SelfX_New.ps1') "N4: an unlisted script is refused ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_New.ps1')
	Set-Content -LiteralPath (Join-Path $fileRoot 'Extra.xml') -Value '<X />'
	Assert-True (-not (Test-FileList $fileRoot).Ok) 'N4: an unlisted XML file is refused'
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Extra.xml')
	Set-Content -LiteralPath (Join-Path $fileRoot 'Issues_List.xml') -Value '<Issues><Action /></Issues>'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: Issues_List.xml') 'N4: a changed catalog is refused'
	New-FileList $fileRoot
	Remove-Item -LiteralPath (Join-Path $fileRoot 'HealthStatus.ps1')
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'missing: HealthStatus.ps1') 'N4: a missing file is refused'
	Set-Content -LiteralPath (Join-Path $fileRoot 'HealthStatus.ps1') -Value 'Write-Output 1'
	New-FileList $fileRoot @{ '../Outside.ps1' = ('A' * 64) }
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Code.json invalid entry') 'N4: a name with a path traversal is refused'
	New-FileList $fileRoot @{ 'Issues_List.xml' = 'not-a-hash' } 'SelfX.Config.json'
	Assert-True ((Test-FileList $fileRoot).Problems -match 'file list: SelfX.Config.json invalid entry') 'N4: an invalid hash is refused'
	New-FileList $fileRoot
	# A changed logo of the company is reported (it is checked like every other file).
	Add-Content -LiteralPath (Join-Path $fileRoot 'Branding\company_logo.png') -Value 'x'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: Branding/company_logo.png') 'N4: a changed logo is refused'
	New-FileList $fileRoot
	# Placement: a file in both lists, a settings file in the code list and a program or script of the project in the configuration list are refused.
	New-FileList $fileRoot @{ 'HealthStatus.ps1' = ('A' * 64) } 'SelfX.Config.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Config.json invalid entry') 'N4: a file in both lists or a project script in the configuration list is refused'
	New-FileList $fileRoot @{ 'Tool_Config.xml' = ('A' * 64) } 'SelfX.Code.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Code.json invalid entry') 'N4: a settings file in the code list is refused'
	New-FileList $fileRoot @{ 'SelfXService.exe' = ('A' * 64) } 'SelfX.Config.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Config.json invalid entry') 'N4: a program in the configuration list is refused'
	New-FileList $fileRoot @{ 'Scripts_to_run/SelfX_Test.ps1' = ((Get-FileHash -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_Test.ps1') -Algorithm SHA256).Hash) } 'SelfX.Config.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Config.json invalid entry') 'N4: a file that is already in the code list is refused in the configuration list too (listed twice)'
	# An own script of the company in the configuration list is accepted.
	Set-Content -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\Own_Action.ps1') -Value 'Write-Output 5'
	New-FileList $fileRoot
	$result = Test-FileList $fileRoot
	Assert-True $result.Ok "N4: an own script in the configuration list is accepted ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\Own_Action.ps1')
	# A text override of the company (Texts/<culture>.xml) belongs in the configuration list; nothing below Texts may be in the code list.
	New-Item -ItemType Directory -Path (Join-Path $fileRoot 'Texts') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $fileRoot 'Texts\de.xml') -Value '<SelfX_Language Culture="de" />'
	New-FileList $fileRoot
	$result = Test-FileList $fileRoot
	Assert-True $result.Ok "text overrides: Texts/de.xml in the configuration list is accepted ($($result.Problems))"
	Add-Content -LiteralPath (Join-Path $fileRoot 'Texts\de.xml') -Value ' '
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: Texts/de.xml') 'text overrides: a changed Texts/de.xml is refused'
	New-FileList $fileRoot
	New-FileList $fileRoot @{ 'Texts/de-AT.xml' = ('A' * 64) } 'SelfX.Code.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Code.json invalid entry') 'text overrides: a file below Texts in the code list is refused'
	New-FileList $fileRoot @{ 'Texts/x.ps1' = ('A' * 64) } 'SelfX.Config.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Config.json invalid entry') 'text overrides: a script below Texts in the configuration list is refused'
	New-FileList $fileRoot @{ 'Texts/sub/de.xml' = ('A' * 64) } 'SelfX.Config.json'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX.Config.json invalid entry') 'text overrides: a sub folder below Texts in the configuration list is refused'
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Texts') -Recurse -Force
	New-FileList $fileRoot
	# The old SelfX.Files.json of an earlier version is not a list any more: left in the folder it is an unlisted file.
	Set-Content -LiteralPath (Join-Path $fileRoot 'SelfX.Files.json') -Value '{"ManifestVersion":1,"Files":{}}'
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: SelfX.Files.json') 'N4: a left-over SelfX.Files.json is refused'
	Remove-Item -LiteralPath (Join-Path $fileRoot 'SelfX.Files.json')
	foreach ($listName in 'SelfX.Code.json', 'SelfX.Config.json') {
		New-FileList $fileRoot
		Set-Content -LiteralPath (Join-Path $fileRoot $listName) -Value '{ broken'
		$result = Test-FileList $fileRoot
		Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: |check failed') "N4: a broken $listName is refused (fail closed)"
		Set-Content -LiteralPath (Join-Path $fileRoot $listName) -Value '{"ManifestVersion":2,"Files":{"a.ps1":"%s"}}'.Replace('%s', ('A' * 64))
		Assert-True ((Test-FileList $fileRoot).Problems -match "$([regex]::Escape($listName)) unsupported format") "N4: an unknown format of $listName is refused"
		Remove-Item -LiteralPath (Join-Path $fileRoot $listName)
		$result = Test-FileList $fileRoot
		Assert-True ((-not $result.Ok) -and $result.Problems -match "file list: $([regex]::Escape($listName)) missing") "N4: a missing $listName is refused (fail closed)"
	}
	# A junction in the way is refused: the files behind it are not the files of the package.
	New-FileList $fileRoot
	$elsewhere = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFilesElsewhere_' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path $elsewhere -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path $fileRoot 'Scripts_to_run\SelfX_Test.ps1') -Destination $elsewhere
	Remove-Item -LiteralPath (Join-Path $fileRoot 'Scripts_to_run') -Recurse -Force
	New-Item -ItemType Junction -Path (Join-Path $fileRoot 'Scripts_to_run') -Target $elsewhere | Out-Null
	$result = Test-FileList $fileRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'link: ') "N4: a junction is refused ($($result.Problems))"
	(Get-Item -LiteralPath (Join-Path $fileRoot 'Scripts_to_run')).Delete()
	Remove-Item -LiteralPath $elsewhere, $fileRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# --- N1/N2: Tool_Config.xml and the catalog are checked first; every file type in the install folder must be listed ---
if ($verifyMethod) {
	$checkRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXFilesTest2_' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path (Join-Path $checkRoot 'Scripts_to_run') -Force | Out-Null
	function Write-CheckList([string]$Root) {
		$lists = @{ 'SelfX.Code.json' = [ordered]@{}; 'SelfX.Config.json' = [ordered]@{} }
		foreach ($file in Get-ChildItem -LiteralPath $Root -Recurse -File | Where-Object { $_.Name -notin 'SelfX.Code.json', 'SelfX.Config.json' }) {
			$relative = $file.FullName.Substring($Root.Length + 1).Replace('\', '/')
			$lists[(Get-ListOf $relative)][$relative] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
		}
		foreach ($listName in $lists.Keys) { Write-ListFile $Root $listName $lists[$listName] }
	}
	function Test-CheckList([string]$Root) {
		$arguments = [object[]]@($Root, $null)
		$ok = [bool]$verifyMethod.Invoke($null, $arguments)
		return [pscustomobject]@{ Ok = $ok; Problems = @($arguments[1]) }
	}
	Set-Content -LiteralPath (Join-Path $checkRoot 'Tool_Config.xml') -Value '<GUI_Config />'
	Set-Content -LiteralPath (Join-Path $checkRoot 'Issues_List.xml') -Value '<Issues />'
	Set-Content -LiteralPath (Join-Path $checkRoot 'Logo.png') -Value 'image'
	Write-CheckList $checkRoot
	$result = Test-CheckList $checkRoot
	Assert-True $result.Ok "N2: a list of all files (also images) is accepted ($($result.Problems -join '; '))"
	# N2: any file type next to the checked ones is reported, also in a sub folder and in the folder of the libraries.
	foreach ($name in 'Extra.config', 'Extra.json', 'Extra.cmd', 'Extra.bat', 'Extra.vbs', 'Extra.psc1', 'Extra.dll.config', 'Extra.exe.manifest', 'Scripts_to_run\Extra.json') {
		Set-Content -LiteralPath (Join-Path $checkRoot $name) -Value 'planted'
		$result = Test-CheckList $checkRoot
		$expected = 'not listed: ' + $name.Replace('\', '/')
		Assert-True ((-not $result.Ok) -and ($result.Problems -contains $expected)) "N2: an unlisted file '$name' is refused ($($result.Problems -join '; '))"
		Remove-Item -LiteralPath (Join-Path $checkRoot $name)
	}
	Assert-True (Test-CheckList $checkRoot).Ok 'N2: accepted again after the planted files are removed (the list itself is not reported)'
	# N1: Tool_Config.xml and the catalog come first although 25 other files are wrong, and the cut-off is noted.
	foreach ($index in 1..25) { Set-Content -LiteralPath (Join-Path $checkRoot ('A{0:D2}.ps1' -f $index)) -Value 'Write-Output 1' }
	Write-CheckList $checkRoot
	foreach ($index in 1..25) { Add-Content -LiteralPath (Join-Path $checkRoot ('A{0:D2}.ps1' -f $index)) -Value 'Write-Output 2' }
	Add-Content -LiteralPath (Join-Path $checkRoot 'Tool_Config.xml') -Value '<!-- changed -->'
	Add-Content -LiteralPath (Join-Path $checkRoot 'Issues_List.xml') -Value '<!-- changed -->'
	$result = Test-CheckList $checkRoot
	Assert-True ((-not $result.Ok) -and ((@($result.Problems[0..1]) | Sort-Object) -join '|') -eq 'changed: Issues_List.xml|changed: Tool_Config.xml') "N1: Tool_Config.xml and Issues_List.xml are reported first ($($result.Problems[0..2] -join '; '))"
	Assert-True ($result.Problems.Count -eq 21 -and $result.Problems[20] -eq 'check stopped: more problems may exist') "N1: the cut-off at 20 problems is noted as the last entry ($($result.Problems.Count) entries)"
	# Exactly 20 problems and nothing more: no cut-off entry.
	foreach ($index in 1..25) { Remove-Item -LiteralPath (Join-Path $checkRoot ('A{0:D2}.ps1' -f $index)) }
	Write-CheckList $checkRoot
	foreach ($index in 1..18) { Set-Content -LiteralPath (Join-Path $checkRoot ('A{0:D2}.ps1' -f $index)) -Value 'x' }
	Write-CheckList $checkRoot
	foreach ($index in 1..18) { Add-Content -LiteralPath (Join-Path $checkRoot ('A{0:D2}.ps1' -f $index)) -Value 'y' }
	Add-Content -LiteralPath (Join-Path $checkRoot 'Tool_Config.xml') -Value '<!-- changed again -->'
	Add-Content -LiteralPath (Join-Path $checkRoot 'Issues_List.xml') -Value '<!-- changed again -->'
	$result = Test-CheckList $checkRoot
	Assert-True ((-not $result.Ok) -and $result.Problems.Count -eq 20 -and ($result.Problems -notcontains 'check stopped: more problems may exist')) "N1: 20 problems (the changed Tool_Config.xml, Issues_List.xml and 18 files) are complete, no cut-off entry ($($result.Problems.Count) entries)"
	Remove-Item -LiteralPath $checkRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# --- 3.1.0: layout App/Config. The configuration folder, the only path of a settings file, the scripts of the company and the file check
# of both folders and of the install folder above them ---
$flags = [Reflection.BindingFlags]'NonPublic,Static'
$configRootMethod = [SelfX.SelfXService].GetMethod('GetConfigRoot', $flags)
$configFileMethod = [SelfX.SelfXService].GetMethod('GetConfigFilePath', $flags, $null, [type[]]@([string], [string]), $null)
$layoutMethod = [SelfX.SelfXService].GetMethod('VerifyInstalledLayout', $flags)
$resolveMethod = [SelfX.SelfXService].GetMethod('ResolveScriptPath', $flags)
Assert-True ($null -ne $configRootMethod) 'Layout: the service has GetConfigRoot'
Assert-True ($null -ne $configFileMethod) 'Layout: the service has GetConfigFilePath'
Assert-True ($null -ne $layoutMethod) 'Layout: the service has VerifyInstalledLayout'
Assert-True ($null -ne $resolveMethod) 'Layout: the service has ResolveScriptPath'
$serviceText = Get-SelfXServiceSourceText
Assert-True ($serviceText -notmatch 'Path\.Combine\(installRoot, "(Tool_Config|Issues_List|Health_Config|Ticket_Config|Network_Test_Config)\.xml"\)') 'Layout: no settings file is built from the code folder any more'
Assert-True ($serviceText.Contains('ResolveScriptPath(installRoot, configRoot, "Scripts_to_run", scriptName)')) 'Layout: RUN resolves the script through ResolveScriptPath'
if ($configRootMethod -and $configFileMethod -and $layoutMethod -and $resolveMethod) {
	foreach ($case in @(@('C:\Program Files\SelfXService\App', 'C:\Program Files\SelfXService\Config'), @('C:\Program Files\SelfXService\app\', 'C:\Program Files\SelfXService\Config'), @('C:\Repo\SelfX Service\Sources', 'C:\Repo\SelfX Service\Sources'), @('C:\Program Files\SelfXService\App\Sub', 'C:\Program Files\SelfXService\App\Sub'), @('C:\Program Files\SelfXService', 'C:\Program Files\SelfXService'))) {
		Assert-True ($configRootMethod.Invoke($null, [object[]]@($case[0])) -eq $case[1]) "Layout: the configuration folder of '$($case[0])' is '$($case[1])'"
	}
	Assert-True ($configFileMethod.Invoke($null, [object[]]@('C:\X\Config', 'Tool_Config.xml')) -eq 'C:\X\Config\Tool_Config.xml') 'Layout: GetConfigFilePath gives the settings file in the configuration folder'
	foreach ($bad in '..\Tool_Config.xml', 'Branding\logo.png', 'C:\Windows\Tool_Config.xml', 'tool_config.xml', 'Tool_Config.xml ', 'Scripts_to_run\Own.ps1', '') {
		$threw = $false
		try { [void]$configFileMethod.Invoke($null, [object[]]@('C:\X\Config', $bad)) } catch { $threw = $true }
		Assert-True $threw "Layout: GetConfigFilePath refuses '$bad' (only the fixed names of the settings files)"
	}

	function Write-LayoutLists([string]$Root) {
		# Lists of the layout: App against SelfX.Code.json, Config against SelfX.Config.json (names relative to the folder).
		foreach ($part in @(@{ Folder = 'App'; List = 'SelfX.Code.json' }, @{ Folder = 'Config'; List = 'SelfX.Config.json' })) {
			$folder = Join-Path $Root $part.Folder
			$files = [ordered]@{}
			foreach ($file in @(Get-ChildItem -LiteralPath $folder -Recurse -File | Where-Object { $_.Name -ne $part.List })) {
				$files[$file.FullName.Substring($folder.Length + 1).Replace('\', '/')] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
			}
			$json = [ordered]@{ ManifestVersion = 1; Files = $files } | ConvertTo-Json -Depth 4
			[IO.File]::WriteAllText((Join-Path $folder $part.List), $json, (New-Object Text.UTF8Encoding($false)))
		}
	}
	function Test-Layout([string]$Root) {
		$arguments = [object[]]@([string](Join-Path $Root 'App'), [string](Join-Path $Root 'Config'), $null)
		$ok = [bool]$layoutMethod.Invoke($null, $arguments)
		return [pscustomobject]@{ Ok = $ok; Problems = @($arguments[2]) -join '; ' }
	}
	function Resolve-Script([string]$Root, [string]$Folder, [string]$Name, [switch]$Flat) {
		$config = if ($Flat) { Join-Path $Root 'App' } else { Join-Path $Root 'Config' }
		return $resolveMethod.Invoke($null, [object[]]@([string](Join-Path $Root 'App'), [string]$config, [string]$Folder, [string]$Name))
	}
	$layoutRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLayoutTest_' + [guid]::NewGuid().ToString('N'))
	foreach ($folder in 'App\Scripts_to_run', 'App\HealthChecks', 'Config\Scripts_to_run', 'Config\Branding') { New-Item -ItemType Directory -Path (Join-Path $layoutRoot $folder) -Force | Out-Null }
	Set-Content -LiteralPath (Join-Path $layoutRoot 'App\HealthStatus.ps1') -Value 'Write-Output 1'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'App\SelfXService.exe') -Value 'binary of the service'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'App\Scripts_to_run\SelfX_Test.ps1') -Value 'Write-Output 2'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'App\HealthChecks\Check-Compliance.ps1') -Value 'exit 0'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Tool_Config.xml') -Value '<GUI_Config />'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Issues_List.xml') -Value '<Issues />'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Branding\company_logo.png') -Value 'logo'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\Own_Action.ps1') -Value 'Write-Output 3'
	Write-LayoutLists $layoutRoot
	$result = Test-Layout $layoutRoot
	Assert-True $result.Ok "Layout: App and Config that match their lists are accepted ($($result.Problems))"
	# Install folder above App and Config: a file or a non-empty folder of an older layout is refused, an empty folder is allowed.
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Tool_Config.xml') -Value '<GUI_Config />'
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: \.\./Tool_Config\.xml') "Layout: a file of the old layout next to App and Config is refused ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Tool_Config.xml')
	New-Item -ItemType Directory -Path (Join-Path $layoutRoot 'Scripts_to_run') -Force | Out-Null
	Assert-True (Test-Layout $layoutRoot).Ok 'Layout: an empty folder of the old layout (still in use) is allowed'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Scripts_to_run\SelfX_Device_Restart.ps1') -Value 'old'
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: \.\./Scripts_to_run/SelfX_Device_Restart\.ps1') "Layout: a file in a folder of the old layout is refused ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Scripts_to_run') -Recurse -Force
	# A file in the wrong folder: every folder is checked against its own list only.
	Copy-Item -LiteralPath (Join-Path $layoutRoot 'Config\Tool_Config.xml') -Destination (Join-Path $layoutRoot 'App\Tool_Config.xml')
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match '(^|; )not listed: Tool_Config\.xml') "Layout: a settings file in App is refused although Config lists it ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'App\Tool_Config.xml')
	Copy-Item -LiteralPath (Join-Path $layoutRoot 'App\Scripts_to_run\SelfX_Test.ps1') -Destination (Join-Path $layoutRoot 'Config\Scripts_to_run\SelfX_Test.ps1')
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: Config/Scripts_to_run/SelfX_Test\.ps1') "Layout: a project script in Config is refused although App lists it ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\SelfX_Test.ps1')
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\Planted.ps1') -Value 'calc.exe'
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'not listed: Config/Scripts_to_run/Planted\.ps1') "Layout: an unlisted own script in Config is refused ($($result.Problems))"
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\Planted.ps1')
	Add-Content -LiteralPath (Join-Path $layoutRoot 'Config\Issues_List.xml') -Value '<!-- changed -->'
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'changed: Issues_List\.xml') "Layout: a changed catalog in Config is refused ($($result.Problems))"
	Write-LayoutLists $layoutRoot
	# The list of the other folder in a folder: SelfX.Config.json in App is an unlisted file, a missing SelfX.Config.json in Config is refused.
	Move-Item -LiteralPath (Join-Path $layoutRoot 'Config\SelfX.Config.json') -Destination (Join-Path $layoutRoot 'App\SelfX.Config.json')
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'file list: SelfX\.Config\.json missing') "Layout: SelfX.Config.json in App instead of Config is refused ($($result.Problems))"
	Move-Item -LiteralPath (Join-Path $layoutRoot 'App\SelfX.Config.json') -Destination (Join-Path $layoutRoot 'Config\SelfX.Config.json')
	# A missing folder Config or a link instead of it is refused (fail closed).
	Rename-Item -LiteralPath (Join-Path $layoutRoot 'Config') -NewName 'Config.moved'
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'missing: Config') "Layout: a missing folder Config is refused ($($result.Problems))"
	New-Item -ItemType Junction -Path (Join-Path $layoutRoot 'Config') -Target (Join-Path $layoutRoot 'Config.moved') | Out-Null
	$result = Test-Layout $layoutRoot
	Assert-True ((-not $result.Ok) -and $result.Problems -match 'link: Config') "Layout: a junction instead of the folder Config is refused ($($result.Problems))"
	(Get-Item -LiteralPath (Join-Path $layoutRoot 'Config')).Delete()
	Rename-Item -LiteralPath (Join-Path $layoutRoot 'Config.moved') -NewName 'Config'
	Assert-True (Test-Layout $layoutRoot).Ok 'Layout: accepted again'

	# Scripts: the script of the project wins, an own script of the company only with its entry and current SHA256 in SelfX.Config.json.
	$appScript = Join-Path $layoutRoot 'App\Scripts_to_run\SelfX_Test.ps1'
	$ownScript = Join-Path $layoutRoot 'Config\Scripts_to_run\Own_Action.ps1'
	Assert-True ((Resolve-Script $layoutRoot 'Scripts_to_run' 'SelfX_Test.ps1') -eq $appScript) 'Scripts: a script of the project is started from App'
	Assert-True ((Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1') -eq $ownScript) 'Scripts: a listed own script is started from Config'
	Assert-True ((Resolve-Script $layoutRoot 'HealthChecks' 'Check-Compliance.ps1') -eq (Join-Path $layoutRoot 'App\HealthChecks\Check-Compliance.ps1')) 'Scripts: a health script of the project is found in App'
	Copy-Item -LiteralPath $appScript -Destination (Join-Path $layoutRoot 'Config\Scripts_to_run\SelfX_Test.ps1')
	Assert-True ((Resolve-Script $layoutRoot 'Scripts_to_run' 'SelfX_Test.ps1') -eq $appScript) 'Scripts: a script of the same name in Config cannot replace the script of the project'
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\SelfX_Test.ps1')
	Add-Content -LiteralPath $ownScript -Value 'Write-Output 4'
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1')) 'Scripts: a changed own script is not started (also with Service_FileCheck=Audit)'
	Write-LayoutLists $layoutRoot
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\Unlisted.ps1') -Value 'calc.exe'
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Unlisted.ps1')) 'Scripts: an own script without an entry in SelfX.Config.json is not started'
	Remove-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run\Unlisted.ps1')
	foreach ($bad in '..\SelfX_Test.ps1', '..\..\App\Scripts_to_run\SelfX_Test.ps1', 'Scripts_to_run\Own_Action.ps1', 'C:\Windows\x.ps1', 'Own_Action.ps1:x', 'Own_Action', '') {
		Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' $bad)) "Scripts: the name '$bad' is refused"
	}
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Branding' 'Own_Action.ps1')) 'Scripts: only the folders Scripts_to_run and HealthChecks are used'
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1' -Flat)) 'Scripts: in the flat layout no script is taken from another folder'
	Rename-Item -LiteralPath (Join-Path $layoutRoot 'Config\SelfX.Config.json') -NewName 'SelfX.Config.json.moved'
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1')) 'Scripts: without SelfX.Config.json no own script is started'
	Rename-Item -LiteralPath (Join-Path $layoutRoot 'Config\SelfX.Config.json.moved') -NewName 'SelfX.Config.json'
	Set-Content -LiteralPath (Join-Path $layoutRoot 'Config\SelfX.Config.json') -Value '{ broken'
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1')) 'Scripts: a broken SelfX.Config.json starts no own script'
	Write-LayoutLists $layoutRoot
	$elsewhere = Join-Path ([IO.Path]::GetTempPath()) ('SelfXLayoutElsewhere_' + [guid]::NewGuid().ToString('N'))
	Move-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run') -Destination $elsewhere
	New-Item -ItemType Junction -Path (Join-Path $layoutRoot 'Config\Scripts_to_run') -Target $elsewhere | Out-Null
	Assert-True ($null -eq (Resolve-Script $layoutRoot 'Scripts_to_run' 'Own_Action.ps1')) 'Scripts: an own script behind a junction is not started'
	(Get-Item -LiteralPath (Join-Path $layoutRoot 'Config\Scripts_to_run')).Delete()
	Remove-Item -LiteralPath $layoutRoot, $elsewhere -Recurse -Force -ErrorAction SilentlyContinue
}

# --- Trust mode: the anchor HKLM\SOFTWARE\SelfX\Trust, signatures through pinned handles, the signed catalogs, the cache ---
# The anchor is tested in a key of the current user. The signatures are made with self-signed test certificates
# (Cert:\CurrentUser\My, removed at the end). Windows accepts them only when they are trusted roots: with administrator rights in
# CI, or with SELFX_TEST_ALLOW_ROOT_IMPORT=1, they are added to the trusted roots for the time of the test (same rule as
# Test-InstallBinaries.ps1). Without that, the cases that need an accepted signature are skipped and the others expect the
# result UntrustedRoot where the signature itself fits.
$anchorMethod = [SelfX.SelfXService].GetMethod('ReadTrustAnchor', $flags)
$signedMethod = [SelfX.SelfXService].GetMethod('VerifySignedLayout', $flags)
$pinnedType = [SelfX.SelfXService].GetNestedType('PinnedFiles', [Reflection.BindingFlags]'NonPublic')
$cacheType = [SelfX.SelfXService].GetNestedType('SignatureCache', [Reflection.BindingFlags]'NonPublic')
$trustType = [SelfX.SelfXService].Assembly.GetType('SelfX.SelfXTrust')
Assert-True ($null -ne $anchorMethod) 'Trust: the service has ReadTrustAnchor'
Assert-True ($null -ne $signedMethod) 'Trust: the service has VerifySignedLayout'
Assert-True (($null -ne $pinnedType) -and ($null -ne $cacheType) -and ($null -ne $trustType)) 'Trust: the service has PinnedFiles, SignatureCache and SelfXTrust'
Assert-True ($serviceText.Contains('ReadTrustAnchor(RegistryHive.LocalMachine, TrustKeyPath, TrustAnchorWriterSids, out anchorProblem)')) 'Trust: the service reads the anchor from HKLM with the fixed key and the fixed identities'
Assert-True ($serviceText.Contains('const string TrustKeyPath = @"SOFTWARE\SelfX\Trust";')) 'Trust: the key is SOFTWARE\SelfX\Trust'
Assert-True ($serviceText.Contains('static readonly string[] TrustAnchorWriterSids = { "S-1-5-18", "S-1-5-32-544" };')) 'Trust: only SYSTEM and Administrators may own or change the anchor (by SID)'
Assert-True ($serviceText.Contains('if (!CheckInstalledFiles(scriptName, scriptPath, out pinned))')) 'Trust: every start goes through the check with the anchor'
Assert-True ($serviceText.Contains('if (pinned != null) pinned.Dispose();')) 'Trust: the pinned files are released after the script has ended'
Assert-True ($serviceText -match 'WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT\) \| WTD_CACHE_ONLY_URL_RETRIEVAL') 'Trust: revocation is checked from the cache only (no network request)'
Assert-True ($serviceText -match 'noRevocation \? WTD_REVOCATION_CHECK_NONE : WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT' -and $serviceText.Contains('return VerifyEmbeddedCore(path, pinned, false);') -and ([regex]::Matches($serviceText, 'VerifyEmbeddedCore\(path, pinned, true\)')).Count -eq 1) 'Trust: only the check of PowerShell 7 leaves out the revocation check'
Assert-True (($serviceText -split 'data\.dwUIChoice = WTD_UI_NONE;').Count -eq 2) 'Trust: WinVerifyTrust never shows a window'
Assert-True ($serviceText -notmatch '(?i)"BUILTIN\\|"NT AUTHORITY|Administratoren') 'Trust: the service names accounts by SID only'

if ($anchorMethod -and $signedMethod -and $pinnedType -and $cacheType -and $trustType) {
	# 1. The anchor.
	$anchorRoot = 'Software\SelfXServiceTest_' + [guid]::NewGuid().ToString('N')
	$anchorKey = "$anchorRoot\Trust"
	$anchorWriters = [string[]]@('S-1-5-18', 'S-1-5-32-544', $currentSid)
	$hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
	function Read-Anchor([string[]]$Writers = $anchorWriters) {
		$arguments = [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$anchorKey, $Writers, $null)
		$anchor = $anchorMethod.Invoke($null, $arguments)
		$mode = $null; $signers = @()
		if ($null -ne $anchor) {
			$mode = if ($anchor.GetType().GetField('Signature').GetValue($anchor)) { 'Signature' } else { 'Hash' }
			$signers = @($anchor.GetType().GetField('Signers').GetValue($anchor))
		}
		return [pscustomobject]@{ Mode = $mode; Signers = ($signers -join ','); Problem = [string]$arguments[3] }
	}
	function Set-AnchorRights([string[]]$ReadSids = @('S-1-5-32-545'), [hashtable]$Extra = @{}) {
		# Rights like Set-SelfXTrustAnchor of Install.ps1, plus full control for the current user (the test must remove the key again).
		$security = New-Object System.Security.AccessControl.RegistrySecurity
		$security.SetAccessRuleProtection($true, $false)
		foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $currentSid) {
			$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
		}
		foreach ($sid in $ReadSids) {
			$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
		}
		foreach ($sid in $Extra.Keys) {
			$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'ContainerInherit', 'None', 'Allow')))
		}
		$key = $hkcu.OpenSubKey($anchorKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
		try { $key.SetAccessControl($security) } finally { $key.Dispose() }
	}
	function Set-AnchorValues([scriptblock]$Action) {
		$key = $hkcu.CreateSubKey($anchorKey)
		try { foreach ($name in @($key.GetValueNames())) { $key.DeleteValue($name, $false) }; & $Action $key } finally { $key.Dispose() }
	}
	$thumbA = 'A1' * 20
	$thumbB = 'b2' * 20
	try {
		$read = Read-Anchor
		Assert-True (($null -eq $read.Mode) -and ($read.Problem -eq 'the key is missing')) "Anchor: a missing key is a problem, nothing starts ($($read.Problem))"
		Set-AnchorValues { param($key) $key.SetValue('Mode', 'Hash', 'String') }
		Set-AnchorRights
		$read = Read-Anchor
		Assert-True (($read.Mode -eq 'Hash') -and (-not $read.Problem)) "Anchor: Mode = Hash is read ($($read.Problem))"
		Set-AnchorValues { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', [string[]]@($thumbA, $thumbB), 'MultiString') }
		$read = Read-Anchor
		Assert-True (($read.Mode -eq 'Signature') -and ($read.Signers -eq "$thumbA,$($thumbB.ToUpperInvariant())")) "Anchor: Mode = Signature with two signers is read, thumbprints in upper case ($($read.Signers) $($read.Problem))"
		$invalid = [ordered]@{
			'Mode in another case'                     = { param($key) $key.SetValue('Mode', 'hash', 'String') }
			'Mode with another text'                   = { param($key) $key.SetValue('Mode', 'None', 'String') }
			'Mode as a number'                         = { param($key) $key.SetValue('Mode', 1, 'DWord') }
			'Mode as an expandable text'               = { param($key) $key.SetValue('Mode', 'Hash', 'ExpandString') }
			'no Mode'                                  = { param($key) $key.SetValue('Signers', [string[]]@($thumbA), 'MultiString') }
			'Signature without Signers'                = { param($key) $key.SetValue('Mode', 'Signature', 'String') }
			'Signature with Signers as one text'       = { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', $thumbA, 'String') }
			'Signature with an empty list'             = { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', [string[]]@(), 'MultiString') }
			'Signature with a short thumbprint'        = { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', [string[]]@($thumbA, 'A1B2'), 'MultiString') }
			'Signature with a thumbprint and a space'  = { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', [string[]]@("$thumbA "), 'MultiString') }
			'Signature with 11 signers'                = { param($key) $key.SetValue('Mode', 'Signature', 'String'); $key.SetValue('Signers', [string[]]@(0..10 | ForEach-Object { '{0:X2}' -f $_ * 20 }), 'MultiString') }
		}
		foreach ($case in $invalid.Keys) {
			Set-AnchorValues $invalid[$case]
			$read = Read-Anchor
			Assert-True (($null -eq $read.Mode) -and $read.Problem) "Anchor: $case is refused ($($read.Problem))"
		}
		Set-AnchorValues { param($key) $key.SetValue('Mode', 'Hash', 'String'); $key.SetValue('Signers', 'left over', 'String') }
		Assert-True ((Read-Anchor).Mode -eq 'Hash') 'Anchor: in the mode Hash a left-over value Signers does not matter'
		# Unsafe anchors: who owns the key and who may change it.
		$read = Read-Anchor -Writers ([string[]]@('S-1-5-18', 'S-1-5-32-544'))
		Assert-True (($null -eq $read.Mode) -and ($read.Problem -match 'owned by|can be changed by')) "Anchor: a key that a normal account owns or may change is refused ($($read.Problem))"
		foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'), @('S-1-5-32-545', 'Delete'), @('S-1-5-4', 'ChangePermissions'), @('S-1-5-32-545', 'TakeOwnership'), @('S-1-5-32-545', 'CreateLink'))) {
			Set-AnchorRights -Extra @{ $unsafe[0] = $unsafe[1] }
			$read = Read-Anchor
			Assert-True (($null -eq $read.Mode) -and ($read.Problem -eq "the key can be changed by $($unsafe[0])")) "Anchor: $($unsafe[0]) with $($unsafe[1]) makes the anchor unsafe, nothing starts ($($read.Problem))"
		}
		Set-AnchorRights -ReadSids @('S-1-5-32-545', 'S-1-5-11', 'S-1-1-0')
		Assert-True ((Read-Anchor).Mode -eq 'Hash') 'Anchor: read rights for users do not make the anchor unsafe'
	}
	finally {
		try { $hkcu.DeleteSubKeyTree($anchorRoot, $false) } catch { }
		$hkcu.Dispose()
	}

	# 2. Signatures and catalogs.
	$isAdminTest = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
	$canTrust = (($env:GITHUB_ACTIONS -eq 'true') -and $isAdminTest) -or ($env:SELFX_TEST_ALLOW_ROOT_IMPORT -eq '1')
	$rootLocation = $(if ($isAdminTest) { 'LocalMachine' } else { 'CurrentUser' })
	$accepted = $(if ($canTrust) { 'Ok' } else { 'UntrustedRoot' })
	if (-not $canTrust) {
		Write-Output 'Trust: the test certificates are not trusted roots here, so the cases that need an accepted signature are skipped (set SELFX_TEST_ALLOW_ROOT_IMPORT=1 to add two test certificates to the trusted roots until the end of the test: Cert:\LocalMachine\Root with administrator rights, otherwise Cert:\CurrentUser\Root with a question of Windows; CI runs them).'
	}
	$signedRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXSignedTest_' + [guid]::NewGuid().ToString('N'))
	$signedApp = Join-Path $signedRoot 'App'
	$signedConfig = Join-Path $signedRoot 'Config'
	$testCertificates = New-Object System.Collections.Generic.List[string]
	$testRoots = New-Object System.Collections.Generic.List[string]
	$utf8 = New-Object System.Text.UTF8Encoding($false)
	function New-TestSigner([string]$Name) {
		$created = New-SelfSignedCertificate -Subject "CN=SelfX Service Test $Name $([guid]::NewGuid().ToString('N'))" -CertStoreLocation 'Cert:\CurrentUser\My' -Type CodeSigningCert -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -KeyUsage DigitalSignature -NotAfter (Get-Date).AddDays(2)
		$testCertificates.Add($created.Thumbprint)
		if ($canTrust) {
			$store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', $rootLocation)
			$store.Open([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
			try { $store.Add([System.Security.Cryptography.X509Certificates.X509Certificate2]::new($created.RawData)) } finally { $store.Close() }
			$testRoots.Add($created.Thumbprint)
		}
		return (Get-Item -LiteralPath "Cert:\CurrentUser\My\$($created.Thumbprint)")
	}
	function Set-TestSignature([string[]]$Path, $Certificate) {
		foreach ($file in $Path) { $null = Set-AuthenticodeSignature -LiteralPath $file -Certificate $Certificate -HashAlgorithm SHA256 -IncludeChain NotRoot }
	}
	function Write-SignedLists($Certificate, $CatalogCertificate = $Certificate) {
		# The two lists (as Write-LayoutLists) and, next to each, its signed catalog. On a device SelfX.Code.cat is the catalog of the
		# package; here it is a catalog of the folder App. The service looks the list up by its hash, so the names do not matter.
		foreach ($part in @(@{ Folder = $signedApp; List = 'SelfX.Code.json'; Catalog = 'SelfX.Code.cat' }, @{ Folder = $signedConfig; List = 'SelfX.Config.json'; Catalog = 'SelfX.Config.cat' })) {
			$catalog = Join-Path $part.Folder $part.Catalog
			if (Test-Path -LiteralPath $catalog) { Remove-Item -LiteralPath $catalog -Force }
			$files = [ordered]@{}
			foreach ($file in @(Get-ChildItem -LiteralPath $part.Folder -Recurse -File | Where-Object { $_.Name -ne $part.List } | Sort-Object FullName)) {
				$files[$file.FullName.Substring($part.Folder.Length + 1).Replace('\', '/')] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
			}
			[IO.File]::WriteAllText((Join-Path $part.Folder $part.List), ([ordered]@{ ManifestVersion = 1; Files = $files } | ConvertTo-Json -Depth 4), $utf8)
			$temporary = Join-Path $signedRoot $part.Catalog
			$null = New-FileCatalog -Path $part.Folder -CatalogFilePath $temporary -CatalogVersion 2
			if ($CatalogCertificate) { Set-TestSignature $temporary $CatalogCertificate }
			Move-Item -LiteralPath $temporary -Destination $catalog -Force
		}
	}
	function New-SignedLayout($Certificate) {
		if (Test-Path -LiteralPath $signedRoot) { Remove-Item -LiteralPath $signedRoot -Recurse -Force }
		foreach ($folder in 'App\Scripts_to_run', 'App\WinRT', 'App\Languages', 'Config\Scripts_to_run', 'Config\Branding') { New-Item -ItemType Directory -Path (Join-Path $signedRoot $folder) -Force | Out-Null }
		$scripts = @('App\HealthStatus.ps1', 'App\SelfXPaths.ps1', 'App\Scripts_to_run\SelfX_Test.ps1', 'Config\Scripts_to_run\Own_Action.ps1') | ForEach-Object { Join-Path $signedRoot $_ }
		foreach ($file in $scripts) { [IO.File]::WriteAllText($file, "Write-Output '$(Split-Path -Leaf $file)'`r`n", $utf8) }
		# A real library: the service built for this test.
		$library = Join-Path $signedApp 'WinRT\SelfXTest.dll'
		Copy-Item -LiteralPath (Join-Path $script:serviceBuildFolder 'SelfXService.dll') -Destination $library
		[IO.File]::WriteAllText((Join-Path $signedApp 'SelfXService.exe'), 'binary of the service', $utf8)
		[IO.File]::WriteAllText((Join-Path $signedApp 'Languages\de.xml'), '<Language />', $utf8)
		[IO.File]::WriteAllText((Join-Path $signedConfig 'Tool_Config.xml'), '<GUI_Config><Service_FileCheck>Enforce</Service_FileCheck></GUI_Config>', $utf8)
		[IO.File]::WriteAllText((Join-Path $signedConfig 'Issues_List.xml'), '<Issues><Action><Script>SelfX_Test.ps1</Script><Context>System</Context></Action></Issues>', $utf8)
		[IO.File]::WriteAllText((Join-Path $signedConfig 'Health_Config.xml'), '<HealthConfig><Background Enabled="true" /></HealthConfig>', $utf8)
		[IO.File]::WriteAllText((Join-Path $signedConfig 'Branding\company_logo.png'), 'logo', $utf8)
		Set-TestSignature ($scripts + $library) $Certificate
		Write-SignedLists $Certificate
	}
	function New-Pins { return [Activator]::CreateInstance($pinnedType, $true) }
	function Test-SignedLayout([string[]]$Signers, $Cache = $null, $Pins = $null) {
		$own = ($null -eq $Pins)
		if ($own) { $Pins = New-Pins }
		try {
			if ($null -ne $Cache) { $Cache = $Cache.PSObject.BaseObject }
			$Pins = $Pins.PSObject.BaseObject
			$arguments = [object[]]@([string]$signedApp, [string]$signedConfig, $Signers, $Cache, $Pins, $null, $null)
			$ok = [bool]$signedMethod.Invoke($null, $arguments)
			return [pscustomobject]@{ Ok = $ok; Files = (@($arguments[5]) -join '; '); Signatures = (@($arguments[6]) -join '; '); Pinned = [int]$pinnedType.GetProperty('Count').GetValue($Pins) }
		}
		finally { if ($own) { ([IDisposable]$Pins).Dispose() } }
	}
	function Test-Embedded([string]$Path) {
		$stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		try {
			$verdict = $trustType.GetMethod('VerifyEmbedded', $flags).Invoke($null, [object[]]@([string]$Path, $stream))
			return [pscustomobject]@{ Reason = [string]$verdict.GetType().GetField('Reason').GetValue($verdict); Thumbprint = [string]$verdict.GetType().GetField('Thumbprint').GetValue($verdict) }
		}
		finally { $stream.Dispose() }
	}
	function Test-Member([string]$Catalog, [string]$Path) {
		$stream = [IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		try {
			$verdict = $trustType.GetMethod('VerifyCatalogMember', $flags).Invoke($null, [object[]]@([string]$Catalog, [string]$Path, $stream))
			return [pscustomobject]@{ Reason = [string]$verdict.GetType().GetField('Reason').GetValue($verdict); Thumbprint = [string]$verdict.GetType().GetField('Thumbprint').GetValue($verdict) }
		}
		finally { $stream.Dispose() }
	}
	try {
		$certA = New-TestSigner 'A'
		$certB = New-TestSigner 'B'
		$signersA = [string[]]@($certA.Thumbprint)
		$signersB = [string[]]@($certB.Thumbprint)
		New-SignedLayout $certA
		$script = Join-Path $signedApp 'Scripts_to_run\SelfX_Test.ps1'
		$ownScript = Join-Path $signedConfig 'Scripts_to_run\Own_Action.ps1'
		$library = Join-Path $signedApp 'WinRT\SelfXTest.dll'
		$catalogXml = Join-Path $signedConfig 'Issues_List.xml'
		$configCatalog = Join-Path $signedConfig 'SelfX.Config.cat'
		$codeCatalog = Join-Path $signedApp 'SelfX.Code.cat'
		$listedCount = @(Get-ChildItem -LiteralPath $signedRoot -Recurse -File).Count

		# 2a. The calls of Windows, file by file (these cases need no trusted root).
		$result = Test-Embedded $script
		Assert-True (($result.Reason -eq $accepted) -and ($result.Thumbprint -eq $certA.Thumbprint)) "Signature: a signed script gives $accepted and the thumbprint of its signer ($($result.Reason))"
		$result = Test-Embedded $library
		Assert-True (($result.Reason -eq $accepted) -and ($result.Thumbprint -eq $certA.Thumbprint)) "Signature: a signed library gives $accepted and the thumbprint of its signer ($($result.Reason))"
		$probe = Join-Path $signedRoot 'Probe.ps1'
		[IO.File]::WriteAllText($probe, "Write-Output 'changed'`r`n" + [IO.File]::ReadAllText($script), $utf8)
		Assert-True ((Test-Embedded $probe).Reason -eq 'BadDigest') 'Signature: a script changed before the signature block gives BadDigest'
		[IO.File]::WriteAllText($probe, [IO.File]::ReadAllText($script) + "# added`r`n", $utf8)
		Assert-True ((Test-Embedded $probe).Reason -eq 'NoSignature') 'Signature: a script with text after the signature block gives NoSignature'
		[IO.File]::WriteAllText($probe, "Write-Output 'unsigned'`r`n", $utf8)
		Assert-True ((Test-Embedded $probe).Reason -eq 'NoSignature') 'Signature: an unsigned script gives NoSignature'
		$result = Test-Member $configCatalog $catalogXml
		Assert-True (($result.Reason -eq $accepted) -and ($result.Thumbprint -eq $certA.Thumbprint)) "Catalog: the catalog XML is a member of SelfX.Config.cat, signer of the catalog read ($($result.Reason))"
		Assert-True ((Test-Member $configCatalog (Join-Path $signedConfig 'SelfX.Config.json')).Reason -eq $accepted) 'Catalog: SelfX.Config.json is a member of SelfX.Config.cat'
		Assert-True ((Test-Member $codeCatalog (Join-Path $signedApp 'SelfX.Code.json')).Reason -eq $accepted) 'Catalog: SelfX.Code.json is a member of SelfX.Code.cat'
		Assert-True ((Test-Member $codeCatalog $catalogXml).Reason -eq 'NoSignature') 'Catalog: a file of Config is not a member of SelfX.Code.cat'
		[IO.File]::WriteAllText($probe, [IO.File]::ReadAllText($catalogXml) + '<!-- changed -->', $utf8)
		Assert-True ((Test-Member $configCatalog $probe).Reason -eq 'NoSignature') 'Catalog: a changed XML is not a member'
		Assert-True ((Test-Member (Join-Path $signedRoot 'Missing.cat') $catalogXml).Reason -notin 'Ok', 'UntrustedRoot') 'Catalog: a missing catalog never gives a positive result'
		Remove-Item -LiteralPath $probe -Force

		# 2b. Pinned files: what was checked cannot be changed or replaced until it is released.
		$pins = New-Pins
		try {
			$entry = $pinnedType.GetMethod('Open').Invoke($pins, [object[]]@([string]$script))
			Assert-True ($entry.GetType().GetField('Hash').GetValue($entry) -eq (Get-FileHash -LiteralPath $script -Algorithm SHA256).Hash) 'Pinned: the SHA256 is the one of the file behind the handle'
			Assert-True ([IO.File]::ReadAllText($script).Length -gt 0) 'Pinned: other processes can still read the file (PowerShell reads the script)'
			foreach ($attempt in @(
					@{ Name = 'written'; Action = { [IO.File]::AppendAllText($script, '# x') } },
					@{ Name = 'replaced'; Action = { [IO.File]::WriteAllText($script, 'Write-Output 0') } },
					@{ Name = 'deleted'; Action = { [IO.File]::Delete($script) } },
					@{ Name = 'renamed'; Action = { [IO.File]::Move($script, "$script.moved") } },
					@{ Name = 'replaced by another file'; Action = { [IO.File]::Copy($ownScript, $script, $true) } })) {
				$refused = $false
				try { & $attempt.Action } catch { $refused = $true }
				Assert-True $refused "Pinned: the file cannot be $($attempt.Name) while it is pinned"
			}
			$refused = $false
			try { [IO.Directory]::Move((Join-Path $signedApp 'Scripts_to_run'), (Join-Path $signedApp 'Scripts_moved')) } catch { $refused = $true }
			Assert-True $refused 'Pinned: the folder of a pinned file cannot be renamed'
		}
		finally { ([IDisposable]$pins).Dispose() }
		[IO.File]::AppendAllText($script, '')
		Assert-True (Test-Path -LiteralPath $script -PathType Leaf) 'Pinned: after the release the file can be opened for writing again'

		# 2c. Without an accepted signature nothing passes: the lists are refused first.
		if (-not $canTrust) {
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'SelfX\.Code\.json against SelfX\.Code\.cat \(UntrustedRoot\)') -and ($result.Signatures -match 'SelfX\.Config\.json against SelfX\.Config\.cat \(UntrustedRoot\)')) "Signature mode: a signer that Windows does not trust is refused, also when he is in the list ($($result.Signatures))"
		}
		# Cases that do not depend on the trust of the root.
		Remove-Item -LiteralPath $configCatalog -Force
		$result = Test-SignedLayout $signersA
		Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'signature: SelfX\.Config\.cat \(missing\)')) "Signature mode: a missing SelfX.Config.cat is refused ($($result.Signatures))"
		New-SignedLayout $certA
		Remove-Item -LiteralPath $codeCatalog -Force
		$result = Test-SignedLayout $signersA
		Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'signature: SelfX\.Code\.cat \(missing\)')) "Signature mode: a missing SelfX.Code.cat is refused ($($result.Signatures))"
		New-SignedLayout $certA
		Add-Content -LiteralPath (Join-Path $signedConfig 'SelfX.Config.json') -Value ' '
		$result = Test-SignedLayout $signersA
		Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'SelfX\.Config\.json against SelfX\.Config\.cat \(NotInCatalogOrCatalogUnsigned\)')) "Signature mode: a changed SelfX.Config.json is refused ($($result.Signatures))"
		New-SignedLayout $certA
		Write-SignedLists $certA $null
		$result = Test-SignedLayout $signersA
		Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'against SelfX\.Code\.cat \(NotInCatalogOrCatalogUnsigned\)')) "Signature mode: unsigned catalogs are refused ($($result.Signatures))"
		$result = Test-SignedLayout ([string[]]@())
		Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: no allowed signer')) 'Signature mode: an empty list of signers never means "everything is allowed"'
		# Mode Hash: a catalog in the install folder is a file that is not listed.
		New-SignedLayout $certA
		$arguments = [object[]]@([string]$signedApp, [string]$signedConfig, $null)
		$ok = [bool]$layoutMethod.Invoke($null, $arguments)
		Assert-True ((-not $ok) -and ((@($arguments[2]) -join '; ') -match 'not listed: SelfX\.Code\.cat') -and ((@($arguments[2]) -join '; ') -match 'not listed: Config/SelfX\.Config\.cat')) 'Mode Hash: the file check refuses a catalog like every unlisted file'

		if ($canTrust) {
			# 2d. The whole check with accepted signatures.
			New-SignedLayout $certA
			$result = Test-SignedLayout $signersA
			Assert-True ($result.Ok -and (-not $result.Files) -and (-not $result.Signatures)) "Signature mode: a completely signed installation is accepted ($($result.Files) $($result.Signatures))"
			Assert-True ($result.Pinned -eq $listedCount) "Signature mode: every list, catalog and listed file is pinned ($($result.Pinned) of $listedCount)"
			$pins = New-Pins
			try {
				$null = Test-SignedLayout $signersA $null $pins
				$checked = $pinnedType.GetMethod('IsSignatureChecked')
				Assert-True ([bool]$checked.Invoke($pins, [object[]]@([string]$script))) 'Signature mode: the script of the project counts as checked'
				Assert-True ([bool]$checked.Invoke($pins, [object[]]@([string]$ownScript))) 'Signature mode: the own script of the company counts as checked'
				Assert-True ([bool]$checked.Invoke($pins, [object[]]@([string]$library))) 'Signature mode: the library counts as checked'
				Assert-True (-not [bool]$checked.Invoke($pins, [object[]]@([string](Join-Path $signedApp 'SelfXService.exe')))) 'Signature mode: a file without a signature check does not count as checked (it could not be started)'
				Assert-True (-not [bool]$checked.Invoke($pins, [object[]]@([string](Join-Path $signedApp 'Scripts_to_run\Other.ps1')))) 'Signature mode: a script that is not in the lists does not count as checked'
				$refused = $false
				try { [IO.File]::AppendAllText($catalogXml, '<!-- x -->') } catch { $refused = $true }
				Assert-True $refused 'Signature mode: the catalog XML cannot be changed while the check holds it'
			}
			finally { ([IDisposable]$pins).Dispose() }
			Assert-True (Test-SignedLayout ([string[]]@($certB.Thumbprint, $certA.Thumbprint.ToLowerInvariant()))).Ok 'Signature mode: the signer is one of several allowed signers (any case)'
			# Wrong signer: validly signed, but not by a signer of the anchor.
			$result = Test-SignedLayout $signersB
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'SelfX\.Code\.json against SelfX\.Code\.cat \(SignerNotAllowed\)')) "Signature mode: a valid signature of a signer that is not in the anchor is refused ($($result.Signatures))"
			# Catalogs of another signer than the files.
			Write-SignedLists $certA $certB
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'against SelfX\.Config\.cat \(SignerNotAllowed\)')) "Signature mode: catalogs signed by another signer are refused ($($result.Signatures))"
			$result = Test-SignedLayout ([string[]]@($certA.Thumbprint, $certB.Thumbprint))
			Assert-True $result.Ok 'Signature mode: files of one allowed signer and catalogs of another allowed signer are accepted'
			# One script of another signer, lists and catalogs correct.
			New-SignedLayout $certA
			Set-TestSignature $script $certB
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: Scripts_to_run/SelfX_Test.ps1 (SignerNotAllowed)')) "Signature mode: one script of a signer that is not allowed is refused ($($result.Signatures))"
			# Changed XML: the list no longer fits (file problem) and the XML is not in the catalog (signature problem).
			New-SignedLayout $certA
			[IO.File]::WriteAllText($catalogXml, '<Issues><Action><Script>Planted.ps1</Script><Context>System</Context></Action></Issues>', $utf8)
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Files -match 'changed: Issues_List\.xml') -and ($result.Signatures -match 'Issues_List\.xml against SelfX\.Config\.cat \(NotInCatalogOrCatalogUnsigned\)')) "Signature mode: a changed catalog XML is refused as a signature problem (not open to Audit) ($($result.Files) | $($result.Signatures))"
			# Changed XML with the list rewritten to fit: the list is no longer the signed one.
			$list = Join-Path $signedConfig 'SelfX.Config.json'
			$json = Get-Content -LiteralPath $list -Raw | ConvertFrom-Json
			$json.Files.'Issues_List.xml' = (Get-FileHash -LiteralPath $catalogXml -Algorithm SHA256).Hash
			[IO.File]::WriteAllText($list, ($json | ConvertTo-Json -Depth 4), $utf8)
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'SelfX\.Config\.json against SelfX\.Config\.cat \(NotInCatalogOrCatalogUnsigned\)')) "Signature mode: a changed XML with a rewritten list is refused ($($result.Signatures))"
			# Changed Health_Config.xml.
			New-SignedLayout $certA
			Add-Content -LiteralPath (Join-Path $signedConfig 'Health_Config.xml') -Value '<!-- changed -->'
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'Health_Config\.xml against SelfX\.Config\.cat')) "Signature mode: a changed Health_Config.xml is refused ($($result.Signatures))"
			# Unsigned script, unsigned own script, unsigned library, changed script: lists and catalogs fit, the embedded signature decides.
			New-SignedLayout $certA
			[IO.File]::WriteAllText($script, "Write-Output 'unsigned'`r`n", $utf8)
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and (-not $result.Files) -and ($result.Signatures -eq 'signature: Scripts_to_run/SelfX_Test.ps1 (NoSignature)')) "Signature mode: an unsigned script is refused although the lists and catalogs fit ($($result.Signatures))"
			New-SignedLayout $certA
			[IO.File]::WriteAllText($ownScript, "Write-Output 'unsigned'`r`n", $utf8)
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: Config/Scripts_to_run/Own_Action.ps1 (NoSignature)')) "Signature mode: an unsigned own script of the company is refused ($($result.Signatures))"
			New-SignedLayout $certA
			Copy-Item -LiteralPath (Join-Path $script:serviceBuildFolder 'SelfXService.dll') -Destination $library -Force
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: WinRT/SelfXTest.dll (NoSignature)')) "Signature mode: an unsigned library is refused ($($result.Signatures))"
			New-SignedLayout $certA
			[IO.File]::WriteAllText($script, "Write-Output 'changed'`r`n" + [IO.File]::ReadAllText($script), $utf8)
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: Scripts_to_run/SelfX_Test.ps1 (BadDigest)')) "Signature mode: a script changed after signing is refused ($($result.Signatures))"
			# A file that is not listed is a problem of the file check only (Service_FileCheck decides, as in the mode Hash).
			New-SignedLayout $certA
			[IO.File]::WriteAllText((Join-Path $signedApp 'Extra.txt'), 'x', $utf8)
			$result = Test-SignedLayout $signersA
			Assert-True ((-not $result.Ok) -and ($result.Files -eq 'not listed: Extra.txt') -and (-not $result.Signatures)) "Signature mode: an unlisted file is a problem of the file check, not of the signatures ($($result.Files) | $($result.Signatures))"

			# 2e. The cache: a second check of unchanged files asks Windows nothing; any change of a file is checked again.
			New-SignedLayout $certA
			$cache = [Activator]::CreateInstance($cacheType, $true)
			function Get-CacheCount([string]$Name) { return [int]$cacheType.GetField($Name).GetValue($cache) }
			$watch = [Diagnostics.Stopwatch]::StartNew()
			$result = Test-SignedLayout $signersA $cache
			$cold = $watch.Elapsed.TotalMilliseconds
			$asked = Get-CacheCount 'Misses'
			Assert-True ($result.Ok -and ($asked -eq 10) -and ((Get-CacheCount 'Hits') -eq 0)) "Cache: the first check asks Windows for every signature (2 lists, 5 signed files, 3 settings files; counted $asked)"
			$watch.Restart()
			$result = Test-SignedLayout $signersA $cache
			$warm = $watch.Elapsed.TotalMilliseconds
			Assert-True ($result.Ok -and ((Get-CacheCount 'Misses') -eq $asked) -and ((Get-CacheCount 'Hits') -eq $asked)) "Cache: the second check of unchanged files uses the stored results only (hits $(Get-CacheCount 'Hits'), checks $(Get-CacheCount 'Misses'); $($result.Files) $($result.Signatures))"
			Write-Output ("Trust: signature check of the small test installation: first run {0:N1} ms, second run (cache) {1:N1} ms." -f $cold, $warm)
			$result = Test-SignedLayout $signersB $cache
			Assert-True ((-not $result.Ok) -and ($result.Signatures -match 'SignerNotAllowed')) 'Cache: a stored result does not replace the list of signers of the anchor'
			$before = Get-CacheCount 'Misses'
			(Get-Item -LiteralPath $script).LastWriteTimeUtc = (Get-Date).ToUniversalTime().AddMinutes(-5)
			$result = Test-SignedLayout $signersA $cache
			Assert-True ($result.Ok -and ((Get-CacheCount 'Misses') -eq ($before + 1))) 'Cache: a file with another write time is checked again'
			[IO.File]::WriteAllText($script, "Write-Output 'unsigned'`r`n", $utf8)
			Write-SignedLists $certA
			$result = Test-SignedLayout $signersA $cache
			Assert-True ((-not $result.Ok) -and ($result.Signatures -eq 'signature: Scripts_to_run/SelfX_Test.ps1 (NoSignature)')) "Cache: a replaced script is checked again and refused ($($result.Signatures))"
			$result = Test-SignedLayout $signersA $cache
			Assert-True (-not $result.Ok) 'Cache: a negative result is never stored'

			# 2f. Measurement with the scripts, language files and settings of the project (the two programs are not built here; their
			#     SHA256 is calculated once per start in both modes).
			if (Test-Path -LiteralPath $signedRoot) { Remove-Item -LiteralPath $signedRoot -Recurse -Force }
			New-Item -ItemType Directory -Path $signedApp, $signedConfig -Force | Out-Null
			Copy-Item -Path (Join-Path $PSScriptRoot 'Sources\*') -Destination $signedApp -Recurse
			foreach ($name in 'Tool_Config.xml', 'Issues_List.xml', 'Health_Config.xml', 'Ticket_Config.xml', 'Network_Test_Config.xml', 'Branding') { Move-Item -LiteralPath (Join-Path $signedApp $name) -Destination $signedConfig }
			$projectScripts = @(Get-ChildItem -LiteralPath $signedApp -Recurse -File -Filter '*.ps1' | ForEach-Object { $_.FullName })
			Set-TestSignature $projectScripts $certA
			Write-SignedLists $certA
			$projectFiles = @(Get-ChildItem -LiteralPath $signedRoot -Recurse -File).Count
			$cache = [Activator]::CreateInstance($cacheType, $true)
			$watch = [Diagnostics.Stopwatch]::StartNew()
			$result = Test-SignedLayout $signersA $cache
			$cold = $watch.Elapsed.TotalMilliseconds
			Assert-True $result.Ok "Measurement: the signed scripts of the project are accepted ($($result.Files) $($result.Signatures))"
			$warmRuns = 5
			$watch.Restart()
			for ($i = 0; $i -lt $warmRuns; $i++) { $result = Test-SignedLayout $signersA $cache }
			$warm = $watch.Elapsed.TotalMilliseconds / $warmRuns
			Assert-True ($result.Ok -and ((Get-CacheCount 'Misses') -eq ($projectScripts.Count + 2 + 5))) "Measurement: only the first run asks Windows ($(Get-CacheCount 'Misses') checks for $($projectScripts.Count) scripts, 2 lists and 5 settings files)"
			Remove-Item -LiteralPath (Join-Path $signedApp 'SelfX.Code.cat'), (Join-Path $signedConfig 'SelfX.Config.cat') -Force
			$arguments = [object[]]@([string]$signedApp, [string]$signedConfig, $null)
			$watch.Restart()
			for ($i = 0; $i -lt $warmRuns; $i++) { $hashOk = [bool]$layoutMethod.Invoke($null, $arguments) }
			$hashMode = $watch.Elapsed.TotalMilliseconds / $warmRuns
			Assert-True $hashOk 'Measurement: the same files pass the file check of the mode Hash'
			Write-Output ("Trust: measurement with {0} files of the project ({1} signed scripts): mode Hash {2:N0} ms per start; mode Signature {3:N0} ms for the first start and {4:N0} ms for each later start within 60 minutes (cache)." -f $projectFiles, $projectScripts.Count, $hashMode, $cold, $warm)
		}
	}
	finally {
		foreach ($thumbprint in $testRoots) { Remove-Item -LiteralPath "Cert:\$rootLocation\Root\$thumbprint" -Force -ErrorAction SilentlyContinue }
		foreach ($thumbprint in $testCertificates) { Remove-Item -LiteralPath "Cert:\CurrentUser\My\$thumbprint" -Force -ErrorAction SilentlyContinue }
		Remove-Item -LiteralPath $signedRoot -Recurse -Force -ErrorAction SilentlyContinue
	}
}

$pipeName = 'SelfX.Test.' + [guid]::NewGuid().ToString('N')
$dataRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfXPipeTest_' + [guid]::NewGuid().ToString('N'))
$logDirectory = Join-Path $dataRoot 'Logs'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null

function New-TestClient {
	# Asynchronous client handle, so that the test can wait with a timeout.
	$client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $pipeName, [System.IO.Pipes.PipeDirection]::InOut,
		[System.IO.Pipes.PipeOptions]::Asynchronous, [System.Security.Principal.TokenImpersonationLevel]::Identification)
	$client.Connect(3000)
	return $client
}

function Send-TestBytes($Client, [string]$Text) {
	$data = (New-Object System.Text.UTF8Encoding($false)).GetBytes($Text)
	$Client.Write($data, 0, $data.Length)
	$Client.Flush()
}

function Read-TestAnswer($Client, [int]$TimeoutMs) {
	# Returns the answer line, '' when the service closed the connection without an answer, $null on a timeout.
	$buffer = New-Object byte[] 1024
	$text = New-Object System.Text.StringBuilder
	$watch = [Diagnostics.Stopwatch]::StartNew()
	while ($true) {
		$remaining = $TimeoutMs - [int]$watch.ElapsedMilliseconds
		if ($remaining -le 0) { return $null }
		try {
			$pending = $Client.BeginRead($buffer, 0, $buffer.Length, $null, $null)
			if (-not $pending.AsyncWaitHandle.WaitOne($remaining)) { return $null }
			$count = $Client.EndRead($pending)
		}
		catch { return $text.ToString().Trim() }
		if ($count -le 0) { return $text.ToString().Trim() }
		[void]$text.Append([Text.Encoding]::UTF8.GetString($buffer, 0, $count))
		if ($text.ToString().Contains("`n")) { return $text.ToString().Trim() }
	}
}

function Invoke-TestRequest([string]$Request, [int]$TimeoutMs = 5000) {
	$client = $null
	try {
		$client = New-TestClient
		Send-TestBytes $client ($Request + "`n")
		return Read-TestAnswer $client $TimeoutMs
	}
	catch { return '' }
	finally { if ($client) { $client.Dispose() } }
}

# --- N5: the OtherSessions check needs no SeTcbPrivilege (no WTSQueryUserToken); it fails closed on bad input ---
$sourceText = Get-SelfXServiceSourceText
Assert-True ($sourceText -notmatch 'static\s+extern\s+bool\s+WTSQueryUserToken') 'N5: the service does not import WTSQueryUserToken (no SeTcbPrivilege needed)'
$countMethod = [SelfX.SelfXService].GetMethod('CountOtherUserSessions', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $countMethod) 'N5: the service has the session check'
if ($countMethod) {
	Assert-True ($countMethod.Invoke($null, @($null, [long]1)) -eq -1) 'N5: no caller SID fails closed'
	Assert-True ($countMethod.Invoke($null, @('S-1-5-21-1-2-3-1001', [long]-1)) -eq -1) 'N5: unknown caller session fails closed'
	Assert-True ($countMethod.Invoke($null, @('S-1-5-21-1-2-3-1001', [long]99999)) -eq -1) 'N5: a session without a user fails closed'
	$own = [long][Diagnostics.Process]::GetCurrentProcess().SessionId
	$result = $countMethod.Invoke($null, @('S-1-5-21-1-2-3-1001', $own))
	Assert-True ($result -ge -1) "N5: the check for the own session returns a number (got $result)"
}
# OtherSessions counts signed-in sessions of other users, active (0) or disconnected (4, fast user switching): the counting rule
# without Windows calls. Each case: states, accounts (null = no readable user), expected result.
$countRule = [SelfX.SelfXService].GetMethod('CountOtherAccounts', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $countRule) 'OtherSessions: the service has the counting rule'
if ($countRule) {
	$caller = 'CONTOSO\alice'
	foreach ($case in @(
		@(@(), @(), 0, 'no other session'),
		@(@(0), @('CONTOSO\bob'), 1, 'another user, active session'),
		@(@(4), @('CONTOSO\bob'), 1, 'another user, disconnected session (fast user switching)'),
		@(@(4, 0), @('CONTOSO\bob', 'CONTOSO\carol'), 2, 'two other users'),
		@(@(4), @('contoso\ALICE'), 0, 'a second, disconnected session of the caller'),
		@(@(0), @('CONTOSO\alice'), 0, 'a second, active session of the caller'),
		@(@(4), @($null), 0, 'a disconnected session without a user'),
		@(@(0), @($null), -1, 'an active session without a readable user fails closed'),
		@(@(6), @('CONTOSO\bob'), 0, 'a listener session is not counted'),
		@(@(5, 1), @('CONTOSO\bob', 'CONTOSO\bob'), 0, 'idle and connected sessions are not counted'))) {
		$states = [int[]]@($case[0])
		$accounts = [string[]]@($case[1])
		$result = $countRule.Invoke($null, [object[]]@($states, $accounts, $caller))
		Assert-True ($result -eq $case[2]) "OtherSessions: $($case[3]) = $($case[2]) (got $result)"
	}
	Assert-True ($countRule.Invoke($null, [object[]]@([int[]]@(0), [string[]]@(), $caller)) -eq -1) 'OtherSessions: lists of different length fail closed'
	Assert-True ($countRule.Invoke($null, [object[]]@([int[]]@(), [string[]]@(), '')) -eq -1) 'OtherSessions: no caller account fails closed'
}
Assert-True ($sourceText -match 'session\.State != WtsActive && session\.State != WtsDisconnected') 'OtherSessions: the enumeration keeps active and disconnected sessions'

# --- Mode (from Windows): TerminalServer refuses actions that are not classified Show, for every caller ---------------------------
# A test instance gets its code, configuration and catalogue folders set to a test folder; ProcessRequest is called directly. The mode
# of a test instance is set through the field terminalServerForTest (the CI runs on Windows Server, a developer PC on Windows 11). Every
# case ends before a script could start: a refusal, "Script not found" (the script file does not exist: the request passed the
# TerminalServer check) or "OtherSessions" (unknown caller session, fail closed).
$sourceText = Get-SelfXServiceSourceText
$instanceFlags = [Reflection.BindingFlags]'NonPublic,Instance'
$staticFlags = [Reflection.BindingFlags]'NonPublic,Static'
$productMethod = [SelfX.SelfXService].GetMethod('IsSessionHostProduct', $staticFlags)
$hostMethod = [SelfX.SelfXService].GetMethod('IsSessionHost', $staticFlags)
$terminalMethod = [SelfX.SelfXService].GetMethod('IsTerminalServer', $instanceFlags)
$terminalField = [SelfX.SelfXService].GetField('terminalServerForTest', $instanceFlags)
Assert-True ($null -ne $productMethod -and $null -ne $hostMethod -and $null -ne $terminalMethod -and $null -ne $terminalField) 'Mode: the service has the product type check, the mode and the test field'
Assert-True ($null -eq [SelfX.SelfXService].GetMethod('IsTerminalServerMode', $staticFlags)) 'Mode: there is no check of a setting Environment_Mode any more'
# wProductType 1 = workstation, 2 = domain controller, 3 = server (Windows Enterprise multi-session reports 3); suite 0x10 = terminal
# services, 0x100 = single user (not set in application server mode).
foreach ($case in @(@(1, 0x0110, $false), @(1, 0x0010, $true), @(3, 0x0110, $true), @(3, 0x0010, $true), @(2, 0x0000, $true), @(1, 0x0000, $false))) {
	$result = $productMethod.Invoke($null, [object[]]@([byte]$case[0], [uint16]$case[1]))
	Assert-True ($result -eq $case[2]) "Session host: product type $($case[0]), suite 0x$('{0:X4}' -f $case[1]) = $($case[2])"
}
$hostNow = $hostMethod.Invoke($null, @())
Assert-True ($hostNow -is [bool]) "Session host: the version data of this Windows can be read (got '$hostNow')"
$modeService = New-Object SelfX.SelfXService(('SelfX.ModeTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
Assert-True ($null -eq $terminalField.GetValue($modeService)) 'Mode: a new service instance has no test value (the mode comes from Windows)'
Assert-True (($terminalMethod.Invoke($modeService, @())) -eq $hostNow) "Mode: without a test value the mode is the session host check of this Windows ($hostNow)"
Assert-True ($sourceText -match 'return !host\.HasValue \|\| host\.Value;') 'Mode: version data that cannot be read count as TerminalServer (fail closed)'
Assert-True ($sourceText -match 'if \(hideOnTerminalServer && IsTerminalServer\(\)\)' -and $sourceText -match 'GetHealthAccess\(IsTerminalServer\(\), ReadToolConfigValue\("TerminalServer_Health"\)\)') 'Mode: RUN and the device status ask Windows, not Tool_Config.xml'
Assert-True ([regex]::Matches($sourceText, 'ReadToolConfigValue\("Environment_Mode"\)').Count -eq 1 -and $sourceText -match 'Environment_Mode in Tool_Config.xml is not used any more and is ignored') 'Mode: Environment_Mode is read only for a note in the log'
Assert-True ($sourceText.IndexOf('return Refuse(ReasonTerminalServer, "ERROR TerminalServer"') -gt 0 -and $sourceText.IndexOf('return Refuse(ReasonTerminalServer, "ERROR TerminalServer"') -lt $sourceText.IndexOf('ResolveScriptPath(installRoot, configRoot, "Scripts_to_run", scriptName)')) 'Mode: the refusal comes before the script is resolved or started'
Assert-True ($sourceText.Contains('if (blockOtherSessions && !callerIsAdmin)') -and $sourceText -notmatch 'blockOtherSessions\s*&&\s*[^;]*TerminalServer') 'Mode: the check of other sessions does not depend on the mode'
Assert-True ($sourceText -match 'EventTerminalServerRefused\s*=\s*4008' -and $sourceText -notmatch 'EventSessionHostClient') 'Mode: event 4008 is defined; event 4009 (session host but Client) is gone'

$envRoot = Join-Path $dataRoot 'EnvironmentMode'
$envApp = Join-Path $envRoot 'App'
$envConfig = Join-Path $envRoot 'Config'
New-Item -ItemType Directory -Path (Join-Path $envApp 'Scripts_to_run'), $envConfig -Force | Out-Null
Set-Content -LiteralPath (Join-Path $envApp 'Scripts_to_run\Ts_Block.ps1') -Value 'exit 0'
foreach ($name in 'Ts_RemTwo.ps1', 'Ts_UserRem.ps1', 'Ts_CatRem.ps1') { Set-Content -LiteralPath (Join-Path $envApp "Scripts_to_run\$name") -Value 'exit 0' }
Set-Content -LiteralPath (Join-Path $envConfig 'Issues_List.xml') -Value @'
<Actions><Quick_Solution>
<Action Id="S_Hide"><Script>Ts_Hide.ps1</Script><Context>System</Context><TerminalServer>Hide</TerminalServer></Action>
<Action Id="S_Show"><Script>Ts_Show.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="S_None"><Script>Ts_None.ps1</Script><Context>System</Context></Action>
<Action Id="S_Lower"><Script>Ts_Lower.ps1</Script><Context>System</Context><TerminalServer>show</TerminalServer></Action>
<Action Id="S_Two"><Script>Ts_Two.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer><TerminalServer>Hide</TerminalServer></Action>
<Action Id="S_Mixed1"><Script>Ts_Mixed.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="S_Mixed2"><Script>Ts_Mixed.ps1</Script><Context>System</Context><TerminalServer>Hide</TerminalServer></Action>
<Action Id="S_Block"><Script>Ts_Block.ps1</Script><Context>System</Context><OtherSessions>Block</OtherSessions><TerminalServer>Show</TerminalServer></Action>
<Action Id="U_User"><Script>Ts_User.ps1</Script><Context>User</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="U_UserRem"><Script>Ts_UserRem.ps1</Script><Context>User</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="S_CatRem"><Script>Ts_CatRem.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action>
</Quick_Solution></Actions>
'@
Set-Content -LiteralPath (Join-Path $envConfig 'Health_Config.xml') -Value @'
<HealthConfig><Remediations>
<Remediation Id="Disk" Script="Ts_RemHide.ps1" TerminalServer="Hide" />
<Remediation Id="Updates" Script="Ts_RemShow.ps1" TerminalServer="Show" />
<Remediation Id="Defender" Script="Ts_RemNone.ps1" />
<Remediation Id="Two1" Script="Ts_RemTwo.ps1" TerminalServer="Show" />
<Remediation Id="Two2" Script="Ts_RemTwo.ps1" OtherSessions="Block" TerminalServer="Hide" />
<Remediation Id="UserRem" Script="Ts_UserRem.ps1" TerminalServer="Show" />
<Remediation Id="CatRem" Script="Ts_CatRem.ps1" OtherSessions="Block" TerminalServer="Show" />
</Remediations></HealthConfig>
'@
$envService = New-Object SelfX.SelfXService(('SelfX.EnvTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($envService, $envApp)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($envService, $envConfig)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($envService, (Join-Path $envConfig 'Issues_List.xml'))
$processMethod = [SelfX.SelfXService].GetMethod('ProcessRequest', $instanceFlags)
function Invoke-EnvRequest([string]$Script, [bool]$Admin = $false, [long]$Session = -1) {
	return [string]$processMethod.Invoke($envService, [object[]]@("RUN $Script", 'TEST\user', 'S-1-5-21-1-2-3-1001', $Admin, $Session))
}
function Set-EnvConfig([string]$Text) { Set-Content -LiteralPath (Join-Path $envConfig 'Tool_Config.xml') -Value $Text }
function Set-EnvTerminalServer([bool]$Value) { $terminalField.SetValue($envService, [Nullable[bool]]$Value) }

# Mode TerminalServer; an Environment_Mode Client in Tool_Config.xml (earlier build) cannot switch it.
Set-EnvTerminalServer $true
Set-EnvConfig '<GUI_Config><Environment_Mode>Client</Environment_Mode></GUI_Config>'
foreach ($case in @(
	@('Ts_Hide.ps1', $false, 'ERROR TerminalServer', 'an action classified Hide is refused'),
	@('Ts_Hide.ps1', $true, 'ERROR TerminalServer', 'an action classified Hide is refused for an elevated administrator too'),
	@('Ts_None.ps1', $false, 'ERROR TerminalServer', 'an action without classification is refused (fail closed)'),
	@('Ts_Lower.ps1', $false, 'ERROR TerminalServer', 'a classification other than exactly Show is refused'),
	@('Ts_Two.ps1', $false, 'ERROR TerminalServer', 'two TerminalServer elements (Show, Hide) are refused'),
	@('Ts_Mixed.ps1', $false, 'ERROR TerminalServer', 'a script with Show and Hide entries is refused'),
	@('Ts_RemHide.ps1', $false, 'ERROR TerminalServer', 'a remediation classified Hide is refused'),
	@('Ts_RemNone.ps1', $true, 'ERROR TerminalServer', 'a remediation without classification is refused, also for an administrator'),
	@('Ts_Show.ps1', $false, 'ERROR Script not found', 'an action classified Show passes the check'),
	@('Ts_RemShow.ps1', $false, 'ERROR Script not found', 'a remediation classified Show passes the check'),
	@('Ts_User.ps1', $false, 'ERROR Action is not allowed', 'a User action is still not a System action'),
	@('Unknown.ps1', $false, 'ERROR Action is not allowed', 'an unknown script is still refused by the whitelist'),
	@('Ts_Block.ps1', $false, 'ERROR OtherSessions', 'the check of other sessions still applies (unknown session = fail closed)'),
	@('Ts_RemTwo.ps1', $false, 'ERROR TerminalServer', 'a second remediation of the script classified Hide is refused'),
	@('Ts_UserRem.ps1', $false, 'ERROR Action is not allowed', 'a User action that is also named as a remediation is refused'),
	@('Ts_UserRem.ps1', $true, 'ERROR Action is not allowed', 'a User action that is also named as a remediation is refused for an administrator too'),
	@('Ts_CatRem.ps1', $false, 'ERROR OtherSessions', 'Block of a remediation applies to the catalog action of the same script'))) {
	$answer = Invoke-EnvRequest $case[0] $case[1]
	Assert-True ($answer -ceq $case[2]) "Mode TerminalServer: $($case[3]) ($($case[0]): '$answer')"
}
# Mode Client (Windows 11); the content of Tool_Config.xml does not matter for the mode.
Set-EnvTerminalServer $false
foreach ($config in @(@('<GUI_Config><Environment_Mode>TerminalServer</Environment_Mode></GUI_Config>', 'an old Environment_Mode TerminalServer'), @('<GUI_Config />', 'no Environment_Mode'), @('<GUI_Config><Environment_Mode>Client', 'an unreadable Tool_Config.xml'))) {
	Set-EnvConfig $config[0]
	foreach ($case in @(@('Ts_Hide.ps1', 'ERROR Script not found'), @('Ts_None.ps1', 'ERROR Script not found'), @('Ts_RemHide.ps1', 'ERROR Script not found'), @('Ts_Block.ps1', 'ERROR OtherSessions'), @('Ts_User.ps1', 'ERROR Action is not allowed'),
			@('Ts_RemTwo.ps1', 'ERROR OtherSessions'), @('Ts_UserRem.ps1', 'ERROR Action is not allowed'), @('Ts_CatRem.ps1', 'ERROR OtherSessions'))) {
		$answer = Invoke-EnvRequest $case[0]
		Assert-True ($answer -ceq $case[1]) "Mode Client with $($config[1]): $($case[0]) gives '$($case[1])' (got '$answer')"
	}
}
# Mode TerminalServer with an unreadable or missing Tool_Config.xml: still TerminalServer.
Set-EnvTerminalServer $true
Set-EnvConfig '<GUI_Config><Environment_Mode>Client'
Assert-True ((Invoke-EnvRequest 'Ts_Hide.ps1') -ceq 'ERROR TerminalServer') 'Mode TerminalServer: an unreadable Tool_Config.xml does not change the mode'
Assert-True ((Invoke-EnvRequest 'Ts_Show.ps1') -ceq 'ERROR Script not found') 'Mode TerminalServer: with an unreadable Tool_Config.xml an action classified Show still passes the check'
Remove-Item -LiteralPath (Join-Path $envConfig 'Tool_Config.xml')
Assert-True ((Invoke-EnvRequest 'Ts_Hide.ps1') -ceq 'ERROR TerminalServer') 'Mode TerminalServer: a missing Tool_Config.xml does not change the mode'
# F8: refusals are in the request log of the service.
$envLog = Join-Path $logDirectory 'SelfXService.Requests.log'
Assert-True ((Test-Path -LiteralPath $envLog) -and ([IO.File]::ReadAllText($envLog) -match 'not available on a terminal server')) 'Mode TerminalServer: a refusal is logged'

# --- Settings actions of the catalogue (Context Settings): no script, so the service has nothing to run. A script that a Settings entry
# names anyway (a hand-edited catalogue; Test-Catalog.ps1 refuses it) is not a System action and is refused; a page name is no script name. ---
Set-Content -LiteralPath (Join-Path $envConfig 'Issues_List.xml') -Value @'
<Actions><Detailed_Solution>
<Action Id="D_Device_Bluetooth"><Settings>bluetooth</Settings><Context>Settings</Context><TerminalServer>Hide</TerminalServer></Action>
<Action Id="X_Smuggled"><Settings>display</Settings><Script>Ts_Smuggled.ps1</Script><Context>Settings</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="X_Shown"><Settings>printers</Settings><Script>Ts_SettingsShow.ps1</Script><Context>Settings</Context><TerminalServer>Show</TerminalServer></Action>
<Action Id="S_Twin"><Script>Ts_SettingsShow.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action>
</Detailed_Solution></Actions>
'@
foreach ($name in 'Ts_Smuggled.ps1', 'Ts_SettingsShow.ps1') { Set-Content -LiteralPath (Join-Path $envApp "Scripts_to_run\$name") -Value 'exit 0' }
Set-EnvTerminalServer $false
Set-EnvConfig '<GUI_Config />'
foreach ($case in @(
	@('Ts_Smuggled.ps1', $false, 'ERROR Action is not allowed', 'a script named by a Settings entry is not a System action'),
	@('Ts_Smuggled.ps1', $true, 'ERROR Action is not allowed', 'a script named by a Settings entry is refused for an elevated administrator too'),
	@('Ts_SettingsShow.ps1', $false, 'ERROR Action is not allowed', 'a script named by a Settings entry and a System entry is refused (one script, one context)'))) {
	$answer = Invoke-EnvRequest $case[0] $case[1]
	Assert-True ($answer -ceq $case[2]) "Settings action: $($case[3]) ($($case[0]): '$answer')"
}
foreach ($page in 'bluetooth', 'ms-settings:bluetooth', 'bluetooth.ps1', 'D_Device_Bluetooth', 'D_Device_Bluetooth.ps1') {
	$answer = Invoke-EnvRequest $page
	Assert-True ($answer -like 'ERROR *' -and $answer -cne 'ERROR Script not found') "Settings action: RUN '$page' is refused ('$answer')"
}

# --- Rebuild of the Windows search with the shipped Health_Config.xml and Issues_List.xml: the script is on the whitelist only as a
# remediation; refused on a terminal server (also for an administrator) and while another session cannot be ruled out. -----------
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources\Health_Config.xml') -Destination (Join-Path $envConfig 'Health_Config.xml') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Sources\Issues_List.xml') -Destination (Join-Path $envConfig 'Issues_List.xml') -Force
Set-Content -LiteralPath (Join-Path $envApp 'Scripts_to_run\SelfX_Search_ResetIndex.ps1') -Value 'exit 0'
Set-EnvTerminalServer $true
Assert-True ((Invoke-EnvRequest 'SelfX_Search_ResetIndex.ps1') -ceq 'ERROR TerminalServer') 'Search rebuild: refused on a terminal server (shipped TerminalServer="Hide")'
Assert-True ((Invoke-EnvRequest 'SelfX_Search_ResetIndex.ps1' $true) -ceq 'ERROR TerminalServer') 'Search rebuild: refused on a terminal server for an elevated administrator too'
Set-EnvTerminalServer $false
$searchAnswer = Invoke-EnvRequest 'SelfX_Search_ResetIndex.ps1'
Assert-True ($searchAnswer -ceq 'ERROR OtherSessions') "Search rebuild: a normal user is refused while the other sessions cannot be read (shipped OtherSessions=Block; got '$searchAnswer')"
# F9: the print queue with the shipped catalogue: refused on a terminal server (also for an administrator) and while other sessions cannot be ruled out.
Set-Content -LiteralPath (Join-Path $envApp 'Scripts_to_run\SelfX_Printer_ClearQueue.ps1') -Value 'exit 0'
Set-EnvTerminalServer $true
foreach ($admin in $false, $true) { Assert-True ((Invoke-EnvRequest 'SelfX_Printer_ClearQueue.ps1' $admin) -ceq 'ERROR TerminalServer') "Print queue: refused on a terminal server (administrator: $admin)" }
Set-EnvTerminalServer $false
$printerAnswer = Invoke-EnvRequest 'SelfX_Printer_ClearQueue.ps1'
Assert-True ($printerAnswer -ceq 'ERROR OtherSessions') "Print queue: a normal user is refused while the other sessions cannot be read (shipped OtherSessions=Block; got '$printerAnswer')"
Assert-True ((Invoke-EnvRequest 'SelfX_Printer_ClearQueue.ps1 C:\x') -ceq 'ERROR Invalid action') 'Print queue: RUN accepts no argument for the script'
Assert-True ((Invoke-EnvRequest 'SelfX_Search_ResetIndex.ps1 x') -ceq 'ERROR Invalid action') 'Search rebuild: RUN accepts no argument for the script'
Assert-True ((Invoke-EnvRequest 'SelfX_Search_ResetIndex2.ps1') -ceq 'ERROR Action is not allowed') 'Search rebuild: another file name is not on the whitelist'
Set-EnvTerminalServer $true

# --- When="NotOK" in the service: a normal user starts such a repair only while the status cache lists its row as not OK ----------
$whenFlags = [Reflection.BindingFlags]'NonPublic,Static'
$rowRule = [SelfX.SelfXService].GetMethod('AnyHealthRowNotOk', $whenFlags)
Assert-True ($null -ne $rowRule) 'When: the service has the rule for the status rows'
if ($rowRule) {
	# F14: every row carries its own time (CheckedAt, written by HealthStatus.ps1); a fixed "now" keeps the cases independent of the clock.
	$whenNow = [datetime]::new(2030, 1, 1, 12, 0, 0, [DateTimeKind]::Utc)
	$whenMaxAge = [TimeSpan]::FromMinutes(60)
	$fresh = $whenNow.AddMinutes(-5).ToString('o')
	$rows = '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"' + $fresh + '"},{"Id":"Disk","Name":"D:","Status":"OK","CheckedAt":"' + $fresh + '"},{"Id":"Defender","Name":"","Status":"OK","CheckedAt":"' + $fresh + '"},{"Id":"Compliance","Status":"Pending","CheckedAt":"' + $fresh + '"}]'
	function Get-WhenRow([string]$Status, [string]$CheckedAt, [string]$Id = 'Disk') { return '[{"Id":"' + $Id + '","Name":"C:","Status":"' + $Status + '","CheckedAt":' + $CheckedAt + '}]' }
	foreach ($case in @(
		@($rows, @('Disk'), @('C:'), $true, 'the row of the drive is not OK'),
		@($rows, @('Disk'), @('D:'), $false, 'the row of another drive does not count'),
		@($rows, @('Disk'), @($null), $true, 'without a name any row of the check counts'),
		@($rows, @('Defender'), @($null), $false, 'an OK row does not count'),
		@($rows, @('Defender', 'Compliance'), @($null, $null), $true, 'one of two remediations of the script is enough'),
		@($rows, @('Updates'), @($null), $false, 'a check without a row does not count'),
		@(('{"Id":"Disk","Status":"Error","CheckedAt":"' + $fresh + '"}'), @('Disk'), @($null), $false, 'a cache that is no array does not count'),
		@('[{"Id":"Disk","Status":', @('Disk'), @($null), $false, 'broken JSON does not count'),
		@(('[{"Id":"Disk","Status":"","CheckedAt":"' + $fresh + '"}]'), @('Disk'), @($null), $false, 'an empty status does not count'),
		@('', @('Disk'), @($null), $false, 'an empty cache does not count'),
		# B62: the row Applications counts only while an app failed or its download stalled (Error) or with a warning (Pending).
		@((Get-WhenRow 'Unknown' "`"$fresh`"" 'Applications'), @('Applications'), @($null), $false, 'Applications Unknown (no IME cache, installation running) does not count'),
		@((Get-WhenRow 'Error' "`"$fresh`"" 'Applications'), @('Applications'), @($null), $true, 'Applications Error (failed or stalled app) counts'),
		@((Get-WhenRow 'Pending' "`"$fresh`"" 'Applications'), @('Applications'), @($null), $true, 'Applications Pending counts'),
		@((Get-WhenRow 'Whatever' "`"$fresh`"" 'Applications'), @('Applications'), @($null), $false, 'Applications with another status does not count'),
		@((Get-WhenRow 'Unknown' "`"$fresh`"" 'applications'), @('applications'), @($null), $true, 'the rule is only for the exact Id Applications'),
		@((Get-WhenRow 'Unknown' "`"$fresh`"" 'IME'), @('IME'), @($null), $true, 'another row with Unknown still counts'),
		# F14: the age of the row decides, not the time of the file. An old, missing or unreadable time is old (fail closed).
		@((Get-WhenRow 'Error' ('"' + $whenNow.AddMinutes(-60).ToString('o') + '"')), @('Disk'), @('C:'), $true, 'F14: a row checked exactly 60 minutes ago still counts'),
		@((Get-WhenRow 'Error' ('"' + $whenNow.AddMinutes(-60).AddSeconds(-1).ToString('o') + '"')), @('Disk'), @('C:'), $false, 'F14: a row checked 60 minutes and 1 second ago does not count'),
		@((Get-WhenRow 'Error' ('"' + $whenNow.AddDays(-3).ToString('o') + '"')), @('Disk'), @('C:'), $false, 'F14: a row of a collection three days ago does not count'),
		@((Get-WhenRow 'Error' ('"' + $whenNow.AddMinutes(1).ToString('o') + '"')), @('Disk'), @('C:'), $false, 'F14: a row time in the future does not count'),
		@((Get-WhenRow 'Error' '"2030-01-01T11:55:00"'), @('Disk'), @('C:'), $false, 'F14: a row time without a time zone does not count'),
		@((Get-WhenRow 'Error' '"2030-01-01T12:55:00+01:00"'), @('Disk'), @('C:'), $false, 'F14: a row time that is not UTC does not count'),
		@((Get-WhenRow 'Error' '"2030-01-01T11:55:00Z"'), @('Disk'), @('C:'), $true, 'F14: a UTC row time without fractions counts'),
		@((Get-WhenRow 'Error' '"not a time"'), @('Disk'), @('C:'), $false, 'F14: an unreadable row time does not count'),
		@((Get-WhenRow 'Error' '""'), @('Disk'), @('C:'), $false, 'F14: an empty row time does not count'),
		@((Get-WhenRow 'Error' '1893499200'), @('Disk'), @('C:'), $false, 'F14: a row time that is a number does not count'),
		@((Get-WhenRow 'Error' 'null'), @('Disk'), @('C:'), $false, 'F14: a row time null does not count'),
		@('[{"Id":"Disk","Name":"C:","Status":"Error"}]', @('Disk'), @('C:'), $false, 'F14: a row without CheckedAt does not count'),
		@(('[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"' + $whenNow.AddMinutes(-90).ToString('o') + '"},{"Id":"Defender","Status":"OK","CheckedAt":"' + $whenNow.ToString('o') + '"}]'), @('Disk'), @('C:'), $false, 'F14: an old not-OK row next to a fresh row of another check does not count'),
		@(('[{"Id":"Defender","Status":"Error","CheckedAt":"' + $whenNow.AddMinutes(-90).ToString('o') + '"},{"Id":"Compliance","Status":"Pending","CheckedAt":"' + $fresh + '"}]'), @('Defender', 'Compliance'), @($null, $null), $true, 'F14: of two remediations of a script the fresh not-OK row counts'))) {
		# A cast to [string[]] turns $null into '': the names are copied one by one so that "no name" stays null.
		$names = [string[]]::new(@($case[2]).Count)
		for ($i = 0; $i -lt $names.Length; $i++) { if ($null -ne @($case[2])[$i]) { $names[$i] = [string]@($case[2])[$i] } }
		$result = $rowRule.Invoke($null, [object[]]@([string]$case[0], [string[]]@($case[1]), $names, $whenNow, $whenMaxAge))
		Assert-True ($result -eq $case[3]) "When: $($case[4]) = $($case[3]) (got $result)"
	}
}
$whenRoot = Join-Path $dataRoot ('When-' + [guid]::NewGuid().ToString('N'))
$whenApp = Join-Path $whenRoot 'App'
$whenConfig = Join-Path $whenRoot 'Config'
$whenLogs = Join-Path $whenRoot 'Data\Logs'
$whenCache = Join-Path $whenRoot 'Data\Cache\Health.json'
New-Item -ItemType Directory -Path (Join-Path $whenApp 'Scripts_to_run'), $whenConfig, $whenLogs, (Split-Path -Parent $whenCache) -Force | Out-Null
foreach ($name in 'W_Disk.ps1', 'W_Always.ps1', 'W_Cat.ps1', 'W_Two.ps1', 'W_Apps.ps1') { Set-Content -LiteralPath (Join-Path $whenApp "Scripts_to_run\$name") -Value 'exit 0' }
Set-Content -LiteralPath (Join-Path $whenApp 'HealthStatus.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $whenConfig 'Issues_List.xml') -Value '<Actions><Quick_Solution><Action Id="S_Cat"><Script>W_Cat.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action></Quick_Solution></Actions>'
Set-Content -LiteralPath (Join-Path $whenConfig 'Health_Config.xml') -Value @'
<HealthConfig><Remediations>
<Remediation Id="Disk" Name="C:" Script="W_Disk.ps1" When="NotOK" TerminalServer="Show" />
<Remediation Id="Updates" Script="W_Always.ps1" TerminalServer="Show" />
<Remediation Id="Defender" Script="W_Two.ps1" When="NotOK" TerminalServer="Show" />
<Remediation Id="Compliance" Script="W_Two.ps1" When="NotOK" TerminalServer="Show" />
<Remediation Id="IME" Script="W_Cat.ps1" When="NotOK" TerminalServer="Show" />
<Remediation Id="Applications" Script="W_Apps.ps1" When="NotOK" TerminalServer="Show" />
</Remediations></HealthConfig>
'@
$whenService = New-Object SelfX.SelfXService(('SelfX.WhenTest.' + [guid]::NewGuid().ToString('N')), $whenLogs)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($whenService, $whenApp)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($whenService, $whenConfig)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($whenService, (Join-Path $whenConfig 'Issues_List.xml'))
$terminalField.SetValue($whenService, [Nullable[bool]]$false)
$script:whenCaller = 2000
# Every request comes from another caller, so the pause per user never answers BUSY; an allowed request ends at the file check.
function Invoke-WhenRequest([string]$Request, [bool]$Admin = $false) {
	$script:whenCaller++
	return [string]$processMethod.Invoke($whenService, [object[]]@($Request, "TEST\w$script:whenCaller", "S-1-5-21-1-2-3-$script:whenCaller", $Admin, [long]-1))
}
function Set-WhenCache([string]$Json, [int]$AgeMinutes = 0, [int]$RowAgeMinutes = 0) {
	# F14: "<checked>" stands for the own time of a row (CheckedAt, as HealthStatus.ps1 writes it), RowAgeMinutes before now.
	[IO.File]::WriteAllText($whenCache, $Json.Replace('<checked>', [datetime]::UtcNow.AddMinutes(-$RowAgeMinutes).ToString('o')))
	[IO.File]::SetLastWriteTimeUtc($whenCache, [datetime]::UtcNow.AddMinutes(-$AgeMinutes))
}
function Test-WhenAllowed([string]$Answer) { return ($Answer -cne 'ERROR NotNeeded' -and $Answer -notlike 'DONE*' -and $Answer -cne 'BUSY') }
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When: without a status cache a normal user cannot start a NotOK repair'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Disk.ps1' $true)) 'When: an elevated administrator is not restricted'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Always.ps1')) 'When: a repair without When="NotOK" needs no cache'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Cat.ps1')) 'When: a script that is also a System action of the catalog needs no cache'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"},{"Id":"Defender","Status":"OK","CheckedAt":"<checked>"},{"Id":"Compliance","Status":"OK","CheckedAt":"<checked>"}]'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Disk.ps1')) 'When: the row of the repair is not OK in the cache: allowed'
Assert-True ((Invoke-WhenRequest 'RUN W_Two.ps1') -ceq 'ERROR NotNeeded') 'When: both rows of a script are OK: refused'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"OK","CheckedAt":"<checked>"},{"Id":"Disk","Name":"D:","Status":"Error","CheckedAt":"<checked>"},{"Id":"Defender","Status":"OK","CheckedAt":"<checked>"},{"Id":"Compliance","Status":"Pending","CheckedAt":"<checked>"}]'
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When: only another drive is not OK: refused'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Two.ps1')) 'When: one of the two rows of a script is not OK: allowed'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"}]' 90
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When: a cache older than 60 minutes does not count'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error"}' 0
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When: a broken cache does not count'
# F14: the file was just written (a single check of another row rewrites the whole file), but the not-OK row is from an old full
# collection: its own time decides. Before the fix the time of the file decided and the repair was allowed.
Set-WhenCache ('[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"},{"Id":"Defender","Status":"OK","CheckedAt":"' + [datetime]::UtcNow.ToString('o') + '"}]') 0 90
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When (F14): an old not-OK row in a file that a single check of another row just wrote: refused'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"}]' 0 61
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When (F14): a not-OK row checked 61 minutes ago in a new file: refused'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"}]' 0 (-10)
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When (F14): a not-OK row with a time in the future: refused'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error"}]'
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When (F14): a not-OK row without its own time: refused'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"yesterday"}]'
Assert-True ((Invoke-WhenRequest 'RUN W_Disk.ps1') -ceq 'ERROR NotNeeded') 'When (F14): a not-OK row with an unreadable time: refused'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Disk.ps1' $true)) 'When (F14): an old row does not restrict an elevated administrator'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"Error","CheckedAt":"<checked>"}]' 0 59
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Disk.ps1')) 'When (F14): a not-OK row checked 59 minutes ago: allowed'
# B62: the app retry through the pipe follows the rule of the window: Unknown is refused, Error is allowed, an administrator is free.
Set-WhenCache '[{"Id":"Applications","Name":"","Status":"Unknown","CheckedAt":"<checked>"}]'
Assert-True ((Invoke-WhenRequest 'RUN W_Apps.ps1') -ceq 'ERROR NotNeeded') 'When: Applications Unknown (no IME cache): a normal user cannot start the app retry'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Apps.ps1' $true)) 'When: Applications Unknown: an elevated administrator is not restricted'
Set-WhenCache '[{"Id":"Applications","Name":"","Status":"Error","CheckedAt":"<checked>"}]'
Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Apps.ps1')) 'When: Applications Error (failed or stalled app): allowed'
$whenSource = Get-SelfXServiceSourceText
Assert-True ($whenSource -match '!callerIsAdmin && !IsRemediationNeeded\(scriptName\)') 'When: the check applies to normal users only'
# HEALTH without a filter: a cache of the last minute is the answer; an older one is not used.
$cacheJson = '[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"x"}]'
Set-WhenCache $cacheJson
$expected = 'HEALTH ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($cacheJson))
# The write time of the cache is not enough: a check of a single row writes the file too, and its other rows can be old. Only a full check of
# this service in the last minute counts.
$whenFullTicks = [SelfX.SelfXService].GetField('lastFullHealthTicks', $instanceFlags)
foreach ($seconds in 0, 120, -600) {
	$whenFullTicks.SetValue($whenService, $(if ($seconds -eq 0) { [long]0 } else { [long][datetime]::UtcNow.AddSeconds(-$seconds).Ticks }))
	Set-WhenCache $cacheJson
	Assert-True ((Invoke-WhenRequest 'HEALTH') -cne $expected) "HEALTH: a new cache without a full check in the last minute is not the answer (last full check: $seconds s ago, 0 = none)"
}
Set-WhenCache $cacheJson
$whenFullTicks.SetValue($whenService, [long][datetime]::UtcNow.Ticks)
Assert-True ((Invoke-WhenRequest 'HEALTH') -ceq $expected) 'HEALTH: a full request is answered from a status cache of the last 60 seconds'
Assert-True ((Invoke-WhenRequest 'HEALTH Disk') -cne $expected) 'HEALTH: a request with a filter runs the check (not the cache)'
Set-WhenCache $cacheJson 2
Assert-True ((Invoke-WhenRequest 'HEALTH') -cne $expected) 'HEALTH: an older status cache is not used for the answer'
$whenFullTicks.SetValue($whenService, [long]0)
# The name of a check (base64) is a plain text: control characters, line breaks, invalid UTF-8 and an empty name are refused before the slots.
foreach ($name in "Contoso`nCheck", "Contoso`r", "a`tb", "a$([char]0x2028)b", "a$([char]0x85)b", ' ') {
	$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($name))
	Assert-True ((Invoke-WhenRequest "HEALTH Custom $encoded") -ceq 'ERROR Invalid health check name') "HEALTH: a check name with a control character, a line break or without a text is refused ($encoded)"
}
Assert-True ((Invoke-WhenRequest ('HEALTH Custom ' + [Convert]::ToBase64String([byte[]](0xC3, 0x28)))) -ceq 'ERROR Invalid health check name') 'HEALTH: a check name that is no valid UTF-8 is refused'
Assert-True ((Invoke-WhenRequest ('HEALTH Custom ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("Pr$([char]0xFC)fung (Contoso) 1")))) -cne 'ERROR Invalid health check name') 'HEALTH: a normal check name passes'
# B54 review: the pause per user after a check (HealthCooldownSeconds). A second HEALTH of the same user within the pause is BUSY
# with the code R05 and a security event 4002, also a full request when the cache is older than 60 s; after the pause it runs again.
# The window therefore starts the full check after a single check only after this pause ($Global:SelfX_HealthRetryDelayMs).
$cooldownEvents = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($whenService, $cooldownEvents)
# F8: refusals (R05, R34) are in the request log; the lines of the service (background check) in the audit log.
$whenLog = Join-Path $whenLogs 'SelfXService.Requests.log'
$whenAuditLog = Join-Path $whenLogs 'SelfXService.log'
$cooldownCaller = 'S-1-5-21-1-2-3-2999'
# F8/F10: every refusal of the instance shares the limit of 20 lines a minute; the checks of the log below start a new minute.
function Reset-WhenLogLimit {
	[SelfX.SelfXService].GetField('rejectedWindowStart', $instanceFlags).SetValue($whenService, [datetime]::UtcNow)
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($whenService, 0)
}
Reset-WhenLogLimit
function Invoke-CooldownRequest([string]$Request) { return [string]$processMethod.Invoke($whenService, [object[]]@($Request, 'TEST\cooldown', $cooldownCaller, $false, [long]-1)) }
$first = Invoke-CooldownRequest 'HEALTH Disk'
$logBefore = if (Test-Path -LiteralPath $whenLog) { [IO.File]::ReadAllText($whenLog).Length } else { 0 }
$cooldownEvents.Clear()
$second = Invoke-CooldownRequest 'HEALTH'
$logAdded = if (Test-Path -LiteralPath $whenLog) { [IO.File]::ReadAllText($whenLog).Substring($logBefore) } else { '' }
Assert-True ($first -cne 'BUSY') "B54 review: the first HEALTH of a user is not refused (got '$first')"
Assert-True ($second -ceq 'BUSY') "B54 review: a full HEALTH of the same user within the pause is BUSY (got '$second')"
Assert-True ($logAdded -match '\[R05\] ') 'B54 review: the refusal within the pause is logged with the code R05'
Assert-True (@($cooldownEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 1) "B54 review: the refusal within the pause writes the security event 4002 ($($cooldownEvents.Count) event(s))"
$pauseSeconds = [int]([SelfX.SelfXService].GetField('HealthCooldownSeconds', $staticFlags).GetValue($null))
Start-Sleep -Milliseconds (($pauseSeconds + 1) * 1000)
$third = Invoke-CooldownRequest 'HEALTH'
Assert-True ($third -cne 'BUSY') "B54 review: after the pause ($pauseSeconds s + 1 s) the same user gets HEALTH again (got '$third')"
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($whenService, $null)

# R6b (S5): HEALTH has its own slot. Before the change a HEALTH request took the run slot (runLock) and held it while it waited for or ran
# the check (up to HealthTimeoutSeconds), and a single check has no cache: users who repeat HEALTH <Id> kept the slot busy and a RUN of
# another user got BUSY. The check is held in progress here by taking healthLock, as a running background check does; the request of the
# first user then waits for it in its own thread.
$healthLockWhen = [SelfX.SelfXService].GetField('healthLock', $instanceFlags).GetValue($whenService)
$healthWaitingWhen = [SelfX.SelfXService].GetField('healthWaiting', $instanceFlags)
$runLockWhen = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($whenService)
function Start-AsyncWhenRequest([string]$Request, [string]$User, [string]$Sid) {
	$shell = [powershell]::Create()
	[void]$shell.AddScript({ param($Method, $Service, $Text, $Account, $Caller) [string]$Method.Invoke($Service, [object[]]@($Text, $Account, $Caller, $false, [long]-1)) }).AddArgument($processMethod).AddArgument($whenService).AddArgument($Request).AddArgument($User).AddArgument($Sid)
	return [pscustomobject]@{ Shell = $shell; Handle = $shell.BeginInvoke() }
}
# F10: the queue of the slot (one entry per SID) and the caller for which the freed slot is kept. A case of this test refuses callers that
# never ask again; in the service their entries and a turn kept for one of them run out after 20 s (TurnEntryExpirySeconds,
# TurnReservationSeconds). Clear-TurnState ends them at once instead of waiting, while no request is in progress, so the next case starts
# with a free slot that is kept for nobody.
$turnEntryType = [SelfX.SelfXService].GetNestedType('TurnEntry', [Reflection.BindingFlags]'NonPublic')
$turnQueueField = [SelfX.SelfXService].GetField('turnQueue', $instanceFlags)
$turnReservedForField = [SelfX.SelfXService].GetField('turnReservedFor', $instanceFlags)
Assert-True ($null -ne $turnEntryType -and $null -ne $turnQueueField -and $null -ne $turnReservedForField) 'F10: the service has the queue of the slot (turnQueue, turnReservedFor)'
function Get-TurnKeys($Service) { return @($turnQueueField.GetValue($Service) | ForEach-Object { [string]$turnEntryType.GetField('Key').GetValue($_) }) }
function Get-TurnReserved($Service) { return [string]$turnReservedForField.GetValue($Service) }
function Set-TurnEntryAge($Service, [string]$Key, [int]$Seconds) {
	foreach ($entry in @($turnQueueField.GetValue($Service))) {
		if ([string]$turnEntryType.GetField('Key').GetValue($entry) -ceq $Key) { $turnEntryType.GetField('LastSeenUtc').SetValue($entry, [datetime]::UtcNow.AddSeconds(-$Seconds)) }
	}
}
function Clear-TurnState($Service) {
	$turnQueueField.GetValue($Service).Clear()
	$turnReservedForField.SetValue($Service, $null)
}
$maxWaitingField = [SelfX.SelfXService].GetField('MaxWaitingHealthRequests', $staticFlags)
$maxWaiting = if ($null -ne $maxWaitingField) { [int]$maxWaitingField.GetValue($null) } else { -1 }
Assert-True ($maxWaiting -eq 1) "R6b: at most one HEALTH request waits for a health run in progress (MaxWaitingHealthRequests = 1, got $maxWaiting)"
$healthBranch = $sourceText.Substring($sourceText.IndexOf('Match healthMatch = HealthRequestPattern.Match(request);'))
$healthBranch = $healthBranch.Substring(0, $healthBranch.IndexOf('if (request.StartsWith("HEALTH", StringComparison.Ordinal))'))
Assert-True ($healthBranch -notmatch 'runLock\.Wait' -and $healthBranch -notmatch 'runLock\.Release') 'R6b: the HEALTH branch does not take or release the run slot (runLock)'
Assert-True ($healthBranch -match 'TryEnterSlot\(healthTurnKey, SlotKind\.Health, out healthQueueFull\)' -and $healthBranch -match 'if \(healthSlot == SlotResult\.ActionRunning\)\s*\{\s*return Refuse\(ReasonHealthSlotBusy, "BUSY"' -and $sourceText -match 'else if \(runLock\.CurrentCount == 0\) result = SlotResult\.ActionRunning;') 'R6b: a running repair still keeps HEALTH away (R06; F10: through the gate TryEnterSlot)'
Assert-True ($sourceText -match 'const string ReasonHealthWaitingFull = "R34";' -and $healthBranch -match 'Refuse\(ReasonHealthWaitingFull, "BUSY"') 'R6b: a HEALTH request behind a full waiting place is refused with R34 and the answer BUSY (the answers of the window stay)'
Reset-WhenLogLimit
$null = $healthLockWhen.Wait(0)
$heldAsync = $null
try {
	# One health run is in progress (healthLock held). User A asks HEALTH <Id>: A waits in its own thread.
	$heldAsync = Start-AsyncWhenRequest 'HEALTH Disk' 'TEST\holder' 'S-1-5-21-1-2-3-3101'
	Start-Sleep -Milliseconds 1500
	Assert-True (-not $heldAsync.Handle.IsCompleted) 'R6b: the request of user A waits for the health run in progress (the test holds the slot)'
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$other = Invoke-WhenRequest 'RUN W_Always.ps1'
	Assert-True (Test-WhenAllowed $other) "R6b: a RUN of another user is not BUSY while a HEALTH request of user A holds its place (got '$other')"
	Assert-True ($runLockWhen.CurrentCount -eq 1) 'R6b: the run slot is free while a HEALTH request waits'
	# F10: the waiting HEALTH request is first in the queue (its place for the turn after the check); the RUN ran next to the check and has
	# no entry: a caller that waits for a check does not hold a repair back (R38 only for a caller that waits for an action).
	$queueNow = @(Get-TurnKeys $whenService)
	Assert-True (($queueNow -join ',') -ceq 'S-1-5-21-1-2-3-3101') "R6b/F10: only the waiting HEALTH request is in the queue ($($queueNow -join ', '))"
	$appRetry = Invoke-WhenRequest 'APPRETRY 11111111-1111-1111-1111-111111111111'
	Assert-True ($appRetry -cne 'BUSY') "R6b: APPRETRY is not BUSY because of HEALTH (got '$appRetry')"
	# A second HEALTH request of another user: the waiting place is taken, BUSY at once (no connection waits for minutes).
	$watch.Restart()
	$third = Invoke-WhenRequest 'HEALTH Disk'
	$watch.Stop()
	$thirdSid = "S-1-5-21-1-2-3-$script:whenCaller"
	Assert-True ($third -ceq 'BUSY' -and $watch.ElapsedMilliseconds -lt 3000) "R6b: a further HEALTH request is BUSY at once (answer '$third', $($watch.ElapsedMilliseconds) ms)"
	$thirdFull = Invoke-WhenRequest 'HEALTH'
	Assert-True ($thirdFull -ceq 'BUSY' -or $thirdFull -like 'HEALTH *') "R6b: a full request is BUSY or answered from the cache, never queued (got '$thirdFull')"
	$whenLogText = if (Test-Path -LiteralPath $whenLog) { [IO.File]::ReadAllText($whenLog) } else { '' }
	Assert-True ($whenLogText -match '\[R34\] ') 'R6b: the refusal behind the full waiting place is logged with R34'
	# Many users repeat HEALTH <Id>: none of them takes the place of a RUN.
	$repeat = 0
	for ($i = 0; $i -lt 6; $i++) { if ((Invoke-WhenRequest 'HEALTH Disk') -ceq 'BUSY') { $repeat++ } }
	$queueHealth = @(Get-TurnKeys $whenService).Count
	$afterRepeat = Invoke-WhenRequest 'RUN W_Cat.ps1'
	Assert-True ($repeat -eq 6 -and (Test-WhenAllowed $afterRepeat)) "R6b: six more HEALTH requests of other users are BUSY and a RUN is still not BUSY (BUSY $repeat of 6, RUN answer '$afterRepeat')"
	Assert-True ($queueHealth -ge 7) "R6b/F10: the refused HEALTH requests wait in the queue ($queueHealth entries), but they do not hold the repair back"
}
finally {
	[void]$healthLockWhen.Release()
	if ($null -ne $heldAsync) {
		if (-not $heldAsync.Handle.AsyncWaitHandle.WaitOne(30000)) { $script:errors.Add('R6b: the waiting HEALTH request did not end after the slot was released'); $heldAsync.Shell.Stop() }
		else { try { [void]$heldAsync.Shell.EndInvoke($heldAsync.Handle) } catch { $script:errors.Add("R6b: the waiting HEALTH request failed: $($_.Exception.Message)") } }
		$heldAsync.Shell.Dispose()
	}
}
Assert-True ($healthLockWhen.CurrentCount -eq 1 -and $runLockWhen.CurrentCount -eq 1) 'R6b: after the request ended both slots are free'
Assert-True (($null -ne $healthWaitingWhen) -and ($healthWaitingWhen.GetValue($whenService).CurrentCount -eq $maxWaiting)) 'R6b: the waiting place is free again after the waiting request ended'
# F10: after the check of the waiting HEALTH request the freed slot is kept for the HEALTH request that was refused first (R34); its next
# request (the window asks again every 5 s) starts it.
$turnAfterHealth = Get-TurnReserved $whenService
$thirdTurn = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH Disk', 'TEST\third', $thirdSid, $false, [long]-1))
Assert-True ($turnAfterHealth -ceq $thirdSid -and $thirdTurn -cne 'BUSY') "F10: after the check the freed slot is kept for the HEALTH request refused first, which then runs (kept for '$turnAfterHealth', got '$thirdTurn')"
Clear-TurnState $whenService
# A repair that runs keeps HEALTH away as before (R06); after it ended HEALTH is allowed again.
$null = $runLockWhen.Wait(0)
try { $duringRepair = Invoke-WhenRequest 'HEALTH Disk' } finally { [void]$runLockWhen.Release() }
Assert-True ($duringRepair -ceq 'BUSY') "R6b: HEALTH is BUSY while a repair runs (got '$duringRepair')"
Assert-True ((Invoke-WhenRequest 'HEALTH Disk') -cne 'BUSY') 'R6b: HEALTH runs again after the repair ended (a fresh single check, no cache)'
# F10: the HEALTH request refused above (R06) waits in the queue and would get the turn after this check; it does not ask again here.
Clear-TurnState $whenService
# B-4 and B-5: a sequence of repairs of one user with the check of a row in between: no step is refused because of the slot. The answers of
# a refusal stay exactly BUSY (the window tells "service gone" and "check failed" apart by them).
$sequenceUser = 'TEST\sequence'
$sequenceSid = 'S-1-5-21-1-2-3-3102'
$step1 = [string]$processMethod.Invoke($whenService, [object[]]@('RUN W_Always.ps1', $sequenceUser, $sequenceSid, $false, [long]-1))
$step2 = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH Disk', $sequenceUser, $sequenceSid, $false, [long]-1))
$step3 = [string]$processMethod.Invoke($whenService, [object[]]@('RUN W_Cat.ps1', $sequenceUser, $sequenceSid, $false, [long]-1))
Assert-True ($step1 -cne 'BUSY' -and $step2 -cne 'BUSY' -and $step3 -cne 'BUSY') "R6b (B-4): repair, check of the row, next repair of one user: no step is BUSY ($step1 / $step2 / $step3)"

# R6b-R1: one HEALTH request in progress per user. Before the change the pause of a user started only at the end of a run, so a second
# request of the same user during the first one took the waiting place: one account could hold the run and the waiting place without a
# gap, and every other user got BUSY (R34). Now every further HEALTH request of a user who has one running or waiting is BUSY at once with
# the code R05 (and event 4002, as every refusal with R05). A request answered from the cache does not count.
$perUserField = [SelfX.SelfXService].GetField('MaxHealthRequestsPerUser', $staticFlags)
$perUser = if ($null -ne $perUserField) { [int]$perUserField.GetValue($null) } else { -1 }
Assert-True ($perUser -eq 1) "R6b-R1: at most one HEALTH request of a user is in progress (MaxHealthRequestsPerUser = 1, got $perUser)"
$enterHealthMethod = [SelfX.SelfXService].GetMethod('EnterHealthRequest', $instanceFlags)
$leaveHealthMethod = [SelfX.SelfXService].GetMethod('LeaveHealthRequest', $instanceFlags)
$perUserTable = [SelfX.SelfXService].GetField('healthRequestsPerUser', $instanceFlags)
function Get-HealthInProgress { if ($null -eq $perUserTable) { return -1 }; return [int]$perUserTable.GetValue($whenService).Count }
function Wait-AsyncAnswer($Async, [int]$Milliseconds) {
	if (-not $Async.Handle.AsyncWaitHandle.WaitOne($Milliseconds)) { return $null }
	try { return [string](@($Async.Shell.EndInvoke($Async.Handle)) | Select-Object -Last 1) } catch { return 'EXCEPTION ' + $_.Exception.InnerException.GetType().Name }
}
function Stop-AsyncRequest($Async) {
	if ($null -eq $Async) { return }
	if (-not $Async.Handle.AsyncWaitHandle.WaitOne(30000)) { $script:errors.Add('R6b-R1: a waiting HEALTH request did not end after the slot was released'); $Async.Shell.Stop() }
	$Async.Shell.Dispose()
}
function Get-WhenLogLength { if (Test-Path -LiteralPath $whenLog) { return [IO.File]::ReadAllText($whenLog).Length } else { return 0 } }
function Get-WhenLogAdded([int]$From) { if (Test-Path -LiteralPath $whenLog) { return [IO.File]::ReadAllText($whenLog).Substring($From) } else { return '' } }
$userA = 'S-1-5-21-1-2-3-3201'
$userB = 'S-1-5-21-1-2-3-3202'
$perUserEvents = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($whenService, $perUserEvents)
# Case 1: a health run is in progress (the test holds healthLock); the first request of user A waits. A second request of A is BUSY at
# once with R05 (before the change it was BUSY with R34, because the request of A held the waiting place).
$null = $healthLockWhen.Wait(0)
$waitA = $null
$secondA = $null
try {
	$waitA = Start-AsyncWhenRequest 'HEALTH Disk' 'TEST\userA' $userA
	Start-Sleep -Milliseconds 1500
	Assert-True (-not $waitA.Handle.IsCompleted) 'R6b-R1: the first request of user A waits for the health run in progress'
	Assert-True ((Get-HealthInProgress) -eq 1) "R6b-R1: the waiting request of user A is counted ($(Get-HealthInProgress))"
	# The rate limit of logged refusals (20 a minute) must not hide the line that this case reads.
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($whenService, 0)
	$logFrom = Get-WhenLogLength
	$perUserEvents.Clear()
	$secondA = Start-AsyncWhenRequest 'HEALTH Defender' 'TEST\userA' $userA
	$secondAnswer = Wait-AsyncAnswer $secondA 3000
	$added = Get-WhenLogAdded $logFrom
	Assert-True ($secondAnswer -ceq 'BUSY') "R6b-R1: a second HEALTH request of user A while the first waits is BUSY at once (got '$secondAnswer')"
	Assert-True ($added -match '\[R05\] ' -and $added -notmatch '\[R34\] ') "R6b-R1: the second request of user A is refused with R05, not R34 (log: '$($added.Trim())')"
	Assert-True (@($perUserEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 1) "R6b-R1: the refusal of the second request writes the security event 4002 ($($perUserEvents.Count) event(s))"
	Assert-True (Test-WhenAllowed (Invoke-WhenRequest 'RUN W_Always.ps1')) 'R6b-R1: a RUN of another user is not BUSY while user A has a request in progress'
}
finally {
	[void]$healthLockWhen.Release()
	Stop-AsyncRequest $waitA
	Stop-AsyncRequest $secondA
}
Assert-True ((Get-HealthInProgress) -eq 0) "R6b-R1: after the request of user A ended its entry is gone ($(Get-HealthInProgress))"
Start-Sleep -Milliseconds (($pauseSeconds + 1) * 1000)
$againA = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH Disk', 'TEST\userA', $userA, $false, [long]-1))
Assert-True ($againA -cne 'BUSY') "R6b-R1: after the pause user A gets HEALTH again (got '$againA')"
# Case 2: the request of user C runs (the test holds healthLock and counts C as in progress, as ProcessRequest does). A second request of C
# is BUSY at once; the request of user B gets the waiting place. Before the change the second request of C took the waiting place.
# (User C, because user A is in its pause after the request above.)
$userC = 'S-1-5-21-1-2-3-3204'
$null = $healthLockWhen.Wait(0)
$aMarked = $false
$secondA = $null
$waitB = $null
try {
	if ($null -ne $enterHealthMethod) { $aMarked = [bool]$enterHealthMethod.Invoke($whenService, [object[]]@('HEALTH|' + $userC)) }
	$secondA = Start-AsyncWhenRequest 'HEALTH Disk' 'TEST\userC' $userC
	$secondAnswer = Wait-AsyncAnswer $secondA 3000
	Assert-True ($secondAnswer -ceq 'BUSY') "R6b-R1: a second HEALTH request of user C while C's check runs is BUSY at once (got '$secondAnswer')"
	$waitB = Start-AsyncWhenRequest 'HEALTH Disk' 'TEST\userB' $userB
	Start-Sleep -Milliseconds 1500
	Assert-True (-not $waitB.Handle.IsCompleted) 'R6b-R1: the request of user B gets the waiting place while user C has a check running'
	Assert-True ($runLockWhen.CurrentCount -eq 1) 'R6b-R1: the run slot stays free'
}
finally {
	if ($aMarked) { [void]$leaveHealthMethod.Invoke($whenService, [object[]]@('HEALTH|' + $userC)) }
	[void]$healthLockWhen.Release()
	$answerB = if ($null -ne $waitB) { Wait-AsyncAnswer $waitB 30000 } else { $null }
	Stop-AsyncRequest $waitB
	Stop-AsyncRequest $secondA
}
Assert-True ($null -ne $answerB -and $answerB -cne 'BUSY') "R6b-R1: the waiting request of user B is answered after the run (got '$answerB')"
Assert-True ((Get-HealthInProgress) -eq 0) "R6b-R1: after both requests no entry is left ($(Get-HealthInProgress))"
# Case 3: an exception while a request is in progress (here: the waiting place cannot be used) also frees the entry of the user.
$userE = 'S-1-5-21-1-2-3-3203'
$waitingField = [SelfX.SelfXService].GetField('healthWaiting', $instanceFlags)
$realWaiting = $waitingField.GetValue($whenService)
$brokenWaiting = [System.Threading.SemaphoreSlim]::new(1, 1)
$brokenWaiting.Dispose()
$null = $healthLockWhen.Wait(0)
$exceptionSeen = $false
try {
	$waitingField.SetValue($whenService, $brokenWaiting)
	try { [void]$processMethod.Invoke($whenService, [object[]]@('HEALTH Disk', 'TEST\userE', $userE, $false, [long]-1)) } catch { $exceptionSeen = $true }
}
finally {
	$waitingField.SetValue($whenService, $realWaiting)
	[void]$healthLockWhen.Release()
}
Assert-True $exceptionSeen 'R6b-R1: the test request ended with an exception (unusable waiting place)'
Assert-True ((Get-HealthInProgress) -eq 0) "R6b-R1: after an exception the entry of the user is gone ($(Get-HealthInProgress))"
$afterException = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH Disk', 'TEST\userE', $userE, $false, [long]-1))
Assert-True ($afterException -cne 'BUSY') "R6b-R1: after an exception the same user gets HEALTH again (got '$afterException')"
Assert-True ($healthLockWhen.CurrentCount -eq 1 -and $runLockWhen.CurrentCount -eq 1) 'R6b-R1: after all cases both slots are free'
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($whenService, $null)

# Code review of R6b-R: a HEALTH request that waited for the health slot checks again whether a repair started meanwhile. Before the fix
# the check of the run slot (R06) came only before the wait, so a request that waited could start while a repair ran.
$userW = 'S-1-5-21-1-2-3-3501'
$null = $healthLockWhen.Wait(0)
$waitW = $null
$repairTaken = $false
$answerW = $null
try {
	$waitW = Start-AsyncWhenRequest 'HEALTH Disk' 'TEST\userW' $userW
	Start-Sleep -Milliseconds 1500
	Assert-True (-not $waitW.Handle.IsCompleted) 'R6b-R review: the request of user W waits for the health run in progress'
	# A repair starts while the request waits (the test takes the run slot as the RUN branch does).
	$repairTaken = $runLockWhen.Wait(0)
	# The rate limit of logged refusals (20 a minute) must not hide the line that this case reads.
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($whenService, 0)
	$logFrom = Get-WhenLogLength
	[void]$healthLockWhen.Release()
	$answerW = Wait-AsyncAnswer $waitW 30000
	$added = Get-WhenLogAdded $logFrom
	Assert-True ($answerW -ceq 'BUSY' -and $added -match '\[R06\] ') "R6b-R review: a waiting HEALTH request is refused with R06 when a repair started while it waited (got '$answerW')"
}
finally {
	if ($repairTaken) { [void]$runLockWhen.Release() }
	Stop-AsyncRequest $waitW
}
Assert-True ($healthLockWhen.CurrentCount -eq 1 -and $runLockWhen.CurrentCount -eq 1 -and (Get-HealthInProgress) -eq 0) 'R6b-R review: after the refusal the health slot, the run slot and the entry of the user are free'
# F10: user W waits in the queue after the refusal; it does not ask again here.
Clear-TurnState $whenService

# --- F10: one slot for actions and checks, with a queue. One user could keep the single run slot by starting the next long System action
# milliseconds after the last one ended: RUN and APPRETRY of other users got BUSY (R19), HEALTH got BUSY (R06) and the background check was
# postponed for as long as the loop ran. Now RUN, APPRETRY, HEALTH and the background check pass one gate (TryEnterSlot). A caller refused
# because the slot is busy is put at the end of a queue (one entry per SID, at most TurnQueueMaxLength) and keeps its entry while it asks
# again within TurnEntryExpirySeconds (the window asks again every 5 s). When the slot is freed it is kept for the first caller of the queue
# for TurnReservationSeconds; every other caller gets BUSY (R37, rate limited, no event). The caller that holds the slot is never put in the
# queue, so after its action it comes after every caller that waited. A RUN or APPRETRY while a health run is in progress runs next to it as
# before, unless another caller waits in the queue for an action before it (R38). Every refusal at the slot is rate limited (R19 included).
# The background check joins the queue after BackgroundTurnAfterPostponements busy tries in a row (pinned entry "background") and is woken
# for its turn. A caller whose SID cannot be read gets nothing but PING and STATUS (R36). The test holds the slot through TryEnterSlot and
# LeaveSlot, as RUN does around its script; a request that gets the slot ends at the file check of the test folder, so no script runs.
$turnRoot = Join-Path $dataRoot ('Turn-' + [guid]::NewGuid().ToString('N'))
$turnApp = Join-Path $turnRoot 'App'
$turnConfig = Join-Path $turnRoot 'Config'
$turnLogs = Join-Path $turnRoot 'Data\Logs'
New-Item -ItemType Directory -Path (Join-Path $turnApp 'Scripts_to_run'), $turnConfig, $turnLogs -Force | Out-Null
foreach ($name in 'T_Long.ps1', 'T_Other.ps1') { Set-Content -LiteralPath (Join-Path $turnApp "Scripts_to_run\$name") -Value 'exit 0' }
Set-Content -LiteralPath (Join-Path $turnApp 'HealthStatus.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $turnConfig 'Issues_List.xml') -Value ('<Actions><Quick_Solution><Action Id="T_Long"><Script>T_Long.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action>' +
	'<Action Id="T_Other"><Script>T_Other.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action></Quick_Solution></Actions>')
Set-Content -LiteralPath (Join-Path $turnConfig 'Health_Config.xml') -Value '<HealthConfig><Remediations /></HealthConfig>'
$turnService = New-Object SelfX.SelfXService(('SelfX.TurnTest.' + [guid]::NewGuid().ToString('N')), $turnLogs)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($turnService, $turnApp)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($turnService, $turnConfig)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($turnService, (Join-Path $turnConfig 'Issues_List.xml'))
$terminalField.SetValue($turnService, [Nullable[bool]]$false)
$turnEvents = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($turnService, $turnEvents)
# F8: refusals are in the request log.
$turnLog = Join-Path $turnLogs 'SelfXService.Requests.log'
$slotKindType = [SelfX.SelfXService].GetNestedType('SlotKind', [Reflection.BindingFlags]'NonPublic')
$tryEnterSlot = [SelfX.SelfXService].GetMethod('TryEnterSlot', $instanceFlags)
$leaveSlot = [SelfX.SelfXService].GetMethod('LeaveSlot', $instanceFlags)
$withdrawBackground = [SelfX.SelfXService].GetMethod('WithdrawBackgroundTurn', $instanceFlags)
$peekBackground = [SelfX.SelfXService].GetMethod('PeekBackgroundSlot', $instanceFlags)
$loadCapMethod = [SelfX.SelfXService].GetMethod('IsBackgroundLoadCapReached', $staticFlags)
$reservedUntilField = [SelfX.SelfXService].GetField('turnReservedUntil', $instanceFlags)
$backgroundTurnField = [SelfX.SelfXService].GetField('backgroundTurn', $instanceFlags)
Assert-True ($null -ne $slotKindType -and $null -ne $tryEnterSlot -and $null -ne $leaveSlot -and $null -ne $withdrawBackground -and $null -ne $peekBackground -and $null -ne $loadCapMethod -and $null -ne $reservedUntilField -and $null -ne $backgroundTurnField) 'F10: the service has the gate of the slot (TryEnterSlot, LeaveSlot, PeekBackgroundSlot, WithdrawBackgroundTurn, IsBackgroundLoadCapReached)'
$turnRunLock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($turnService)
$turnHealthLock = [SelfX.SelfXService].GetField('healthLock', $instanceFlags).GetValue($turnService)
$queueMax = [int][SelfX.SelfXService].GetField('TurnQueueMaxLength', $staticFlags).GetValue($null)
$entryExpiry = [int][SelfX.SelfXService].GetField('TurnEntryExpirySeconds', $staticFlags).GetValue($null)
$reservationSeconds = [int][SelfX.SelfXService].GetField('TurnReservationSeconds', $staticFlags).GetValue($null)
$turnAfter = [int][SelfX.SelfXService].GetField('BackgroundTurnAfterPostponements', $staticFlags).GetValue($null)
$loadCap = [int][SelfX.SelfXService].GetField('BackgroundMaxLoadPostponements', $staticFlags).GetValue($null)
Assert-True ($queueMax -eq 16 -and $entryExpiry -eq 20 -and $reservationSeconds -eq 20 -and $turnAfter -eq 3 -and $loadCap -eq 5) "F10: queue of 16 callers, an entry lasts 20 s without a new request, the freed slot is kept 20 s, the background check joins after 3 busy tries and starts without the load check after 5 postponements for the load (got $queueMax, $entryExpiry s, $reservationSeconds s, $turnAfter, $loadCap)"
# The window asks again well within both times of the service: the interval of the client plus the deadline of a request stays below them,
# and the longest wait of the client covers the longest action the service allows (MaxTimeoutSeconds).
$turnClientText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\SelfXServiceClient.ps1'))
$clientRetryMs = if ($turnClientText -match '(?m)^\$Script:SelfXTurnRetryMs = (\d+)\r?$') { [int]$Matches[1] } else { -1 }
$clientMaxWait = if ($turnClientText -match '(?m)^\$Script:SelfXTurnMaxWaitSeconds = (\d+)\r?$') { [int]$Matches[1] } else { -1 }
$requestDeadlineMs = [int][SelfX.SelfXService].GetField('RequestReadTimeoutMs', $staticFlags).GetValue($null)
$maxActionSeconds = [int][SelfX.SelfXService].GetField('MaxTimeoutSeconds', $staticFlags).GetValue($null)
Assert-True ($clientRetryMs -gt 0 -and ($clientRetryMs + $requestDeadlineMs) -lt ([Math]::Min($entryExpiry, $reservationSeconds) * 1000)) "F10: the window asks again every $clientRetryMs ms; with the deadline of a request ($requestDeadlineMs ms) this stays below $entryExpiry s and $reservationSeconds s"
Assert-True ($clientMaxWait -gt $maxActionSeconds) "F10: the window waits at most $clientMaxWait s for its turn, more than the longest action ($maxActionSeconds s)"
function Invoke-Turn([string]$Request, [string]$Sid, [string]$User = 'TEST\turn') {
	return [string]$processMethod.Invoke($turnService, [object[]]@($Request, $User, $Sid, $false, [long]-1))
}
function Enter-Slot([string]$Key, [string]$Kind = 'Action') {
	$arguments = [object[]]@($Key, [Enum]::Parse($slotKindType, $Kind), $false)
	$result = [string]$tryEnterSlot.Invoke($turnService, $arguments)
	$script:lastQueueFull = [bool]$arguments[2]
	return $result
}
function Exit-Slot([string]$Key, [string]$Kind = 'Action') { [void]$leaveSlot.Invoke($turnService, [object[]]@($Key, [Enum]::Parse($slotKindType, $Kind))) }
function Get-TurnLogLength { if (Test-Path -LiteralPath $turnLog) { return [IO.File]::ReadAllText($turnLog).Length } else { return 0 } }
function Get-TurnLogAdded([int]$From) { if (Test-Path -LiteralPath $turnLog) { return [IO.File]::ReadAllText($turnLog).Substring($From) } else { return '' } }
# The rate limit of logged refusals (20 a minute) must not hide the lines that a case reads.
function Reset-TurnLogLimit {
	[SelfX.SelfXService].GetField('rejectedWindowStart', $instanceFlags).SetValue($turnService, [datetime]::UtcNow)
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($turnService, 0)
}
# A request that got the slot ends at the file check of the test folder: never BUSY, never a refusal of the whitelist.
function Test-TurnStarted([string]$Answer) { return ($Answer -cne 'BUSY' -and $Answer -cne 'ERROR Action is not allowed' -and $Answer -notlike 'DONE*') }
Assert-True (([int]$peekBackground.Invoke($turnService, @())) -eq 0) 'F10: a free slot that is kept for nobody is free for the background check (PeekBackgroundSlot 0)'

# Case 1 (the finding, objection 1 to the second attempt): attacker A holds the slot and asks again at once after its action, faster than
# the window of B (every 5 s). B is refused (R19) and put in the queue; A's own request while it holds the slot is R19 too but never puts A
# in the queue. When A's action ends the slot is kept for B: A's requests right after its DONE (five in a row) and C's request are BUSY with
# R37 and go to the end of the queue. B's next request takes the slot; then the turn goes to A (it asked before C), then to C: the users
# take turns, one action each.
$turnA = 'S-1-5-21-1-2-3-4101'; $turnB = 'S-1-5-21-1-2-3-4102'; $turnC = 'S-1-5-21-1-2-3-4103'
Reset-TurnLogLimit
$turnEvents.Clear()
$from = Get-TurnLogLength
$held = Enter-Slot $turnA
$bBusy = Invoke-Turn 'RUN T_Other.ps1' $turnB
$aOwn = Invoke-Turn 'RUN T_Other.ps1' $turnA
$queueWhileHeld = @(Get-TurnKeys $turnService)
$peekHeld = [int]$peekBackground.Invoke($turnService, @())
Exit-Slot $turnA
$reservedAfter = Get-TurnReserved $turnService
$reservedUntil = [datetime]$reservedUntilField.GetValue($turnService)
$aLoop = @(for ($i = 0; $i -lt 5; $i++) { Invoke-Turn 'RUN T_Long.ps1' $turnA })
$cKept = Invoke-Turn 'RUN T_Long.ps1' $turnC
$queueKept = @(Get-TurnKeys $turnService)
$peekOther = [int]$peekBackground.Invoke($turnService, @())
$added = Get-TurnLogAdded $from
$r37Lines = @($added -split "`r`n" | Where-Object { $_ -match '\[R37\] ' })
Assert-True ($held -ceq 'Taken' -and $bBusy -ceq 'BUSY' -and $aOwn -ceq 'BUSY' -and ([regex]::Matches($added, '\[R19\] Busy: request for ')).Count -eq 2) "F10: while A holds the slot, B and A's own second request get BUSY with R19 ($held, '$bBusy', '$aOwn')"
Assert-True (($queueWhileHeld -join ',') -ceq $turnB) "F10: B waits in the queue; the holder A is never put in it while it holds the slot (queue '$($queueWhileHeld -join ', ')')"
Assert-True ($reservedAfter -ceq $turnB -and $reservedUntil -gt [datetime]::UtcNow.AddSeconds($reservationSeconds - 10) -and $reservedUntil -le [datetime]::UtcNow.AddSeconds($reservationSeconds)) "F10: after A's action the freed slot is kept for B for $reservationSeconds s ('$reservedAfter' until $($reservedUntil.ToString('o')))"
Assert-True (@($aLoop | Where-Object { $_ -cne 'BUSY' }).Count -eq 0 -and $cKept -ceq 'BUSY' -and $r37Lines.Count -eq 6) "F10: while the slot is kept for B, A's five requests right after its action and C's request are BUSY with R37 ($($aLoop -join ', '), '$cKept', $($r37Lines.Count) R37 lines)"
Assert-True (($queueKept -join ',') -ceq "$turnA,$turnC") "F10: A and C wait behind the turn of B in the order of their first refusal (queue '$($queueKept -join ', ')')"
Assert-True ($peekHeld -eq -1 -and $peekOther -eq -1) "F10: the background check sees the slot busy while it is taken or kept for a user ($peekHeld, $peekOther)"
Assert-True (@($r37Lines | Where-Object { $_ -cmatch "\[R37\] Busy: request for 'T_Long\.ps1' from S-1-5-21-1-2-3-410[13] \(TEST\\turn\) refused \(the free slot is kept for another caller for at most $reservationSeconds s\)\." }).Count -eq 6) 'F10: the R37 line has the form of a refusal of the report (SID before the name)'
Assert-True (@($r37Lines | Where-Object { $_.Contains($turnB) }).Count -eq 0) 'F10: an R37 line does not name the caller for which the slot is kept'
Assert-True (@($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 0) 'F10: R19 and R37 write no security event (the refused caller did nothing wrong)'
$bTurn = Invoke-Turn 'RUN T_Other.ps1' $turnB
$afterB = Get-TurnReserved $turnService
$cWhileA = Invoke-Turn 'RUN T_Long.ps1' $turnC
$aTurn = Invoke-Turn 'RUN T_Long.ps1' $turnA
$afterA = Get-TurnReserved $turnService
$cTurn = Invoke-Turn 'RUN T_Long.ps1' $turnC
Assert-True ((Test-TurnStarted $bTurn) -and $afterB -ceq $turnA) "F10: B takes its turn (got '$bTurn'); then the freed slot is kept for A, which asked before C (kept for '$afterB')"
Assert-True ($cWhileA -ceq 'BUSY' -and (Test-TurnStarted $aTurn) -and $afterA -ceq $turnC -and (Test-TurnStarted $cTurn)) "F10: C waits for the turn of A, then C gets the slot: A, B and C take turns ('$cWhileA', '$aTurn', kept for '$afterA', '$cTurn')"
Assert-True ($turnRunLock.CurrentCount -eq 1 -and $turnHealthLock.CurrentCount -eq 1 -and (Get-TurnReserved $turnService) -ceq '' -and @(Get-TurnKeys $turnService).Count -eq 0) 'F10: after the case the slot is free, kept for nobody, and the queue is empty'

# Case 2 (objection 2 to the second attempt): HEALTH has its turn in the same queue. While A holds the slot, D's HEALTH <Id> and E's full
# HEALTH are BUSY with R06 and wait in the queue (before, a HEALTH request never got a turn). After A's action the slot is kept for D: A's
# next action is BUSY (R37); D's HEALTH takes the slot, then E's, then A gets it.
$turnA2 = 'S-1-5-21-1-2-3-4201'; $turnD2 = 'S-1-5-21-1-2-3-4202'; $turnE2 = 'S-1-5-21-1-2-3-4203'
Reset-TurnLogLimit
$from = Get-TurnLogLength
$held = Enter-Slot $turnA2
$healthSingle = Invoke-Turn 'HEALTH Disk' $turnD2
$healthFull = Invoke-Turn 'HEALTH' $turnE2
$queue2 = @(Get-TurnKeys $turnService)
Exit-Slot $turnA2
$kept2 = Get-TurnReserved $turnService
$aAfter = Invoke-Turn 'RUN T_Long.ps1' $turnA2
$dTurn = Invoke-Turn 'HEALTH Disk' $turnD2
$kept2b = Get-TurnReserved $turnService
$eTurn = Invoke-Turn 'HEALTH' $turnE2
$aTurn2 = Invoke-Turn 'RUN T_Long.ps1' $turnA2
$added = Get-TurnLogAdded $from
Assert-True ($held -ceq 'Taken' -and $healthSingle -ceq 'BUSY' -and $healthFull -ceq 'BUSY' -and ([regex]::Matches($added, '\[R06\] ')).Count -eq 2 -and ($queue2 -join ',') -ceq "$turnD2,$turnE2") "F10: HEALTH while an action runs is BUSY with R06 and waits in the queue ('$healthSingle', '$healthFull', queue '$($queue2 -join ', ')')"
Assert-True ($kept2 -ceq $turnD2 -and $aAfter -ceq 'BUSY' -and $added -match "\[R37\] Busy: request for 'T_Long\.ps1' from $turnA2 ") "F10: after A's action the freed slot is kept for D's HEALTH; A's next action is BUSY with R37 (kept for '$kept2', '$aAfter')"
Assert-True ((Test-TurnStarted $dTurn) -and $kept2b -ceq $turnE2 -and (Test-TurnStarted $eTurn)) "F10: D's HEALTH takes its turn, then E's full HEALTH ('$dTurn', kept for '$kept2b', '$eTurn')"
Assert-True ((Test-TurnStarted $aTurn2) -and (Get-TurnReserved $turnService) -ceq '') "F10: after the checks A gets the slot again (got '$aTurn2')"

# Case 3 (objection 2 to the third attempt): a check and an action. While a health run is in progress (here the background check holds the
# health slot) and nobody waits, A's action runs next to it, as before F10 (R6b: checks never push a repair out). B's RUN while A's action
# runs is BUSY with R19 and waits for an action; D's HEALTH is BUSY with R06. When A's action ends the check still runs, so nothing is kept:
# A asks again at once, but B waits for an action before A, so A is BUSY with R38 and goes to the end of the queue; the run slot stays free
# for B. G's HEALTH is BUSY with R34 at once (the one waiting place behind a health run only for the first caller of the queue). B, the
# first caller that waits for an action, runs next to the check; then A (D and G wait for a check and do not hold it back). After the
# health run the slot is kept for D, then for G.
$turnA3 = 'S-1-5-21-1-2-3-4301'; $turnB3 = 'S-1-5-21-1-2-3-4302'; $turnD3 = 'S-1-5-21-1-2-3-4303'; $turnG3 = 'S-1-5-21-1-2-3-4304'
Reset-TurnLogLimit
$turnEvents.Clear()
$from = Get-TurnLogLength
$held = Enter-Slot 'background' 'Background'
$aAlong = Enter-Slot $turnA3
$queueAlong = @(Get-TurnKeys $turnService)
$b3 = Invoke-Turn 'RUN T_Other.ps1' $turnB3
$d3 = Invoke-Turn 'HEALTH Disk' $turnD3
Exit-Slot $turnA3
$keptAfterA = Get-TurnReserved $turnService
$a3Again = Invoke-Turn 'RUN T_Long.ps1' $turnA3
$runFree3 = $turnRunLock.CurrentCount
$g3 = Invoke-Turn 'HEALTH Disk' $turnG3
$queue3 = @(Get-TurnKeys $turnService)
$b3Turn = Invoke-Turn 'RUN T_Other.ps1' $turnB3
$a3Turn = Invoke-Turn 'RUN T_Long.ps1' $turnA3
$queue3b = @(Get-TurnKeys $turnService)
$healthHeld3 = $turnHealthLock.CurrentCount
Exit-Slot 'background' 'Background'
$kept3 = Get-TurnReserved $turnService
$g3Kept = Invoke-Turn 'HEALTH Disk' $turnG3
$d3Turn = Invoke-Turn 'HEALTH Disk' $turnD3
$kept3b = Get-TurnReserved $turnService
$g3Turn = Invoke-Turn 'HEALTH Disk' $turnG3
$added = Get-TurnLogAdded $from
Assert-True ($held -ceq 'Taken' -and $aAlong -ceq 'Taken' -and $queueAlong.Count -eq 0) "F10: with an empty queue an action runs next to a health run, as before F10 ('$held', '$aAlong')"
Assert-True ($b3 -ceq 'BUSY' -and $d3 -ceq 'BUSY' -and $added -match "\[R19\] Busy: request for 'T_Other\.ps1' from $turnB3 " -and $added -match '\[R06\] ' -and $keptAfterA -ceq '') "F10: while the action runs, B's RUN is BUSY with R19 and D's HEALTH with R06; nothing is kept while the check still runs ('$b3', '$d3', kept for '$keptAfterA')"
Assert-True ($a3Again -ceq 'BUSY' -and $runFree3 -eq 1 -and $added -match "\[R38\] Busy: request for 'T_Long\.ps1' from $turnA3 \([^)]*\) refused \(a health run is in progress and another caller waits for an action before this one\)\.") "F10: A asks again at once after its action while the check runs: BUSY with R38, because B waits for an action before A; the run slot stays free ('$a3Again')"
Assert-True ($g3 -ceq 'BUSY' -and $added -match '\[R34\] ' -and ($queue3 -join ',') -ceq "$turnB3,$turnD3,$turnA3,$turnG3") "F10: G's HEALTH is BUSY with R34 (the waiting place only for the first caller); the queue is in the order of arrival ('$g3', queue '$($queue3 -join ', ')')"
Assert-True ((Test-TurnStarted $b3Turn) -and (Test-TurnStarted $a3Turn) -and ($queue3b -join ',') -ceq "$turnD3,$turnG3" -and $healthHeld3 -eq 0) "F10: B, then A run next to the check; D and G wait for a check and do not hold them back ('$b3Turn', '$a3Turn', queue '$($queue3b -join ', ')')"
Assert-True ($kept3 -ceq $turnD3 -and $g3Kept -ceq 'BUSY' -and (Test-TurnStarted $d3Turn) -and $kept3b -ceq $turnG3 -and (Test-TurnStarted $g3Turn)) "F10: after the health run D gets its turn, then G (kept for '$kept3', '$g3Kept', '$d3Turn', kept for '$kept3b', '$g3Turn')"
Assert-True (@($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 0) 'F10: R19, R06, R38, R34 and R37 write no security event'
Assert-True ($turnRunLock.CurrentCount -eq 1 -and $turnHealthLock.CurrentCount -eq 1 -and (Get-TurnReserved $turnService) -ceq '' -and @(Get-TurnKeys $turnService).Count -eq 0) 'F10: after case 3 the slot is free, kept for nobody, and the queue is empty'

# Case 4 (objection 3 to the second attempt): the background check. While A holds the slot, the background check is postponed; after
# BackgroundTurnAfterPostponements busy tries in a row it joins the queue, so B, who is refused after it, waits behind it. After A's action
# the slot is kept for the background check and its loop is woken (backgroundTurn). A's HEALTH right after its DONE (which ended the turn of
# the background check in the second attempt) is BUSY with R37 and the turn stays; so is B's RUN. The turn ends only when the background
# check takes the slot; then B, then A get the slot. The count of busy tries starts again after a background run.
$turnA4 = 'S-1-5-21-1-2-3-4401'; $turnB4 = 'S-1-5-21-1-2-3-4402'
$turnWake = $backgroundTurnField.GetValue($turnService)
[void]$turnWake.Reset()
Reset-TurnLogLimit
$from = Get-TurnLogLength
$held = Enter-Slot $turnA4
$tries = @()
for ($i = 1; $i -le $turnAfter; $i++) { $tries += ,@((Enter-Slot 'background' 'Background'), (@(Get-TurnKeys $turnService) -join ',')) }
$b4 = Invoke-Turn 'RUN T_Other.ps1' $turnB4
$queue4 = @(Get-TurnKeys $turnService)
Exit-Slot $turnA4
$kept4 = Get-TurnReserved $turnService
$woken = $turnWake.WaitOne(0)
$peekTurn = [int]$peekBackground.Invoke($turnService, @())
$aHealth = Invoke-Turn 'HEALTH' $turnA4
$kept4AfterHealth = Get-TurnReserved $turnService
$b4Kept = Invoke-Turn 'RUN T_Other.ps1' $turnB4
$background4 = Enter-Slot 'background' 'Background'
$kept4AfterTake = Get-TurnReserved $turnService
Exit-Slot 'background' 'Background'
$kept4AfterRun = Get-TurnReserved $turnService
$b4Turn = Invoke-Turn 'RUN T_Other.ps1' $turnB4
$kept4AfterB = Get-TurnReserved $turnService
$a4Turn = Invoke-Turn 'HEALTH' $turnA4
$added = Get-TurnLogAdded $from
Assert-True (@($tries | Where-Object { $_[0] -cne 'ActionRunning' }).Count -eq 0 -and @($tries[0..($turnAfter - 2)] | Where-Object { $_[1] -cne '' }).Count -eq 0 -and $tries[$turnAfter - 1][1] -ceq 'background') "F10: the background check is postponed while the slot is taken and joins the queue after $turnAfter busy tries ($(@($tries | ForEach-Object { "$($_[0])/$($_[1])" }) -join ', '))"
Assert-True ($b4 -ceq 'BUSY' -and ($queue4 -join ',') -ceq "background,$turnB4") "F10: a user refused after the background check joined waits behind it (queue '$($queue4 -join ', ')')"
Assert-True ($kept4 -ceq 'background' -and $woken -and $peekTurn -eq 1) "F10: after the action the slot is kept for the background check and its loop is woken (kept for '$kept4', woken $woken, peek $peekTurn)"
Assert-True ($aHealth -ceq 'BUSY' -and $kept4AfterHealth -ceq 'background' -and $b4Kept -ceq 'BUSY' -and $added -match '\[R37\] Busy: HEALTH request from TEST\\turn refused') "F10: A's HEALTH right after its DONE is BUSY with R37 and does not end the turn of the background check ('$aHealth', kept for '$kept4AfterHealth', '$b4Kept')"
Assert-True ($background4 -ceq 'Taken' -and $kept4AfterTake -ceq '' -and $kept4AfterRun -ceq $turnB4 -and (Test-TurnStarted $b4Turn) -and $kept4AfterB -ceq $turnA4 -and (Test-TurnStarted $a4Turn)) "F10: the turn ends with the take of the background check; then B, then A get the slot ('$background4', '$kept4AfterTake', '$kept4AfterRun', '$b4Turn', '$kept4AfterB', '$a4Turn')"
$held = Enter-Slot $turnA4
$afterRun = Enter-Slot 'background' 'Background'
$queueAfterRun = @(Get-TurnKeys $turnService)
Exit-Slot $turnA4
Assert-True ($afterRun -ceq 'ActionRunning' -and $queueAfterRun.Count -eq 0 -and (Get-TurnReserved $turnService) -ceq '') "F10: after a background run one busy try does not put it in the queue again (queue '$($queueAfterRun -join ', ')')"
[void]$withdrawBackground.Invoke($turnService, @())

# Case 5: a background check that no longer wants the slot (not due, switched off, on battery) gives its turn to the next caller at once
# (WithdrawBackgroundTurn), and its count of busy tries starts again.
$turnA5 = 'S-1-5-21-1-2-3-4501'; $turnB5 = 'S-1-5-21-1-2-3-4502'
$held = Enter-Slot $turnA5
for ($i = 1; $i -le $turnAfter; $i++) { [void](Enter-Slot 'background' 'Background') }
$b5 = Invoke-Turn 'RUN T_Other.ps1' $turnB5
Exit-Slot $turnA5
$kept5 = Get-TurnReserved $turnService
[void]$withdrawBackground.Invoke($turnService, @())
$kept5After = Get-TurnReserved $turnService
$queue5 = @(Get-TurnKeys $turnService)
$b5Turn = Invoke-Turn 'RUN T_Other.ps1' $turnB5
$held = Enter-Slot $turnA5
$oneTry = Enter-Slot 'background' 'Background'
$queue5b = @(Get-TurnKeys $turnService)
Exit-Slot $turnA5
Assert-True ($b5 -ceq 'BUSY' -and $kept5 -ceq 'background' -and $kept5After -ceq $turnB5 -and $queue5.Count -eq 0 -and (Test-TurnStarted $b5Turn)) "F10: WithdrawBackgroundTurn gives the turn of the background check to the next caller ('$kept5' -> '$kept5After', '$b5Turn')"
Assert-True ($oneTry -ceq 'ActionRunning' -and $queue5b.Count -eq 0) "F10: after WithdrawBackgroundTurn the count of busy tries starts again (queue '$($queue5b -join ', ')')"
[void]$withdrawBackground.Invoke($turnService, @())

# Case 6: a caller that does not ask again within TurnEntryExpirySeconds (its window was closed) loses its entry; the entry of the background
# check stays (pinned). A turn that is not used within TurnReservationSeconds goes to the next caller. (The times are moved here instead of
# waiting.)
$turnA6 = 'S-1-5-21-1-2-3-4601'; $turnB6 = 'S-1-5-21-1-2-3-4602'; $turnC6 = 'S-1-5-21-1-2-3-4603'; $turnD6 = 'S-1-5-21-1-2-3-4604'
$held = Enter-Slot $turnA6
foreach ($sid in $turnB6, $turnC6, $turnD6) { [void](Invoke-Turn 'RUN T_Other.ps1' $sid) }
for ($i = 1; $i -le $turnAfter; $i++) { [void](Enter-Slot 'background' 'Background') }
Set-TurnEntryAge $turnService $turnB6 ($entryExpiry + 1)
Set-TurnEntryAge $turnService 'background' ($entryExpiry + 60)
Exit-Slot $turnA6
$kept6 = Get-TurnReserved $turnService
$queue6 = @(Get-TurnKeys $turnService)
$reservedUntilField.SetValue($turnService, [datetime]::UtcNow.AddSeconds(-1))
$a6 = Invoke-Turn 'RUN T_Long.ps1' $turnA6
$kept6b = Get-TurnReserved $turnService
$b6Late = Invoke-Turn 'RUN T_Other.ps1' $turnB6
$queue6b = @(Get-TurnKeys $turnService)
Assert-True ($kept6 -ceq $turnC6 -and ($queue6 -join ',') -ceq "$turnD6,background") "F10: the entry of B ran out, the slot is kept for C; the pinned entry of the background check stays (kept for '$kept6', queue '$($queue6 -join ', ')')"
Assert-True ($a6 -ceq 'BUSY' -and $kept6b -ceq $turnD6 -and $b6Late -ceq 'BUSY' -and ($queue6b -join ',') -ceq "background,$turnA6,$turnB6") "F10: the unused turn of C ran out and went to D; A and B, who ask again, wait at the end ('$a6', kept for '$kept6b', queue '$($queue6b -join ', ')')"
[void]$withdrawBackground.Invoke($turnService, @())
Clear-TurnState $turnService

# Case 7: the queue holds at most TurnQueueMaxLength callers, one entry per SID (a user who asks again keeps its one place). A further caller
# gets BUSY as before; its line says that it has no place, and it is not put in the queue.
Reset-TurnLogLimit
$from = Get-TurnLogLength
$held = Enter-Slot 'S-1-5-21-1-2-3-4700'
for ($i = 1; $i -le $queueMax; $i++) { [void](Invoke-Turn 'RUN T_Other.ps1' ('S-1-5-21-1-2-3-47{0:D2}' -f $i)) }
$again7 = Invoke-Turn 'RUN T_Other.ps1' 'S-1-5-21-1-2-3-4701'
$overflow = Invoke-Turn 'RUN T_Other.ps1' 'S-1-5-21-1-2-3-4799'
$queue7 = @(Get-TurnKeys $turnService)
Exit-Slot 'S-1-5-21-1-2-3-4700'
$added = Get-TurnLogAdded $from
Assert-True ($queue7.Count -eq $queueMax -and $queue7 -notcontains 'S-1-5-21-1-2-3-4799' -and @($queue7 | Select-Object -Unique).Count -eq $queueMax -and $queue7[0] -ceq 'S-1-5-21-1-2-3-4701') "F10: the queue holds $queueMax callers, one entry each; a caller who asks again keeps its place ($($queue7.Count) entries)"
Assert-True ($again7 -ceq 'BUSY' -and $overflow -ceq 'BUSY' -and $added -match "\[R19\] Busy: request for 'T_Other\.ps1' from S-1-5-21-1-2-3-4799 \(TEST\\turn\) refused\. The queue of the slot is full \($queueMax callers wait\); the caller has no place in it\.") "F10: a caller behind a full queue is BUSY and its line says that it has no place ('$overflow')"
Clear-TurnState $turnService

# Case 8 (objection 4 to the second attempt): the background check postponed for the processor load. After BackgroundMaxLoadPostponements
# postponements for the load in a row it starts without the check of the load, so a user who keeps the processor busy cannot postpone it
# for good; on its turn of the queue it starts without the check of the load as well (source text below).
for ($n = 0; $n -le $loadCap + 1; $n++) {
	Assert-True (([bool]$loadCapMethod.Invoke($null, [object[]]@($n))) -eq ($n -ge $loadCap)) "F10: after $n postponements for the processor load the cap is reached = $($n -ge $loadCap)"
}

# Case 9 (objection to the first attempt): a caller whose SID cannot be read had a second key ("user:<name>") next to its own SID and could
# take the slot again under it. Now every request but PING and STATUS is refused with R36 (rate limited, event 4002), also while the slot is
# taken, so such a caller never gets the slot or a place in the queue.
Reset-TurnLogLimit
$turnEvents.Clear()
$from = Get-TurnLogLength
$noSidAnswers = [ordered]@{}
foreach ($request in @('RUN T_Long.ps1', 'APPRETRY 11111111-1111-1111-1111-111111111111', 'HEALTH', 'HEALTH Disk', 'NOPE')) {
	$noSidAnswers[$request] = [string]$processMethod.Invoke($turnService, [object[]]@($request, 'unknown', $null, $false, [long]-1))
}
$added = Get-TurnLogAdded $from
foreach ($request in $noSidAnswers.Keys) {
	Assert-True ($noSidAnswers[$request] -ceq 'ERROR Action is not allowed') "F10: '$request' from a caller without a SID is refused (got '$($noSidAnswers[$request])')"
}
Assert-True (([regex]::Matches($added, '\[R36\] Rejected request from a caller without a readable SID \(unknown\)\.')).Count -eq 5 -and ([regex]::Matches($added, '\[R\d\d\] ')).Count -eq 5) "F10: each refusal is logged with R36 and nothing else ($(([regex]::Matches($added, '\[R\d\d\] ')).Count) lines)"
Assert-True (@($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 5) "F10: each R36 refusal writes the security event 4002 ($(@($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count))"
Assert-True (([string]$processMethod.Invoke($turnService, [object[]]@('PING', 'unknown', $null, $false, [long]-1))) -ceq 'PONG 1.3.0') 'F10: PING still answers a caller without a SID (no slot, no limit per user)'
Assert-True (([string]$processMethod.Invoke($turnService, [object[]]@('STATUS', 'unknown', $null, $false, [long]-1))) -like 'STATUS *') 'F10: STATUS still answers a caller without a SID (it reads the cache only)'
$held = Enter-Slot 'S-1-5-21-1-2-3-4901'
$noSidBusy = [string]$processMethod.Invoke($turnService, [object[]]@('RUN T_Other.ps1', 'unknown', $null, $false, [long]-1))
$noSidQueue = @(Get-TurnKeys $turnService)
Exit-Slot 'S-1-5-21-1-2-3-4901'
Assert-True ($noSidBusy -ceq 'ERROR Action is not allowed' -and $noSidQueue.Count -eq 0 -and (Get-TurnReserved $turnService) -ceq '') "F10: a caller without a SID gets no place in the queue while the slot is taken ('$noSidBusy', queue '$($noSidQueue -join ', ')')"
# A loop of such a caller cannot fill the log: 20 lines a minute.
Reset-TurnLogLimit
$from = Get-TurnLogLength
for ($i = 0; $i -lt 30; $i++) { [void]$processMethod.Invoke($turnService, [object[]]@('RUN T_Long.ps1', 'unknown', $null, $false, [long]-1)) }
$loopLines = ([regex]::Matches((Get-TurnLogAdded $from), '\[R36\] ')).Count
Assert-True ($loopLines -eq 20) "F10: 30 refusals of a caller without a SID write 20 log lines in the minute (got $loopLines)"

# Case 10 (objection 1 to the third attempt): the window asks again every 5 s while it waits for its turn, for up to 130 minutes. Every
# refusal on the path of a turn goes through the rate limit of the rejected requests (MaxRejectedLogsPerWindow lines a minute, the rest is
# counted in one summary line) and writes no event: R19 while an action runs (before, R19 was written without a limit), R06 for HEALTH while
# an action runs, R37 while the free slot is kept for another caller, R38 while a check runs and another caller waits for an action, and R34
# behind a running check. 100 requests of one waiting caller add at most that many lines, so a waiting user cannot rotate SelfXService.log;
# the caller keeps one entry in the queue.
$maxRejectedLines = [int][SelfX.SelfXService].GetField('MaxRejectedLogsPerWindow', $staticFlags).GetValue($null)
$reportRejected = [SelfX.SelfXService].GetMethod('ReportRejectedLogs', $instanceFlags)
Assert-True ($maxRejectedLines -eq 20 -and $null -ne $reportRejected) "F10: the rate limit of rejected requests is $maxRejectedLines lines a minute; ReportRejectedLogs writes the rest as a count"
function Measure-TurnResend([string]$Request, [string]$Sid, [string]$Code) {
	# A count left from an earlier case is written first, so the lines below belong to these 100 requests only.
	[void]$reportRejected.Invoke($turnService, [object[]]@($true))
	Reset-TurnLogLimit
	$from = Get-TurnLogLength
	$busy = 0
	for ($i = 0; $i -lt 100; $i++) { if ((Invoke-Turn $Request $Sid) -ceq 'BUSY') { $busy++ } }
	[void]$reportRejected.Invoke($turnService, [object[]]@($true))
	$lines = @((Get-TurnLogAdded $from) -split "`r`n" | Where-Object { $_ -ne '' })
	return [pscustomobject]@{
		Busy = $busy
		Lines = $lines.Count
		Coded = @($lines | Where-Object { $_ -match "\[$Code\] " }).Count
		Summary = @($lines | Where-Object { $_ -match "Rate limit: $(100 - $maxRejectedLines) further rejected request\(s\) in the last minute were not logged\." }).Count
	}
}
function Test-TurnResend($Result) { return ($Result.Busy -eq 100 -and $Result.Coded -eq $maxRejectedLines -and $Result.Summary -eq 1 -and $Result.Lines -eq ($maxRejectedLines + 1)) }
$turnA10 = 'S-1-5-21-1-2-3-5001'; $turnB10 = 'S-1-5-21-1-2-3-5002'; $turnC10 = 'S-1-5-21-1-2-3-5003'; $turnD10 = 'S-1-5-21-1-2-3-5004'
$turnEvents.Clear()
$held = Enter-Slot $turnA10
$resend19 = Measure-TurnResend 'RUN T_Other.ps1' $turnB10 'R19'
$resend06 = Measure-TurnResend 'HEALTH Disk' $turnD10 'R06'
$queue10 = @(Get-TurnKeys $turnService)
Exit-Slot $turnA10
$resend37 = Measure-TurnResend 'RUN T_Other.ps1' $turnC10 'R37'
Clear-TurnState $turnService
$held = Enter-Slot 'background' 'Background'
$along10 = Enter-Slot $turnA10
[void](Invoke-Turn 'RUN T_Other.ps1' $turnB10)
Exit-Slot $turnA10
$resend38 = Measure-TurnResend 'RUN T_Long.ps1' $turnC10 'R38'
$resend34 = Measure-TurnResend 'HEALTH Disk' $turnD10 'R34'
$queue10b = @(Get-TurnKeys $turnService)
Exit-Slot 'background' 'Background'
Clear-TurnState $turnService
foreach ($case in @(@('R19', $resend19, 'RUN while an action runs'), @('R06', $resend06, 'HEALTH while an action runs'), @('R37', $resend37, 'RUN while the slot is kept for another caller'),
	@('R38', $resend38, 'RUN while a check runs and another caller waits for an action'), @('R34', $resend34, 'HEALTH behind a running check and another caller'))) {
	$r = $case[1]
	Assert-True (Test-TurnResend $r) "F10: 100 requests of a waiting caller ($($case[2])) are BUSY and add $maxRejectedLines lines with $($case[0]) and one count line (BUSY $($r.Busy), lines $($r.Lines), $($case[0]) $($r.Coded), count lines $($r.Summary))"
}
Assert-True (($queue10 -join ',') -ceq "$turnB10,$turnD10" -and ($queue10b -join ',') -ceq "$turnB10,$turnC10,$turnD10") "F10: a caller that asks 100 times keeps one entry in the queue ($($queue10 -join ', ') / $($queue10b -join ', '))"
Assert-True ($along10 -ceq 'Taken' -and @($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 0) "F10: the refusals of a waiting caller write no security event ($(@($turnEvents | Where-Object { [int]$_[0] -eq 4002 }).Count))"

# Case 11 (objection 3 to the third attempt): WithdrawBackgroundTurn removes the entries that ran out before it passes the turn of the
# background check on: the turn goes to C, who still asks, not to B, whose window was closed and whose entry ran out.
$turnA11 = 'S-1-5-21-1-2-3-5101'; $turnB11 = 'S-1-5-21-1-2-3-5102'; $turnC11 = 'S-1-5-21-1-2-3-5103'
$held = Enter-Slot $turnA11
for ($i = 1; $i -le $turnAfter; $i++) { [void](Enter-Slot 'background' 'Background') }
[void](Invoke-Turn 'RUN T_Other.ps1' $turnB11)
[void](Invoke-Turn 'RUN T_Other.ps1' $turnC11)
Exit-Slot $turnA11
$kept11 = Get-TurnReserved $turnService
Set-TurnEntryAge $turnService $turnB11 ($entryExpiry + 1)
[void]$withdrawBackground.Invoke($turnService, @())
$kept11After = Get-TurnReserved $turnService
$queue11 = @(Get-TurnKeys $turnService)
$c11Turn = Invoke-Turn 'RUN T_Other.ps1' $turnC11
Assert-True ($kept11 -ceq 'background' -and $kept11After -ceq $turnC11 -and $queue11.Count -eq 0 -and (Test-TurnStarted $c11Turn)) "F10: the turn of the background check goes to the next caller that still waits, not to an entry that ran out (kept for '$kept11' -> '$kept11After', queue '$($queue11 -join ', ')', '$c11Turn')"
Clear-TurnState $turnService

Assert-True ($turnRunLock.CurrentCount -eq 1 -and $turnHealthLock.CurrentCount -eq 1) 'F10: after all cases both slots are free'
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($turnService, $null)

# Source text: RUN, APPRETRY and HEALTH take and free the slot only through the gate; the check of the turn and the take are one step under
# limitLock; the turn is set before the slot is free; R19, R37 and R38 are rate limited without an event; R36 comes after PING and STATUS and
# before every other request; the background loop uses the same gate, measures the load only while the slot is free and kept for nobody,
# and is woken for its turn.
$turnSource = Get-SelfXServiceSourceText
$turnProcess = $turnSource.Substring($turnSource.IndexOf('string ProcessOneRequest('), $turnSource.IndexOf('static bool IsRetryableAppState(') - $turnSource.IndexOf('string ProcessOneRequest('))
Assert-True ($turnProcess -notmatch 'runLock\.Wait\(|runLock\.Release\(|healthLock\.Release\(' -and ([regex]::Matches($turnProcess, 'TryEnterSlot\(turnKey, SlotKind\.Action, out queueFull\)')).Count -eq 2 -and ([regex]::Matches($turnProcess, 'LeaveSlot\(turnKey, SlotKind\.Action\);')).Count -eq 2) 'F10: RUN and APPRETRY take and free the slot only through TryEnterSlot and LeaveSlot'
Assert-True ($turnProcess -match 'TryEnterSlot\(healthTurnKey, SlotKind\.Health, out healthQueueFull\)' -and $turnProcess -match 'finally\s*\{\s*healthWaiting\.Release\(\);\s*healthSlot = FinishHealthWait\(healthTurnKey, acquired\);\s*\}' -and $turnProcess -match 'finally\s*\{\s*LeaveSlot\(healthTurnKey, SlotKind\.Health\);') 'F10: HEALTH passes the same gate, ends its wait through FinishHealthWait and frees the slot through LeaveSlot'
$enterBody = $turnSource.Substring($turnSource.IndexOf('SlotResult TryEnterSlot('), $turnSource.IndexOf('SlotResult FinishHealthWait(') - $turnSource.IndexOf('SlotResult TryEnterSlot('))
Assert-True ($enterBody.IndexOf('lock (limitLock)') -ge 0 -and $enterBody.IndexOf('lock (limitLock)') -lt $enterBody.IndexOf('turnReservedFor != null') -and $enterBody.IndexOf('turnReservedFor != null') -lt $enterBody.IndexOf('slot.Wait(0)') -and $enterBody -match 'if \(string\.Equals\(actionHolder, key, StringComparison\.Ordinal\) \|\| string\.Equals\(healthHolder, key, StringComparison\.Ordinal\)\) return result;') 'F10: the check of the turn and the take of the slot are one step under limitLock; a holder of the action slot or the health slot is never put in the queue'
# Objection 2 to the third attempt: a running check refuses an action (R38) only while another caller waits in the queue for an action
# before it; otherwise the action takes the run slot next to the check, as before F10.
Assert-True ($enterBody -match 'else if \(healthLock\.CurrentCount == 0 && \(kind != SlotKind\.Action \|\| HasActionTurnBeforeLocked\(key\)\)\) result = SlotResult\.HealthRunning;' -and $enterBody -match 'queueFull = !QueueTurnLocked\(key, now, false, kind == SlotKind\.Action\);') 'F10: R38 only while another caller waits for an action before the caller; only a refused RUN or APPRETRY marks its entry as waiting for an action'
# Objection 3 to the third attempt: WithdrawBackgroundTurn removes the entries that ran out before it passes the turn on.
$withdrawBody = $turnSource.Substring($turnSource.IndexOf('void WithdrawBackgroundTurn()'), $turnSource.IndexOf('void PruneTurnsLocked(') - $turnSource.IndexOf('void WithdrawBackgroundTurn()'))
Assert-True ($withdrawBody.IndexOf('PruneTurnsLocked(now);') -gt 0 -and $withdrawBody.IndexOf('PruneTurnsLocked(now);') -lt $withdrawBody.IndexOf('ReserveForFirstLocked(now);')) 'F10: WithdrawBackgroundTurn removes the entries that ran out before it keeps the slot for the next caller'
# Objection 1 to the third attempt: no refusal is written without the rate limit; R19 is rate limited without an event like R37 and R38.
$refuseBody = [regex]::Match($turnSource, '(?s)string Refuse\(string reasonCode, string answer, string message, RefusalLog log[^)]*\)\s*\{.*?\r?\n        \}').Value
Assert-True ($turnSource -notmatch 'RefusalLog\.Busy' -and $refuseBody -match 'LogRejected\(line, log == RefusalLog\.Rejected \? eventId : 0, eventText\);' -and $refuseBody -notmatch '\bLog\(line\)' -and $turnSource -match 'Refuse\(ReasonRunSlotBusy, "BUSY", [^;]*RefusalLog\.Quiet\);') 'F10: every refusal goes through LogRejected (no RefusalLog.Busy); R19 is rate limited without an event'
$leaveBody = $turnSource.Substring($turnSource.IndexOf('void LeaveSlot('), $turnSource.IndexOf('int PeekBackgroundSlot()') - $turnSource.IndexOf('void LeaveSlot('))
Assert-True ($leaveBody.IndexOf('lock (limitLock)') -ge 0 -and $leaveBody.IndexOf('ReserveForFirstLocked(now);') -gt $leaveBody.IndexOf('lock (limitLock)') -and $leaveBody.IndexOf('ReserveForFirstLocked(now);') -lt $leaveBody.IndexOf('slot.Release();')) 'F10: the turn is set before the slot is free (nobody can take it in between)'
Assert-True ($turnSource -match 'Refuse\(ReasonTurnOfAnother, "BUSY", [^;]*RefusalLog\.Quiet\);' -and $turnSource -match 'Refuse\(ReasonActionWaitsForHealth, "BUSY", [^;]*RefusalLog\.Quiet\);' -and ([regex]::Matches($turnProcess, 'RefuseActionSlot\(slot, queueFull, ')).Count -eq 2) 'F10: R37 and R38 answer BUSY and go through the rate limit without an event'
$sidCheck = $turnProcess.IndexOf('if (!IsCallerSidKnown(callerSid))')
Assert-True ($sidCheck -gt $turnProcess.IndexOf('return GetStatusResponse();') -and $sidCheck -lt $turnProcess.IndexOf('Match healthMatch = HealthRequestPattern.Match(request);') -and $turnProcess -match 'if \(!IsCallerSidKnown\(callerSid\)\)\s*\{\s*return Refuse\(ReasonCallerWithoutSid, "ERROR Action is not allowed", [^;]*RefusalLog\.Rejected\);') 'F10: R36 comes after PING and STATUS and before HEALTH, APPRETRY and RUN, rate limited with event 4002'
Assert-True ($turnSource -notmatch '"user:"' -and $turnSource -match 'static string LimitKey\(string callerSid\)') 'F10: the limits per user have no key by name (no "user:" fallback)'
$turnLoop = [regex]::Match($turnSource, '(?s)void BackgroundLoop\(\).*?\r?\n        \}').Value
Assert-True ($turnLoop -match 'TryEnterSlot\(BackgroundTurnKey, SlotKind\.Background, out queueFull\)' -and $turnLoop -match 'finally \{ LeaveSlot\(BackgroundTurnKey, SlotKind\.Background\); \}' -and $turnLoop -notmatch 'healthLock\.|runLock\.' -and $turnLoop -match 'WaitHandle\.WaitAny\(new WaitHandle\[\] \{ stopEvent, backgroundTurn \}, wait\) == 0\) return;') 'F10: the background loop takes the slot through the gate and is woken by backgroundTurn'
Assert-True ($turnLoop -match '(?s)if \(slotState == 0 && settings\.MaxCpuPercent < 100\)\s*\{\s*if \(IsBackgroundLoadCapReached\(backgroundLoadPostponements\)\).*?int cpu = GetCpuPercent\(\);' -and ([regex]::Matches($turnLoop, 'GetCpuPercent\(\)')).Count -eq 1 -and ([regex]::Matches($turnLoop, 'WithdrawBackgroundTurn\(\);')).Count -eq 4) 'F10: the processor load is measured only while the slot is free and kept for nobody and below the cap; the background check withdraws its turn when it does not want the slot'
# The window connects at the level Identification, at which the service can read the SID (an Anonymous client would be refused, R36).
Assert-True ($turnClientText -match "NamedPipeClientStream\('\.', \`$PipeName, \[System\.IO\.Pipes\.PipeDirection\]::InOut,\s*\[System\.IO\.Pipes\.PipeOptions\]::None, \[System\.Security\.Principal\.TokenImpersonationLevel\]::Identification\)") 'F10: the window connects at the impersonation level Identification (the service reads its SID)'

# --- TerminalServer_Health: HEALTH and STATUS in the mode TerminalServer (Off = nobody, AdminOnly = elevated administrators) ---------
$accessMethod = [SelfX.SelfXService].GetMethod('GetHealthAccess', $staticFlags)
Assert-True ($null -ne $accessMethod) 'TerminalServer_Health: the service has the access check'
foreach ($case in @(
	@($false, 'Off', 'Everyone'), @($false, 'AdminOnly', 'Everyone'), @($false, $null, 'Everyone'),
	@($true, '', 'Off'), @($true, 'Off', 'Off'), @($true, 'AdminOnly', 'AdminOnly'), @($true, ' adminonly ', 'AdminOnly'),
	@($true, 'Everyone', 'Off'), @($true, $null, 'Off'))) {
	$result = "$($accessMethod.Invoke($null, [object[]]@([bool]$case[0], $case[1])))"
	Assert-True ($result -ceq $case[2]) "TerminalServer_Health: terminal server $($case[0]), value '$($case[1])' = $($case[2]) (got $result)"
}
function Invoke-EnvRaw([string]$Request, [bool]$Admin) {
	return [string]$processMethod.Invoke($envService, [object[]]@($Request, 'TEST\user', 'S-1-5-21-1-2-3-1001', $Admin, [long]-1))
}
foreach ($mode in @(
	@($true, '<GUI_Config />', 'TerminalServer without TerminalServer_Health (= Off)', $false, $false),
	@($true, '<GUI_Config><TerminalServer_Health>Off</TerminalServer_Health></GUI_Config>', 'TerminalServer, Off', $false, $false),
	@($true, '<GUI_Config><TerminalServer_Health>Everyone</TerminalServer_Health></GUI_Config>', 'TerminalServer, invalid value (= Off)', $false, $false),
	@($true, '<GUI_Config><TerminalServer_Health>AdminOnly</TerminalServer_Health></GUI_Config>', 'TerminalServer, AdminOnly', $false, $true),
	@($true, '<GUI_Config><Environment_Mode>Client</Environment_Mode><TerminalServer_Health>Off</TerminalServer_Health></GUI_Config>', 'TerminalServer with an old Environment_Mode Client (= TerminalServer, Off)', $false, $false),
	@($false, '<GUI_Config><TerminalServer_Health>Off</TerminalServer_Health></GUI_Config>', 'Client (TerminalServer_Health does not apply)', $true, $true),
	@($false, '<GUI_Config><TerminalServer_Health>Off', 'Client with an unreadable Tool_Config.xml', $true, $true),
	@($true, '<GUI_Config><TerminalServer_Health>AdminOnly', 'TerminalServer with an unreadable Tool_Config.xml (= Off)', $false, $false))) {
	Set-EnvTerminalServer $mode[0]
	Set-EnvConfig $mode[1]
	$mode = @($mode[1], $mode[2], $mode[3], $mode[4])
	foreach ($admin in $false, $true) {
		$allowed = if ($admin) { $mode[3] } else { $mode[2] }
		$who = if ($admin) { 'an elevated administrator' } else { 'a user' }
		$status = Invoke-EnvRaw 'STATUS' $admin
		$health = Invoke-EnvRaw 'HEALTH' $admin
		$single = Invoke-EnvRaw 'HEALTH Disk' $admin
		if ($allowed) {
			Assert-True ($status -like 'STATUS *' -and $health -ceq 'ERROR Health collector not installed' -and $single -ceq 'ERROR Health collector not installed') "$($mode[1]): $who gets STATUS and HEALTH (STATUS '$($status.Substring(0, [Math]::Min(30, $status.Length)))', HEALTH '$health', '$single')"
		} else {
			Assert-True ($status -ceq 'UNAVAILABLE TerminalServer' -and $health -ceq 'UNAVAILABLE TerminalServer' -and $single -ceq 'UNAVAILABLE TerminalServer') "$($mode[1]): $who gets no device status (STATUS '$status', HEALTH '$health', '$single')"
		}
	}
}
# The log of the earlier requests may already be at its limit of 20 lines per minute, so the source is checked: the refusal goes through
# Refuse with RefusalLog.Rejected (the rate-limited LogRejected).
Assert-True ($sourceText -match 'Refuse\(ReasonHealthUnavailable, HealthUnavailableResponse,\s+"HEALTH request from " \+ user \+ " refused: the device status is not available[^;]+RefusalLog\.Rejected\);') 'TerminalServer_Health: a refused HEALTH request is logged through the rate-limited LogRejected (Refuse, R02)'
$loopStart = $sourceText.IndexOf('void BackgroundLoop()')
$loop = $sourceText.Substring($loopStart, $sourceText.IndexOf('int ReadLogRetentionDays()') - $loopStart)
$offAt = $loop.IndexOf('ReadHealthAccess() == HealthAccess.Off')
Assert-True ($offAt -gt 0 -and $offAt -lt $loop.IndexOf('RunScript(healthScript') -and $loop.IndexOf('CleanupLogs()') -lt $offAt) 'TerminalServer_Health Off: the background loop runs no check, the log housekeeping still runs'
Assert-True ($sourceText.IndexOf('if (!IsHealthAllowed(callerIsAdmin)) return HealthUnavailableResponse;') -lt $sourceText.IndexOf('return GetStatusResponse();')) 'TerminalServer_Health: STATUS is checked before the cache is read'

# Report housekeeping: only old DeviceLogs-* files in SID-named folders are deleted, empty SID folders are removed.
$reportRoot = Join-Path $dataRoot 'Reports'
$sidOld = Join-Path $reportRoot 'S-1-5-21-1-2-3-1001'
$sidNew = Join-Path $reportRoot 'S-1-5-21-1-2-3-1002'
$other = Join-Path $reportRoot 'NotASid'
New-Item -ItemType Directory -Path $sidOld, $sidNew, $other -Force | Out-Null
$old = (Get-Date).AddDays(-8)
$oldReport = Join-Path $sidOld 'DeviceLogs-PC-20260101-000000.txt'
$oldZip = Join-Path $sidOld 'DeviceLogs-PC-20260101-000000.zip'
$oldOther = Join-Path $sidOld 'Notes.txt'
$newReport = Join-Path $sidNew 'DeviceLogs-PC-20260102-000000.txt'
$otherOld = Join-Path $other 'DeviceLogs-PC-20260101-000000.txt'
foreach ($file in $oldReport, $oldZip, $oldOther, $newReport, $otherOld) { Set-Content -LiteralPath $file -Value 'x' }
foreach ($file in $oldReport, $oldZip, $oldOther, $otherOld) { (Get-Item -LiteralPath $file).LastWriteTime = $old }
$reportService = New-Object SelfX.SelfXService(('SelfX.ReportTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
$deleted = $reportService.CleanupReports()
Assert-True ($deleted -eq 2) "Reports: two old report files are deleted (got $deleted)"
Assert-True (-not (Test-Path -LiteralPath $oldReport)) 'Reports: the old .txt report is deleted'
Assert-True (-not (Test-Path -LiteralPath $oldZip)) 'Reports: the old .zip report is deleted'
Assert-True (Test-Path -LiteralPath $oldOther) 'Reports: a file that is no report stays'
Assert-True (Test-Path -LiteralPath $sidOld) 'Reports: a folder with a remaining file stays'
Assert-True (Test-Path -LiteralPath $newReport) 'Reports: a recent report stays'
Assert-True (Test-Path -LiteralPath $otherOld) 'Reports: a folder that is no SID folder is not touched'
Remove-Item -LiteralPath $oldOther -Force
[void]$reportService.CleanupReports()
Assert-True (-not (Test-Path -LiteralPath $sidOld)) 'Reports: an empty SID folder is removed'
Assert-True (Test-Path -LiteralPath $sidNew) 'Reports: the folder with a recent report stays'

# F27: the report housekeeping never waits for good. A user who holds an own old report with a read-handle oplock (FSCTL_REQUEST_OPLOCK,
# read and handle caching, share read/write/delete, never acknowledged) can make its delete wait, and a user who holds the own folder
# without sharing made the listing fail and ended the run. Every folder of a user is cleaned on a thread of its own with a time limit (here
# 5 s through reportFolderLimitForTest instead of ReportFolderTimeLimitSeconds): the folders after the held ones are cleaned, a later run
# while the oplock is still held leaves only that folder (at once) and cleans the others, and the waiting thread ends when the oplock is
# released. Whether Windows makes the delete wait is written out: a housekeeping that does not wait is fine too. Only files of the test.
Assert-True ($loop.Contains('StartReportHousekeeping();') -and -not $loop.Contains('CleanupReports();') -and $sourceText.Contains('const int ReportFolderTimeLimitSeconds = 60;')) 'F27: the background loop only starts the report housekeeping on a thread of its own (time limit 60 s per folder) and never waits for it'
if (-not ('SelfXPipeTestOplock' -as [type])) {
	Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXPipeTestOplock
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle handle, uint code, IntPtr input, uint inputSize, IntPtr output, uint outputSize, IntPtr returned, IntPtr overlapped);
    // Existing file: GENERIC_READ, share read/write/delete, OPEN_EXISTING, FILE_FLAG_OVERLAPPED; FSCTL_REQUEST_OPLOCK with
    // OPLOCK_LEVEL_CACHE_READ and _HANDLE. 997 = the oplock is held. The buffers stay allocated: Windows writes into them when it breaks.
    public static SafeFileHandle HoldReadHandle(string path, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, 0x80000000, 7, IntPtr.Zero, 3, 0x40000000, IntPtr.Zero);
        if (handle.IsInvalid) { error = Marshal.GetLastWin32Error(); return handle; }
        IntPtr pending = Marshal.AllocHGlobal(64), input = Marshal.AllocHGlobal(12), output = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) { Marshal.WriteByte(pending, i, 0); Marshal.WriteByte(output, i, 0); }
        Marshal.WriteInt16(input, 0, 1); Marshal.WriteInt16(input, 2, 12); Marshal.WriteInt32(input, 4, 3); Marshal.WriteInt32(input, 8, 1);
        error = DeviceIoControl(handle, 0x00090240, input, 12, output, 24, IntPtr.Zero, pending) ? 0 : Marshal.GetLastWin32Error();
        return handle;
    }
    // Existing folder: FILE_LIST_DIRECTORY, no sharing, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS.
    public static SafeFileHandle HoldFolder(string path)
    {
        return CreateFileW(path, 1, 0, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero);
    }
}
'@
}
$f27Service = New-Object SelfX.SelfXService(('SelfX.ReportTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
$f27LimitField = [SelfX.SelfXService].GetField('reportFolderLimitForTest', $instanceFlags)
$f27WaitingField = [SelfX.SelfXService].GetField('reportFoldersWaiting', $instanceFlags)
$f27LockField = [SelfX.SelfXService].GetField('reportFolderLock', $instanceFlags)
Assert-True ($null -ne $f27LimitField -and $null -ne $f27WaitingField -and $null -ne $f27LockField) 'F27: the service has the time limit per folder and the list of folders whose thread still waits'
$f27LimitField.SetValue($f27Service, [Nullable[TimeSpan]][TimeSpan]::FromSeconds(5))
function Test-F27Waiting([string]$Name) {
	$lockObject = $f27LockField.GetValue($f27Service)
	[System.Threading.Monitor]::Enter($lockObject)
	try { return $f27WaitingField.GetValue($f27Service).Contains($Name) } finally { [System.Threading.Monitor]::Exit($lockObject) }
}
# In the order of the listing: the report held with the oplock, the folder held without sharing, then a folder with an old and an old
# read-only report.
$f27Held = Join-Path $reportRoot 'S-1-5-21-1-2-3-2001'
$f27Busy = Join-Path $reportRoot 'S-1-5-21-1-2-3-2002'
$f27After = Join-Path $reportRoot 'S-1-5-21-1-2-3-2003'
New-Item -ItemType Directory -Path $f27Held, $f27Busy, $f27After -Force | Out-Null
$f27HeldReport = Join-Path $f27Held 'DeviceLogs-PC-20260101-000000.txt'
$f27BusyReport = Join-Path $f27Busy 'DeviceLogs-PC-20260101-000000.zip'
$f27AfterReport = Join-Path $f27After 'DeviceLogs-PC-20260101-000000.txt'
$f27ReadOnly = Join-Path $f27After 'DeviceLogs-PC-20260101-000001.zip'
foreach ($file in $f27HeldReport, $f27BusyReport, $f27AfterReport, $f27ReadOnly) { Set-Content -LiteralPath $file -Value 'x'; (Get-Item -LiteralPath $file).LastWriteTime = $old }
(Get-Item -LiteralPath $f27ReadOnly).IsReadOnly = $true
$f27Error = 0
$f27Hold = [SelfXPipeTestOplock]::HoldReadHandle($f27HeldReport, [ref]$f27Error)
$f27Folder = [SelfXPipeTestOplock]::HoldFolder($f27Busy)
$f27Waits = $false
try {
	Assert-True ($f27Error -eq 997 -and -not $f27Folder.IsInvalid) "F27: setup, the read-handle oplock on the old report and the folder without sharing are held ($f27Error)"
	$f27Watch = [Diagnostics.Stopwatch]::StartNew()
	$f27First = $f27Service.CleanupReports()
	$f27Seconds = $f27Watch.Elapsed.TotalSeconds
	$f27Waits = Test-F27Waiting 'S-1-5-21-1-2-3-2001'
	Write-Output "F27: the delete of a report with a read-handle oplock $(if ($f27Waits) { 'waits: the folder is left' } else { 'does not wait' }) ($([math]::Round($f27Seconds, 1)) s)."
	Assert-True ($f27Seconds -lt 30 -and $f27First -ge 1) "F27: the housekeeping ends after the time limit per folder while a delete waits ($([math]::Round($f27Seconds, 1)) s, deleted $f27First)"
	Assert-True (-not (Test-Path -LiteralPath $f27AfterReport)) 'F27: the old report of a folder after the held ones is deleted'
	Assert-True (Test-Path -LiteralPath $f27ReadOnly) 'F27: an old read-only report stays (DeleteFile did not delete it before either)'
	Assert-True (Test-Path -LiteralPath $f27BusyReport) 'F27: a folder held without sharing is left without ending the run'
	Assert-True (Test-Path -LiteralPath $newReport) 'F27: a recent report stays'
	# A later run while both holds are still in place: a new old report in another folder is deleted with its folder.
	$f27Later = Join-Path $reportRoot 'S-1-5-21-1-2-3-2004'
	New-Item -ItemType Directory -Path $f27Later -Force | Out-Null
	$f27LaterReport = Join-Path $f27Later 'DeviceLogs-PC-20260103-000000.zip'
	Set-Content -LiteralPath $f27LaterReport -Value 'x'
	(Get-Item -LiteralPath $f27LaterReport).LastWriteTime = $old
	$f27Watch.Restart()
	$f27Second = $f27Service.CleanupReports()
	$f27Seconds = $f27Watch.Elapsed.TotalSeconds
	Assert-True ($f27Second -eq 1 -and -not (Test-Path -LiteralPath $f27Later)) "F27: a later run while the holds are in place cleans the other folders (old report and empty folder gone; deleted $f27Second)"
	if ($f27Waits) {
		Assert-True ((Test-F27Waiting 'S-1-5-21-1-2-3-2001') -and $f27Seconds -lt 4) "F27: the later run leaves the folder whose delete still waits at once, without a second thread there ($([math]::Round($f27Seconds, 1)) s)"
		Assert-True ([IO.File]::ReadAllText((Join-Path $logDirectory 'SelfXService.log')) -match 'Report housekeeping: 1 folder\(s\) of users left for a later day') 'F27: the audit log names the number of folders that were left (one line per run)'
	}
} finally {
	$f27Hold.Dispose()
	$f27Folder.Dispose()
}
# The holds end: the waiting thread deletes the report and frees the folder; the next run cleans what was left.
$f27End = [Diagnostics.Stopwatch]::StartNew()
while ((Test-F27Waiting 'S-1-5-21-1-2-3-2001') -and $f27End.Elapsed.TotalSeconds -lt 20) { Start-Sleep -Milliseconds 100 }
Assert-True (-not (Test-F27Waiting 'S-1-5-21-1-2-3-2001')) 'F27: when the oplock is released, the waiting thread ends and frees the folder for later runs'
[void]$f27Service.CleanupReports()
Assert-True (-not (Test-Path -LiteralPath $f27HeldReport) -and -not (Test-Path -LiteralPath $f27Busy)) 'F27: without the holds the next run cleans both folders that were held (reports and folders gone)'

# --- Event log SelfX: fields as separate insertion strings, cleaning, SID setting, health changes, rate limits ---------------------
# Test instances collect the entries in the field eventsForTest instead of writing to the Windows event log (nothing is registered).
Assert-True ($sourceText.Contains('const string EventLogName = "SelfX";') -and $sourceText.Contains('const string EventSourceName = "SelfXService";')) 'Event log: own log SelfX with the source SelfXService'
Assert-True ($sourceText.Contains('AutoLog = false;') -and -not $sourceText.Contains('AutoLog = true;')) 'Event log: AutoLog is off (it would write to the Application log)'
Assert-True (-not $sourceText.Contains('this.EventLog.WriteEntry')) 'Event log: nothing is written through the Application log of ServiceBase any more'
Assert-True ($sourceText.Contains('eventLog.WriteEvent(new EventInstance(id, 0, type), fields);')) 'Event log: entries are written with separate insertion strings (EventInstance)'
Assert-True (-not ($sourceText -match 'const int \w+ = 4009;')) 'Event log: the ID 4009 is not used again'
$evService = New-Object SelfX.SelfXService(('SelfX.EventTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
$evConfig = Join-Path $dataRoot 'EventConfig'
New-Item -ItemType Directory -Path $evConfig -Force | Out-Null
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($evService, $evConfig)
$evList = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($evService, $evList)
$evClock = [SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags)
$evNow = [datetime]::new(2026, 11, 28, 10, 0, 0, [DateTimeKind]::Utc)
$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
$writeRecord = [SelfX.SelfXService].GetMethod('WriteEventRecord', $instanceFlags)
$securityEvent = [SelfX.SelfXService].GetMethod('SecurityEvent', $instanceFlags)
$startScript = [SelfX.SelfXService].GetMethod('StartScript', $instanceFlags)
$cleanField = [SelfX.SelfXService].GetMethod('CleanEventField', $staticFlags)
$findChanges = [SelfX.SelfXService].GetMethod('FindHealthErrorChanges', $staticFlags)
$reportChanges = [SelfX.SelfXService].GetMethod('ReportHealthChanges', $instanceFlags)
Assert-True ($null -ne $writeRecord -and $null -ne $startScript -and $null -ne $cleanField -and $null -ne $findChanges -and $null -ne $reportChanges) 'Event log: the service has the event functions'
function Get-TestEvents([int]$Id) { return @($evList | Where-Object { [int]$_[0] -eq $Id }) }
function Clear-TestEvents { $evList.Clear() }
function Set-EventConfig([string]$Text) { Set-Content -LiteralPath (Join-Path $evConfig 'Tool_Config.xml') -Value $Text }

# Cleaning of one field: control characters and separators are removed, '%' becomes '_', empty = '-', length limit.
foreach ($case in @(
	@($null, 256, '-', 'null'), @('', 256, '-', 'empty'), @("   ", 256, '-', 'only spaces'),
	@("a`r`nb`tc", 256, 'abc', 'CR, LF and tab'), @("x$([char]0x2028)y$([char]0x2029)z$([char]0x85)", 256, 'xyz', 'Unicode line and paragraph separators'),
	@("$([char]0)n$([char]0x1b)[31m", 256, 'n[31m', 'NUL and escape'), @('%%1234 and %1', 256, '__1234 and _1', 'parameter references'),
	@(('A' * 300), 256, ('A' * 256), 'longer than the limit'), @('Disk C:', 256, 'Disk C:', 'a normal value'))) {
	$value = if ($null -eq $case[0]) { $null } else { [string]$case[0] }
	$result = [string]$cleanField.Invoke($null, [object[]]@($value, [int]$case[1]))
	Assert-True ($result -ceq $case[2]) "Event log: cleaning of $($case[3]) gives '$($case[2])' (got '$result')"
}

# A security event has one field (the fixed text); a test instance writes also outside the Service Control Manager.
Clear-TestEvents
[void]$securityEvent.Invoke($evService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, "A request was rejected.`r`nInjected line"))
$entry = @(Get-TestEvents 4002)
Assert-True ($entry.Count -eq 1 -and @($entry[0][2]).Count -eq 1) 'Event log: a security event has exactly one field'
Assert-True ($entry.Count -eq 1 -and [string]$entry[0][2][0] -ceq 'A request was rejected.Injected line') 'Event log: the message of a security event is cleaned (no line break)'
$plain = New-Object SelfX.SelfXService(('SelfX.EventPlain.' + [guid]::NewGuid().ToString('N')), $logDirectory)
$plainError = $null
try { [void]$securityEvent.Invoke($plain, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'x')) } catch { $plainError = $_ }
Assert-True ($null -eq $plainError) 'Event log: outside the Service Control Manager (console, tests) nothing is written and nothing fails'

# System actions through the real start path with small scripts in a temporary folder (pwsh of this test; nothing is changed).
$evScripts = Join-Path $dataRoot 'EventScripts'
New-Item -ItemType Directory -Path $evScripts -Force | Out-Null
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_Ok.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_Fail.ps1') -Value 'exit 3'
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_Slow.ps1') -Value 'Start-Sleep -Seconds 30'
$pwshPath = [string](Get-Process -Id $PID).Path
# The working directory of an action is the scripts folder of the instance.
[SelfX.SelfXService].GetField('scriptsRoot', $instanceFlags).SetValue($evService, [string]$evScripts)
# Run ID of the service (protocol 1.3.0): an action answers "DONE <code> <run id>" or "TIMEOUT <run id>".
$runIdRx = '[23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}'
function Test-Done([string]$Answer, [string]$Code) { return ($Answer -cmatch ('^DONE ' + [regex]::Escape($Code) + ' ' + $runIdRx + '\z')) }
function Get-RunId([string]$Answer) { if ($Answer -cmatch (' (' + $runIdRx + ')\z')) { return $Matches[1] } return '' }
function Invoke-EventScript([string]$Name, [int]$Timeout = 60, [string]$Sid = 'S-1-5-21-1-2-3-1001', [bool]$Admin = $false) {
	return [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts $Name), $Name, [int]$Timeout, 'TEST\user', $false, '', $Sid, $false, $Admin, $null, $null))
}
Set-EventConfig '<GUI_Config />'
Clear-TestEvents
$answer = Invoke-EventScript 'Ev_Ok.ps1'
$started = @(Get-TestEvents 4010)
$succeeded = @(Get-TestEvents 4011)
Assert-True (Test-Done $answer '0') "Event log: the test script ends with DONE 0 and a run ID (got '$answer')"
$okRunId = Get-RunId $answer
# The run ID is a new last field; the older fields keep their number and order (4010: 4, 4011 and 4012: 6).
Assert-True ($started.Count -eq 1 -and @($started[0][2]).Count -eq 5) 'Event log: 4010 (started) has 5 fields (4 as before and the run ID)'
Assert-True ($started.Count -eq 1 -and [string]$started[0][2][0] -ceq 'A SelfX action was started as SYSTEM.' -and [string]$started[0][2][1] -ceq 'Ev_Ok.ps1' -and [string]$started[0][2][2] -ceq '-' -and [string]$started[0][2][3] -ceq 'False') 'Event log: 4010 = message, script, SID (- without the setting), elevated'
Assert-True ($started.Count -eq 1 -and $okRunId -ne '' -and [string]$started[0][2][4] -ceq $okRunId) "Event log: the last field of 4010 is the run ID of the answer ($okRunId)"
Assert-True ($succeeded.Count -eq 1 -and @($succeeded[0][2]).Count -eq 7) 'Event log: 4011 (succeeded) has 7 fields (6 as before and the run ID)'
Assert-True ($succeeded.Count -eq 1 -and "$($succeeded[0][1])" -eq 'Information' -and [string]$succeeded[0][2][0] -ceq 'A SelfX action as SYSTEM ended successfully.' -and [string]$succeeded[0][2][1] -ceq 'Ev_Ok.ps1' -and [string]$succeeded[0][2][2] -ceq 'ExitCode' -and [string]$succeeded[0][2][3] -ceq '0' -and [string]$succeeded[0][2][4] -match '^\d+$' -and [string]$succeeded[0][2][5] -ceq '-') 'Event log: 4011 = message, script, ExitCode, 0, seconds, SID'
Assert-True ($succeeded.Count -eq 1 -and [string]$succeeded[0][2][6] -ceq $okRunId) 'Event log: the last field of 4011 is the run ID of the answer'
Assert-True (@(Get-TestEvents 4012).Count -eq 0) 'Event log: no 4012 for a successful action'
Clear-TestEvents
$runOffset = if (Test-Path -LiteralPath (Join-Path $logDirectory 'SelfXService.log')) { (Get-Item -LiteralPath (Join-Path $logDirectory 'SelfXService.log')).Length } else { 0 }
$answer = Invoke-EventScript 'Ev_Fail.ps1'
$failed = @(Get-TestEvents 4012)
$failRunId = Get-RunId $answer
Assert-True ((Test-Done $answer '3') -and $failed.Count -eq 1 -and @($failed[0][2]).Count -eq 7) 'Event log: 4012 (failed) has 7 fields (6 as before and the run ID)'
Assert-True ($failed.Count -eq 1 -and "$($failed[0][1])" -eq 'Warning' -and [string]$failed[0][2][0] -ceq 'A SelfX action as SYSTEM failed.' -and [string]$failed[0][2][1] -ceq 'Ev_Fail.ps1' -and [string]$failed[0][2][2] -ceq 'ExitCode' -and [string]$failed[0][2][3] -ceq '3' -and [string]$failed[0][2][5] -ceq '-') 'Event log: 4012 for an exit code other than 0 = Warning with the exit code'
Assert-True ($failed.Count -eq 1 -and [string]$failed[0][2][6] -ceq $failRunId) 'Event log: the last field of 4012 is the run ID of the answer'
Assert-True ($okRunId -ne '' -and $failRunId -ne '' -and $okRunId -cne $failRunId) "Run ID: two runs have different run IDs ($okRunId, $failRunId)"
# The same run ID in the start and the end line of SelfXService.log, with the times of the process start and the run time.
$runLogText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes((Join-Path $logDirectory 'SelfXService.log')))
$runLogText = $runLogText.Substring([Math]::Min([int]$runOffset, $runLogText.Length))
Assert-True ($runLogText -match ("Start 'Ev_Fail\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user \(timeout 60 s, run " + $failRunId + "\)\.")) 'Run ID: the start line of the log has the run ID of the answer'
Assert-True ($runLogText -match ("End 'Ev_Fail\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user: DONE 3 after \d+ s \(run " + $failRunId + ", process start \d+ ms, run time \d+ ms\)\.")) 'Run ID: the end line of the log has the run ID, the process start and the run time in milliseconds'
# The ticket of the window gets the same run ID through the client (ConvertFrom-SelfXActionResponse, New-SelfXTicket).
. (Join-Path $PSScriptRoot 'Sources\SelfXServiceClient.ps1')
. (Join-Path $PSScriptRoot 'Sources\TicketMail.ps1')
$parsed = ConvertFrom-SelfXActionResponse -Response $answer
$ticketBody = (New-SelfXTicket -DeviceName 'PC-1' -RunId $parsed.RunId).Body
Assert-True ($parsed.Status -ceq 'Failed' -and $parsed.ExitCode -eq 3 -and $parsed.RunId -ceq $failRunId) 'Run ID: the client reads exit code and run ID from the answer'
Assert-True ($ticketBody -match ('(?m)^Run ID: ' + $failRunId + '\r?$')) 'Run ID: the ticket has the same run ID as the answer, the log and event 4012'
Clear-TestEvents
$answer = Invoke-EventScript 'Ev_Slow.ps1' 1
$failed = @(Get-TestEvents 4012)
Assert-True (($answer -cmatch ('^TIMEOUT ' + $runIdRx + '\z')) -and $failed.Count -eq 1 -and "$($failed[0][1])" -eq 'Error' -and [string]$failed[0][2][2] -ceq 'Timeout' -and [string]$failed[0][2][3] -ceq '-' -and [string]$failed[0][2][6] -ceq (Get-RunId $answer)) "Event log: 4012 for a timeout = Error, result Timeout, no exit code; answer TIMEOUT with the run ID (got '$answer')"
# The times of the checks of RunScript go into the start line.
$runOffset = (Get-Item -LiteralPath (Join-Path $logDirectory 'SelfXService.log')).Length
$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Ev_Ok.ps1'), 'Ev_Ok.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, 'file check 7 ms'))
$runLogText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes((Join-Path $logDirectory 'SelfXService.log')))
$runLogText = $runLogText.Substring([Math]::Min([int]$runOffset, $runLogText.Length))
Assert-True ($runLogText -match ("Start 'Ev_Ok\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user \(timeout 60 s, run " + (Get-RunId $answer) + ", file check 7 ms\)\.") -and $runLogText -match ("run " + (Get-RunId $answer) + ", file check 7 ms, process start \d+ ms, run time \d+ ms\)")) 'Run ID: the time of the file or signature check is in the start and the end line'
$runScriptText = $sourceText.Substring($sourceText.IndexOf('string RunScript('), $sourceText.IndexOf('string StartScript(') - $sourceText.IndexOf('string RunScript('))
Assert-True ($runScriptText.Contains('(pinned != null ? "signature check " : "file check ")') -and $runScriptText.Contains('Stopwatch checkWatch = Stopwatch.StartNew();')) 'Run ID: RunScript measures the rights and file check (Hash) or signature check (Signature)'
Clear-TestEvents
$startError = $null
try { [void]$startScript.Invoke($evService, [object[]]@([string](Join-Path $evScripts 'missing-pwsh.exe'), [string](Join-Path $evScripts 'Ev_Ok.ps1'), 'Ev_Ok.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null)) } catch { $startError = $_ }
$failed = @(Get-TestEvents 4012)
Assert-True ($null -ne $startError -and $failed.Count -eq 1 -and [string]$failed[0][2][2] -ceq 'StartError' -and @($failed[0][2]).Count -eq 7 -and [string]$failed[0][2][6] -cmatch ('^' + $runIdRx + '\z')) 'Event log: 4012 with StartError when PowerShell cannot be started (the error is passed on), with a run ID'
# HEALTH answers and the background check keep their form: no run ID in the answer.
Assert-True ($sourceText.Contains('if (health) return result;') -and $sourceText.Contains('return result + " " + runId;')) 'Run ID: only an action answer carries the run ID (HEALTH and the background check return the result alone)'

# The SID only with EventLog_CallerSid = True, and only in the form of a SID.
foreach ($case in @(
	@('<GUI_Config><EventLog_CallerSid>True</EventLog_CallerSid></GUI_Config>', 'S-1-5-21-1-2-3-1001', 'S-1-5-21-1-2-3-1001', 'True'),
	@('<GUI_Config><EventLog_CallerSid> true </EventLog_CallerSid></GUI_Config>', 'S-1-5-21-1-2-3-1001', 'S-1-5-21-1-2-3-1001', 'true with spaces'),
	@('<GUI_Config><EventLog_CallerSid>False</EventLog_CallerSid></GUI_Config>', 'S-1-5-21-1-2-3-1001', '-', 'False'),
	@('<GUI_Config><EventLog_CallerSid>Yes</EventLog_CallerSid></GUI_Config>', 'S-1-5-21-1-2-3-1001', '-', 'an invalid value'),
	@('<GUI_Config><EventLog_CallerSid>True', 'S-1-5-21-1-2-3-1001', '-', 'an unreadable Tool_Config.xml'),
	@('<GUI_Config><EventLog_CallerSid>True</EventLog_CallerSid></GUI_Config>', 'S-1-5-21-1-2-3-1001%%1', '-', 'True with a value that is no SID'),
	@('<GUI_Config><EventLog_CallerSid>True</EventLog_CallerSid></GUI_Config>', $null, '-', 'True without a caller SID'))) {
	Set-EventConfig $case[0]
	Clear-TestEvents
	[void](Invoke-EventScript 'Ev_Ok.ps1' 60 $case[1] $true)
	$s1 = @(Get-TestEvents 4010)
	$s2 = @(Get-TestEvents 4011)
	Assert-True ($s1.Count -eq 1 -and $s2.Count -eq 1 -and [string]$s1[0][2][2] -ceq $case[2] -and [string]$s2[0][2][5] -ceq $case[2]) "Event log: EventLog_CallerSid with $($case[3]) writes the SID '$($case[2])'"
	Assert-True ($s1.Count -eq 1 -and [string]$s1[0][2][3] -ceq 'True') "Event log: 4010 marks an elevated caller ($($case[3]))"
}
Assert-True ($sourceText.Contains('if (health)') -and $sourceText.Contains('ReportHealthChanges(text)')) 'Event log: a health run reports rows that changed to Error, no action events'

# --- Run ID and reason codes (protocol 1.3.0) --------------------------------------------------------------------------------------
# The generator: the fixed alphabet (no 0, 1, I, L, O, U), the fixed length, the cryptographic generator, no input.
$newRunId = [SelfX.SelfXService].GetMethod('NewRunId', $staticFlags)
$alphabet = [string][SelfX.SelfXService].GetField('RunIdAlphabet', $staticFlags).GetValue($null)
$idLength = [int][SelfX.SelfXService].GetField('RunIdLength', $staticFlags).GetValue($null)
Assert-True ($null -ne $newRunId -and $newRunId.GetParameters().Count -eq 0) 'Run ID: NewRunId takes no input (nothing of the request, the caller or the time)'
Assert-True ($alphabet -ceq '23456789ABCDEFGHJKMNPQRSTVWXYZ' -and $idLength -eq 8) "Run ID: alphabet without characters that are easy to mix up, length 8 (got '$alphabet', $idLength)"
Assert-True ($alphabet -cnotmatch '[01ILOU]' -and ($alphabet.ToCharArray() | Select-Object -Unique).Count -eq $alphabet.Length) 'Run ID: no 0, 1, I, L, O or U and no character twice in the alphabet'
Assert-True ($runIdRx -ceq ('[' + $alphabet + ']{' + $idLength + '}')) 'Run ID: the pattern of the tests is the alphabet of the service'
Assert-True ($sourceText.Contains('return RandomNumberGenerator.GetString(RunIdAlphabet, RunIdLength);') -and $sourceText -notmatch 'new Random\(') 'Run ID: drawn by RandomNumberGenerator.GetString (cryptographic, without bias), never by System.Random'
$ids = @(1..500 | ForEach-Object { [string]$newRunId.Invoke($null, @()) })
Assert-True (@($ids | Where-Object { $_ -cnotmatch ('^' + $runIdRx + '\z') }).Count -eq 0) 'Run ID: 500 IDs have only the fixed alphabet and the fixed length'
Assert-True (@($ids | Select-Object -Unique).Count -eq 500) 'Run ID: 500 IDs are all different'
$usedChars = @(($ids -join '').ToCharArray() | Select-Object -Unique)
Assert-True ($usedChars.Count -eq $alphabet.Length) "Run ID: 500 IDs use every character of the alphabet ($($usedChars.Count) of $($alphabet.Length))"
$runIdPattern = [regex][SelfX.SelfXService].GetField('RunIdPattern', $staticFlags).GetValue($null)
foreach ($case in @(@($ids[0], $true), @('ABCDEFG2', $true), @('ABCDEFG', $false), @('ABCDEFGHJ', $false), @('abcdefgh', $false), @('ABCDEFG0', $false), @('ABCDEFGI', $false), @("ABCDEFGH`n", $false), @('', $false))) {
	Assert-True ($runIdPattern.IsMatch([string]$case[0]) -eq $case[1]) "Run ID: RunIdPattern for '$($case[0] -replace "`n", '\n')' is $($case[1])"
}
# The event field takes only a run ID; anything else becomes '-'.
$eventFields = [SelfX.SelfXService].GetMethod('ActionEventFields', $staticFlags)
$f = [string[]]$eventFields.Invoke($null, [object[]]@(4011, 'X.ps1', 'ExitCode', '0', [long]1, '-', $false, 'abc%1'))
Assert-True ($f.Count -eq 7 -and $f[6] -ceq '-') 'Run ID: a value that is not a run ID is not written into the event'
$f = [string[]]$eventFields.Invoke($null, [object[]]@(4010, 'X.ps1', $null, $null, [long]0, '-', $true, $null))
Assert-True ($f.Count -eq 5 -and $f[4] -ceq '-' -and $f[3] -ceq 'True') 'Run ID: 4010 without a run ID has "-" in the last field'
# No request carries a run ID: the service reads none.
$processText = $sourceText.Substring($sourceText.IndexOf('string ProcessRequest('), $sourceText.IndexOf('static bool IsRetryableAppState(') - $sourceText.IndexOf('string ProcessRequest('))
Assert-True ($processText -notmatch 'RunIdPattern|runId') 'Run ID: ProcessRequest and ProcessAppRetry read no run ID from a request'
Assert-True (([regex]::Matches($sourceText, '= NewRunId\(\);')).Count -eq 1 -and $sourceText.Contains('string runId = NewRunId();')) 'Run ID: created at one place only (StartScript)'

# --- B48: run ID in the script logs ------------------------------------------------------------------------------------------------
# The service hands the run ID of each start to the script in SELFX_RUN_ID: a fixed value of NewRunId, set after every inherited
# SELFX_* variable is removed. Write-SelfXLog (SelfXLog.ps1) writes it at the start of every message of a log in the machine
# folder (SYSTEM, elevated administrator); a value in another form and every value in a user log are ignored.
$startText = $sourceText.Substring($sourceText.IndexOf('string StartScript('), $sourceText.IndexOf('StringBuilder output = new StringBuilder();') - $sourceText.IndexOf('string StartScript('))
Assert-True ($sourceText.Contains('const string RunIdVariable = "SELFX_RUN_ID";') -and $sourceText.Contains('const string ServiceVariablePrefix = "SELFX_";')) 'B48: the run ID variable and the prefix of the service variables are named constants'
Assert-True ($startText.Contains('RemoveServiceVariables(startInfo.EnvironmentVariables);') -and $startText.IndexOf('RemoveServiceVariables(startInfo.EnvironmentVariables);') -lt $startText.IndexOf('startInfo.EnvironmentVariables[RunIdVariable] = runId;')) 'B48: inherited SELFX_* variables are removed before the run ID is set'
Assert-True ($startText -match 'if \(RunIdPattern\.IsMatch\(runId\)\)\s*\{\s*startInfo\.EnvironmentVariables\[RunIdVariable\] = runId;\s*\}\s*else\s*\{') 'B48: only a run ID in the fixed form is passed (if with an else branch)'
# B48 review: the else branch leaves a trace in SelfXService.log with a fixed text, without the value.
$runIdElse = [regex]::Match($startText, 'startInfo\.EnvironmentVariables\[RunIdVariable\] = runId;\s*\}\s*else\s*\{(?<body>[^}]*)\}')
Assert-True ($runIdElse.Success -and $runIdElse.Groups['body'].Value.Contains('Log("Warning: the run ID does not have the fixed form; the script log gets none.");') -and $runIdElse.Groups['body'].Value -notmatch 'runId') 'B48: a run ID in another form writes one warning line without the value, and the start goes on'
Assert-True (([regex]::Matches($sourceText, 'EnvironmentVariables\[RunIdVariable\]')).Count -eq 1) 'B48: the run ID variable is set at one place only'
$removeVariables = [SelfX.SelfXService].GetMethod('RemoveServiceVariables', $staticFlags)
Assert-True ($null -ne $removeVariables) 'B48: the service has RemoveServiceVariables'
if ($null -ne $removeVariables) {
	$dictionary = (New-Object Diagnostics.ProcessStartInfo).EnvironmentVariables
	foreach ($name in @('SELFX_RUN_ID', 'selfx_caller_sid', 'SelfX_App_Id', 'SELFX_', 'SELFX_OTHER', 'SELFXNOPREFIX', 'PATH_SELFX_X', 'MY_VALUE')) { $dictionary[$name] = 'x' }
	$removeArguments = [object[]]::new(1)
	$removeArguments[0] = $dictionary
	[void]$removeVariables.Invoke($null, $removeArguments)
	$left = @(@($dictionary.Keys) | ForEach-Object { [string]$_ } | Where-Object { $_ -in @('SELFX_RUN_ID', 'selfx_caller_sid', 'SelfX_App_Id', 'SELFX_', 'SELFX_OTHER', 'SELFXNOPREFIX', 'PATH_SELFX_X', 'MY_VALUE') })
	Assert-True ((@($left | Where-Object { $_ -like 'SELFX_*' }).Count -eq 0) -and ($left -contains 'SELFXNOPREFIX') -and ($left -contains 'PATH_SELFX_X') -and ($left -contains 'MY_VALUE')) "B48: RemoveServiceVariables removes every SELFX_* name in any case and nothing else (left: $($left -join ', '))"
}

# The logger in this process: machine folder (Mode System) and user folder (Mode User) in a temporary data folder.
. (Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1')
$logTestRoot = Join-Path $dataRoot 'LogRunId'
New-Item -ItemType Directory -Path (Join-Path $logTestRoot 'Logs\Users') -Force | Out-Null
$noConfig = Join-Path $logTestRoot 'none.xml'
$savedRunId = $env:SELFX_RUN_ID
# A user log falls back to %LOCALAPPDATA%\SelfX\Logs when Logs\Users\<SID> cannot be used (for example when an elevated
# runner creates the folder and the owner is then the Administrators group). The test points LOCALAPPDATA into its own
# folder, so even that fallback stays inside the test data.
$savedLocalAppData = $env:LOCALAPPDATA
function Get-LogLines([string]$Folder, [string]$Component) {
	$file = @(Get-ChildItem -LiteralPath $Folder -Filter ($Component + '_*.log') -File -ErrorAction SilentlyContinue)
	if ($file.Count -eq 0) { return @() }
	return @([IO.File]::ReadAllLines($file[0].FullName, [Text.Encoding]::UTF8))
}
try {
	$env:LOCALAPPDATA = Join-Path $logTestRoot 'LocalAppData'
	$caseNumber = 0
	# Fields: value of SELFX_RUN_ID, log folder, expected run ID, name, expected warning lines of the logger. An empty value removes
	# the variable (SetEnvironmentVariable), so that case is the same as "no variable". A user log never reads the variable.
	foreach ($case in @(
		@($null, 'System', '', 'no variable', 0),
		@('ABCDEFG2', 'System', 'ABCDEFG2', 'a valid run ID', 0),
		@('abcdefg2', 'System', '', 'lower case', 1),
		@('ABCDEFG0', 'System', '', 'a character outside the alphabet', 1),
		@('ABCDEFG', 'System', '', 'seven characters', 1),
		@('ABCDEFG23', 'System', '', 'nine characters', 1),
		@('ABCDEFG2 ', 'System', '', 'a trailing space', 1),
		@("ABCDEFG2`nX", 'System', '', 'a line break', 1),
		@('ABCD|FG2', 'System', '', 'a separator', 1),
		@('', 'System', '', 'an empty value', 0),
		@('ABCDEFG2', 'User', '', 'a valid run ID in a user log', 0),
		@('abcdefg2', 'User', '', 'a value in another form in a user log', 0))) {
		$caseNumber++
		$component = 'RunIdCase' + $caseNumber
		if ($null -eq $case[0]) { Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue } else { [Environment]::SetEnvironmentVariable('SELFX_RUN_ID', [string]$case[0], 'Process') }
		Initialize-SelfXLog -Component $component -DataRoot $logTestRoot -ConfigPath $noConfig -Mode $case[1]
		Write-SelfXLog "first message`nsecond line of it"
		Write-SelfXLog 'a warning' 'Warning'
		# The file the logger chose: machine folder, Logs\Users\<SID> or the LOCALAPPDATA fallback, always below the test folder.
		$logFile = Get-SelfXLogPath
		$insideTest = $logFile -and $logFile.StartsWith($logTestRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)
		$expectedFolder = if ($case[1] -eq 'System') { Join-Path $logTestRoot 'Logs' } else { $null }
		Assert-True ($insideTest -and ($null -eq $expectedFolder -or (Split-Path -Parent $logFile) -eq $expectedFolder)) "B48 logger ($($case[3])): the log file is in the test folder (got '$logFile')"
		$lines = if ($insideTest -and (Test-Path -LiteralPath $logFile -PathType Leaf)) { @([IO.File]::ReadAllLines($logFile, [Text.Encoding]::UTF8)) } else { @() }
		$entries = @($lines | Where-Object { $_ -match '^\uFEFF?\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3} \| ' })
		$continuation = @($lines | Where-Object { $_ -notmatch '^\uFEFF?\d{4}-' })
		Assert-True ($entries.Count -ge 3 -and $continuation.Count -eq 1 -and $continuation[0] -ceq ((' ' * 49) + 'second line of it')) "B48 logger ($($case[3])): one line per entry, the continuation line keeps its indent (got $($lines.Count) lines)"
		$formWarnings = @($entries | Where-Object { $_ -cmatch '\| Warning \|\s+\d+ \| The run ID in SELFX_RUN_ID does not have the form of the SelfX service and is ignored\.$' })
		Assert-True ($formWarnings.Count -eq [int]$case[4]) "B48 logger ($($case[3])): $($case[4]) warning line(s) about the form of the run ID (got $($formWarnings.Count))"
		if ($case[2]) {
			$tagged = @($entries | Where-Object { $_ -cmatch ('^\uFEFF?\S+ \S+ \| \w+\s* \|\s+\d+ \| \[Run ' + $case[2] + '\] ') })
			Assert-True ($tagged.Count -eq $entries.Count) "B48 logger ($($case[3])): every entry starts its message with [Run $($case[2])] ($($tagged.Count) of $($entries.Count))"
			Assert-True (@($entries | Where-Object { $_ -cmatch ('\| \[Run ' + $case[2] + '\] Start ' + $component + ' as ') }).Count -eq 1) "B48 logger ($($case[3])): the start line carries the run ID"
		}
		else {
			Assert-True (@($lines | Where-Object { $_ -match '\[Run ' }).Count -eq 0) "B48 logger ($($case[3])): no run ID in the log"
			Assert-True (@($entries | Where-Object { $_ -cmatch ('^\uFEFF?\S+ \S+ \| Info    \|\s+\d+ \| Start ' + $component + ' as ') }).Count -eq 1) "B48 logger ($($case[3])): the start line is unchanged"
			Assert-True (-not (($lines -join "`n").Contains([string]$case[0]) -and [string]$case[0] -ne '')) "B48 logger ($($case[3])): the value of the variable is not written"
		}
	}
}
finally {
	if ($null -eq $savedRunId) { Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue } else { $env:SELFX_RUN_ID = $savedRunId }
	$env:LOCALAPPDATA = $savedLocalAppData
	$Script:SelfXLogState = $null
}

# End to end: a script started by the service writes the run ID of the answer into its own log; an inherited SELFX_RUN_ID (in the
# right form) and a foreign SELFX_* variable of the service environment do not reach it.
$runLogRoot = Join-Path $dataRoot 'RunLogData'
$runLogScript = @'
. '__LIB__'
Initialize-SelfXLog -Component 'Ev_RunLog' -DataRoot '__ROOT__' -ConfigPath '__CONFIG__' -Mode System
Write-SelfXLog ('foreign=' + "$env:SELFX_FOREIGN_TEST" + ';')
exit 0
'@
$runLogScript = $runLogScript.Replace('__LIB__', ((Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1') -replace "'", "''")).Replace('__ROOT__', ($runLogRoot -replace "'", "''")).Replace('__CONFIG__', ((Join-Path $runLogRoot 'none.xml') -replace "'", "''"))
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_RunLog.ps1') -Value $runLogScript -Encoding UTF8
$env:SELFX_RUN_ID = 'ZZZZZZZZ'
$env:SELFX_FOREIGN_TEST = 'inherited'
# Events 4010/4011 of this run go into a window of their own (30 minutes later), so the rate limits checked below stay as they were.
$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(30))
try { $runAnswer = Invoke-EventScript 'Ev_RunLog.ps1' }
finally {
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	if ($null -eq $savedRunId) { Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue } else { $env:SELFX_RUN_ID = $savedRunId }
	Remove-Item Env:\SELFX_FOREIGN_TEST -ErrorAction SilentlyContinue
}
$runAnswerId = Get-RunId $runAnswer
Assert-True ((Test-Done $runAnswer '0') -and $runAnswerId -ne '') "B48: the test script ends with DONE 0 and a run ID (got '$runAnswer')"
$scriptLines = @(Get-LogLines (Join-Path $runLogRoot 'Logs') 'Ev_RunLog')
$scriptEntries = @($scriptLines | Where-Object { $_ -match '^\uFEFF?\d{4}-' })
Assert-True ($scriptEntries.Count -eq 2 -and @($scriptEntries | Where-Object { $_ -cmatch ('\| \[Run ' + $runAnswerId + '\] ') }).Count -eq 2) "B48: every line of the script log carries the run ID of the answer ($runAnswerId; got: $($scriptLines -join ' / '))"
Assert-True (-not (($scriptLines -join "`n").Contains('ZZZZZZZZ'))) 'B48: an inherited SELFX_RUN_ID does not reach the script'
Assert-True (@($scriptLines | Where-Object { $_ -cmatch 'foreign=;' }).Count -eq 1) 'B48: a foreign SELFX_* variable of the service environment does not reach the script'

# B48 review: a start with health = true (the path of HEALTH and the background check) through the same start path. The test
# script takes the parameters of HealthStatus.ps1 (-Collect -OnlyId -CacheFile), writes only into its log and answers with
# one row. A HEALTH answer has no run ID: it is read from the end line of SelfXService.log.
$healthLogRoot = Join-Path $dataRoot 'HealthRunLogData'
$healthLogScript = @'
param([switch]$Collect, [string]$OnlyId, [string]$CacheFile)
. '__LIB__'
Initialize-SelfXLog -Component 'Ev_HealthRunLog' -DataRoot '__ROOT__' -ConfigPath '__CONFIG__' -Mode System
Write-SelfXLog ('caller=' + "$env:SELFX_CALLER_SID" + ';app=' + "$env:SELFX_APP_ID" + ';')
Write-Output '[{"Id":"Disk","Name":"C:","Status":"OK","Detail":""}]'
exit 0
'@
$healthLogScript = $healthLogScript.Replace('__LIB__', ((Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1') -replace "'", "''")).Replace('__ROOT__', ($healthLogRoot -replace "'", "''")).Replace('__CONFIG__', ((Join-Path $healthLogRoot 'none.xml') -replace "'", "''"))
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_HealthRunLog.ps1') -Value $healthLogScript -Encoding UTF8
# F8: the lines of a health run go to the request log (rate limited; the window is emptied so the end line is written).
$healthRequestLog = Join-Path $logDirectory 'SelfXService.Requests.log'
$healthOffset = if (Test-Path -LiteralPath $healthRequestLog) { (Get-Item -LiteralPath $healthRequestLog).Length } else { 0 }
[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($evService, 0)
$env:SELFX_RUN_ID = 'ZZZZZZZZ'
$env:SELFX_CALLER_SID = 'S-1-5-21-9-9-9-9'
$env:SELFX_APP_ID = '00000000-0000-0000-0000-000000000000'
try {
	# Caller SID and app ID are passed to the start too: a start with health = true must not hand them to the script.
	$healthAnswer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Ev_HealthRunLog.ps1'), 'Ev_HealthRunLog.ps1', 60, 'TEST\user', $true, ' -OnlyId Disk', 'S-1-5-21-1-2-3-1001', $false, $false, '11111111-1111-1111-1111-111111111111', $null))
}
finally {
	if ($null -eq $savedRunId) { Remove-Item Env:\SELFX_RUN_ID -ErrorAction SilentlyContinue } else { $env:SELFX_RUN_ID = $savedRunId }
	Remove-Item Env:\SELFX_CALLER_SID -ErrorAction SilentlyContinue
	Remove-Item Env:\SELFX_APP_ID -ErrorAction SilentlyContinue
}
$healthServiceLog = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($healthRequestLog))
$healthServiceLog = $healthServiceLog.Substring([Math]::Min([int]$healthOffset, $healthServiceLog.Length))
$healthAuditText = [IO.File]::ReadAllText((Join-Path $logDirectory 'SelfXService.log'))
Assert-True ($healthAuditText -notmatch "End 'Ev_HealthRunLog\.ps1'") 'F8: the end line of a health run of a request is not in the audit log'
$healthRunId = ''
if ($healthServiceLog -cmatch ("End 'Ev_HealthRunLog\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user: DONE 0 after \d+ s \(run (" + $runIdRx + ")")) { $healthRunId = $Matches[1] }
Assert-True ($healthAnswer -cmatch '^HEALTH [A-Za-z0-9+/]+={0,2}\z' -and $healthRunId -cmatch ('^' + $runIdRx + '\z') -and $healthRunId -cne 'ZZZZZZZZ') "B48: a start with health = true answers HEALTH without a run ID; the end line of the service log has one in the fixed form (got '$healthRunId')"
$healthLines = @(Get-LogLines (Join-Path $healthLogRoot 'Logs') 'Ev_HealthRunLog')
$healthEntries = @($healthLines | Where-Object { $_ -match '^\uFEFF?\d{4}-' })
Assert-True ($healthRunId -ne '' -and $healthEntries.Count -eq 2 -and @($healthEntries | Where-Object { $_ -cmatch ('\| \[Run ' + $healthRunId + '\] ') }).Count -eq 2) "B48: every line of the script log of a start with health = true carries the run ID of the service log (got: $($healthLines -join ' / '))"
Assert-True (-not (($healthLines -join "`n").Contains('ZZZZZZZZ'))) 'B48: an inherited SELFX_RUN_ID does not reach a start with health = true'
Assert-True (@($healthLines | Where-Object { $_ -cmatch 'caller=;app=;' }).Count -eq 1) 'B48: a start with health = true sees no SELFX_CALLER_SID and no SELFX_APP_ID (neither passed nor inherited)'

# Reason codes: one list of constants, no code twice, every refusal of ProcessRequest and ProcessAppRetry has one.
$reasonFields = @([SelfX.SelfXService].GetFields($staticFlags) | Where-Object { $_.IsLiteral -and $_.FieldType -eq [string] -and $_.Name -like 'Reason*' })
$reasonCodes = @($reasonFields | ForEach-Object { [string]$_.GetRawConstantValue() })
Assert-True ($reasonFields.Count -eq 43) "Reason codes: 43 codes (R43 .NET runtime not protected; R42 PowerShell 7 not trusted; F20: R41 list of the policy not settled; F10: R36 caller without SID, R37 turn of another caller, R38 action waits for a check; F8: R39 start limit per user, R40 file in use; got $($reasonFields.Count))"
Assert-True (@($reasonCodes | Where-Object { $_ -cnotmatch '^R\d{2}\z' }).Count -eq 0) 'Reason codes: every code has the form R and two digits'
Assert-True (@($reasonCodes | Select-Object -Unique).Count -eq $reasonCodes.Count) "Reason codes: no code twice ($(($reasonCodes | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name) -join ', '))"
$expected = @(1..43 | ForEach-Object { 'R{0:D2}' -f $_ })
Assert-True ((@($reasonCodes | Sort-Object) -join ',') -ceq ($expected -join ',')) 'Reason codes: R01 to R43 without a gap'
foreach ($field in $reasonFields) {
	$uses = ([regex]::Matches($sourceText, '\b' + $field.Name + '\b')).Count
	Assert-True ($uses -ge 2) "Reason codes: $($field.Name) is used (found $($uses - 1) use)"
}
$definitionStart = $sourceText.IndexOf('const string ReasonEmptyRequest')
$definitionEnd = $sourceText.IndexOf('const string ReasonInternalError')
Assert-True ($definitionStart -gt 0 -and $definitionEnd -gt $definitionStart -and $sourceText.Substring($definitionStart, $definitionEnd - $definitionStart) -cnotmatch '\n\s*\n') 'Reason codes: the codes stand in one block'
# In ProcessRequest and ProcessAppRetry every ERROR, BUSY and UNAVAILABLE answer goes through Refuse with a code; the only exception is
# UNAVAILABLE to STATUS (state answer of the status icon, not logged).
Assert-True ($processText -cnotmatch 'return "(ERROR|BUSY|UNAVAILABLE)') 'Reason codes: no answer ERROR, BUSY or UNAVAILABLE without Refuse'
Assert-True (([regex]::Matches($processText, 'return HealthUnavailableResponse;')).Count -eq 1 -and $processText.Contains('if (!IsHealthAllowed(callerIsAdmin)) return HealthUnavailableResponse;')) 'Reason codes: only STATUS answers UNAVAILABLE without a code'
$refusals = @([regex]::Matches($processText, 'Refuse\((?<code>[^,]+), (?<answer>"[^"]*"|HealthUnavailableResponse)'))
Assert-True ($refusals.Count -eq 37) "Reason codes: 37 refusals (F20: two of R41) in ProcessRequest and ProcessAppRetry (R6b-R1: a second refusal with R05; review: a second R06 after the wait; R4: R35 in RUN and APPRETRY; F10: R36 once, R37 twice in HEALTH, the busy refusal of RUN and APPRETRY in RefuseActionSlot; F8: R39 before the slot and inside the start in RUN and APPRETRY; got $($refusals.Count))"
Assert-True (@($refusals | Where-Object { $_.Groups['code'].Value -cnotmatch '^(Reason\w+|others < 0 \? ReasonSessionsUnreadable : ReasonOtherUserSignedIn)$' }).Count -eq 0) 'Reason codes: every Refuse names a code constant'
# The answers to the client are the answers of protocol 1.2.0 (older windows keep working).
$oldAnswers = @('"ERROR Empty request"', 'HealthUnavailableResponse', '"ERROR Health collector not installed"', '"ERROR Invalid health check name"', '"BUSY"', '"ERROR Invalid health request"',
	'"ERROR Invalid app"', '"ERROR Unknown command"', '"ERROR Invalid action"', '"ERROR Action is not allowed"', '"ERROR TerminalServer"', '"ERROR Script not found"',
	'"ERROR OtherSessions"', '"ERROR NotNeeded"', '"ERROR Unknown app"')
$newAnswers = @($refusals | ForEach-Object { $_.Groups['answer'].Value } | Sort-Object -Unique)
Assert-True ((@($oldAnswers | Sort-Object -Unique) -join '|') -ceq ($newAnswers -join '|')) "Reason codes: the answers to the client are unchanged ($($newAnswers -join ', '))"
Assert-True ($sourceText.Contains('response = "ERROR Internal error";') -and $sourceText.Contains('LogRejected(ReasonTag(ReasonInternalError) + "Request error (')) 'Reason codes: an unexpected exception keeps its answer and logs R31 (F8: rate limited)'
foreach ($pair in @(@('ReasonPowerShellMissing', 'PowerShell 7 not found'), @('ReasonPowerShellUnprotected', 'PowerShell 7 is not protected'), @('ReasonPowerShellUntrusted', 'PowerShell 7 is not trusted: '), @('ReasonPowerShellTooOld', '" found; " + MinimumPowerShellMajor + "." +'),
		@('ReasonInstallationIncomplete', 'The installation is incomplete'), @('ReasonInstallationUnprotected', 'The installation is not protected'), @('ReasonTrustAnchor', 'The trust anchor HKLM'),
		@('ReasonSignature', 'Trust mode Signature: the signature check failed'), @('ReasonFilesDiffer', 'Installed files do not match'), @('ReasonServiceStopping', 'The service is stopping'), @('ReasonDataFolderUnsafe', 'The data folder is not protected'))) {
	Assert-True ($sourceText -match ('ReasonTag\(' + $pair[0] + '\)[^;]*' + [regex]::Escape($pair[1]))) "Reason codes: the log line '$($pair[1])' of RunScript has $($pair[0])"
}
# W1: the minimum version of PowerShell 7 is one pair of constants (major 7, minor 6: nothing older starts as SYSTEM); the check uses only these,
# the answer names no version (no window compares it), the log line names the found and the minimum version.
Assert-True ($sourceText -match 'const int MinimumPowerShellMajor = 7;' -and $sourceText -match 'const int MinimumPowerShellMinor = 6;') 'W1: the minimum version of PowerShell 7 is major 7, minor 6 (constants)'
Assert-True ($sourceText.Contains('if (version.FileMajorPart < MinimumPowerShellMajor || (version.FileMajorPart == MinimumPowerShellMajor && version.FileMinorPart < MinimumPowerShellMinor))')) 'W1: the version check before a start uses the constants'
Assert-True (-not ($sourceText -match 'FileMinorPart\s*<\s*\d') -and -not ($sourceText -match 'FileMajorPart\s*<\s*\d')) 'W1: no version number is compared in place of the constants'
Assert-True ($sourceText.Contains('return "ERROR Your PowerShell 7 is too old";') -and -not ($sourceText -match '"ERROR PowerShell 7\.\d')) 'W1: the answer for an older PowerShell 7 is "ERROR Your PowerShell 7 is too old"'
# Through ProcessRequest of a fresh test instance (own rate limit, own log folder): answer unchanged, code at the start of the log line.
# The configuration of the instance is the shipped catalog and Health_Config.xml (copied above for the rebuild of the Windows search).
$reasonLogDir = Join-Path $dataRoot 'ReasonLog'
New-Item -ItemType Directory -Path $reasonLogDir -Force | Out-Null
$rcService = New-Object SelfX.SelfXService(('SelfX.ReasonTest.' + [guid]::NewGuid().ToString('N')), $reasonLogDir)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($rcService, $envApp)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($rcService, $envConfig)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($rcService, (Join-Path $envConfig 'Issues_List.xml'))
$rcEvents = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($rcService, $rcEvents)
Set-Content -LiteralPath (Join-Path $envConfig 'Tool_Config.xml') -Value '<GUI_Config />'
# F8: refusals are in the request log ($rcRequestLog); lines of the policy report in the audit log ($rcLog).
$rcLog = Join-Path $reasonLogDir 'SelfXService.log'
$rcRequestLog = Join-Path $reasonLogDir 'SelfXService.Requests.log'
foreach ($case in @(
		@('', $false, 'ERROR Empty request', 'R01', $false), @('HEALTH Nope', $false, 'ERROR Invalid health request', 'R08', $false),
		@('APPRETRY C:\x', $false, 'ERROR Invalid app', 'R09', $true), @('NOPE', $false, 'ERROR Unknown command', 'R10', $false),
		@('RUN ..\x.ps1', $false, 'ERROR Invalid action', 'R11', $true), @('RUN Unknown.ps1', $false, 'ERROR Action is not allowed', 'R12', $true),
		@('RUN SelfX_Search_ResetIndex.ps1', $true, 'ERROR TerminalServer', 'R13', $true), @('RUN SelfX_Defender_QuickScan.ps1', $false, 'ERROR Script not found', 'R14', $true),
		@('RUN SelfX_Search_ResetIndex.ps1', $false, 'ERROR OtherSessions', 'R16', $true))) {
	$terminalField.SetValue($rcService, [Nullable[bool]]$case[1])
	$before = if (Test-Path -LiteralPath $rcRequestLog) { [IO.File]::ReadAllText($rcRequestLog).Length } else { 0 }
	$rcEvents.Clear()
	$answer = [string]$processMethod.Invoke($rcService, [object[]]@([string]$case[0], 'TEST\user', 'S-1-5-21-1-2-3-1001', $false, [long]-1))
	$text = if (Test-Path -LiteralPath $rcRequestLog) { [IO.File]::ReadAllText($rcRequestLog) } else { '' }
	$added = @(($text.Substring([Math]::Min($before, $text.Length)) -split "`r`n") | Where-Object { $_ -ne '' })
	Assert-True ($answer -ceq $case[2]) "Reason codes: '$($case[0])' keeps the answer '$($case[2])' (got '$answer')"
	Assert-True ($added.Count -eq 1 -and $added[0] -match ('^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}  \[' + $case[3] + '\] ')) "Reason codes: '$($case[0])' logs one line that starts with [$($case[3])] ($($added -join ' | '))"
	Assert-True (($rcEvents.Count -gt 0) -eq $case[4]) "Reason codes: '$($case[0])' writes $(if ($case[4]) { 'a' } else { 'no' }) security event as before"
	Assert-True ($added.Count -eq 0 -or $added[0] -notmatch 'C:\\x|NOPE|Nope') "Reason codes: the text of a refused request is not logged ('$($case[0])')"
}
$terminalField.SetValue($rcService, [Nullable[bool]]$false)

# --- R4: policies of SelfX (HKLM\SOFTWARE\Policies\SelfX). The key of the tests is below HKCU with the rights of the trust anchor plus
# full control for the current user (only as a writer of the test instance); the service itself reads only HKLM. ---
$r4Root = 'Software\SelfXServiceTest_' + [guid]::NewGuid().ToString('N')
$r4Key = "$r4Root\Policy"
$r4Writers = [string[]]@('S-1-5-18', 'S-1-5-32-544', $currentSid)
$r4Hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
$r4Read = [SelfX.SelfXService].GetMethod('ReadPolicy', $staticFlags)
$r1OperationalForR4 = [SelfX.SelfXService].GetMethod('IsOperationalEvent', $staticFlags)
$r4DebugMethod = [SelfX.SelfXService].GetMethod('ReadPolicyDebugSetting', $instanceFlags)
$r4ReportMethod = [SelfX.SelfXService].GetMethod('ReportPolicy', $instanceFlags)
$r4Format = "yyyy-MM-dd'T'HH:mm:ss'Z'"
function Set-R4Rights([string]$Path = $r4Key, [hashtable]$Extra = @{}) {
	$security = New-Object System.Security.AccessControl.RegistrySecurity
	$security.SetAccessRuleProtection($true, $false)
	foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $currentSid) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
	}
	$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
	foreach ($sid in $Extra.Keys) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'None', 'None', 'Allow')))
	}
	$key = $r4Hkcu.OpenSubKey($Path, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
	try { $key.SetAccessControl($security) } finally { $key.Dispose() }
}
function Reset-R4([hashtable]$Values = @{}, [string[]]$Blocked = $null) {
	try { $r4Hkcu.DeleteSubKeyTree($r4Key, $false) } catch { Write-Verbose "R4: no key to remove ($($_.Exception.GetType().Name))." }
	$key = $r4Hkcu.CreateSubKey($r4Key)
	try {
		foreach ($name in $Values.Keys) { $key.SetValue($name, $Values[$name][0], [Microsoft.Win32.RegistryValueKind]$Values[$name][1]) }
		if ($null -ne $Blocked) {
			$list = $key.CreateSubKey('BlockedActions')
			try { $i = 1; foreach ($id in $Blocked) { $list.SetValue([string]$i, $id, [Microsoft.Win32.RegistryValueKind]::String); $i++ } } finally { $list.Dispose() }
		}
	} finally { $key.Dispose() }
	Set-R4Rights
}
function Read-R4([string[]]$Writers = $r4Writers) {
	$snapshot = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $Writers))
	$type = $snapshot.GetType()
	$field = { param($name) $type.GetField($name).GetValue($snapshot) }
	return [pscustomobject]@{
		Unsafe = [bool](& $field 'Unsafe'); Problem = [string](& $field 'Problem'); Days = [int](& $field 'LogRetentionDays'); CallerSid = [int](& $field 'EventLogCallerSid')
		Inventory = [int](& $field 'Inventory'); TsOff = [bool](& $field 'TerminalServerHealthOff'); Debug = [string](& $field 'DebugUntil')
		Blocked = @($type.GetField('Blocked').GetValue($snapshot)); Problems = @($type.GetField('Problems').GetValue($snapshot))
	}
}
try {
	# a) Reading: no key, valid values, invalid values (each one not used, a problem without its value), unknown values ignored.
	$r4 = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]($r4Root + '\Missing'), $r4Writers))
	Assert-True (-not [bool]$r4.GetType().GetField('Unsafe').GetValue($r4) -and $r4.GetType().GetField('Blocked').GetValue($r4).Count -eq 0) 'R4 policy: no key = no policy, no problem'
	$debugText = [datetime]::UtcNow.AddHours(2).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)
	Reset-R4 -Values @{ Log_Retention_Days = @(30, 'DWord'); EventLog_CallerSid = @(1, 'DWord'); Health_Inventory = @(0, 'DWord'); TerminalServer_Health = @('off', 'String'); DebugUntilUtc = @($debugText, 'String'); Unknown_Value = @('x', 'String') } -Blocked @('D_Defender_QuickScan', 'D_Defender_QuickScan', 'Bad Id!', 'd_defender_quickscan')
	$r4 = Read-R4
	Assert-True (-not $r4.Unsafe -and $r4.Days -eq 30 -and $r4.CallerSid -eq 1 -and $r4.Inventory -eq 0 -and $r4.TsOff -and $r4.Debug -ceq $debugText) "R4 policy: valid values are read (days $($r4.Days), SID $($r4.CallerSid), inventory $($r4.Inventory), TS off $($r4.TsOff), debug '$($r4.Debug)')"
	Assert-True ((@($r4.Blocked) -join ',') -ceq 'D_Defender_QuickScan' -and @($r4.Problems | Where-Object { $_ -match 'not an action Id' }).Count -eq 1) "R4 policy: BlockedActions without a doubled entry (also in another case), an entry that is not an Id is not used ($(@($r4.Blocked) -join ','); $(@($r4.Problems) -join ' / '))"
	Assert-True (@($r4.Problems | Where-Object { $_ -match 'Unknown_Value' }).Count -eq 0) 'R4 policy: a value that the service does not read is ignored without a problem in the service (the window logs it)'
	$invalid = [ordered]@{
		'days 0'                 = @{ Log_Retention_Days = @(0, 'DWord') }
		'days 3651'              = @{ Log_Retention_Days = @(3651, 'DWord') }
		'days as text'           = @{ Log_Retention_Days = @('30', 'String') }
		'SID 2'                  = @{ EventLog_CallerSid = @(2, 'DWord') }
		'inventory as text'      = @{ Health_Inventory = @('1', 'String') }
		'TerminalServer AdminOnly' = @{ TerminalServer_Health = @('AdminOnly', 'String') }
		'TerminalServer as number' = @{ TerminalServer_Health = @(0, 'DWord') }
		'debug local time'       = @{ DebugUntilUtc = @([datetime]::UtcNow.AddHours(2).ToString('yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture), 'String') }
		'debug expandable'       = @{ DebugUntilUtc = @($debugText, 'ExpandString') }
		'debug with a control character' = @{ DebugUntilUtc = @($debugText.Insert(4, [string][char]7), 'String') }
	}
	foreach ($case in $invalid.Keys) {
		Reset-R4 -Values $invalid[$case]
		$r4 = Read-R4
		Assert-True (-not $r4.Unsafe -and $r4.Days -eq 0 -and $r4.CallerSid -eq -1 -and $r4.Inventory -eq -1 -and -not $r4.TsOff -and -not $r4.Debug -and @($r4.Problems).Count -eq 1) "R4 policy: $case is not used and named once ($(@($r4.Problems) -join ' / '))"
		Assert-True (-not ((@($r4.Problems) -join ' ').Contains('AdminOnly'))) "R4 policy: the problem of $case does not name the value"
	}
	Reset-R4 -Blocked @(1..205 | ForEach-Object { "Id_$_" })
	$r4 = Read-R4
	Assert-True (@($r4.Blocked).Count -eq 200 -and @($r4.Problems | Where-Object { $_ -match 'more than 200' }).Count -eq 1) "R4 policy: at most 200 blocked actions ($(@($r4.Blocked).Count))"
	# b) Rights: a key or a BlockedActions that a normal account may change, or a key owned by a normal account = no value applies.
	foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'))) {
		Reset-R4 -Values @{ Log_Retention_Days = @(30, 'DWord') } -Blocked @('D_Defender_QuickScan')
		Set-R4Rights -Extra @{ $unsafe[0] = $unsafe[1] }
		$r4 = Read-R4
		Assert-True ($r4.Unsafe -and $r4.Days -eq 0 -and @($r4.Blocked).Count -eq 0 -and $r4.Problem -eq "the key can be changed by $($unsafe[0])") "R4 policy: $($unsafe[0]) with $($unsafe[1]) on the key = no policy ($($r4.Problem))"
	}
	Reset-R4 -Values @{ Log_Retention_Days = @(30, 'DWord') } -Blocked @('D_Defender_QuickScan')
	Set-R4Rights -Path "$r4Key\BlockedActions" -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	$r4 = Read-R4
	Assert-True ($r4.Unsafe -and $r4.Days -eq 0 -and @($r4.Blocked).Count -eq 0 -and $r4.Problem -match '^BlockedActions: the key can be changed by S-1-5-32-545') "R4 policy: an unprotected BlockedActions = no policy at all ($($r4.Problem))"
	Reset-R4 -Values @{ Log_Retention_Days = @(30, 'DWord') }
	$r4 = Read-R4 -Writers ([string[]]@('S-1-5-18', 'S-1-5-32-544'))
	Assert-True ($r4.Unsafe -and $r4.Days -eq 0) 'R4 policy: a key that the current account owns or may change is unsafe without it among the writers'

	# R4-R (9): one table of key rights, each case through both versions of the rule (IsKeyProtected in the service, Get-SelfXPolicyKeyProblem
	# in SelfXPolicy.ps1): the same result, and the expected one. The current account is a writer (it builds the keys), except in the owner
	# case: there the owner is set to the current account (allowed without elevation, the same on the elevated CI runner) and the writers
	# are SYSTEM and Administrators only, so the owner decides on both.
	. (Join-Path $PSScriptRoot 'Sources\SelfXPolicy.ps1')
	$r4Protected = [SelfX.SelfXService].GetMethod('IsKeyProtected', $staticFlags)
	$r4RightsKey = "$r4Root\Rights"
	$fullRights = [System.Security.AccessControl.RegistryRights]::FullControl
	$rightsCases = @(
		@{ Name = 'SYSTEM, Administrators, test account; Users read'; Extra = @(); Expected = $true }
		@{ Name = 'Users SetValue'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::SetValue, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Authenticated Users FullControl'; Extra = @(, @('S-1-5-11', $fullRights, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Everyone CreateSubKey'; Extra = @(, @('S-1-1-0', [System.Security.AccessControl.RegistryRights]::CreateSubKey, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Users TakeOwnership'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::TakeOwnership, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Users ChangePermissions'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::ChangePermissions, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Users Delete'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::Delete, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Users CreateLink'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::CreateLink, 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'CREATOR OWNER FullControl, inherit only'; Extra = @(, @('S-1-3-0', $fullRights, 'Allow', 'ContainerInherit', 'InheritOnly')); Expected = $false }
		@{ Name = 'Users raw 0x40000000 (generic write)'; Extra = @(, @('S-1-5-32-545', [Enum]::ToObject([System.Security.AccessControl.RegistryRights], 0x40000000), 'Allow', 'None', 'None')); Expected = $false }
		@{ Name = 'Users raw 0x10000000 (generic all)'; Extra = @(, @('S-1-5-32-545', [Enum]::ToObject([System.Security.AccessControl.RegistryRights], 0x10000000), 'Allow', 'None', 'None')); Expected = $false }
		# Deny for S-1-5-32-546 (Guests): a Deny for Users would lock out the test account itself (it is a member of Users).
		@{ Name = 'Deny Guests FullControl next to clean rules'; Extra = @(, @('S-1-5-32-546', $fullRights, 'Deny', 'None', 'None')); Expected = $true }
		@{ Name = 'Users ReadKey only'; Extra = @(, @('S-1-5-32-545', [System.Security.AccessControl.RegistryRights]::ReadKey, 'Allow', 'None', 'None')); Expected = $true }
		@{ Name = 'owned by the test account (not a writer)'; Extra = @(); Expected = $false; Owner = $true }
	)
	foreach ($case in $rightsCases) {
		try { $r4Hkcu.DeleteSubKeyTree($r4RightsKey, $false) } catch { Write-Verbose "R4 rights: no key to remove ($($_.Exception.GetType().Name))." }
		$caseKey = $r4Hkcu.CreateSubKey($r4RightsKey)
		$caseKey.Dispose()
		$security = New-Object System.Security.AccessControl.RegistrySecurity
		$security.SetAccessRuleProtection($true, $false)
		foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $currentSid) {
			$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), $fullRights, 'ContainerInherit', 'None', 'Allow')))
		}
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
		foreach ($rule in $case.Extra) {
			$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($rule[0])), $rule[1], [System.Security.AccessControl.InheritanceFlags]$rule[3], [System.Security.AccessControl.PropagationFlags]$rule[4], [System.Security.AccessControl.AccessControlType]$rule[2])))
		}
		if ($case.Owner) { $security.SetOwner((New-Object System.Security.Principal.SecurityIdentifier($currentSid))) }
		$caseKey = $r4Hkcu.OpenSubKey($r4RightsKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, TakeOwnership, ReadKey')
		try { $caseKey.SetAccessControl($security) } finally { $caseKey.Dispose() }
		$caseWriters = $(if ($case.Owner) { [string[]]@('S-1-5-18', 'S-1-5-32-544') } else { $r4Writers })
		$caseKey = $r4Hkcu.OpenSubKey($r4RightsKey, $false)
		try {
			$args3 = [object[]]@($caseKey, [string[]]$caseWriters, $null)
			$serviceOk = [bool]$r4Protected.Invoke($null, $args3)
			$serviceReason = [string]$args3[2]
			$scriptReason = Get-SelfXPolicyKeyProblem -Key $caseKey -WriterSids ([string[]]$caseWriters)
			# F9: the client reads the service key with the same rule (Get-SelfXServiceKeyProblem in SelfXServiceClient.ps1).
			$clientReason = Get-SelfXServiceKeyProblem -Key $caseKey -WriterSids ([string[]]$caseWriters)
			$owner = $caseKey.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Owner).GetOwner([System.Security.Principal.SecurityIdentifier]).Value
		} finally { $caseKey.Dispose() }
		$scriptOk = -not $scriptReason
		$sameKind = ($serviceOk -and $scriptOk) -or (($serviceReason -match 'owned by') -and ($scriptReason -match 'owned by')) -or (($serviceReason -match 'changed by (S-[0-9-]+)$') -and $scriptReason.EndsWith('changed by ' + $Matches[1]))
		Assert-True ($serviceOk -eq $case.Expected -and $scriptOk -eq $case.Expected -and $sameKind) "R4 rights: $($case.Name): service $serviceOk, script $scriptOk, expected $($case.Expected) (owner $owner; '$serviceReason' / '$scriptReason')"
		Assert-True ("$clientReason" -ceq "$scriptReason") "F9 rights: $($case.Name): the client reads the service key with the rule of the policy key ('$clientReason' / '$scriptReason')"
	}
	try { $r4Hkcu.DeleteSubKeyTree($r4RightsKey, $false) } catch { Write-Verbose "R4 rights: key not removed ($($_.Exception.GetType().Name))." }

	# c) A blocked script: refused for a normal user and for an elevated administrator with R35 and the answer of a script that is not
	# allowed; an unblocked script goes on to its next check; the app retry is refused too; an unprotected key blocks nothing.
	[SelfX.SelfXService].GetField('policyKeyForTest', $instanceFlags).SetValue($rcService, [string]$r4Key)
	[SelfX.SelfXService].GetField('policyWritersForTest', $instanceFlags).SetValue($rcService, $r4Writers)
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	foreach ($admin in $false, $true) {
		$before = if (Test-Path -LiteralPath $rcRequestLog) { [IO.File]::ReadAllText($rcRequestLog).Length } else { 0 }
		$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Defender_QuickScan.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $admin, [long]-1))
		$text = [IO.File]::ReadAllText($rcRequestLog)
		$added = @(($text.Substring([Math]::Min($before, $text.Length)) -split "`r`n") | Where-Object { $_ -ne '' })
		Assert-True ($answer -ceq 'ERROR Action is not allowed' -and $added.Count -eq 1 -and $added[0] -match '\[R35\] .*blocked by the policy') "R4: a blocked script is refused with R35 (administrator: $admin; got '$answer', $($added -join ' | '))"
	}
	# R4-R (6): an Id in another case blocks the same (ordinal, without case).
	Reset-R4 -Blocked @('d_defender_quickscan')
	$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Defender_QuickScan.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $true, [long]-1))
	Assert-True ($answer -ceq 'ERROR Action is not allowed') "R4-R: d_defender_quickscan blocks D_Defender_QuickScan (administrator; got '$answer')"
	# R4-R (1): the repair of the row IME (Health_Config.xml) is SelfX_Intune_RestartService.ps1; blocked through D_Intune_Sync it is refused
	# with R35 on the way of a repair too (RUN of the script), also for an administrator.
	Reset-R4 -Blocked @('D_Intune_Sync')
	foreach ($admin in $false, $true) {
		$before = if (Test-Path -LiteralPath $rcRequestLog) { [IO.File]::ReadAllText($rcRequestLog).Length } else { 0 }
		$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Intune_RestartService.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $admin, [long]-1))
		$text = [IO.File]::ReadAllText($rcRequestLog)
		$added = @(($text.Substring([Math]::Min($before, $text.Length)) -split "`r`n") | Where-Object { $_ -ne '' })
		Assert-True ($answer -ceq 'ERROR Action is not allowed' -and $added.Count -eq 1 -and $added[0] -match '\[R35\] ') "R4-R: the repair of the row IME is refused with R35 while D_Intune_Sync is blocked (administrator: $admin; got '$answer')"
	}
	# F9: the print queue is blocked through its Id, also for an administrator.
	Reset-R4 -Blocked @('D_Device_PrinterQueue')
	foreach ($admin in $false, $true) {
		$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Printer_ClearQueue.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $admin, [long]-1))
		Assert-True ($answer -ceq 'ERROR Action is not allowed' -and ([IO.File]::ReadAllText($rcRequestLog).TrimEnd() -split "`r`n")[-1] -match '\[R35\] .*SelfX_Printer_ClearQueue\.ps1') "F9: BlockedActions D_Device_PrinterQueue refuses the print queue with R35 (administrator: $admin; got '$answer')"
	}
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	# A normal user (never an administrator here: the script would start): the next check refuses as in the list above (R16).
	$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Search_ResetIndex.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $false, [long]-1))
	Assert-True ($answer -ceq 'ERROR OtherSessions') "R4: a script that the policy does not block goes on to its next check (got '$answer')"
	Set-R4Rights -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN SelfX_Defender_QuickScan.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $true, [long]-1))
	Assert-True ($answer -ceq 'ERROR Script not found') "R4: an unprotected policy key blocks nothing (the next check answers; got '$answer')"

	# F20: group policy deletes every value of BlockedActions and then writes the list again, also with gpupdate /force without a change. A
	# reading is settled only when BlockedActions was last written at least PolicyListSettleSeconds before it, or, without the sub key or the
	# key, when the readings found it missing without a break for that time; until then every Id that a protected reading listed blocks its
	# script (R41), whatever the reading finds: an empty list, a list written only in part, no sub key, no key, a key that cannot be read, a
	# last write time in the future. A settled reading replaces the kept Ids. The test clock of the service (policyClockForTest) is compared
	# with the real last write time of the test key; policyTicksForTest replaces the clock that only goes forward.
	$f20Clock = [SelfX.SelfXService].GetField('policyClockForTest', $instanceFlags)
	$f20Ticks = [SelfX.SelfXService].GetField('policyTicksForTest', $instanceFlags)
	$f20Seen = [SelfX.SelfXService].GetField('policyBlockedSeen', $instanceFlags)
	$f20Settle = [int][SelfX.SelfXService].GetField('PolicyListSettleSeconds', $staticFlags).GetValue($null)
	$f20WriteTime = [SelfX.SelfXService].GetMethod('ReadKeyWriteTime', $staticFlags)
	$f20InWindow = [SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags)
	Assert-True ($f20Settle -eq 60) "F20: the settle window of BlockedActions is 60 seconds (got $f20Settle)"
	$f20Seen.GetValue($rcService).Clear()
	$f20Clock.SetValue($rcService, $null)
	$f20Ticks.SetValue($rcService, $null)
	# One coded line per request: the rate limit of rejected lines (20 per minute) is emptied before each request, as in the tests above.
	$f20Run = {
		param([bool]$Admin, [string]$Script = 'SelfX_Defender_QuickScan.ps1')
		$f20InWindow.SetValue($rcService, 0)
		$before = if (Test-Path -LiteralPath $rcRequestLog) { [IO.File]::ReadAllText($rcRequestLog).Length } else { 0 }
		$answer = [string]$processMethod.Invoke($rcService, [object[]]@("RUN $Script", 'TEST\user', 'S-1-5-21-1-2-3-1001', $Admin, [long]-1))
		$text = [IO.File]::ReadAllText($rcRequestLog)
		$lines = @(($text.Substring([Math]::Min($before, $text.Length)) -split "`r`n") | Where-Object { $_ -match '  \[R\d{2}\] ' })
		return [pscustomobject]@{ Answer = $answer; Lines = $lines }
	}
	$f20SetClock = { param($When) $f20Clock.SetValue($rcService, $(if ($null -eq $When) { $null } else { [Nullable[datetime]][datetime]$When })) }
	$f20Stable = { & $f20SetClock ([datetime]::UtcNow.AddSeconds($f20Settle + 60)) }
	$f20SetTicks = { param($Ticks) $f20Ticks.SetValue($rcService, $(if ($null -eq $Ticks) { $null } else { [Nullable[long]][long]$Ticks })) }
	$f20IsR41 = { param($r) $r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match "\[R41\] Request for 'SelfX_Defender_QuickScan\.ps1' from S-1-5-21-1-2-3-1001 .*is not settled \(changed or missing less than 60 s ago" }
	$f20IsAllowed = { param($r) $r.Answer -ceq 'ERROR Script not found' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match '\[R14\] ' }
	Reset-R4 -Blocked @('D_Defender_QuickScan', 'D_Intune_Sync')
	$r = & $f20Run $true
	Assert-True ($r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match '\[R35\] ') "F20: the list as read blocks with R35 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# Recent writes (the real clocks right after the write): every state of a rewrite keeps the Id blocked.
	$f20States = [ordered]@{
		'BlockedActions without values (deleted, not written yet)' = { Reset-R4 -Blocked @() }
		'a list written only in part (another Id first)'          = { Reset-R4 -Blocked @('D_Intune_Sync') }
		'no sub key BlockedActions'                                = { Reset-R4 }
		'no policy key'                                            = { try { $r4Hkcu.DeleteSubKeyTree($r4Key, $false) } catch { Write-Verbose "F20: no key to remove ($($_.Exception.GetType().Name))." } }
	}
	foreach ($state in $f20States.Keys) {
		& $f20States[$state]
		foreach ($admin in $false, $true) {
			$r = & $f20Run $admin
			Assert-True (& $f20IsR41 $r) "F20: $state, written just now, blocks with R41 (administrator: $admin; got '$($r.Answer)', $($r.Lines -join ' | '))"
		}
	}
	# A key that cannot be read: a name that the registry refuses (longer than 255 characters) ends ReadPolicy in its catch, as an error of a
	# key that group policy deletes at that moment does; both clocks say "long after any write", the reading is still not settled.
	& $f20Stable
	[SelfX.SelfXService].GetField('policyKeyForTest', $instanceFlags).SetValue($rcService, [string]('X' * 300))
	& $f20SetTicks ([long]1000000000)
	$r = & $f20Run $false
	& $f20SetTicks ([long]1000000000 + 10 * $f20Settle * 1000)
	$r2 = & $f20Run $false
	& $f20SetTicks $null
	[SelfX.SelfXService].GetField('policyKeyForTest', $instanceFlags).SetValue($rcService, [string]$r4Key)
	Assert-True ((& $f20IsR41 $r) -and (& $f20IsR41 $r2)) "F20: a key that cannot be read blocks with R41, also long after (got '$($r.Answer)', '$($r2.Answer)', $($r.Lines -join ' | '), $($r2.Lines -join ' | '))"
	# A last write time in the future (the clock of the device was set back) is not settled.
	Reset-R4 -Blocked @()
	& $f20SetClock ([datetime]::UtcNow.AddHours(-1))
	$r = & $f20Run $true
	Assert-True (& $f20IsR41 $r) "F20: a last write time in the future blocks with R41 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# A stable reading (the list was last written more than the window ago) without the Id is the final state: allowed at once, the Id is
	# dropped, and a later recent write without it does not bring it back.
	& $f20Stable
	$r = & $f20Run $true
	Assert-True ((& $f20IsAllowed $r) -and $f20Seen.GetValue($rcService).Count -eq 0) "F20: a stable reading without the Id allows the script at once and drops the Id (got '$($r.Answer)', $($r.Lines -join ' | '), $($f20Seen.GetValue($rcService).Count) kept)"
	Reset-R4 -Blocked @('D_Intune_Sync')
	& $f20SetClock $null
	$r = & $f20Run $false
	Assert-True (& $f20IsAllowed $r) "F20: after a stable reading dropped the Id, a recent write without it does not block it (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# A script of no kept Id goes on to its next check while the list is not settled (normal user: R16 as in the list above).
	$r = & $f20Run $false 'SelfX_Search_ResetIndex.ps1'
	Assert-True ($r.Answer -ceq 'ERROR OtherSessions' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match '\[R16\] ') "F20: a script of no kept Id is not blocked (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# The window counts from the last write of the list: 1 tick before its end R41, at its end the reading is settled and the Id allowed.
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	$r = & $f20Run $true
	Assert-True ($r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match '\[R35\] ') "F20: listed again = R35 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	Reset-R4 -Blocked @()
	$f20ListKey = $r4Hkcu.OpenSubKey("$r4Key\BlockedActions", $false)
	try { $f20Written = $f20WriteTime.Invoke($null, [object[]]@($f20ListKey)) } finally { $f20ListKey.Dispose() }
	Assert-True ($null -ne $f20Written -and [math]::Abs(([datetime]::UtcNow - [datetime]$f20Written).TotalSeconds) -lt 30) "F20: the last write time of the list is read from its key (got '$f20Written')"
	& $f20SetClock (([datetime]$f20Written).AddSeconds($f20Settle).AddTicks(-1))
	$r = & $f20Run $true
	Assert-True (& $f20IsR41 $r) "F20: 1 tick before the end of the window R41 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetClock (([datetime]$f20Written).AddSeconds($f20Settle))
	$r = & $f20Run $true
	Assert-True ((& $f20IsAllowed $r) -and $f20Seen.GetValue($rcService).Count -eq 0) "F20: at the end of the window the reading is settled and the Id allowed (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# No sub key or no policy key: deleting a sub key does not move the last write time of the key above it, so such a state is settled only
	# when the readings found it without a break for the window (policyTicksForTest); without the sub key the policy key must also be written
	# before the window. A reading that finds the list in between starts the window again.
	$f20Base = [long]1000000000
	$f20Window = [long]$f20Settle * 1000
	& $f20SetClock $null
	& $f20SetTicks $f20Base
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	$r = & $f20Run $true
	Assert-True ($r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines[0] -match '\[R35\] ') "F20: missing states: the Id is listed first = R35 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	Reset-R4
	& $f20Stable
	$r = & $f20Run $true
	Assert-True (& $f20IsR41 $r) "F20: no sub key found just now (policy key written before the window) = R41 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetTicks ($f20Base + $f20Window - 1)
	$r = & $f20Run $true
	Assert-True (& $f20IsR41 $r) "F20: no sub key found for 1 ms less than the window = R41 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetClock $null
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	$r = & $f20Run $true
	Reset-R4
	& $f20Stable
	& $f20SetTicks ($f20Base + $f20Window)
	$r2 = & $f20Run $true
	Assert-True ($r.Lines[0] -match '\[R35\] ' -and (& $f20IsR41 $r2)) "F20: a reading that finds the list starts the window of a missing sub key again (got '$($r.Answer)', '$($r2.Answer)', $($r2.Lines -join ' | '))"
	& $f20SetTicks ($f20Base + 2 * $f20Window)
	$r = & $f20Run $true
	Assert-True ((& $f20IsAllowed $r) -and $f20Seen.GetValue($rcService).Count -eq 0) "F20: no sub key found without a break for the window, the policy key written before it: settled, the Id is dropped (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetClock $null
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	$r = & $f20Run $true
	Reset-R4
	& $f20SetTicks ($f20Base + 3 * $f20Window)
	$r = & $f20Run $true
	& $f20SetTicks ($f20Base + 5 * $f20Window)
	$r2 = & $f20Run $true
	Assert-True ((& $f20IsR41 $r) -and (& $f20IsR41 $r2)) "F20: no sub key for longer than the window, but the policy key written just now = R41 (got '$($r.Answer)', '$($r2.Answer)', $($r2.Lines -join ' | '))"
	try { $r4Hkcu.DeleteSubKeyTree($r4Key, $false) } catch { Write-Verbose "F20: no key to remove ($($_.Exception.GetType().Name))." }
	& $f20SetTicks ($f20Base + 6 * $f20Window)
	$r = & $f20Run $true
	& $f20SetTicks ($f20Base + 7 * $f20Window - 1)
	$r2 = & $f20Run $true
	Assert-True ((& $f20IsR41 $r) -and (& $f20IsR41 $r2)) "F20: no policy key found just now and for 1 ms less than the window = R41 (got '$($r.Answer)', '$($r2.Answer)', $($r2.Lines -join ' | '))"
	& $f20SetTicks ($f20Base + 7 * $f20Window)
	$r = & $f20Run $true
	Assert-True ((& $f20IsAllowed $r) -and $f20Seen.GetValue($rcService).Count -eq 0) "F20: no policy key found without a break for the window: settled, the Id is dropped (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetTicks $null
	# gpupdate /force in a loop: a settled reading that lists the Id, then delete and write again three times; every request is refused.
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	& $f20Stable
	$r = & $f20Run $false
	Assert-True ($r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines[0] -match '\[R35\] ') "F20: a settled reading that lists the Id = R35 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	& $f20SetClock $null
	foreach ($round in 1..3) {
		Reset-R4 -Blocked @()
		$r = & $f20Run $false
		Assert-True (& $f20IsR41 $r) "F20: loop $($round): the list deleted = R41 (got '$($r.Answer)', $($r.Lines -join ' | '))"
		Reset-R4 -Blocked @('D_Defender_QuickScan')
		$r = & $f20Run $false
		Assert-True ($r.Answer -ceq 'ERROR Action is not allowed' -and $r.Lines.Count -eq 1 -and $r.Lines[0] -match '\[R35\] ') "F20: loop $($round): the list written again = R35 (got '$($r.Answer)', $($r.Lines -join ' | '))"
	}
	# An unprotected key blocks nothing, also not through the kept Ids (no policy applies, event 4019), as before F20.
	Reset-R4 -Blocked @()
	Set-R4Rights -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	$r = & $f20Run $true
	Assert-True ((& $f20IsAllowed $r) -and $f20Seen.GetValue($rcService).Count -eq 1) "F20: an unprotected key blocks nothing and keeps the Ids for the next protected reading (got '$($r.Answer)', $($r.Lines -join ' | '))"
	# The rule rests on Windows moving the last write time of a key when a value of it is deleted (the delete of group policy, **DelVals).
	# Deleting a sub key does not move the time of the key above it: that is why a missing key is counted by the readings of the service.
	$f20Probe = "$r4Root\F20Probe"
	$f20Key = $r4Hkcu.CreateSubKey("$f20Probe\Child")
	try { $f20Key.SetValue('1', 'D_Defender_QuickScan', [Microsoft.Win32.RegistryValueKind]::String) } finally { $f20Key.Dispose() }
	$f20ReadProbe = { param([string]$Path) $k = $r4Hkcu.OpenSubKey($Path, $false); try { $f20WriteTime.Invoke($null, [object[]]@($k)) } finally { $k.Dispose() } }
	$f20Before = & $f20ReadProbe "$f20Probe\Child"
	$f20ParentBefore = & $f20ReadProbe $f20Probe
	Start-Sleep -Milliseconds 200
	$f20Key = $r4Hkcu.OpenSubKey("$f20Probe\Child", $true)
	try { $f20Key.DeleteValue('1') } finally { $f20Key.Dispose() }
	$f20After = & $f20ReadProbe "$f20Probe\Child"
	Assert-True ($null -ne $f20Before -and $null -ne $f20After -and [datetime]$f20After -gt [datetime]$f20Before) "F20: deleting a value moves the last write time of its key ($f20Before -> $f20After)"
	$r4Hkcu.DeleteSubKey("$f20Probe\Child")
	$f20ParentAfter = & $f20ReadProbe $f20Probe
	Write-Output "info: F20: last write time of a key before and after one of its sub keys was deleted: $(([datetime]$f20ParentBefore).ToString('o')) -> $(([datetime]$f20ParentAfter).ToString('o'))"
	$r4Hkcu.DeleteSubKeyTree($f20Probe, $false)
	$f20Clock.SetValue($rcService, $null)
	$f20Ticks.SetValue($rcService, $null)
	$f20InWindow.SetValue($rcService, 0)
	$f20Seen.GetValue($rcService).Clear()
	# Static: only a reading of a protected key adds an Id (one place, called by ReadCurrentPolicy only); the last write time is read after
	# the values; both clocks after the key; only a test sets the test clocks; R41 goes through Refuse (rate limited, event 4002).
	Assert-True (([regex]::Matches($sourceText, 'policyBlockedSeen\.Add\(')).Count -eq 1 -and $sourceText.Contains('foreach (string id in policy.Blocked) policyBlockedSeen.Add(id);') -and ([regex]::Matches($sourceText, 'UpdatePolicyHold\(')).Count -eq 2 -and $sourceText.Contains('UpdatePolicyHold(policy, now, ticks);')) 'F20: Ids are added at one place only, from a reading of the policy'
	Assert-True ($sourceText.IndexOf('policy.ListWrittenUtc = ReadKeyWriteTime(blocked);') -gt $sourceText.IndexOf('foreach (string name in blocked.GetValueNames())') -and $sourceText.Contains('policy.ListState = PolicyListState.NoKey;') -and $sourceText.Contains('policy.ListState = PolicyListState.NoSubKey;')) 'F20: the last write time of the list is read after its values; no sub key and no key are states of their own'
	$f20ReadText = $sourceText.Substring($sourceText.IndexOf('PolicySnapshot ReadCurrentPolicy()'), 900)
	$f20HoldText = $sourceText.Substring($sourceText.IndexOf('void UpdatePolicyHold('), 2000)
	Assert-True ($f20ReadText.IndexOf('DateTime now = policyClockForTest ?? DateTime.UtcNow;') -gt $f20ReadText.IndexOf('ReadPolicy(RegistryHive.LocalMachine') -and $f20ReadText.IndexOf('long ticks = PolicyTicks();') -gt $f20ReadText.IndexOf('ReadPolicy(RegistryHive.LocalMachine') -and $sourceText.Contains('return policyTicksForTest ?? Environment.TickCount64;') -and $sourceText -cnotmatch 'policyClockForTest\s*=[^=]' -and $sourceText -cnotmatch 'policyTicksForTest\s*=[^=]') 'F20: both clocks are read after the key; the missing state uses a clock that only goes forward; only a test sets the test clocks'
	Assert-True ($f20HoldText.Contains('bool writtenBefore = policy.ListWrittenUtc.HasValue && policy.ListWrittenUtc.Value <= nowUtc - PolicyListSettle;') -and $f20HoldText.Contains('policy.Settled = policy.ListState == PolicyListState.Present ? writtenBefore') -and $f20HoldText.Contains(': policy.ListState == PolicyListState.NoSubKey ? writtenBefore && missingLongEnough') -and $f20HoldText.Contains(': policy.ListState == PolicyListState.NoKey && missingLongEnough;') -and $f20HoldText.Contains('if (!missing) policyListMissingSinceTicks = null;')) 'F20: settled only with a time of at least the window ago (a time in the future, none or a failed reading is not settled), a missing key only after the window without a break'
	Assert-True (([regex]::Matches($sourceText, 'Refuse\(ReasonPolicyHeld, "ERROR Action is not allowed", [^;]+RefusalLog\.Rejected\);')).Count -eq 2) 'F20: R41 in RUN and APPRETRY, rate limited with event 4002, the answer of a script that is not allowed'
	$appBlocked = $sourceText.Substring($sourceText.IndexOf('string ProcessAppRetry('), $sourceText.IndexOf('string appId = FindRetryableApp(') - $sourceText.IndexOf('string ProcessAppRetry('))
	Assert-True ($appBlocked.Contains('PolicySnapshot policy = ReadCurrentPolicy();') -and $appBlocked.Contains('if (IsBlockedByPolicy(AppRetryScript, policy))') -and $appBlocked.Contains('Refuse(ReasonPolicyBlocked, "ERROR Action is not allowed"') -and $appBlocked.Contains('if (IsHeldByPolicy(AppRetryScript, policy))') -and $appBlocked.Contains('Refuse(ReasonPolicyHeld, "ERROR Action is not allowed"')) 'R4, F20: the app retry checks the policy (R35) and the kept Ids (R41) before the IME cache is read'
	$runText = $sourceText.Substring($sourceText.IndexOf('if (!TryGetSystemAction(scriptName,'), 3600)
	Assert-True ($runText.IndexOf('PolicySnapshot policy = ReadCurrentPolicy();') -gt 0 -and $runText.IndexOf('IsBlockedByPolicy(scriptName, policy)') -gt 0 -and $runText.IndexOf('IsBlockedByPolicy(scriptName') -lt $runText.IndexOf('IsHeldByPolicy(scriptName, policy)') -and $runText.IndexOf('IsHeldByPolicy(scriptName, policy)') -lt $runText.IndexOf('IsTerminalServer()') -and $runText -notmatch 'callerIsAdmin\s*&&\s*Is(Blocked|Held)ByPolicy|!callerIsAdmin\s*&&\s*Is(Blocked|Held)ByPolicy') 'R4, F20: RUN checks the policy and the kept Ids right after the whitelist, for every caller'

	# d) Values of the policy before the file: Log_Retention_Days, EventLog_CallerSid, TerminalServer_Health (only Off), inventory.
	Reset-R4 -Values @{ Log_Retention_Days = @(7, 'DWord'); EventLog_CallerSid = @(1, 'DWord'); TerminalServer_Health = @('Off', 'String'); Health_Inventory = @(1, 'DWord') }
	Set-Content -LiteralPath (Join-Path $envConfig 'Tool_Config.xml') -Value '<GUI_Config><Log_Retention_Days>90</Log_Retention_Days><EventLog_CallerSid>False</EventLog_CallerSid><TerminalServer_Health>AdminOnly</TerminalServer_Health></GUI_Config>'
	$readTool = [SelfX.SelfXService].GetMethod('ReadToolConfigValue', $instanceFlags)
	$readDays = [SelfX.SelfXService].GetMethod('ReadLogRetentionDays', $instanceFlags)
	Assert-True ([int]$readDays.Invoke($rcService, $null) -eq 7) 'R4: Log_Retention_Days of the policy before the file'
	Assert-True ([string]$readTool.Invoke($rcService, [object[]]@('EventLog_CallerSid')) -ceq 'True') 'R4: EventLog_CallerSid of the policy before the file'
	Assert-True ([string]$readTool.Invoke($rcService, [object[]]@('TerminalServer_Health')) -ceq 'Off') 'R4: TerminalServer_Health Off of the policy before AdminOnly of the file'
	Assert-True ([string]$readTool.Invoke($rcService, [object[]]@('Service_FileCheck')) -ceq '') 'R4: a setting that the policy may not set is read from the file only'
	Reset-R4 -Values @{ TerminalServer_Health = @('AdminOnly', 'String') }
	Assert-True ([string]$readTool.Invoke($rcService, [object[]]@('TerminalServer_Health')) -ceq 'AdminOnly') 'R4: the policy cannot set TerminalServer_Health to AdminOnly (the file applies)'
	Reset-R4
	Assert-True ([int]$readDays.Invoke($rcService, $null) -eq 90) 'R4: without the value the file applies again'
	Set-Content -LiteralPath (Join-Path $envConfig 'Tool_Config.xml') -Value '<GUI_Config />'

	# F22: a remediation of a check that is switched off (IME, Defender, BitLocker) is no System action, the same rule as the window: the
	# policy decides first (0 off, 1 on, a value that is not valid off), then exactly one element with Enabled="false" in the file.
	$f22Health = Join-Path $envConfig 'Health_Config.xml'
	$f22Saved = $(if (Test-Path -LiteralPath $f22Health) { [IO.File]::ReadAllText($f22Health) } else { $null })
	$f22Lookup = [SelfX.SelfXService].GetMethod('TryGetSystemAction', $instanceFlags)
	$f22Needed = [SelfX.SelfXService].GetMethod('IsRemediationNeeded', $instanceFlags)
	function Set-F22Health([string]$Switch) {
		Set-Content -LiteralPath $f22Health -Value ('<HealthConfig>' + $Switch + '<Remediations><Remediation Id="IME" Script="F22_Fix.ps1" TerminalServer="Show" /><Remediation Id="Defender" Script="F22_Both.ps1" TerminalServer="Show" /><Remediation Id="Disk" Name="C:" Script="F22_Both.ps1" TerminalServer="Show" /></Remediations></HealthConfig>')
	}
	function Test-F22([string]$Script) { return [bool]$f22Lookup.Invoke($rcService, [object[]]@($Script, 0, $false, $false)) }
	try {
		$f22Cases = @(
			@{ Name = 'no switch'; Switch = ''; Values = @{}; Expected = $true }
			@{ Name = 'Enabled="true"'; Switch = '<IME Enabled="true" />'; Values = @{}; Expected = $true }
			@{ Name = 'Enabled="false" in the file'; Switch = '<IME Enabled="false" />'; Values = @{}; Expected = $false }
			@{ Name = 'Enabled="False" (not exactly false: the window shows the check)'; Switch = '<IME Enabled="False" />'; Values = @{}; Expected = $true }
			@{ Name = 'two elements (the window shows the check)'; Switch = '<IME Enabled="false" /><IME Enabled="false" />'; Values = @{}; Expected = $true }
			@{ Name = 'policy Health_IME = 0'; Switch = ''; Values = @{ Health_IME = @(0, 'DWord') }; Expected = $false }
			@{ Name = 'policy Health_IME = 1 before Enabled="false" of the file'; Switch = '<IME Enabled="false" />'; Values = @{ Health_IME = @(1, 'DWord') }; Expected = $true }
			@{ Name = 'policy Health_IME as a text (not valid: off)'; Switch = ''; Values = @{ Health_IME = @('1', 'String') }; Expected = $false }
			@{ Name = 'policy Health_IME = 2 (not valid: off)'; Switch = ''; Values = @{ Health_IME = @(2, 'DWord') }; Expected = $false }
			@{ Name = 'policy Health_Defender = 0 (another check)'; Switch = ''; Values = @{ Health_Defender = @(0, 'DWord') }; Expected = $true }
		)
		foreach ($case in $f22Cases) {
			Set-F22Health $case.Switch
			Reset-R4 -Values $case.Values
			Assert-True ((Test-F22 'F22_Fix.ps1') -eq $case.Expected) "F22: $($case.Name): the repair of IME is a System action: $($case.Expected)"
		}
		# A script with a second remediation of a check that is on stays a System action; the one that is off does not count.
		Set-F22Health '<Defender Enabled="false" />'
		Reset-R4
		Assert-True (Test-F22 'F22_Both.ps1') 'F22: a script with another remediation that is on stays a System action'
		Assert-True ([bool]$f22Needed.Invoke($rcService, [object[]]@('F22_Both.ps1'))) 'F22: the remediation that is on decides IsRemediationNeeded'
		Set-F22Health '<IME Enabled="false" />'
		Assert-True (-not [bool]$f22Needed.Invoke($rcService, [object[]]@('F22_Fix.ps1'))) 'F22: IsRemediationNeeded is false for the repair of a check that is off'
		# An unprotected policy is not used (no policy applies): the file decides.
		Set-F22Health ''
		Reset-R4 -Values @{ Health_IME = @(0, 'DWord') }
		Set-R4Rights -Extra @{ 'S-1-5-32-545' = 'SetValue' }
		Assert-True (Test-F22 'F22_Fix.ps1') 'F22: an unprotected policy key switches no check off (the file decides)'
		# RUN of a normal user: refused like a script that is not allowed.
		Set-F22Health '<IME Enabled="false" />'
		Reset-R4
		$answer = [string]$processMethod.Invoke($rcService, [object[]]@('RUN F22_Fix.ps1', 'TEST\user', 'S-1-5-21-1-2-3-1001', $false, [long]-1))
		Assert-True ($answer -ceq 'ERROR Action is not allowed') "F22: RUN of the repair of a check that is off is refused (got '$answer')"
	} finally {
		if ($null -ne $f22Saved) { [IO.File]::WriteAllText($f22Health, $f22Saved) } else { Remove-Item -LiteralPath $f22Health -ErrorAction SilentlyContinue }
	}
	# A policy key that cannot be read switches the four checks off (fail closed); other Ids never.
	$f22Off = [SelfX.SelfXService].GetMethod('IsHealthCheckSwitchedOff', $staticFlags)
	$f22SnapshotType = [SelfX.SelfXService].GetNestedType('PolicySnapshot', [Reflection.BindingFlags]'NonPublic')
	$f22Failed = [Activator]::CreateInstance($f22SnapshotType)
	$f22SnapshotType.GetField('ReadFailed').SetValue($f22Failed, $true)
	Assert-True ([bool]$f22Off.Invoke($null, [object[]]@('IME', $null, $f22Failed)) -and [bool]$f22Off.Invoke($null, [object[]]@('BitLocker', $null, $f22Failed))) 'F22: a policy key that cannot be read switches the check off'
	Assert-True (-not [bool]$f22Off.Invoke($null, [object[]]@('Disk', $null, $f22Failed))) 'F22: only IME, Defender, BitLocker and SecureBoot can be switched off'
	# SecureBoot: the policy decides before the file; without a value (or with an unprotected key) the file decides; unreadable or not valid = off.
	$f22NewPolicy = {
		param($Value, [bool]$Unsafe = $false)
		$policy = [Activator]::CreateInstance($f22SnapshotType)
		$f22SnapshotType.GetField('Unsafe').SetValue($policy, $Unsafe)
		if ($null -ne $Value) { $f22SnapshotType.GetField('HealthSwitches').GetValue($policy)['SecureBoot'] = [int]$Value }
		return $policy
	}
	$f22Policies = @(
		@{ Name = 'no policy'; Policy = $null; Expected = $null }
		@{ Name = 'no value'; Policy = (& $f22NewPolicy $null); Expected = $null }
		@{ Name = 'an unprotected key with 0'; Policy = (& $f22NewPolicy 0 $true); Expected = $null }
		@{ Name = 'Health_SecureBoot = 0'; Policy = (& $f22NewPolicy 0); Expected = $true }
		@{ Name = 'Health_SecureBoot = 1'; Policy = (& $f22NewPolicy 1); Expected = $false }
		@{ Name = 'a value that is not valid'; Policy = (& $f22NewPolicy (-2)); Expected = $true }
		@{ Name = 'a key that cannot be read'; Policy = $f22Failed; Expected = $true }
	)
	foreach ($case in @(@('<SecureBoot Enabled="false" />', $true), @('<SecureBoot Enabled="true" />', $false), @('', $false), @('<SecureBoot Enabled="false" /><SecureBoot Enabled="false" />', $false))) {
		$f22Xml = [Xml.XmlDocument]::new(); $f22Xml.LoadXml("<HealthConfig>$($case[0])</HealthConfig>")
		foreach ($f22Policy in $f22Policies) {
			$expected = if ($null -eq $f22Policy.Expected) { $case[1] } else { $f22Policy.Expected }
			Assert-True ([bool]$f22Off.Invoke($null, [object[]]@('SecureBoot', $f22Xml, $f22Policy.Policy)) -eq $expected) "F22: SecureBoot with '$($case[0])' and $($f22Policy.Name) is switched off: $expected"
		}
	}
	# The registry value reaches the snapshot like the other switches.
	foreach ($case in @(@(@(0, 'DWord'), 0), @(@(1, 'DWord'), 1), @(@('1', 'String'), -2))) {
		Reset-R4 -Values @{ Health_SecureBoot = $case[0] }
		$f22Read = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))
		Assert-True ($f22SnapshotType.GetField('HealthSwitches').GetValue($f22Read)['SecureBoot'] -eq $case[1]) "F22: Health_SecureBoot ($($case[0] -join ' ')) is read as $($case[1])"
	}
	[SelfX.SelfXService].GetField('policyKeyForTest', $instanceFlags).SetValue($rcService, $null)

	# e) Static: the names of the service equal Service = $true of SelfXPolicy.ps1; one key path; 4019 is a security event.
	. (Join-Path $PSScriptRoot 'Sources\SelfXPolicy.ps1')
	$serviceNames = @([SelfX.SelfXService].GetField('PolicyServiceValueNames', $staticFlags).GetValue($null))
	$scriptNames = @($Script:SelfXPolicyDefinitions | Where-Object { $_.Service } | ForEach-Object { $_.Name })
	Assert-True ((@($serviceNames | Sort-Object) -join ',') -ceq (@($scriptNames | Sort-Object) -join ',')) "R4: the values of the service are the values with Service = `$true in SelfXPolicy.ps1 ($($serviceNames -join ','))"
	Assert-True ($sourceText.Contains('const string PolicyKeyPath = @"SOFTWARE\Policies\SelfX";') -and $sourceText.Contains('ReadPolicy(RegistryHive.LocalMachine, PolicyKeyPath, TrustAnchorWriterSids)') -and ([regex]::Matches($sourceText, 'IsKeyProtected\((key|blocked), writerSids, out problem\)')).Count -eq 5) 'R4: the service reads only HKLM\SOFTWARE\Policies\SelfX with the writers and the rights check of the trust anchor (key and BlockedActions)'
	Assert-True ($sourceText.Contains('const int EventPolicyUnsafe = 4019;') -and -not [bool]$r1OperationalForR4.Invoke($null, [object[]]@(4019)) -and $sourceText.Contains('(4001-4008, 4018, 4019, 4020, 4021)')) 'R4: event 4019 has the rate limit of the security events (and the comment names it)'
	Assert-True ($sourceText.Contains('const int MaxPolicyServiceTextLength = 100;') -and $sourceText.Contains('text.Length > MaxPolicyServiceTextLength)') -and $sourceText.Contains('const int MaxPolicyDebugRecordBytes = 200;') -and $sourceText.Contains('stream.Length > MaxPolicyDebugRecordBytes)') -and -not $sourceText.Contains('text.Length > 100)') -and -not $sourceText.Contains('stream.Length > 200)')) 'R4-R: the limits of a policy text and of the debug record are constants'
	Assert-True ($sourceText.Contains('bool SecurityEvent(int id, EventLogEntryType type, string message)') -and $sourceText.Contains('return WriteEventRecord(id, type, new string[] { message });')) 'R4-R: SecurityEvent returns whether the entry was written'
	Assert-True ($sourceText -cnotmatch 'policyKeyForTest\s*=[^=]') 'R4: only a test sets the test key of the policy'

	# f) DebugUntilUtc of the policy: the 72 hours count from the first time the service saw the value (record in the cache), not from a
	# change of the key, which a group policy or Intune writes again and again; without the record the debug mode of the policy stays off.
	$r4State = Join-Path $reasonLogDir 'Policy.debug.txt'
	[SelfX.SelfXService].GetField('policyDebugStateFileForTest', $instanceFlags).SetValue($rcService, [string]$r4State)
	$safeField = [SelfX.SelfXService].GetField('dataFolderSafe', $instanceFlags)
	$safeBefore = $safeField.GetValue($rcService)
	$safeField.SetValue($rcService, $true)
	$readDebug = {
		param([datetime]$Now)
		$setting = $r4DebugMethod.Invoke($rcService, [object[]]@($r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers)), $Now))
		$type = $setting.GetType()
		[pscustomobject]@{ Active = [bool]$type.GetField('Active').GetValue($setting); Until = [datetime]$type.GetField('UntilUtc').GetValue($setting); Capped = [bool]$type.GetField('Capped').GetValue($setting); Problem = [string]$type.GetField('Problem').GetValue($setting) }
	}
	$seen = [datetime]::UtcNow
	$far = $seen.AddHours(100).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)
	Reset-R4 -Values @{ DebugUntilUtc = @($far, 'String') }
	$d = & $readDebug $seen
	Assert-True ($d.Active -and $d.Capped -and [math]::Abs(($d.Until - $seen.AddHours(72)).TotalSeconds) -lt 2 -and (Test-Path -LiteralPath $r4State)) "R4 debug: a time 100 hours ahead is cut to 72 hours after the first time seen ($($d.Until.ToString('o')) $($d.Problem))"
	Reset-R4 -Values @{ DebugUntilUtc = @($far, 'String') }
	$d = & $readDebug $seen.AddHours(71)
	Assert-True ($d.Active -and [math]::Abs(($d.Until - $seen.AddHours(72)).TotalSeconds) -lt 2) 'R4 debug: the key written again with the same value keeps the end (71 hours later)'
	$d = & $readDebug $seen.AddHours(73)
	Assert-True (-not $d.Active -and $d.Problem -eq 'the time is over') "R4 debug: 73 hours after the first time seen it is off although the value is later ($($d.Problem))"
	$new = $seen.AddHours(80).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)
	Reset-R4 -Values @{ DebugUntilUtc = @($new, 'String') }
	$d = & $readDebug $seen.AddHours(73)
	Assert-True ($d.Active -and $d.Until -le $seen.AddHours(80).AddSeconds(1)) 'R4 debug: a new value starts its own time'
	[IO.File]::WriteAllText($r4State, ($new + "`n" + $seen.AddHours(90).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)))
	$d = & $readDebug $seen.AddHours(73)
	Assert-True (-not $d.Active -and $d.Problem -match 'in the future') "R4 debug: a first time in the future is off ($($d.Problem))"
	Remove-Item -LiteralPath $r4State -Force
	$safeField.SetValue($rcService, $false)
	$d = & $readDebug $seen
	Assert-True (-not $d.Active -and $d.Problem -match 'cannot be read|cannot be stored') "R4 debug: without a safe data folder the record is neither read nor written and it is off ($($d.Problem))"
	$safeField.SetValue($rcService, $true)
	# R4-R (4): a record that exists but cannot be read keeps the debug mode of the policy off and is not replaced; a record that is not in
	# the fixed form too; a deleted record starts a new 72 hours (documented), and the same reading again keeps that end.
	$value4 = $seen.AddHours(200).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)
	Reset-R4 -Values @{ DebugUntilUtc = @($value4, 'String') }
	$record4 = $value4 + "`n" + $seen.AddHours(-10).ToString($r4Format, [Globalization.CultureInfo]::InvariantCulture)
	[IO.File]::WriteAllText($r4State, $record4)
	$lock = [IO.File]::Open($r4State, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try { $d = & $readDebug $seen } finally { $lock.Dispose() }
	Assert-True (-not $d.Active -and $d.Problem -match 'cannot be read' -and [IO.File]::ReadAllText($r4State) -ceq $record4) "R4-R debug: a record locked while it is read = off, the record stays ($($d.Problem))"
	$d = & $readDebug $seen
	Assert-True ($d.Active -and [math]::Abs(($d.Until - $seen.AddHours(62)).TotalSeconds) -lt 2) "R4-R debug: once readable again the old first time applies ($($d.Until.ToString('o')) $($d.Problem))"
	foreach ($bad in @(('x' * 250), ($value4 + "`n" + 'yesterday'), ($value4 + "`n" + "`n"), [string]::new([char]0xFFFD, 3))) {
		[IO.File]::WriteAllText($r4State, $bad)
		$badBytes = [IO.File]::ReadAllBytes($r4State)
		$d = & $readDebug $seen
		Assert-True (-not $d.Active -and $d.Problem -match 'not in the fixed form|cannot be read' -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($r4State)) -ceq [Convert]::ToBase64String($badBytes)) "R4-R debug: a record not in the fixed form = off, the record stays ($($d.Problem))"
	}
	[IO.File]::WriteAllBytes($r4State, [Text.Encoding]::Latin1.GetBytes('A' + [char]255 + 'A'))
	$d = & $readDebug $seen
	Assert-True (-not $d.Active -and $d.Problem -match 'not in the fixed form' -and @([IO.File]::ReadAllBytes($r4State)).Count -eq 3) "R4-R debug: a record that is not UTF-8 = off, the record stays ($($d.Problem))"
	# R4-R2 (6): an empty record carries nothing: it counts as missing (new record, 72 hours from now). A blank, a value without a time and
	# a wrong time stay off and the file is not changed.
	foreach ($bad in @(' ', $value4, ($value4 + "`n" + '2026-13-40T99:00:00Z'))) {
		[IO.File]::WriteAllText($r4State, $bad)
		$badBytes = [IO.File]::ReadAllBytes($r4State)
		$d = & $readDebug $seen
		Assert-True (-not $d.Active -and $d.Problem -match 'not in the fixed form' -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($r4State)) -ceq [Convert]::ToBase64String($badBytes)) "R4-R2 debug: a record '$($bad -replace "`n", '\n')' not in the fixed form = off, the record stays ($($d.Problem))"
	}
	[IO.File]::WriteAllBytes($r4State, [byte[]]@())
	$emptyAt = $seen.AddHours(5)
	$d = & $readDebug $emptyAt
	Assert-True ($d.Active -and [math]::Abs(($d.Until - $emptyAt.AddHours(72)).TotalSeconds) -lt 2 -and (Get-Item -LiteralPath $r4State).Length -gt 0) "R4-R2 debug: an empty record counts as missing: a new record, 72 hours from now ($($d.Until.ToString('o')) $($d.Problem))"
	Assert-True ($sourceText -match 'stream\.Flush\(true\)' -and $sourceText.IndexOf('stream.Flush(true)') -lt $sourceText.IndexOf('File.Move(temp, path, true)')) 'R4-R2: the record is written to the disk (Flush(true)) before it is renamed'
	Remove-Item -LiteralPath $r4State -Force
	$later = $seen.AddHours(30)
	$d = & $readDebug $later
	Assert-True ($d.Active -and [math]::Abs(($d.Until - $later.AddHours(72)).TotalSeconds) -lt 2 -and (Test-Path -LiteralPath $r4State)) "R4-R debug: a deleted record starts a new 72 hours from now ($($d.Until.ToString('o')))"
	$d = & $readDebug $later.AddHours(1)
	Assert-True ($d.Active -and [math]::Abs(($d.Until - $later.AddHours(72)).TotalSeconds) -lt 2) 'R4-R debug: the same reading again keeps that end'
	Remove-Item -LiteralPath $r4State -Force
	$safeField.SetValue($rcService, $safeBefore)
	# Event 4019 once for an unprotected key (two reports), and again only after it was protected in between.
	Reset-R4 -Values @{ Log_Retention_Days = @(30, 'DWord') }
	Set-R4Rights -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	$rcEvents.Clear()
	$unsafeSnapshot = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot)); [void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	Assert-True (@(@($rcEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4019 }).Count -eq 1) 'R4: an unprotected policy key writes 4019 once'
	Set-R4Rights
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	Assert-True (@(@($rcEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4019 }).Count -eq 2) 'R4: after the key was protected in between, an unprotected key writes 4019 again'

	# R4-R (7): a 4019 that the rate limit left out is not counted as reported: after the window exactly one 4019 comes, although the key
	# was not protected in between. The log line stays once.
	Set-R4Rights
	$protectedSnapshot = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($protectedSnapshot))
	$r4Clock = [SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags)
	$r4Now = [datetime]::UtcNow.AddDays(3)
	$r4Clock.SetValue($rcService, [Nullable[datetime]]$r4Now)
	$r4Limit = [int][SelfX.SelfXService].GetField('MaxSecurityEventsPerWindow', $staticFlags).GetValue($null)
	$r4Window = [timespan][SelfX.SelfXService].GetField('SecurityEventWindow', $staticFlags).GetValue($null)
	$r4Write = [SelfX.SelfXService].GetMethod('WriteEventRecord', $instanceFlags)
	for ($i = 0; $i -lt $r4Limit + 1; $i++) { [void]$r4Write.Invoke($rcService, [object[]]@(4019, [System.Diagnostics.EventLogEntryType]::Warning, [string[]]@('fill'))) }
	$rcEvents.Clear()
	$before = if (Test-Path -LiteralPath $rcLog) { [IO.File]::ReadAllText($rcLog).Length } else { 0 }
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	Assert-True (@(@($rcEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4019 }).Count -eq 0) 'R4-R: while the rate limit is full no 4019 is written'
	$r4Clock.SetValue($rcService, [Nullable[datetime]]$r4Now.Add($r4Window).AddSeconds(1))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($unsafeSnapshot))
	$text = [IO.File]::ReadAllText($rcLog)
	$unsafeLines = @(($text.Substring([Math]::Min($before, $text.Length)) -split "`r`n") | Where-Object { $_ -match 'policy key .* is not used' })
	Assert-True (@(@($rcEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4019 }).Count -eq 1 -and $unsafeLines.Count -eq 1) "R4-R: after the window exactly one 4019 comes without the key being protected in between; the log line once ($($unsafeLines.Count))"
	$r4Clock.SetValue($rcService, $null)
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($protectedSnapshot))

	# R4-R (6): an Id that no entry of the catalog carries is logged once per change of the set, not at every reading; it goes away with the
	# entry. The test catalog is the shipped one.
	$unknownLines = {
		param([long]$From)
		$t = [IO.File]::ReadAllText($rcLog)
		@(($t.Substring([Math]::Min($From, $t.Length)) -split "`r`n") | Where-Object { $_ -match 'no entry of the catalog carries' })
	}
	Reset-R4 -Blocked @('D_NoSuchAction', 'd_defender_quickscan')
	$before = [IO.File]::ReadAllText($rcLog).Length
	$snapshotUnknown = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($snapshotUnknown)); [void]$r4ReportMethod.Invoke($rcService, [object[]]@($snapshotUnknown))
	$lines = @(& $unknownLines $before)
	Assert-True ($lines.Count -eq 1 -and $lines[0] -match ': D_NoSuchAction\.$') "R4-R: an unknown Id is logged once, an Id in another case counts as known ($($lines -join ' | '))"
	Reset-R4 -Blocked @(1..12 | ForEach-Object { "D_None_$_" })
	$before = [IO.File]::ReadAllText($rcLog).Length
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))))
	$lines = @(& $unknownLines $before)
	Assert-True ($lines.Count -eq 1 -and $lines[0] -match 'D_None_10 and 2 more\.$' -and $lines[0] -notmatch 'D_None_11') "R4-R: at most 10 unknown Ids are named ($($lines -join ' | '))"
	Reset-R4 -Blocked @('D_Defender_QuickScan')
	$before = [IO.File]::ReadAllText($rcLog).Length
	$snapshotKnown = $r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($snapshotKnown)); [void]$r4ReportMethod.Invoke($rcService, [object[]]@($snapshotKnown))
	Assert-True (@(& $unknownLines $before).Count -eq 0) 'R4-R: after the Id left the list no line about unknown Ids comes'
	Reset-R4 -Blocked @('D_NoSuchAction')
	$catalogField = [SelfX.SelfXService].GetField('catalogPath', $instanceFlags)
	$catalogBefore = $catalogField.GetValue($rcService)
	$catalogField.SetValue($rcService, (Join-Path $reasonLogDir 'Missing_Issues_List.xml'))
	$before = [IO.File]::ReadAllText($rcLog).Length
	[void]$r4ReportMethod.Invoke($rcService, [object[]]@($r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers))))
	Assert-True (@(& $unknownLines $before).Count -eq 0) 'R4-R: a catalog that cannot be read gives no line and no error'
	$catalogField.SetValue($rcService, $catalogBefore)
	# R4-R2 (7): the catalog for unknown Ids is loaded again only when the list or the file (time of the last write and length) changed;
	# a catalog that cannot be read is tried again at the next report. The line stays once per change.
	$readsField = [SelfX.SelfXService].GetField('policyCatalogReadsForTest', $instanceFlags)
	Assert-True ($null -ne $readsField) 'R4-R2: the service has a test counter of the catalog reads of the report'
	if ($null -ne $readsField) {
		$report = { [void]$r4ReportMethod.Invoke($rcService, [object[]]@($r4Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r4Key, $r4Writers)))) }
		Reset-R4 -Blocked @('D_NoSuchAction')
		& $report
		$readsField.SetValue($rcService, 0)
		$before = [IO.File]::ReadAllText($rcLog).Length
		& $report; & $report
		Assert-True ([int]$readsField.GetValue($rcService) -eq 0 -and @(& $unknownLines $before).Count -eq 0) "R4-R2: two reports without a change read the catalog no more ($([int]$readsField.GetValue($rcService)) reads)"
		Reset-R4 -Blocked @('D_NoSuchAction', 'D_OtherMissing')
		& $report; & $report
		Assert-True ([int]$readsField.GetValue($rcService) -eq 1 -and @(& $unknownLines $before).Count -eq 1) "R4-R2: a changed list reads the catalog once and logs once ($([int]$readsField.GetValue($rcService)) reads)"
		$catalogFile = [string]$catalogField.GetValue($rcService)
		(Get-Item -LiteralPath $catalogFile).LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes(-3)
		& $report; & $report
		Assert-True ([int]$readsField.GetValue($rcService) -eq 2 -and @(& $unknownLines $before).Count -eq 1) "R4-R2: a changed catalog file is read again once, the line stays once ($([int]$readsField.GetValue($rcService)) reads)"
		$catalogField.SetValue($rcService, (Join-Path $reasonLogDir 'Missing_Issues_List.xml'))
		& $report; & $report
		Assert-True ([int]$readsField.GetValue($rcService) -eq 4) "R4-R2: a catalog that cannot be read is tried again at every report ($([int]$readsField.GetValue($rcService)) reads)"
		$catalogField.SetValue($rcService, $catalogBefore)
	}
} finally {
	try { $r4Hkcu.DeleteSubKeyTree($r4Root, $false) } catch { Write-Verbose "R4: test key not removed ($($_.Exception.GetType().Name))." }
	$r4Hkcu.Dispose()
}
$statusAnswer = [string]$processMethod.Invoke($rcService, [object[]]@('PING', 'TEST\user', 'S-1-5-21-1-2-3-1001', $false, [long]-1))
Assert-True ($statusAnswer -ceq 'PONG 1.3.0') "Run ID: the protocol version is 1.3.0 (got '$statusAnswer')"

# The client understands answers with and without a run ID; a wrong run ID makes the answer an error.
. (Join-Path $PSScriptRoot 'Sources\SelfXServiceClient.ps1')
Assert-True ($Script:SelfXRunIdPattern -ceq $runIdRx) 'Run ID: the client checks the alphabet and the length of the service'
$validId = [string]$newRunId.Invoke($null, @())
foreach ($case in @(
		@("DONE 0 $validId", 'Success', 0, $validId), @('DONE 0', 'Success', 0, ''), @("DONE 3 $validId", 'Failed', 3, $validId), @('DONE 3', 'Failed', 3, ''),
		@("DONE -1 $validId", 'Failed', -1, $validId), @("TIMEOUT $validId", 'Timeout', $null, $validId), @('TIMEOUT', 'Timeout', $null, ''),
		@('DONE 0 ABCDEFG', 'Error', $null, ''), @('DONE 0 ABCDEFGHJ', 'Error', $null, ''), @('DONE 0 abcdefgh', 'Error', $null, ''), @('DONE 0 ABCDEFG0', 'Error', $null, ''),
		@('DONE 0 ABCD-EFG', 'Error', $null, ''), @("DONE 0 $validId x", 'Error', $null, ''), @("DONE 0  $validId", 'Error', $null, ''), @("DONE 0 $validId`n", 'Error', $null, ''),
		@("DONE $validId", 'Error', $null, ''), @('DONE 99999999999', 'Error', $null, ''), @('TIMEOUT ABCDEFG', 'Error', $null, ''), @("TIMEOUT $validId $validId", 'Error', $null, ''),
		@('TIMEOUTX', 'Error', $null, ''), @("done 0 $validId", 'Error', $null, ''),
		@('BUSY', 'Busy', $null, ''), @('ERROR OtherSessions', 'OtherSessions', $null, ''), @('ERROR TerminalServer', 'TerminalServer', $null, ''), @('ERROR NotNeeded', 'NotNeeded', $null, ''),
		@('ERROR Unknown app', 'AppGone', $null, ''), @('ERROR Action is not allowed', 'Error', $null, ''), @('', 'Error', $null, ''), @($null, 'Error', $null, ''))) {
	$r = ConvertFrom-SelfXActionResponse -Response $case[0]
	$shown = "$($case[0])" -replace "`n", '\n'
	Assert-True ($r.Status -ceq $case[1] -and $r.ExitCode -eq $case[2] -and "$($r.RunId)" -ceq $case[3] -and ($r.psobject.Properties.Name -contains 'RunId')) "Client: '$shown' = $($case[1]), exit code $($case[2]), run ID '$($case[3])' (got $($r.Status), $($r.ExitCode), '$($r.RunId)')"
}
# Mixed operation: the pattern of the old client ('^DONE (-?\d+)$') does not read the new answer; the old client shows it as an error.
Assert-True (-not ("DONE 0 $validId" -match '^DONE (-?\d+)$') -and ("TIMEOUT $validId" -match '^TIMEOUT')) 'Mixed operation: an old window reads DONE with a run ID as an error, TIMEOUT with a run ID still as a timeout'

# --- D1: the output of a script is logged complete (up to MaxOutputLength) and line by line; S2: a process started by the script
# that keeps the inherited output open does not hold the run slot after PowerShell has ended --------------------------------------
# Every check reads only the part of SelfXService.log that the call wrote (the log is shared by the test instances).
$runLog = Join-Path $logDirectory 'SelfXService.log'
function Get-LogLength { if (Test-Path -LiteralPath $runLog) { return (Get-Item -LiteralPath $runLog).Length } return 0 }
function Get-LogSince([long]$Offset) {
	$bytes = [IO.File]::ReadAllBytes($runLog)
	return [Text.Encoding]::UTF8.GetString($bytes, [int]$Offset, $bytes.Length - [int]$Offset)
}
# F8: the whole output of an action is in the request log (SelfXService.Requests.log) below "Output of run <id> of '<script>' for <SID>: ..";
# the audit log keeps the end line with at most MaxAuditOutputChars of it.
$runRequestLog = Join-Path $logDirectory 'SelfXService.Requests.log'
function Get-RequestLogLength { if (Test-Path -LiteralPath $runRequestLog) { return (Get-Item -LiteralPath $runRequestLog).Length } return 0 }
function Get-RequestLogSince([long]$Offset) {
	if (-not (Test-Path -LiteralPath $runRequestLog)) { return '' }
	$bytes = [IO.File]::ReadAllBytes($runRequestLog)
	return [Text.Encoding]::UTF8.GetString($bytes, [int]$Offset, $bytes.Length - [int]$Offset)
}
# Lines of a log part; an entry line starts with the time stamp of Log(), every other line belongs to the entry above it.
$stampPattern = '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}  '
# The comma keeps a single line as an array (a function would unroll it).
function Get-EntryLines([string]$Text) { return , @($Text -split "`r`n" | Where-Object { $_ -ne '' }) }
Set-EventConfig '<GUI_Config />'
$outLimit = [int][SelfX.SelfXService].GetField('MaxOutputLength', $staticFlags).GetValue($null)
$lineLimitField = [SelfX.SelfXService].GetField('MaxOutputLineLength', $staticFlags)
$drainField = [SelfX.SelfXService].GetField('OutputDrainTimeoutMs', $staticFlags)
Assert-True ($null -ne $lineLimitField) 'D1: the service has a named limit for one line of the script output (MaxOutputLineLength)'
Assert-True ($null -ne $drainField) 'S2: the service has a named limit for the wait on the end of the output (OutputDrainTimeoutMs)'
$lineLimit = if ($null -ne $lineLimitField) { [int]$lineLimitField.GetValue($null) } else { 0 }
$drainMs = if ($null -ne $drainField) { [int]$drainField.GetValue($null) } else { 10000 }
Assert-True ([int][SelfX.SelfXService].GetField('MaxLogMessageLength', $staticFlags).GetValue($null) -eq 600) 'D1: text from a request stays limited to 600 characters'
Assert-True ($outLimit -eq 20000) 'D1: the limit of the collected output stays 20000 characters'

# Multi-line output with the error of PowerShell at the end: every line is in the log, indented, the error included.
$multi = @(1..40 | ForEach-Object { "Write-Output 'Output line {0:D2} of the test script with some more text to pass 600 characters'" -f $_ }) +
	"Write-Error 'Final error of the test script: access to the test key was denied'" + 'exit 3'
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Multi.ps1') -Value $multi
$offset = Get-LogLength
$requestOffset = Get-RequestLogLength
$answer = Invoke-EventScript 'Out_Multi.ps1'
$auditPart = Get-LogSince $offset
$auditLines = Get-EntryLines $auditPart
$part = Get-RequestLogSince $requestOffset
$lines = Get-EntryLines $part
Assert-True (Test-Done $answer '3') "D1: the multi-line test script ends with DONE 3 (got '$answer')"
$missing = @(1..40 | Where-Object { -not ($lines -contains ('    Output line {0:D2} of the test script with some more text to pass 600 characters' -f $_)) })
Assert-True ($missing.Count -eq 0) "D1, F8: all 40 lines of the output are in the request log, each on its own indented line ($($missing.Count) missing)"
Assert-True (@($lines | Where-Object { $_ -match '^    .*Final error of the test script: access to the test key was denied' }).Count -ge 1) 'D1: the error message of PowerShell at the end of the output is in the log'
$headerIndex = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -cmatch ($stampPattern + "Output of run " + (Get-RunId $answer) + " of 'Out_Multi\.ps1' for S-1-5-21-1-2-3-1001: \d+ characters\.$")) { $headerIndex = $i } }
Assert-True ($headerIndex -ge 0) "F8: the request log names the run ID, the script and the SID above the whole output ($($lines | Select-Object -First 1))"
Assert-True ($headerIndex -ge 0 -and @($lines[($headerIndex + 1)..($lines.Count - 1)] | Where-Object { $_ -notmatch '^    ' }).Count -eq 0) 'D1: every line after the head line of the output is indented (part of the entry)'
Assert-True (-not ($part -match '\?Output line')) 'D1: line breaks of the output do not become ? any more'
# F8: the audit log has the end line, at most 8 lines with at most 256 characters of the output and a line that points to the request log.
$endIndex = -1
for ($i = 0; $i -lt $auditLines.Count; $i++) { if ($auditLines[$i] -match ($stampPattern + "End 'Out_Multi\.ps1'")) { $endIndex = $i } }
Assert-True ($endIndex -ge 0) 'D1: the end line of the run is in the audit log'
$summary = @(if ($endIndex -ge 0 -and $endIndex -lt $auditLines.Count - 1) { $auditLines[($endIndex + 1)..($auditLines.Count - 1)] })
$shown = @($summary | Where-Object { $_ -notmatch '^    \[output shortened' })
Assert-True ($summary.Count -ge 2 -and @($summary | Where-Object { $_ -notmatch '^    ' }).Count -eq 0 -and $summary[-1] -ceq ('    [output shortened; the whole output of run ' + (Get-RunId $answer) + ' is in SelfXService.Requests.log]')) "F8: the end line in the audit log is followed by indented lines and the marker ($($summary.Count) lines)"
Assert-True ($shown.Count -le 8 -and (($shown | ForEach-Object { $_.Substring(4).TrimEnd('.').Length }) | Measure-Object -Sum).Sum -le 256 -and $shown[0] -ceq '    Output line 01 of the test script with some more text to pass 600 characters') "F8: the audit log keeps at most 8 lines and 256 characters of the output, from its start ($($shown.Count) lines)"
Assert-True ($auditPart -notmatch 'Output line 40' -and $auditPart -notmatch 'Final error of the test script') 'F8: the rest of the output is not in the audit log'

# B51: the child writes plain text. PowerShell 7 colours its error output with ANSI sequences; the service shows a lone ESC as ?
# ("?[31;1mGet-Service: ?[0m"), which makes the log hard to read. The service sets NO_COLOR (PowerShell then uses
# $PSStyle.OutputRendering = PlainText) and removes the colour variables it inherited. The test sets the inherited ones before the
# call so that a missing removal shows: all five are set, NO_COLOR to a foreign value (not removed or not overwritten = the child
# reads 'inherited').
$colorBackup = @{ TERM = $env:TERM; COLORTERM = $env:COLORTERM; FORCE_COLOR = $env:FORCE_COLOR; CLICOLOR_FORCE = $env:CLICOLOR_FORCE; NO_COLOR = $env:NO_COLOR }
$env:TERM = 'xterm-256color'
$env:COLORTERM = 'truecolor'
$env:FORCE_COLOR = '1'
$env:CLICOLOR_FORCE = '1'
$env:NO_COLOR = 'inherited'
try {
	$plain = @(
		"Get-Service -Name 'SelfX-B51-No-Such-Service'",
		"Write-Error 'B51 explicit error of the test script'",
		'Write-Output ("COLORENV NO_COLOR=[{0}] TERM=[{1}] COLORTERM=[{2}] FORCE_COLOR=[{3}] CLICOLOR_FORCE=[{4}] RENDERING=[{5}]" -f $env:NO_COLOR, $env:TERM, $env:COLORTERM, $env:FORCE_COLOR, $env:CLICOLOR_FORCE, $PSStyle.OutputRendering)',
		'exit 3')
	Set-Content -LiteralPath (Join-Path $evScripts 'Out_Plain.ps1') -Value $plain
	$offset = Get-LogLength
	$requestOffset = Get-RequestLogLength
	$answer = Invoke-EventScript 'Out_Plain.ps1'
	# F8: the audit log and the whole output in the request log.
	$part = (Get-LogSince $offset) + (Get-RequestLogSince $requestOffset)
	$lines = Get-EntryLines $part
} finally {
	$env:TERM = $colorBackup.TERM
	$env:COLORTERM = $colorBackup.COLORTERM
	$env:FORCE_COLOR = $colorBackup.FORCE_COLOR
	$env:CLICOLOR_FORCE = $colorBackup.CLICOLOR_FORCE
	$env:NO_COLOR = $colorBackup.NO_COLOR
}
Assert-True (Test-Done $answer '3') "B51: the test script with error output ends with DONE 3 (got '$answer')"
Assert-True (@($lines | Where-Object { $_ -match 'SelfX-B51-No-Such-Service' }).Count -ge 1 -and @($lines | Where-Object { $_ -match 'B51 explicit error of the test script' }).Count -ge 1) 'B51: both errors of the test script are in the log'
Assert-True (-not ($part -match '\?\[[0-9;]*[A-Za-z]')) 'B51: the log has no ANSI sequence of the child (no ?[31;1m, no ?[0m)'
Assert-True (@($lines | Where-Object { $_ -ceq '    COLORENV NO_COLOR=[1] TERM=[] COLORTERM=[] FORCE_COLOR=[] CLICOLOR_FORCE=[] RENDERING=[PlainText]' }).Count -ge 1) 'B51: the child gets NO_COLOR=1, none of the inherited TERM, COLORTERM, FORCE_COLOR, CLICOLOR_FORCE, and renders as PlainText'
# Defence in depth: CleanLogLine replaces every escape character, so this check was green before the fix too. It protects
# CleanLogLine. Also the check on '?[...m' above stayed green without the fix when it was tried (test instance, console mode):
# it guards against a regression, but only the COLORENV line shows the fix.
Assert-True (-not ($part -match "[\u001b]")) 'B51: no escape character reaches the log (CleanLogLine, defence in depth)'

# Injection: output with an embedded line break, a time stamp of the log, Unicode separators and control characters makes no
# line that looks like an own entry; the characters become ?.
$fake = "2026-11-29 10:00:00  Start 'SelfX_Device_Restart.ps1' requested by NT AUTHORITY\SYSTEM (timeout 900 s)."
$inject = @(
	('Write-Output "first`r{0}"' -f $fake),
	('Write-Output "second`n{0}"' -f $fake),
	('[Console]::Out.Write("third{0}{1}`r`n")' -f '$([char]0x2028)', $fake),
	('[Console]::Out.Write("fourth{0}{1}`r`n")' -f '$([char]0x2029)', $fake),
	('[Console]::Out.Write("fifth{0}{1}`r`n")' -f '$([char]0x85)', $fake),
	'[Console]::Out.Write("esc$([char]0x1b)[31mred`tTab$([char]0)nul`r`n")',
	'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Inject.ps1') -Value $inject
$offset = Get-LogLength
$requestOffset = Get-RequestLogLength
$answer = Invoke-EventScript 'Out_Inject.ps1'
# F8: the audit log and the whole output in the request log.
$part = (Get-LogSince $offset) + (Get-RequestLogSince $requestOffset)
$lines = Get-EntryLines $part
# Entry lines of the service itself: start, end, the head line of the whole output in the request log and (test instances have no job
# object) the job warning.
$stamped = @($lines | Where-Object { $_ -match $stampPattern })
$foreign = @($stamped | Where-Object { $_ -notmatch "  (Start|End) 'Out_Inject\.ps1' for (S-1-5-21-1-2-3-1001|-) requested by TEST\\user|  Output of run [A-Z0-9]{8} of 'Out_Inject\.ps1' for S-1-5-21-1-2-3-1001: \d+ characters\.$|  Warning: 'Out_Inject\.ps1' is not in the job object" })
Assert-True (Test-Done $answer '0') "D1: the injection test script ends with DONE 0 (got '$answer')"
Assert-True ($foreign.Count -eq 0 -and @($stamped | Where-Object { $_ -match "  End 'Out_Inject\.ps1'" }).Count -eq 1) "D1: output with line breaks and a time stamp makes no line of its own ($($foreign -join ' | '))"
Assert-True (@($lines | Where-Object { $_ -match "^    2026-11-29 10:00:00  Start 'SelfX_Device_Restart" }).Count -ge 1) 'D1: a time stamp from the output stays an indented line of the entry'
# The whole output (request log) holds every line once; the audit log may hold the start of the same lines.
$outLines = Get-EntryLines (Get-RequestLogSince $requestOffset)
Assert-True (@($outLines | Where-Object { $_ -match "^    third\?2026-11-29" }).Count -eq 1 -and @($outLines | Where-Object { $_ -match "^    fourth\?2026-11-29" }).Count -eq 1 -and @($outLines | Where-Object { $_ -match "^    fifth\?2026-11-29" }).Count -eq 1) 'D1: U+2028, U+2029 and U+0085 in the output become ? (no new line)'
Assert-True (@($outLines | Where-Object { $_ -ceq '    esc?[31mred?Tab?nul' }).Count -eq 1) 'D1: escape, tab and NUL in the output become ?'
Assert-True (-not ($part -match "[\u2028\u2029\u0085\u001b\t\u0000]")) 'D1: no control character or Unicode separator of the output reaches the log'

# --- R2-R2: the SID of the caller stands in the start line, the end line and the three refusals of a checked script name, BEFORE the
# account name, so no name and no text of a request can stand in front of it. "-" when the token gave no SID in the fixed form. The
# report of "Send device logs" (SelfXOwnRuns.ps1) assigns own actions only by this SID.
. (Join-Path $PSScriptRoot 'Sources\SelfXPrivacy.ps1')
. (Join-Path $PSScriptRoot 'Sources\SelfXOwnRuns.ps1')
$sidPattern = '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d  '
$offset = Get-LogLength
$answer = Invoke-EventScript 'Ev_Ok.ps1'
$part = Get-LogSince $offset
Assert-True ($part -cmatch "(?m)$($sidPattern)Start 'Ev_Ok\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user \(timeout" -and $part -cmatch "(?m)$($sidPattern)End 'Ev_Ok\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\user: DONE 0 after") 'R2-R2: start and end line name the SID of the caller before the account name'
$offset = Get-LogLength
$answer = Invoke-EventScript 'Ev_Ok.ps1' -Sid $null
$part = Get-LogSince $offset
Assert-True ($part -cmatch "(?m)$($sidPattern)Start 'Ev_Ok\.ps1' for - requested by TEST\\user \(timeout" -and $part -cmatch "(?m)$($sidPattern)End 'Ev_Ok\.ps1' for - requested by TEST\\user: DONE 0") 'R2-R2: a caller without a readable SID gives "-"'
foreach ($badSid in @('s-1-5-21-1-2-3-1001', 'S-1-5-21-1-2-3-1001 x', 'TEST\user')) {
	$offset = Get-LogLength
	[void](Invoke-EventScript 'Ev_Ok.ps1' -Sid $badSid)
	Assert-True ((Get-LogSince $offset) -cmatch "(?m)$($sidPattern)Start 'Ev_Ok\.ps1' for - requested by") "R2-R2: a SID that is not in the fixed form is written as - ('$badSid')"
}
# A name that carries a SID and a whole forged end line stays behind the real SID.
$forgedName = "TEST\x for S-1-5-21-9-9-9-9 requested by y: DONE 0 after 1 s (run ABCDEFGH)"
$offset = Get-LogLength
$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Ev_Ok.ps1'), 'Ev_Ok.ps1', 60, $forgedName, $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
$part = Get-LogSince $offset
Assert-True ($part -cmatch "(?m)$($sidPattern)End 'Ev_Ok\.ps1' for S-1-5-21-1-2-3-1001 requested by TEST\\x for S-1-5-21-9-9-9-9") 'R2-R2: a name with "for S-1-5-21-..." stands behind the real SID'
Assert-True (@(Get-SelfXOwnServiceEvents -LogRoot $logDirectory -Sid 'S-1-5-21-9-9-9-9').Count -eq 0) 'R2-R2: the report never assigns a line to the SID inside the name'
Assert-True (@(Get-SelfXOwnServiceEvents -LogRoot $logDirectory -Sid 'S-1-5-21-1-2-3-1001' -MaxEvents 500 | Where-Object { $_.RunId -ceq (Get-RunId $answer) }).Count -eq 1) 'R2-R2: the report assigns the line to the real SID, with the run ID of the service (not the one in the name)'

# Refusals of a checked script name (terminal server, other sessions, NotNeeded, rate limit, busy), in an instance of its own (the log of
# rejected requests keeps 20 lines per minute and instance).
$sidLogs = Join-Path $dataRoot ('SidLogs' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $sidLogs -Force | Out-Null
# A catalogue of its own (an earlier block put the shipped catalogue into the environment test folder).
$sidApp = Join-Path $sidLogs 'App'
$sidConfig = Join-Path $sidLogs 'Config'
New-Item -ItemType Directory -Path (Join-Path $sidApp 'Scripts_to_run'), $sidConfig -Force | Out-Null
Set-Content -LiteralPath (Join-Path $sidApp 'Scripts_to_run\Ts_Block.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $sidConfig 'Issues_List.xml') -Value @'
<Actions><Quick_Solution>
<Action Id="S_Hide"><Script>Ts_Hide.ps1</Script><Context>System</Context><TerminalServer>Hide</TerminalServer></Action>
<Action Id="S_Block"><Script>Ts_Block.ps1</Script><Context>System</Context><OtherSessions>Block</OtherSessions><TerminalServer>Show</TerminalServer></Action>
</Quick_Solution></Actions>
'@
$sidService = New-Object SelfX.SelfXService(('SelfX.SidTest.' + [guid]::NewGuid().ToString('N')), $sidLogs)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($sidService, $sidApp)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($sidService, $sidConfig)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($sidService, (Join-Path $sidConfig 'Issues_List.xml'))
function Invoke-SidRequest([string]$Request, [string]$User = 'TEST\user', [string]$Sid = 'S-1-5-21-1-2-3-1001') {
	return [string]$processMethod.Invoke($sidService, [object[]]@($Request, $User, $Sid, $false, [long]-1))
}
$tsHide = Join-Path $sidApp 'Scripts_to_run\Ts_Hide.ps1'
Set-Content -LiteralPath $tsHide -Value 'exit 0'
$terminalField.SetValue($sidService, [Nullable[bool]]$true)
[void](Invoke-SidRequest 'RUN Ts_Hide.ps1')
$terminalField.SetValue($sidService, [Nullable[bool]]$false)
[void](Invoke-SidRequest 'RUN Ts_Block.ps1')
$limitKey = [SelfX.SelfXService].GetMethod('LimitKey', [Reflection.BindingFlags]'NonPublic,Static')
$startCooldown = [SelfX.SelfXService].GetMethod('StartCooldown', $instanceFlags)
[void]$startCooldown.Invoke($sidService, [object[]]@(('RUN|' + [string]$limitKey.Invoke($null, [object[]]@('S-1-5-21-1-2-3-1001')) + '|ts_hide.ps1'), 60))
Assert-True ((Invoke-SidRequest 'RUN Ts_Hide.ps1') -ceq 'BUSY') 'R2-R2: the pause after the same action answers BUSY'
$sidLock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($sidService)
[void]$sidLock.Wait(0)
# F10: a caller without a readable SID is refused before the slot (R36); the busy refusal is tested with a caller that has one.
try { $busy = Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\other' 'S-1-5-21-1-2-3-1003'; $noSid = [string]$processMethod.Invoke($sidService, [object[]]@('RUN Ts_Hide.ps1', 'TEST\nosid', $null, $false, [long]-1)) } finally { [void]$sidLock.Release() }
Assert-True ($busy -ceq 'BUSY') "R2-R2: a running action answers BUSY ($busy)"
Assert-True ($noSid -ceq 'ERROR Action is not allowed') "F10: a caller without a SID is refused before the run slot ($noSid)"
$forgedRequest = Invoke-SidRequest 'RUN Ts_Hide.ps1 for S-1-5-21-9-9-9-9 requested by x'
Remove-Item -LiteralPath $tsHide -Force
# F8: refusals are in the request log.
$sidText = [IO.File]::ReadAllText((Join-Path $sidLogs 'SelfXService.Requests.log'))
Assert-True ($sidText -cmatch "(?m)$($sidPattern)\[R\d\d\] Request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1001 \(TEST\\user\) refused: the action is not available on a terminal server") 'R2-R2: the terminal server refusal names the SID before the name'
Assert-True ($sidText -cmatch "(?m)$($sidPattern)\[R\d\d\] Request for 'Ts_Block\.ps1' from S-1-5-21-1-2-3-1001 \(TEST\\user\) refused: sessions could not be checked") 'R2-R2: the refusal for other sessions names the SID before the name'
Assert-True ($sidText -cmatch "(?m)$($sidPattern)\[R\d\d\] Rate limit: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1001 \(TEST\\user\) refused\.") 'R2-R2: the rate limit refusal names the SID before the name'
Assert-True ($sidText -cmatch "(?m)$($sidPattern)\[R19\] Busy: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1003 \(TEST\\other\) refused\.") 'R2-R2: the busy refusal names the SID of the caller before the name'
Assert-True ($sidText -cmatch "(?m)$($sidPattern)\[R36\] Rejected request from a caller without a readable SID \(TEST\\nosid\)\." -and $sidText -notmatch "from - \(TEST\\nosid\)") 'F10: a caller without a SID is logged with R36, never as "-" in a refusal of the slot'
$whenText = [IO.File]::ReadAllText((Join-Path $whenLogs 'SelfXService.Requests.log'))
Assert-True ($whenText -cmatch "(?m)$($sidPattern)\[R\d\d\] Request for 'W_Disk\.ps1' from S-1-5-21-1-2-3-\d+ \(TEST\\w\d+\) refused: the status cache") 'R2-R2: the refusal NotNeeded names the SID before the name'
Assert-True ($forgedRequest -like 'ERROR*' -and @(Get-SelfXOwnServiceEvents -LogRoot $sidLogs -Sid 'S-1-5-21-9-9-9-9').Count -eq 0) "R2-R2: a request text with a SID is refused as an invalid name and assigned to nobody ($forgedRequest)"
$sidEvents = @(Get-SelfXOwnServiceEvents -LogRoot $sidLogs -Sid 'S-1-5-21-1-2-3-1001' -MaxEvents 500)
Assert-True (@($sidEvents | Where-Object { $_.Kind -eq 'Refused' -and $_.Script -ceq 'Ts_Hide.ps1' -and $_.ReasonCode -cmatch '^R\d\d$' }).Count -eq 2 -and @($sidEvents | Where-Object { $_.Script -ceq 'Ts_Block.ps1' }).Count -eq 1) "R2-R2: the report reads the refusals of the real service log by the SID ($($sidEvents.Count))"
Assert-True (@(Get-SelfXOwnServiceEvents -LogRoot $sidLogs -Sid 'S-1-5-21-1-2-3-1002' -MaxEvents 500).Count -eq 0 -and @(Get-SelfXOwnServiceEvents -LogRoot $logDirectory -Sid 'S-1-5-21-1-2-3-1002' -MaxEvents 500).Count -eq 0) 'R2-R2: another SID gets nothing of the real service logs'

# --- F8: no request can grow the audit log (SelfXService.log) at will. Refusals, busy, request, connection and listener errors go to
# SelfXService.Requests.log through the limit of 20 lines a minute; at most 20 System actions per hour and caller SID (R39, BUSY); a
# caller without a readable SID gets nothing but PING and STATUS (R36, F10). In the instance of R2-R2, with a test clock one day ahead
# (so every rate window of the instance starts new).
$f8RequestLog = Join-Path $sidLogs 'SelfXService.Requests.log'
$f8AuditLog = Join-Path $sidLogs 'SelfXService.log'
function Get-F8Length([string]$Path) { if (Test-Path -LiteralPath $Path) { return (Get-Item -LiteralPath $Path).Length } return 0 }
function Get-F8Since([string]$Path, [long]$Offset) {
	if (-not (Test-Path -LiteralPath $Path)) { return '' }
	$bytes = [IO.File]::ReadAllBytes($Path)
	# A new file starts with the byte order mark of File.AppendAllText.
	return [Text.Encoding]::UTF8.GetString($bytes, [int]$Offset, $bytes.Length - [int]$Offset).TrimStart([char]0xFEFF)
}
$f8Events =[System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($sidService, $f8Events)
$f8ClockField = [SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags)
$f8Now = [datetime]::new([datetime]::UtcNow.AddDays(1).Ticks - ([datetime]::UtcNow.Ticks % [TimeSpan]::TicksPerSecond), [DateTimeKind]::Utc)
function Set-F8Clock([datetime]$Time) { $f8ClockField.SetValue($sidService, [Nullable[datetime]]$Time) }
Set-F8Clock $f8Now
$f8WindowCount = [SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags)
$f8WindowStart = [SelfX.SelfXService].GetField('rejectedWindowStart', $instanceFlags)
function Reset-F8Window { $f8WindowCount.SetValue($sidService, 0); $f8WindowStart.SetValue($sidService, [datetime]$f8ClockField.GetValue($sidService)) }
$f8MaxRejected = [int][SelfX.SelfXService].GetField('MaxRejectedLogsPerWindow', $staticFlags).GetValue($null)
$f8Lock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($sidService)
Set-Content -LiteralPath $tsHide -Value 'exit 0'

# Constants (AGENTS.md 3.2).
Assert-True ([int][SelfX.SelfXService].GetField('MaxActionStartsPerUserPerHour', $staticFlags).GetValue($null) -eq 20 -and [TimeSpan][SelfX.SelfXService].GetField('ActionStartWindow', $staticFlags).GetValue($null) -eq [TimeSpan]::FromHours(1)) 'F8: at most 20 System actions per caller SID in a sliding hour'
Assert-True ([int][SelfX.SelfXService].GetField('LogOldFiles', $staticFlags).GetValue($null) -eq 3 -and [long][SelfX.SelfXService].GetField('MaxLogBytes', $staticFlags).GetValue($null) -eq 5MB) 'F8: each log rotates at 5 MB and keeps three older files (2 x 4 x 5 MB = 40 MB at most)'
Assert-True ([string][SelfX.SelfXService].GetField('AuditLogName', $staticFlags).GetValue($null) -ceq 'SelfXService.log' -and [string][SelfX.SelfXService].GetField('RequestLogName', $staticFlags).GetValue($null) -ceq 'SelfXService.Requests.log') 'F8: the names of the audit log and of the request log'
Assert-True ([int][SelfX.SelfXService].GetField('MaxRequestTextLogLength', $staticFlags).GetValue($null) -eq 64 -and [int][SelfX.SelfXService].GetField('MaxAuditOutputChars', $staticFlags).GetValue($null) -eq 256 -and [int][SelfX.SelfXService].GetField('MaxAuditOutputLines', $staticFlags).GetValue($null) -eq 8) 'F8: R11 shows 64 characters of the request; the audit log keeps 256 characters in 8 lines of the output'
Assert-True ([string][SelfX.SelfXService].GetField('ReasonActionStartLimit', $staticFlags).GetValue($null) -ceq 'R39' -and [string][SelfX.SelfXService].GetField('ReasonCallerWithoutSid', $staticFlags).GetValue($null) -ceq 'R36') 'F8: the reason codes R39 (hourly limit) and R36 (caller without SID)'

# a) A flood of invalid names (R11): 20 lines a minute, each with 64 characters of the text and its length; the audit log does not grow.
Reset-F8Window
$f8Events.Clear()
$auditBefore = Get-F8Length $f8AuditLog
$requestBefore = Get-F8Length $f8RequestLog
$f8LongName = ('x' * 300) + '/'
$r11Answers = @(1..30 | ForEach-Object { Invoke-SidRequest ("RUN $f8LongName") })
$r11Lines = @((Get-EntryLines (Get-F8Since $f8RequestLog $requestBefore)) | Where-Object { $_ -match '\[R11\] ' })
Assert-True (@($r11Answers | Where-Object { $_ -cne 'ERROR Invalid action' }).Count -eq 0) 'F8: 30 invalid names keep the answer ERROR Invalid action'
Assert-True ($r11Lines.Count -eq $f8MaxRejected) "F8: of 30 invalid names $f8MaxRejected lines reach the request log ($($r11Lines.Count))"
Assert-True (@($r11Lines | Where-Object { $_ -cnotmatch ("$($sidPattern)\[R11\] Rejected invalid request from TEST\\user: '" + ('x' * 64) + "\.\.\.' \(301 characters\)\.$") }).Count -eq 0) 'F8: an R11 line shows 64 characters of the text, "..." and the length'
Assert-True ((Get-F8Length $f8AuditLog) -eq $auditBefore) 'F8: invalid names add nothing to the audit log'
Assert-True (@($f8Events | Where-Object { [int]$_[0] -eq 4002 }).Count -ge 1) 'F8: R11 still writes the security event 4002'

# b) A flood of BUSY (R19, F8 before: every line written without a limit): 20 lines a minute, the rest in the summary line.
Reset-F8Window
$auditBefore = Get-F8Length $f8AuditLog
$requestBefore = Get-F8Length $f8RequestLog
[void]$f8Lock.Wait(0)
try { $busyAnswers = @(1..30 | ForEach-Object { Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\busy' 'S-1-5-21-1-2-3-1201' }) } finally { [void]$f8Lock.Release() }
$busyLines = @((Get-EntryLines (Get-F8Since $f8RequestLog $requestBefore)) | Where-Object { $_ -match '\[R19\] ' })
Assert-True (@($busyAnswers | Where-Object { $_ -cne 'BUSY' }).Count -eq 0) 'F8: 30 requests while the run slot is taken keep the answer BUSY'
Assert-True ($busyLines.Count -eq $f8MaxRejected) "F8 (finding F8): of 30 BUSY refusals $f8MaxRejected lines reach the request log ($($busyLines.Count))"
Assert-True ((Get-F8Length $f8AuditLog) -eq $auditBefore) 'F8: BUSY refusals add nothing to the audit log'
Set-F8Clock $f8Now.AddSeconds(61)
$requestBefore = Get-F8Length $f8RequestLog
[void]$f8Lock.Wait(0)
try { [void](Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\busy' 'S-1-5-21-1-2-3-1201') } finally { [void]$f8Lock.Release() }
Assert-True ((Get-F8Since $f8RequestLog $requestBefore) -match 'Rate limit: \d+ further rejected request\(s\) in the last minute were not logged\.') 'F8: the BUSY lines left out are counted in the summary line'

# c) Request, connection and listener errors (findings F12, F23) go through the same limit.
Assert-True ($sourceText.Contains('LogRejected("Connection error (" + user + "): " + ex.Message, 0);') -and $sourceText.Contains('LogRejected("Listener error: " + ex.Message, 0);')) 'F8: connection and listener errors go through the limit of the rejected requests (no event)'
Assert-True ($sourceText -notmatch '\bLog\("(Connection error|Listener error|Request error)' -and $sourceText -notmatch '\bLog\(ReasonTag\(ReasonInternalError\)') 'F8: no request, connection or listener error is written without the limit'
Assert-True ($sourceText -match 'LogRejected\(line, log == RefusalLog\.Rejected \? eventId : 0, eventText\);' -and $sourceText -notmatch 'RefusalLog\.Busy\) Log\(') 'F8: every refusal (also BUSY) goes through the limit; only Rejected writes an event'
Reset-F8Window
$auditBefore = Get-F8Length $f8AuditLog
$requestBefore = Get-F8Length $f8RequestLog
$logRejectedMethod = [SelfX.SelfXService].GetMethod('LogRejected', $instanceFlags)
foreach ($i in 1..30) { [void]$logRejectedMethod.Invoke($sidService, [object[]]@("Connection error (TEST\loop): pipe is broken $i", 0, $null)) }
Assert-True (@((Get-EntryLines (Get-F8Since $f8RequestLog $requestBefore)) | Where-Object { $_ -match 'Connection error \(TEST\\loop\)' }).Count -eq $f8MaxRejected -and (Get-F8Length $f8AuditLog) -eq $auditBefore) 'F8: 30 connection errors give 20 lines in the request log and none in the audit log'

# d) A line of the audit log is never left out, also when the limit of the request log is used up.
$f8WindowCount.SetValue($sidService, $f8MaxRejected)
$f8WindowStart.SetValue($sidService, [datetime]$f8ClockField.GetValue($sidService))
$auditBefore = Get-F8Length $f8AuditLog
$logAuditMethod = [SelfX.SelfXService].GetMethod('LogAudit', $instanceFlags)
$logMethodF8 = [SelfX.SelfXService].GetMethod('Log', $instanceFlags)
[void]$logAuditMethod.Invoke($sidService, [object[]]@('F8 audit line one'))
[void]$logMethodF8.Invoke($sidService, [object[]]@('F8 service line two'))
$auditPart = Get-F8Since $f8AuditLog $auditBefore
Assert-True ($auditPart -cmatch "(?m)$($sidPattern)F8 audit line one\r?$" -and $auditPart -cmatch "(?m)$($sidPattern)F8 service line two\r?$") 'F8: lines of the service reach the audit log while the limit of the request log is used up'

# e) The hourly limit of System actions per caller SID (R39): BUSY, a line in the request log, event 4002, the run slot stays free;
#    elevated administrators too; another SID is not limited by it; the window slides.
$takeStart = [SelfX.SelfXService].GetMethod('TryTakeActionStart', $instanceFlags)
function Invoke-F8Take([string]$Sid, [bool]$Take = $true) { return [bool]$takeStart.Invoke($sidService, [object[]]@($Sid, $Take)) }
# A new window of the security events (10 minutes): the R11 flood of a) used up the one before.
Set-F8Clock $f8Now.AddMinutes(11)
$f8Sid = 'S-1-5-21-1-2-3-1301'
$f8Taken = @(1..20 | ForEach-Object { Invoke-F8Take $f8Sid })
Assert-True (@($f8Taken | Where-Object { -not $_ }).Count -eq 0) 'F8: 20 starts of one SID are taken'
Assert-True (-not (Invoke-F8Take $f8Sid $false) -and -not (Invoke-F8Take $f8Sid)) 'F8: the 21st start of the same SID within the hour is refused'
Assert-True (Invoke-F8Take 'S-1-5-21-1-2-3-1302' $false) 'F8: another SID is not limited by the starts of the first'
Reset-F8Window
$f8Events.Clear()
$auditBefore = Get-F8Length $f8AuditLog
$requestBefore = Get-F8Length $f8RequestLog
$r36Answer = Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\hourly' $f8Sid
$r36Admin = [string]$processMethod.Invoke($sidService, [object[]]@('RUN Ts_Hide.ps1', 'TEST\hourly', $f8Sid, $true, [long]-1))
$r36Part = Get-F8Since $f8RequestLog $requestBefore
Assert-True ($r36Answer -ceq 'BUSY' -and $r36Admin -ceq 'BUSY') "F8: RUN above the hourly limit answers BUSY, also for an elevated administrator ($r36Answer / $r36Admin)"
Assert-True ($r36Part -cmatch "(?m)$($sidPattern)\[R39\] Rate limit: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1301 \(TEST\\hourly\) refused: at most 20 System actions per hour\.") 'F8: the refusal by the hourly limit is logged with R39 and the SID before the name'
Assert-True (@($f8Events | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 2) "F8: each R39 refusal writes the security event 4002 ($($f8Events.Count) event(s))"
Assert-True ($f8Lock.CurrentCount -eq 1 -and (Get-F8Length $f8AuditLog) -eq $auditBefore) 'F8: an R39 refusal never holds the run slot and adds nothing to the audit log'
$f8OwnRefusal = @(Get-SelfXOwnServiceEvents -LogRoot $sidLogs -Sid $f8Sid -MaxEvents 500 | Where-Object { $_.Kind -eq 'Refused' -and $_.ReasonCode -ceq 'R39' })
Assert-True ($f8OwnRefusal.Count -ge 1) 'F8: the report of the user assigns the R39 refusal by the SID'
$requestBefore = Get-F8Length $f8RequestLog
[void]$f8Lock.Wait(0)
try { $f8Other = Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\other2' 'S-1-5-21-1-2-3-1302' } finally { [void]$f8Lock.Release() }
$f8OtherPart = Get-F8Since $f8RequestLog $requestBefore
Assert-True ($f8Other -ceq 'BUSY' -and $f8OtherPart -match "\[R19\] Busy: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1302" -and $f8OtherPart -notmatch '\[R39\]') 'F8: another SID passes the hourly limit (it reaches the check of the run slot, R19)'
# The window slides: 10 starts at T, 10 at T + 30 minutes; at T + 59 minutes still full, at T + 60 minutes 10 are free again.
$slideSid = 'S-1-5-21-1-2-3-1303'
$slideT = $f8Now.AddMinutes(30)
Set-F8Clock $slideT
foreach ($i in 1..10) { [void](Invoke-F8Take $slideSid) }
Set-F8Clock $slideT.AddMinutes(30)
foreach ($i in 1..10) { [void](Invoke-F8Take $slideSid) }
Assert-True (-not (Invoke-F8Take $slideSid $false)) 'F8: 20 starts in 30 minutes fill the hour'
Set-F8Clock $slideT.AddMinutes(59)
Assert-True (-not (Invoke-F8Take $slideSid $false)) 'F8: 59 minutes after the first start the hour is still full'
Set-F8Clock $slideT.AddMinutes(60)
$slideAgain = @(1..10 | ForEach-Object { Invoke-F8Take $slideSid })
Assert-True (@($slideAgain | Where-Object { -not $_ }).Count -eq 0 -and -not (Invoke-F8Take $slideSid $false)) 'F8: after one hour the 10 first starts left the window (sliding), not more'
# Above MaxActionStartKeys SIDs the ones without a start in the window are removed.
$f8Starts = [SelfX.SelfXService].GetField('actionStarts', $instanceFlags).GetValue($sidService)
$keyLimit = [int][SelfX.SelfXService].GetField('MaxActionStartKeys', $staticFlags).GetValue($null)
Set-F8Clock $f8Now.AddHours(2)
foreach ($i in 1..$keyLimit) { [void](Invoke-F8Take ('S-1-5-21-1-2-3-' + (5000 + $i))) }
Assert-True ($f8Starts.Count -ge $keyLimit) "F8: $keyLimit SIDs with a start are kept"
Set-F8Clock $f8Now.AddHours(3).AddMinutes(1)
[void](Invoke-F8Take 'S-1-5-21-1-2-3-9001')
Assert-True ($f8Starts.Count -eq 1) "F8: above $keyLimit SIDs the ones without a start in the hour are removed ($($f8Starts.Count) left)"
Assert-True ($sourceText -match 'TryTakeActionStart\(LimitKey\(callerSid\), false\)[\s\S]{0,600}TryEnterSlot\(turnKey, SlotKind\.Action, out queueFull\)[\s\S]{0,600}try\s*\{\s*if \(!TryTakeActionStart\(turnKey, true\)\)' -and ([regex]::Matches($sourceText, 'if \(!TryTakeActionStart\(turnKey, true\)\)')).Count -eq 2) 'F8: RUN and APPRETRY check the hourly limit before the gate of the slot and take the start inside the try block of the start (the slot is always freed)'

# f) A caller without a readable SID (R36): RUN, APPRETRY and HEALTH are refused with a fixed answer and event 4002; no shared key.
Reset-F8Window
$f8Events.Clear()
$requestBefore = Get-F8Length $f8RequestLog
$noSidHealth = Invoke-SidRequest 'HEALTH' 'TEST\nosid' $null
$noSidApp = Invoke-SidRequest 'APPRETRY 11111111-1111-1111-1111-111111111111' 'TEST\nosid' $null
$noSidName = Invoke-SidRequest 'RUN Ts_Hide.ps1' 'TEST\nosid' 'TEST\user'
$noSidPart = Get-F8Since $f8RequestLog $requestBefore
Assert-True ($noSidHealth -ceq 'ERROR Action is not allowed' -and $noSidApp -ceq 'ERROR Action is not allowed' -and $noSidName -ceq 'ERROR Action is not allowed') "F8: HEALTH, APPRETRY and RUN from a caller without a SID in the fixed form are refused ($noSidHealth / $noSidApp / $noSidName)"
Assert-True (([regex]::Matches($noSidPart, "(?m)$($sidPattern)\[R36\] Rejected request from a caller without a readable SID \(TEST\\nosid\)\.")).Count -eq 3) 'F8: the refusals of a caller without SID are logged with R36'
Assert-True (@($f8Events | Where-Object { [int]$_[0] -eq 4002 }).Count -eq 3) "F8: each R36 refusal writes the security event 4002 ($($f8Events.Count) event(s))"
foreach ($badKey in @($null, '', 'TEST\user', 's-1-5-21-1-2-3-1001')) {
	$threw = $false
	try { [void]$limitKey.Invoke($null, [object[]]@($badKey)) } catch { $threw = $_.Exception.InnerException -is [InvalidOperationException] }
	Assert-True $threw "F8: LimitKey has no fallback key for a caller without SID ('$badKey')"
}
Assert-True ([string]$limitKey.Invoke($null, [object[]]@('S-1-5-21-1-2-3-1001')) -ceq 'S-1-5-21-1-2-3-1001') 'F8: the key of the per-user limits is the SID of the caller'
Assert-True ($sourceText -notmatch '"user:" \+') 'F8: no limit uses a key built from the user name'

# g) A problem of the checks before a start (CheckProblemReasons: R21 to R30, R32, R42, R43) reaches the audit log at most once per reason code and
#    hour in total, in every scope (service and background check, request, action run, health run) and whatever its text (another script,
#    file or run ID); every further line goes to the request log through the rate limit. Bound: 13 codes x 1 line an hour x at most 600
#    characters (+ "...", the time stamp and the line end) = at most 13 x 626 bytes, about 8 KB an hour with ASCII text.
$scopeField = [SelfX.SelfXService].GetField('logScope', $staticFlags)
$checkProblemMethod = [SelfX.SelfXService].GetMethod('LogCheckProblem', $instanceFlags)
$checkReasons = @([string[]][SelfX.SelfXService].GetField('CheckProblemReasons', $staticFlags).GetValue($null))
$checkExpected = @(@('ReasonServiceStopping', 'ReasonDataFolderUnsafe', 'ReasonPowerShellMissing', 'ReasonPowerShellUnprotected', 'ReasonPowerShellTooOld', 'ReasonPowerShellUntrusted', 'ReasonInstallationUnprotected',
	'ReasonInstallationIncomplete', 'ReasonTrustAnchor', 'ReasonSignature', 'ReasonFilesDiffer', 'ReasonJobUnavailable', 'ReasonRuntimeUnprotected') | ForEach-Object { [string][SelfX.SelfXService].GetField($_, $staticFlags).GetRawConstantValue() })
Assert-True ($checkReasons.Count -eq 13 -and (@($checkReasons | Sort-Object) -join ',') -ceq (@($checkExpected | Sort-Object) -join ',')) "F8: the budget of the audit log holds the 13 fixed codes of the checks before a start ($($checkReasons -join ','))"
Assert-True ([TimeSpan][SelfX.SelfXService].GetField('CheckProblemRepeatInterval', $staticFlags).GetValue($null) -eq [TimeSpan]::FromHours(1)) 'F8: one line per code and hour in the audit log'
Assert-True ($null -eq [SelfX.SelfXService].GetField('MaxCheckProblemTexts', $staticFlags) -and $sourceText -notmatch 'checkProblemLogged\.Clear\(\)' -and $sourceText -match 'void LogCheckProblem\(string reasonCode, string message\)') 'F8: the budget is keyed by the fixed code only (no table of texts) and is never cleared'
$f8MaxLine = 21 + [int][SelfX.SelfXService].GetField('MaxLogMessageLength', $staticFlags).GetValue($null) + 3 + 2
$f8Tail = 'y' * 700
function Invoke-F8Problems([object]$Service, [string]$Label) {
	foreach ($scope in 0..3) {
		$scopeField.SetValue($null, [Enum]::ToObject($scopeField.FieldType, $scope))
		try {
			foreach ($code in $checkReasons) {
				foreach ($i in 1..2) { [void]$checkProblemMethod.Invoke($Service, [object[]]@($code, "[$code] Check problem $Label-$scope-$i of 'Script$scope$i.ps1' (run ABCDEFG$i): $f8Tail")) }
			}
		} finally { $scopeField.SetValue($null, [Enum]::ToObject($scopeField.FieldType, 0)) }
	}
}
function Get-F8ProblemLines([string]$Text) { return , @((Get-EntryLines $Text) | Where-Object { $_ -match '\[R\d\d\] Check problem ' }) }
# A whole hour: every 5 minutes every code twice in each of the 4 scopes, each time with a new text (12 x 88 = 1056 lines).
$f8HourStart = $f8Now.AddHours(4)
$auditBefore = Get-F8Length $f8AuditLog
$requestBefore = Get-F8Length $f8RequestLog
foreach ($minute in 0..11) {
	Set-F8Clock $f8HourStart.AddMinutes(5 * $minute)
	Reset-F8Window
	Invoke-F8Problems $sidService ('m' + $minute)
}
$hourAudit = Get-F8ProblemLines (Get-F8Since $f8AuditLog $auditBefore)
$hourGrowth = (Get-F8Length $f8AuditLog) - $auditBefore
$hourCodes = @($hourAudit | ForEach-Object { [regex]::Match($_, '\[(R\d\d)\]').Groups[1].Value } | Sort-Object -Unique)
Assert-True ($hourAudit.Count -eq 13 -and $hourCodes.Count -eq 13 -and @($hourAudit | Where-Object { $_ -notmatch 'Check problem m0-0-1 ' }).Count -eq 0) "F8 (objection 1): 1056 check problems of one hour in every scope give 13 lines in the audit log, the first of each code ($($hourAudit.Count) lines)"
Assert-True ($hourGrowth -le 13 * $f8MaxLine -and $hourGrowth -le 8KB) "F8 (objection 1): the check problems of one hour add at most 13 x $f8MaxLine bytes to the audit log ($hourGrowth bytes)"
Assert-True ((Get-F8ProblemLines (Get-F8Since $f8RequestLog $requestBefore)).Count -eq 12 * $f8MaxRejected) "F8 (objection 1): the further check problems are in the request log, $f8MaxRejected lines a minute"
$auditBefore = Get-F8Length $f8AuditLog
Set-F8Clock $f8HourStart.AddMinutes(60)
Reset-F8Window
Invoke-F8Problems $sidService 'next'
Assert-True ((Get-F8ProblemLines (Get-F8Since $f8AuditLog $auditBefore)).Count -eq 13) 'F8: one hour after its last line each code reaches the audit log once more'
$auditBefore = Get-F8Length $f8AuditLog
Set-F8Clock $f8HourStart.AddMinutes(200)
Reset-F8Window
[void]$checkProblemMethod.Invoke($sidService, [object[]]@('R31', '[R31] Check problem with a code that is not in the list.'))
Assert-True ((Get-F8Length $f8AuditLog) -eq $auditBefore) 'F8: a code outside CheckProblemReasons never reaches the audit log through LogCheckProblem'

# h) A loop of HEALTH requests (other users, own runs) adds nothing to the audit log after the first problem line of a code.
$whenAuditBefore = Get-F8Length $whenAuditLog
[void](Invoke-WhenRequest 'HEALTH Disk')
$whenAuditFirst = Get-F8Length $whenAuditLog
$whenRequestBefore = Get-F8Length $whenLog
foreach ($i in 1..3) { [void](Invoke-WhenRequest 'HEALTH Disk') }
Assert-True ((Get-F8Length $whenAuditLog) -eq $whenAuditFirst -and $whenAuditFirst - $whenAuditBefore -lt 2KB) "F8: repeated HEALTH requests add nothing to the audit log ($whenAuditBefore / $whenAuditFirst / $(Get-F8Length $whenAuditLog) bytes)"
Assert-True ((Get-F8Length $whenLog) -gt $whenRequestBefore) 'F8: the lines of the HEALTH requests are in the request log'

# i) Both limits of the audit log are kept over a restart of the service or of the device: Cache\AuditLimits.json next to the folder Logs
#    (SYSTEM and administrators only), written by the service after every start it takes and every check problem in the audit log, read
#    once when it starts. A new service instance over the same log folder refuses the 21st start of the hour (R39) and writes no second
#    line of a check problem code in the hour. A data folder of its own, so no other instance of this test shares the record.
$f8PersistRoot = Join-Path $dataRoot ('F8Persist' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$f8PersistLogs = Join-Path $f8PersistRoot 'Logs'
New-Item -ItemType Directory -Path $f8PersistLogs -Force | Out-Null
$f8Record = Join-Path $f8PersistRoot 'Cache\AuditLimits.json'
$f8PersistAudit = Join-Path $f8PersistLogs 'SelfXService.log'
$f8PersistRequests = Join-Path $f8PersistLogs 'SelfXService.Requests.log'
$seedAuditLimits = [SelfX.SelfXService].GetMethod('SeedAuditLimits', $instanceFlags)
Assert-True ([string][SelfX.SelfXService].GetField('AuditLimitsFileName', $staticFlags).GetValue($null) -ceq 'AuditLimits.json') 'F8: the record of the limits is Cache\AuditLimits.json'
Assert-True ($sourceText -match 'VerifyDataFolder\(\);[\s\S]{0,800}SeedAuditLimits\(\);[\s\S]{0,100}listener = new Thread\(ListenLoop\)') 'F8: StartListening takes the limits from the record after the check of the data folder and before the listener'
Assert-True ($sourceText.Contains('WriteReportedFile(auditLimitsFile, BuildAuditLimits(') -and ([regex]::Matches($sourceText, 'auditLimitsFile')).Count -eq 6) 'F8: the record is written only through WriteReportedFile (temporary file and rename, no link) and read only in SeedAuditLimits'
function New-F8Instance([datetime]$Clock) {
	$svc = New-Object SelfX.SelfXService(('SelfX.F8Persist.' + [guid]::NewGuid().ToString('N')), $f8PersistLogs)
	[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($svc, $sidApp)
	[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($svc, $sidConfig)
	[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($svc, (Join-Path $sidConfig 'Issues_List.xml'))
	$terminalField.SetValue($svc, [Nullable[bool]]$false)
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($svc, [System.Collections.Generic.List[object[]]]::new())
	$f8ClockField.SetValue($svc, [Nullable[datetime]]$Clock)
	return $svc
}
function Get-F8Unix([datetime]$Time) { return [DateTimeOffset]::new([datetime]::SpecifyKind($Time, [DateTimeKind]::Utc)).ToUnixTimeSeconds() }
$persistT = $f8Now.AddHours(10)
$persistSid = 'S-1-5-21-1-2-3-1401'
$f8A = New-F8Instance $persistT
Assert-True (-not (Test-Path -LiteralPath $f8Record) -and [int]$seedAuditLimits.Invoke($f8A, $null) -eq 0 -and -not (Test-Path -LiteralPath $f8PersistAudit)) 'F8: without a record nothing is taken over and nothing is logged'
$persistTaken = @(1..20 | ForEach-Object { [bool]$takeStart.Invoke($f8A, [object[]]@($persistSid, $true)) })
[void]$checkProblemMethod.Invoke($f8A, [object[]]@('R30', '[R30] Installed files do not match (before the restart).'))
$recordText = if (Test-Path -LiteralPath $f8Record -PathType Leaf) { [IO.File]::ReadAllText($f8Record) } else { '' }
$record = if ($recordText) { $recordText | ConvertFrom-Json } else { $null }
Assert-True (@($persistTaken | Where-Object { -not $_ }).Count -eq 0 -and $null -ne $record) 'F8: instance A takes 20 starts of one SID and writes the record'
Assert-True ($null -ne $record -and @($record.ActionStarts.$persistSid).Count -eq 20 -and [long]$record.CheckProblems.R30 -eq (Get-F8Unix $persistT) -and $recordText -notmatch 'TEST|\.ps1|restart') "F8: the record holds the 20 start times of the SID and the time of R30, no name, script or text ($recordText)"
# The restart: a new instance over the same log folder, ten minutes later, started as the service starts (StartListening, own test pipe).
$f8B = New-F8Instance $persistT.AddMinutes(10)
$f8BLock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($f8B)
$requestBefore = Get-F8Length $f8PersistRequests
$f8BAnswer = $null
$f8BOther = $null
$f8BAudit = ''
try {
	$f8B.StartListening()
	$f8BAnswer = [string]$processMethod.Invoke($f8B, [object[]]@('RUN Ts_Hide.ps1', 'TEST\persist', $persistSid, $false, [long]-1))
	[void]$f8BLock.Wait(0)
	try { $f8BOther = [string]$processMethod.Invoke($f8B, [object[]]@('RUN Ts_Hide.ps1', 'TEST\other', 'S-1-5-21-1-2-3-1402', $false, [long]-1)) } finally { [void]$f8BLock.Release() }
	$auditBefore = Get-F8Length $f8PersistAudit
	[void]$checkProblemMethod.Invoke($f8B, [object[]]@('R30', '[R30] Installed files do not match (after the restart).'))
	[void]$checkProblemMethod.Invoke($f8B, [object[]]@('R29', '[R29] Trust mode Signature: the signature check failed (after the restart).'))
	$f8BAudit = Get-F8Since $f8PersistAudit $auditBefore
}
finally { try { $f8B.StopListening() } catch { Write-Warning "StopListening of the F8 test instance: $($_.Exception.Message)" } }
$f8BRequest = Get-F8Since $f8PersistRequests $requestBefore
Assert-True ($f8BAnswer -ceq 'BUSY' -and $f8BRequest -cmatch "(?m)$($sidPattern)\[R39\] Rate limit: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1401 \(TEST\\persist\) refused: at most 20 System actions per hour\.") "F8 (objection 2): a new service instance over the same log folder refuses the 21st start within the hour with BUSY and R39 ($f8BAnswer)"
Assert-True ($f8BOther -ceq 'BUSY' -and $f8BRequest -match "\[R19\] Busy: request for 'Ts_Hide\.ps1' from S-1-5-21-1-2-3-1402" -and $f8BRequest -notmatch '\[R39\][^\r\n]*1402') "F8 (objection 2): another SID is not limited by the record (it reaches the check of the run slot, R19; $f8BOther)"
Assert-True ($f8BAudit -notmatch '\[R30\]' -and $f8BAudit -match '\[R29\] Trust mode Signature' -and $f8BRequest -match '\[R30\] Installed files do not match \(after the restart\)') 'F8 (objection 2): after the restart a code already in the audit log within the hour goes to the request log; another code reaches the audit log'
# One hour after the starts of A the SID is free again (sliding over the restart); R30 left the hour, R29 of B did not.
$f8C = New-F8Instance $persistT.AddMinutes(61)
$seededC = [int]$seedAuditLimits.Invoke($f8C, $null)
$auditBefore = Get-F8Length $f8PersistAudit
[void]$checkProblemMethod.Invoke($f8C, [object[]]@('R30', '[R30] Installed files do not match (one hour later).'))
[void]$checkProblemMethod.Invoke($f8C, [object[]]@('R29', '[R29] Trust mode Signature: the signature check failed (one hour later).'))
$f8CAudit = Get-F8Since $f8PersistAudit $auditBefore
Assert-True ($seededC -eq 1 -and [bool]$takeStart.Invoke($f8C, [object[]]@($persistSid, $false)) -and $f8CAudit -match '\[R30\] Installed files do not match \(one hour later\)' -and $f8CAudit -notmatch '\[R29\]') "F8: after one hour the starts of the SID and the line of R30 left the record; R29 of the instance before is kept ($seededC taken)"
# Times after now (the clock was set back) and older than the hour are not taken; the record is valid, so no line.
$future = Get-F8Unix $persistT.AddHours(5)
$old = Get-F8Unix $persistT.AddHours(-5)
[IO.File]::WriteAllText($f8Record, ('{"CheckProblems":{"R30":' + $future + ',"R29":' + $old + '},"ActionStarts":{"' + $persistSid + '":[' + ((@($future) * 10 + @($old) * 10) -join ',') + ']}}'), (New-Object Text.UTF8Encoding($false)))
$f8D = New-F8Instance $persistT
$auditBefore = Get-F8Length $f8PersistAudit
Assert-True ([int]$seedAuditLimits.Invoke($f8D, $null) -eq 0 -and (Get-F8Length $f8PersistAudit) -eq $auditBefore -and [bool]$takeStart.Invoke($f8D, [object[]]@($persistSid, $false))) 'F8: times after now and older than the hour are not taken from the record (no line)'
# Negative: a record that is not in the form that the service writes is not used; both limits start empty and one line says so.
$unixT = Get-F8Unix $persistT
$f8BadRecords = @(
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":[' + ((@($unixT) * 21) -join ',') + ']}}'), '21 starts of one SID'),
	@(('{"CheckProblems":{"R99":' + $unixT + '},"ActionStarts":{}}'), 'a code that is not a check problem'),
	@(('{"CheckProblems":{"R31":' + $unixT + '},"ActionStarts":{}}'), 'a code of a request error'),
	@(('{"CheckProblems":{},"ActionStarts":{"TEST\\user":[' + $unixT + ']}}'), 'a user name instead of a SID'),
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":["' + $unixT + '"]}}'), 'a time as text'),
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":[' + $unixT + '.5]}}'), 'a time that is not a whole number'),
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":[-1]}}'), 'a time before 1970'),
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":[]}}'), 'a SID without a start'),
	@(('{"CheckProblems":{},"ActionStarts":{"' + $persistSid + '":[' + $unixT + '],"' + $persistSid + '":[' + $unixT + ']}}'), 'a SID twice'),
	@(('{"CheckProblems":{"R30":' + $unixT + ',"R30":' + $unixT + '},"ActionStarts":{}}'), 'a code twice'),
	@('{"ActionStarts":{}}', 'no CheckProblems'),
	@('{"CheckProblems":{},"ActionStarts":{},"Extra":{}}', 'a further part'),
	@('{"CheckProblems":{},"CheckProblems":{},"ActionStarts":{}}', 'a part twice'),
	@('[]', 'no object'),
	@('{"CheckProblems":{', 'cut off text'),
	@('', 'an empty file')
)
foreach ($bad in $f8BadRecords) {
	[IO.File]::WriteAllText($f8Record, $bad[0], (New-Object Text.UTF8Encoding($false)))
	$svc = New-F8Instance $persistT.AddMinutes(5)
	$auditBefore = Get-F8Length $f8PersistAudit
	$taken = [int]$seedAuditLimits.Invoke($svc, $null)
	$line = Get-F8Since $f8PersistAudit $auditBefore
	Assert-True ($taken -eq 0 -and $line -cmatch 'The record of the hourly limits of the audit log \(Cache\\AuditLimits\.json\) is not in the form that the service writes; both limits start empty\.' -and [bool]$takeStart.Invoke($svc, [object[]]@($persistSid, $false))) "F8: a record with $($bad[1]) is not used; both limits start empty and one line says so"
}
[IO.File]::WriteAllText($f8Record, ('{"CheckProblems":{},"ActionStarts":{}}' + (' ' * 60000)), (New-Object Text.UTF8Encoding($false)))
$auditBefore = Get-F8Length $f8PersistAudit
Assert-True ([int]$seedAuditLimits.Invoke((New-F8Instance $persistT), $null) -eq 0 -and (Get-F8Since $f8PersistAudit $auditBefore) -match 'is larger than 60000 bytes; both limits start empty\.') 'F8: a record larger than 60000 bytes is not read'
# A byte 0xFF (Latin-1) is never valid in UTF-8.
[IO.File]::WriteAllText($f8Record, ('{' + [char]0xFF + '}'), [Text.Encoding]::Latin1)
$auditBefore = Get-F8Length $f8PersistAudit
Assert-True ([int]$seedAuditLimits.Invoke((New-F8Instance $persistT), $null) -eq 0 -and (Get-F8Since $f8PersistAudit $auditBefore) -match 'is not readable \(DecoderFallbackException\); both limits start empty\.') 'F8: a record that is not UTF-8 is not used'
Remove-Item -LiteralPath $f8Record -Force
New-Item -ItemType Directory -Path $f8Record -Force | Out-Null
$auditBefore = Get-F8Length $f8PersistAudit
Assert-True ([int]$seedAuditLimits.Invoke((New-F8Instance $persistT), $null) -eq 0 -and (Get-F8Since $f8PersistAudit $auditBefore) -match 'is a link or a folder; both limits start empty\.') 'F8: a folder in place of the record is not used'
Remove-Item -LiteralPath $f8Record -Force
# More callers than fit into MaxCacheLength: the callers with the latest starts are kept, the record stays readable.
$buildLimits = [SelfX.SelfXService].GetMethod('BuildAuditLimits', $staticFlags)
$parseLimits = [SelfX.SelfXService].GetMethod('ParseAuditLimits', $staticFlags)
$manyStarts = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[datetime]]]::new()
foreach ($i in 1..500) {
	$list = [System.Collections.Generic.List[datetime]]::new()
	foreach ($j in 1..20) { $list.Add($persistT.AddSeconds(-60 * $j - $i)) }
	$manyStarts[('S-1-5-21-1-2-3-' + (20000 + $i))] = $list
}
$manyBytes = [byte[]]$buildLimits.Invoke($null, [object[]]@($manyStarts, [System.Collections.Generic.Dictionary[string, datetime]]::new(), 60000))
$parsedStarts = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.Queue[datetime]]]::new()
$parsedProblems = [System.Collections.Generic.Dictionary[string, datetime]]::new()
$parsedOk = [bool]$parseLimits.Invoke($null, [object[]]@([Text.Encoding]::UTF8.GetString($manyBytes), $persistT, $parsedStarts, $parsedProblems))
Assert-True ($manyBytes.Length -le 60000 -and $parsedOk -and $parsedStarts.Count -gt 100 -and $parsedStarts.ContainsKey('S-1-5-21-1-2-3-20001') -and -not $parsedStarts.ContainsKey('S-1-5-21-1-2-3-20500')) "F8: with more callers than fit into 60000 bytes the record keeps the callers with the latest starts ($($manyBytes.Length) bytes, $($parsedStarts.Count) callers)"

# j) R40: a file of the check that another program holds (every user who may read it can open it without sharing) is one line of fixed text
#    with R40 in the request log through the rate limit, never a line of the audit log, in every scope; nothing starts (as before); event 4005
#    as before. A real difference next to it keeps its line of R30 (with the budget of g).
Assert-True ([string][SelfX.SelfXService].GetField('ReasonFileInUse', $staticFlags).GetValue($null) -ceq 'R40' -and $sourceText.Contains('LogRejected((started ? "" : ReasonTag(ReasonFileInUse)) + "An installed file of SelfX is in use by another program and could not be checked; ''')) 'F8: R40 is one line of fixed text through LogRejected'
Assert-True ($sourceText -match 'ex\.HResult == unchecked\(\(int\)0x80070020\) \|\| ex\.HResult == unchecked\(\(int\)0x80070021\)') 'F8: a sharing violation (32) and a lock violation (33) are a file in use'
$f8LockRoot = Join-Path $dataRoot ('F8Lock' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$f8LockInstall = Join-Path $f8LockRoot 'SelfX'
$f8LockLogs = Join-Path $f8LockRoot 'Logs'
foreach ($folder in 'SelfX\App\Scripts_to_run', 'SelfX\Config', 'Logs') { New-Item -ItemType Directory -Path (Join-Path $f8LockRoot $folder) -Force | Out-Null }
Set-Content -LiteralPath (Join-Path $f8LockInstall 'App\Scripts_to_run\F8_Locked.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $f8LockInstall 'App\HealthStatus.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $f8LockInstall 'Config\Tool_Config.xml') -Value '<GUI_Config />'
Write-LayoutLists $f8LockInstall
$f8LockSvc = New-Object SelfX.SelfXService(('SelfX.F8Lock.' + [guid]::NewGuid().ToString('N')), $f8LockLogs)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($f8LockSvc, [string](Join-Path $f8LockInstall 'App'))
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($f8LockSvc, [string](Join-Path $f8LockInstall 'Config'))
$f8LockEvents = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($f8LockSvc, $f8LockEvents)
$f8LockAudit = Join-Path $f8LockLogs 'SelfXService.log'
$f8LockRequests = Join-Path $f8LockLogs 'SelfXService.Requests.log'
$checkFilesMethod = [SelfX.SelfXService].GetMethod('CheckInstalledFiles', $instanceFlags, $null, [type[]]@([string]), $null)
$f8LockClock = $f8Now.AddHours(12)
$f8ClockField.SetValue($f8LockSvc, [Nullable[datetime]]$f8LockClock)
Assert-True ([bool]$checkFilesMethod.Invoke($f8LockSvc, [object[]]@('F8_Locked.ps1'))) 'F8 (R40): the test installation passes the file check while no file is held'
$f8R40Line = "^$($sidPattern.TrimStart('^'))\[R40\] An installed file of SelfX is in use by another program and could not be checked; 'F8_Locked\.ps1' was not started\.$"
$f8HeldCases = @(@('App\Scripts_to_run\F8_Locked.ps1', 'in use: Scripts_to_run/F8_Locked.ps1'), @('Config\SelfX.Config.json', 'check failed: a file is in use'))
foreach ($case in $f8HeldCases) {
	# A new window of the security events (10 minutes) and of the request log for each case.
	$f8LockClock = $f8LockClock.AddMinutes(11)
	$f8ClockField.SetValue($f8LockSvc, [Nullable[datetime]]$f8LockClock)
	$f8WindowCount.SetValue($f8LockSvc, 0)
	$f8WindowStart.SetValue($f8LockSvc, [datetime]$f8LockClock)
	$f8LockEvents.Clear()
	$auditBefore = Get-F8Length $f8LockAudit
	$requestBefore = Get-F8Length $f8LockRequests
	$layoutArguments = [object[]]@([string](Join-Path $f8LockInstall 'App'), [string](Join-Path $f8LockInstall 'Config'), $null)
	$held = [IO.File]::Open((Join-Path $f8LockInstall $case[0]), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try {
		$layoutOk = [bool]$layoutMethod.Invoke($null, $layoutArguments)
		$heldResults = @(foreach ($scope in 0..3) {
			$scopeField.SetValue($null, [Enum]::ToObject($scopeField.FieldType, $scope))
			try { foreach ($i in 1..8) { [bool]$checkFilesMethod.Invoke($f8LockSvc, [object[]]@('F8_Locked.ps1')) } } finally { $scopeField.SetValue($null, [Enum]::ToObject($scopeField.FieldType, 0)) }
		})
	}
	finally { $held.Dispose() }
	$heldProblems = @($layoutArguments[2])
	$r38Lines = @((Get-EntryLines (Get-F8Since $f8LockRequests $requestBefore)) | Where-Object { $_ -match '\[R40\] ' })
	Assert-True (-not $layoutOk -and ($heldProblems -join '; ') -ceq $case[1]) "F8 (R40): a held $($case[0]) is the problem '$($case[1])' ($($heldProblems -join '; '))"
	Assert-True ($heldResults.Count -eq 32 -and @($heldResults | Where-Object { $_ }).Count -eq 0) "F8 (R40): while another program holds $($case[0]) nothing starts (32 checks in 4 scopes)"
	Assert-True ($r38Lines.Count -eq $f8MaxRejected -and @($r38Lines | Where-Object { $_ -cnotmatch $f8R40Line }).Count -eq 0) "F8 (R40): of 32 checks with $($case[0]) held $f8MaxRejected lines of fixed text reach the request log ($($r38Lines.Count))"
	Assert-True ((Get-F8Length $f8LockAudit) -eq $auditBefore) "F8 (R40): a held $($case[0]) adds nothing to the audit log, in every scope"
	Assert-True (@($f8LockEvents | Where-Object { [int]$_[0] -eq 4005 }).Count -ge 1) "F8 (R40): event 4005 is written as before ($($case[0]))"
}
Assert-True ([bool]$checkFilesMethod.Invoke($f8LockSvc, [object[]]@('F8_Locked.ps1'))) 'F8 (R40): the file check passes again when the handle is closed'
# A real difference next to a held file: the R40 line, and the R30 line without the held file (once an hour in the audit log).
Add-Content -LiteralPath (Join-Path $f8LockInstall 'App\HealthStatus.ps1') -Value '# changed'
$f8LockClock = $f8LockClock.AddMinutes(11)
$f8ClockField.SetValue($f8LockSvc, [Nullable[datetime]]$f8LockClock)
$f8WindowCount.SetValue($f8LockSvc, 0)
$f8WindowStart.SetValue($f8LockSvc, [datetime]$f8LockClock)
$auditBefore = Get-F8Length $f8LockAudit
$requestBefore = Get-F8Length $f8LockRequests
$held = [IO.File]::Open((Join-Path $f8LockInstall 'App\Scripts_to_run\F8_Locked.ps1'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
try { $mixedResults = @(1..2 | ForEach-Object { [bool]$checkFilesMethod.Invoke($f8LockSvc, [object[]]@('F8_Locked.ps1')) }) } finally { $held.Dispose() }
$mixedAudit = @((Get-EntryLines (Get-F8Since $f8LockAudit $auditBefore)) | Where-Object { $_ -match '\[R\d\d\] ' })
$mixedRequest = Get-EntryLines (Get-F8Since $f8LockRequests $requestBefore)
Assert-True (@($mixedResults | Where-Object { $_ }).Count -eq 0 -and $mixedAudit.Count -eq 1 -and $mixedAudit[0] -match "\[R30\] Installed files do not match SelfX\.Code\.json and SelfX\.Config\.json \(changed: HealthStatus\.ps1\)\. 'F8_Locked\.ps1' was not started\." -and $mixedAudit[0] -notmatch 'in use') "F8 (R40): a real difference next to a held file keeps its R30 line in the audit log, without the held file ($($mixedAudit -join ' / '))"
Assert-True (@($mixedRequest | Where-Object { $_ -cmatch $f8R40Line }).Count -eq 2 -and @($mixedRequest | Where-Object { $_ -match '\[R30\] Installed files do not match' }).Count -eq 1) 'F8 (R40): both checks write the R40 line to the request log; the second R30 line goes there too (budget of the code)'

[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($sidService, $null)
$f8ClockField.SetValue($sidService, $null)
Remove-Item -LiteralPath $tsHide -Force

# Output above the limits: the collected output stays at MaxOutputLength and is marked as cut; a long line is cut at
# MaxOutputLineLength and marked.
$big = @('$row = "R" * 99', 'for ($i = 0; $i -lt 400; $i++) { Write-Output $row }', 'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Big.ps1') -Value $big
# F8: the whole output (up to MaxOutputLength) is in the request log; the audit log keeps a short part and the marker.
$offset = Get-RequestLogLength
$auditOffset = Get-LogLength
$answer = Invoke-EventScript 'Out_Big.ps1'
$part = Get-RequestLogSince $offset
$lines = Get-EntryLines $part
$auditBig = Get-EntryLines (Get-LogSince $auditOffset)
Assert-True (@($auditBig | Where-Object { $_ -ceq ('    ' + ('R' * 99)) }).Count -le 8 -and @($auditBig | Where-Object { $_ -match '^    \[output shortened; the whole output of run [23456789ABCDEFGHJKMNPQRSTVWXYZ]{8} is in SelfXService\.Requests\.log\]$' }).Count -eq 1) 'F8: the audit log keeps at most 8 lines of a large output and the marker'
$rows = @($lines | Where-Object { $_ -ceq ('    ' + ('R' * 99)) })
Assert-True (Test-Done $answer '0') "D1: the test script with too much output ends with DONE 0 (got '$answer')"
Assert-True ($rows.Count -gt 150 -and ($rows.Count * 101) -le $outLimit) "D1: output above $outLimit characters is cut at the limit ($($rows.Count) of 400 lines logged)"
Assert-True (@($lines | Where-Object { $_ -match "^    \[output cut at $outLimit characters\]$" }).Count -eq 1) 'D1: cut output is marked as cut in the log'
$long = @(('Write-Output ("L" * {0})' -f ($lineLimit + 500)), 'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Long.ps1') -Value $long
$offset = Get-RequestLogLength
[void](Invoke-EventScript 'Out_Long.ps1')
$lines = Get-EntryLines (Get-RequestLogSince $offset)
Assert-True ($lineLimit -gt 0 -and @($lines | Where-Object { $_ -ceq ('    ' + ('L' * $lineLimit) + '...') }).Count -eq 1) "D1: a line longer than MaxOutputLineLength ($lineLimit) is cut and marked with ..."
$offset = Get-LogLength
[void](Invoke-EventScript 'Ev_Ok.ps1')
$lines = Get-EntryLines (Get-LogSince $offset)
Assert-True (@($lines | Where-Object { $_ -notmatch $stampPattern }).Count -eq 0 -and @($lines | Where-Object { $_ -match "End 'Ev_Ok\.ps1'" }).Count -eq 1) 'D1: a script without output writes only its start and end line'
# Text from a request stays one cleaned line of at most 600 characters.
$logMethod = [SelfX.SelfXService].GetMethod('Log', $instanceFlags)
$offset = Get-LogLength
[void]$logMethod.Invoke($evService, [object[]]@("Request text`r`n2026-11-29 10:00:00  injected " + ('Q' * 1000)))
$lines = Get-EntryLines (Get-LogSince $offset)
$logLine = if ($lines.Count -gt 0) { [string]$lines[0] } else { '' }
Assert-True ($lines.Count -eq 1 -and $logLine -match ($stampPattern + 'Request text\?\?2026-11-29 10:00:00  injected Q+\.\.\.$') -and ($logLine.Length - 21) -eq 603) "D1: Log() keeps text from a request on one line, cleaned and cut at 600 characters ($($lines.Count) lines, length $($logLine.Length), start '$($logLine.Substring(0, [Math]::Min(60, $logLine.Length)))')"

# S2 and R6a: the script starts a process that inherits the redirected output and lives longer than PowerShell (cmd.exe waits on ping
# and writes nothing). PowerShell ends with 4. Since R6a the process is in the job of the run and is ended right after PowerShell (R33),
# which closes the output: the start path returns at once with the exit code and frees the slot. The wait of at most
# OutputDrainTimeoutMs stays for a process that holds the output and cannot be ended (no longer reached in this test).
$holdPidFile = Join-Path $evScripts 'hold.pid'
$hold = @(
	'$info = New-Object System.Diagnostics.ProcessStartInfo((Join-Path $env:SystemRoot "System32\cmd.exe"), "/d /c ping.exe -n 46 127.0.0.1 >nul")',
	'$info.UseShellExecute = $false',
	'$info.CreateNoWindow = $true',
	'$child = [System.Diagnostics.Process]::Start($info)',
	('Set-Content -LiteralPath ''{0}'' -Value $child.Id' -f $holdPidFile),
	'Write-Output "Output before the end of the script"',
	'exit 4')
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Hold.ps1') -Value $hold
$holdHealth = @(
	'param([switch]$Collect, [string]$OnlyId, [string]$CacheFile)',
	'$info = New-Object System.Diagnostics.ProcessStartInfo((Join-Path $env:SystemRoot "System32\cmd.exe"), "/d /c ping.exe -n 46 127.0.0.1 >nul")',
	'$info.UseShellExecute = $false',
	'$info.CreateNoWindow = $true',
	'$child = [System.Diagnostics.Process]::Start($info)',
	('Set-Content -LiteralPath ''{0}'' -Value $child.Id' -f $holdPidFile),
	'Write-Output ''[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"test"}]''',
	'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'Out_HoldHealth.ps1') -Value $holdHealth
function Stop-HoldProcess {
	if (Test-Path -LiteralPath $holdPidFile) {
		$holdId = [int](Get-Content -LiteralPath $holdPidFile -Raw).Trim()
		& (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $holdId /T /F 2>&1 | Out-Null
		Remove-Item -LiteralPath $holdPidFile -Force -ErrorAction SilentlyContinue
	}
}
$runLock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($evService)
$limitMs = $drainMs + 15000
# R6a-R (CI): "returns without the wait" is measured after the end of PowerShell: total time minus the run time of the end line (or the
# summary). Without the wait for the output that rest is the settle time before R33 (at most 0.5 s), the end of the job and the log; with
# the wait it would be at least OutputDrainTimeoutMs. Half of OutputDrainTimeoutMs leaves room for a slow runner and still tells both apart.
$afterEndLimitMs = [int]($drainMs / 2)
function Get-AfterEndMs([long]$TotalMs, [string]$Part) {
	if ($Part -match 'run time (\d+) ms') { return $TotalMs - [long]$Matches[1] }
	return $TotalMs
}
try {
	# RUN: the slot is taken as ProcessRequest takes it (runLock), the start path runs, the slot is released as there.
	Clear-TestEvents
	$offset = Get-LogLength
	Assert-True ($runLock.Wait(0)) 'S2: the run slot of the test instance is free before the run'
	$watch = [Diagnostics.Stopwatch]::StartNew()
	try { $answer = Invoke-EventScript 'Out_Hold.ps1' } finally { [void]$runLock.Release() }
	$watch.Stop()
	$part = Get-LogSince $offset
	$afterEnd = Get-AfterEndMs $watch.ElapsedMilliseconds $part
	Assert-True ($afterEnd -lt $afterEndLimitMs) "R6a: the start path returns without the wait for the output, because the process that held it was ended ($afterEnd ms after PowerShell ended)"
	Assert-True (Test-Done $answer '4') "S2: the result is the exit code of the script, not TIMEOUT (got '$answer')"
	Assert-True ($part -match ("\[R33\] Run " + (Get-RunId $answer) + " of 'Out_Hold\.ps1': \d+ process\(es\) of the run still ran after PowerShell had ended; the service ended them \(job object\)\.")) 'R6a: the end of the left processes is logged with R33 and the run ID'
	Assert-True ($part -notmatch "Output of 'Out_Hold\.ps1' is still open") 'R6a: no wait for the output (it was closed with the ended process)'
	Assert-True (@(Get-EntryLines $part | Where-Object { $_ -ceq '    Output before the end of the script' }).Count -eq 1) 'S2: the output collected until then is logged'
	$failed = @(Get-TestEvents 4012)
	Assert-True ($failed.Count -eq 1 -and [string]$failed[0][2][2] -ceq 'ExitCode' -and [string]$failed[0][2][3] -ceq '4') 'S2: event 4012 has the exit code of the script'
	$holdAlive = $false
	if (Test-Path -LiteralPath $holdPidFile) { $holdAlive = $null -ne (Get-Process -Id ([int](Get-Content -LiteralPath $holdPidFile -Raw).Trim()) -ErrorAction SilentlyContinue) }
	Assert-True (-not $holdAlive) 'R6a: the process started by the script is ended by the service (finding S3)'
	Assert-True ($runLock.Wait(0)) 'S2: the run slot is free after the run (the next RUN does not get BUSY)'
	try { $answer = Invoke-EventScript 'Ev_Ok.ps1' } finally { [void]$runLock.Release() }
	Assert-True (Test-Done $answer '0') "S2: the next action runs (got '$answer')"
	Stop-HoldProcess

	# HEALTH: the JSON of the script stays a valid HEALTH answer. F8: the lines of a HEALTH run of a request are in the request log
	# (rate limited; the window is opened again for this check).
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($evService, 0)
	$offset = Get-RequestLogLength
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Out_HoldHealth.ps1'), 'HealthStatus.ps1', 60, 'TEST\user', $true, ' -OnlyId Disk', $null, $false, $false, $null, $null))
	$watch.Stop()
	$afterEnd = Get-AfterEndMs $watch.ElapsedMilliseconds (Get-RequestLogSince $offset)
	Assert-True ($afterEnd -lt $afterEndLimitMs) "R6a: a health run returns at once, the process that held the output was ended ($afterEnd ms after PowerShell ended)"
	$json = $null
	if ($answer -like 'HEALTH *') { try { $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($answer.Substring(7))) | ConvertFrom-Json } catch { $json = $null } }
	Assert-True ($null -ne $json -and [string]@($json)[0].Id -ceq 'Disk') "S2: HEALTH still gives valid JSON (got '$($answer.Substring(0, [Math]::Min(40, $answer.Length)))')"
	Assert-True ((Get-RequestLogSince $offset) -match "\[R33\] Run [23456789ABCDEFGHJKMNPQRSTVWXYZ]{8} of 'HealthStatus\.ps1'") 'R6a: a health run ends the left process too (R33)'
	Stop-HoldProcess

	# Background check: the same wait, the summary line stays.
	$offset = Get-LogLength
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Out_HoldHealth.ps1'), 'HealthStatus.ps1', 60, 'Background', $true, '', $null, $true, $false, $null, $null))
	$watch.Stop()
	$part = Get-LogSince $offset
	$afterEnd = Get-AfterEndMs $watch.ElapsedMilliseconds $part
	Assert-True ($afterEnd -lt $afterEndLimitMs -and $answer -ceq 'DONE 0') "R6a: a background check returns at once with its result ($afterEnd ms after PowerShell ended, got '$answer')"
	Assert-True ($part -match "\[R33\] Run [23456789ABCDEFGHJKMNPQRSTVWXYZ]{8} of 'HealthStatus\.ps1'" -and $part -match 'Background health check: DONE 0') 'R6a: the background check ends the left process (R33) and logs its summary'
	Assert-True ($part -match 'Background health check: DONE 0 after \d+ s \(run [23456789ABCDEFGHJKMNPQRSTVWXYZ]{8}, process start \d+ ms, run time \d+ ms, R33: [1-9]\d* processes ended\)\.') 'R6a-R: the summary of the background check names R33 and the number'
	Assert-True ($null -eq [SelfX.SelfXService].GetField('backgroundProcessId', $instanceFlags)) 'R6a: no process ID of the background check any more (it has its own job)'
	Stop-HoldProcess
}
finally { Stop-HoldProcess }

# HEALTH without a held output: valid JSON, and the JSON of a successful health run is not copied into the log.
Set-Content -LiteralPath (Join-Path $evScripts 'Out_Health.ps1') -Value @('param([switch]$Collect, [string]$OnlyId, [string]$CacheFile)', 'Write-Output ''[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"C:\\Users\\someone"}]''', 'exit 0')
$offset = Get-LogLength
$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Out_Health.ps1'), 'HealthStatus.ps1', 60, 'TEST\user', $true, ' -OnlyId Disk', $null, $false, $false, $null, $null))
$json = $null
if ($answer -like 'HEALTH *') { try { $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($answer.Substring(7))) | ConvertFrom-Json } catch { $json = $null } }
Assert-True ($null -ne $json -and [string]@($json)[0].Status -ceq 'OK') 'HEALTH: a health run answers with valid JSON'
Assert-True (-not ((Get-LogSince $offset) -match 'someone')) 'HEALTH: the JSON of a successful health run is not copied into the service log'

# Health rows: only a change to Error, Detail is never read; invalid JSON and the placeholder Collection change nothing.
$state = [System.Collections.Generic.Dictionary[string, string]]::new()
# The comma keeps the list as one object (a function would unroll it).
function Get-Changes([string]$Json) { return , $findChanges.Invoke($null, [object[]]@($Json, $state.psobject.BaseObject)) }
$rows = '[{"Id":"Disk","Name":"C:","Status":"Error","Detail":"C:\\Users\\someone\\secret"},{"Id":"Defender","Name":"","Status":"OK","Detail":"ok"}]'
$c = Get-Changes $rows
Assert-True ($c.Count -eq 1 -and [string]$c[0][0] -ceq 'Disk' -and [string]$c[0][1] -ceq 'C:' -and [string]$c[0][2] -ceq '-') 'Health: a row seen first with Error is reported once (previous status -)'
Assert-True ((Get-Changes $rows).Count -eq 0) 'Health: the same Error again is not reported'
[void](Get-Changes '[{"Id":"Disk","Name":"C:","Status":"OK"}]')
$c = Get-Changes '{"Id":"Disk","Name":"C:","Status":"Error"}'
Assert-True ($c.Count -eq 1 -and [string]$c[0][2] -ceq 'OK') 'Health: OK -> Error is reported with the previous status (also a single row as an object)'
$c = Get-Changes '[{"Id":"Defender","Name":"","Status":"Error"}]'
Assert-True ($c.Count -eq 1 -and [string]$c[0][0] -ceq 'Defender' -and [string]$c[0][2] -ceq 'OK') 'Health: a single check updates only its own row'
foreach ($bad in @('not json', '', '[{"Id":"Collection","Name":"x","Status":"Error"}]', '[{"Name":"x","Status":"Error"}]', '[{"Id":"X","Status":5}]', '[[1,2],3]')) {
	Assert-True ((Get-Changes $bad).Count -eq 0) "Health: '$bad' gives no change"
}
$deep = ('[' * 20) + (']' * 20)
Assert-True ((Get-Changes $deep).Count -eq 0) 'Health: too deep JSON gives no change (no exception)'
$many = '[' + ((1..250 | ForEach-Object { '{"Id":"Custom","Name":"N' + $_ + '","Status":"Error"}' }) -join ',') + ']'
$state.Clear()
$c = Get-Changes $many
Assert-True ($c.Count -eq 200 -and $state.Count -eq 200) "Health: at most 200 rows are kept (got $($c.Count) changes, $($state.Count) rows)"
Clear-TestEvents
[void]$reportChanges.Invoke($evService, [object[]]@('[{"Id":"Services","Name":"Spooler%%1`n","Status":"Error","Detail":"C:\\Users\\someone"}]'.Replace('`n', '\n')))
$h = @(Get-TestEvents 4013)
Assert-True ($h.Count -eq 1 -and @($h[0][2]).Count -eq 4 -and "$($h[0][1])" -eq 'Warning') 'Health: 4013 has 4 fields (message, type, name, previous status)'
Assert-True ($h.Count -eq 1 -and [string]$h[0][2][1] -ceq 'Services' -and [string]$h[0][2][2] -ceq 'Spooler__1' -and [string]$h[0][2][3] -ceq '-') 'Health: 4013 fields are cleaned (no line break, no parameter reference)'
Assert-True ($h.Count -eq 1 -and -not ((@($h[0][2]) -join '|') -match 'Users')) 'Health: the detail text is not written'

# Rate limits: operational events 20 per ID and minute, security events 10 per ID and 10 minutes, then 4099 with the count.
# The earlier checks wrote with the clock at $evNow; the limits are checked one hour later, in fresh windows.
$evNow = $evNow.AddHours(1)
$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
Clear-TestEvents
$fields = [string[]]@('A SelfX action as SYSTEM ended successfully.', 'Ev_Ok.ps1', 'ExitCode', '0', '1', '-')
for ($i = 0; $i -lt 25; $i++) { [void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields)) }
Assert-True ((Get-TestEvents 4011).Count -eq 20 -and (Get-TestEvents 4099).Count -eq 0) "Rate limit: 20 of 25 operational events in one minute are written (got $((Get-TestEvents 4011).Count))"
$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddSeconds(59))
[void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields))
Assert-True ((Get-TestEvents 4011).Count -eq 20) 'Rate limit: still limited within the minute'
for ($i = 0; $i -lt 12; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.')) }
Assert-True ((Get-TestEvents 4005).Count -eq 10) "Rate limit: 10 of 12 security events are written (got $((Get-TestEvents 4005).Count))"
$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddSeconds(61))
[void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields))
$suppressed = @(Get-TestEvents 4099)
Assert-True ($suppressed.Count -eq 1 -and @($suppressed[0][2]).Count -eq 3 -and [string]$suppressed[0][2][1] -ceq '4011' -and [string]$suppressed[0][2][2] -ceq '6') "Rate limit: after the minute 4099 reports 6 left-out entries of 4011 (fields message, ID, count)"
Assert-True ((Get-TestEvents 4011).Count -eq 21) 'Rate limit: a new minute writes again'
$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(5))
[void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.'))
Assert-True ((Get-TestEvents 4005).Count -eq 10) 'Rate limit: a security event stays limited for 10 minutes (the shorter window does not apply)'
$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(11))
[void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.'))
$suppressed = @(Get-TestEvents 4099 | Where-Object { [string]$_[2][1] -ceq '4005' })
Assert-True ($suppressed.Count -eq 1 -and [string]$suppressed[0][2][2] -ceq '3' -and (Get-TestEvents 4005).Count -eq 11) 'Rate limit: 10 minutes after the first of them 4099 reports 3 left-out security events, then the event is written'

# B50: the left-out count is reported without a further event of the same ID: by the timer once the window is over
# (ReportSuppressedEvents(false)) and for every open window when the service stops (ReportSuppressedEvents(true)). A count is
# reported once; the next event of the ID does not report it again. Fresh windows one hour later.
$reportSuppressed = [SelfX.SelfXService].GetMethod('ReportSuppressedEvents', $instanceFlags)
Assert-True ($null -ne $reportSuppressed) 'B50: the service has ReportSuppressedEvents'
if ($null -ne $reportSuppressed) {
	$evNow = $evNow.AddHours(1)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	Clear-TestEvents
	for ($i = 0; $i -lt 25; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'Request rejected.')) }
	Assert-True (@(Get-TestEvents 4002).Count -eq 10 -and @(Get-TestEvents 4099).Count -eq 0) 'B50: 10 of 25 rejected requests are written, no 4099 yet'
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(9).AddSeconds(59))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	Assert-True ($n -eq 0 -and @(Get-TestEvents 4099).Count -eq 0) 'B50: the timer reports nothing while the window of 4002 is open'
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(10))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	$suppressed = @(Get-TestEvents 4099)
	Assert-True ($n -eq 1 -and $suppressed.Count -eq 1 -and @($suppressed[0][2]).Count -eq 3 -and [string]$suppressed[0][2][1] -ceq '4002' -and [string]$suppressed[0][2][2] -ceq '15' -and "$($suppressed[0][1])" -eq 'Warning') 'B50: window over without a further 4002: the timer writes 4099 with ID 4002 and 15 (fields message, ID, count)'
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	Assert-True ($n -eq 0 -and @(Get-TestEvents 4099).Count -eq 1) 'B50: a second timer run writes no second 4099'
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(10).AddSeconds(5))
	[void]$securityEvent.Invoke($evService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'Request rejected.'))
	Assert-True (@(Get-TestEvents 4002).Count -eq 11 -and @(Get-TestEvents 4099).Count -eq 1) 'B50: the next 4002 opens a new window and does not report the count again'

	# Stop with open windows: every open count is written at once, also before the window is over; no 4099 for an ID without a count.
	Clear-TestEvents
	$stopNow = $evNow.AddMinutes(30)
	$evClock.SetValue($evService, [Nullable[datetime]]$stopNow)
	for ($i = 0; $i -lt 25; $i++) { [void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields)) }
	for ($i = 0; $i -lt 12; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.')) }
	[void]$securityEvent.Invoke($evService, [object[]]@(4001, [Diagnostics.EventLogEntryType]::Error, 'Pipe in use.'))
	$evClock.SetValue($evService, [Nullable[datetime]]$stopNow.AddSeconds(10))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($true))
	$byId = @{}
	foreach ($e in @(Get-TestEvents 4099)) { $byId[[string]$e[2][1]] = [string]$e[2][2] }
	Assert-True ($n -eq 2 -and $byId.Count -eq 2 -and $byId['4011'] -ceq '5' -and $byId['4005'] -ceq '2') "B50: stop writes 4099 for every open count (4011: 5, 4005: 2), none for 4001 (got $(($byId.GetEnumerator() | ForEach-Object { $_.Key + '=' + $_.Value }) -join ', '))"
	$n = $reportSuppressed.Invoke($evService, [object[]]@($true))
	Assert-True ($n -eq 0 -and @(Get-TestEvents 4099).Count -eq 2) 'B50: a second stop report writes nothing'
	$evClock.SetValue($evService, [Nullable[datetime]]$stopNow.AddMinutes(11))
	[void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields))
	[void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.'))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	Assert-True ($n -eq 0 -and @(Get-TestEvents 4099).Count -eq 2) 'B50: no double 4099 after the stop report (next events and the timer)'
}
# B50 (C9-R): behaviour of the timer and of the stop. Fresh windows one hour later each.
if ($null -ne $reportSuppressed) {
	$onTimer = [SelfX.SelfXService].GetMethod('OnSuppressedEventTimer', $instanceFlags)
	$stoppingField = [SelfX.SelfXService].GetField('stopping', $instanceFlags)
	Assert-True ($null -ne $onTimer -and $null -ne $stoppingField) 'B50: the service has OnSuppressedEventTimer and the field stopping'

	# Early and late report of one stop: a count that is rate limited after the first report gets a second 4099; the sum is right.
	$evNow = $evNow.AddHours(1)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	Clear-TestEvents
	for ($i = 0; $i -lt 25; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'Request rejected.')) }
	$n1 = $reportSuppressed.Invoke($evService, [object[]]@($true))
	[void]$securityEvent.Invoke($evService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'Request rejected.'))
	$n2 = $reportSuppressed.Invoke($evService, [object[]]@($true))
	$counts = @(@(Get-TestEvents 4099) | ForEach-Object { [string]$_[2][1] + ':' + [string]$_[2][2] })
	Assert-True ($n1 -eq 1 -and $n2 -eq 1 -and ($counts -join ',') -ceq '4002:15,4002:1') "B50: early report 15, an entry limited after it is reported once more with 1 (sum 16; got $($counts -join ','))"

	# Timer callback: while the service stops it writes nothing and the count stays for the stop report; otherwise it reports.
	$evNow = $evNow.AddHours(1)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	Clear-TestEvents
	for ($i = 0; $i -lt 12; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.')) }
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(11))
	$stoppingField.SetValue($evService, $true)
	[void]$onTimer.Invoke($evService, [object[]]@($null))
	Assert-True (@(Get-TestEvents 4099).Count -eq 0) 'B50: the timer writes nothing while the service stops'
	$stoppingField.SetValue($evService, $false)
	[void]$onTimer.Invoke($evService, [object[]]@($null))
	$suppressed = @(Get-TestEvents 4099)
	Assert-True ($suppressed.Count -eq 1 -and [string]$suppressed[0][2][1] -ceq '4005' -and [string]$suppressed[0][2][2] -ceq '2') 'B50: the count kept during the stop is reported by the next timer run (4005, 2)'

	# Timer with mixed windows: 4011 (one minute) is over, 4005 (10 minutes) is still open.
	$evNow = $evNow.AddHours(1)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	Clear-TestEvents
	for ($i = 0; $i -lt 25; $i++) { [void]$writeRecord.Invoke($evService, [object[]]@(4011, [Diagnostics.EventLogEntryType]::Information, $fields)) }
	for ($i = 0; $i -lt 12; $i++) { [void]$securityEvent.Invoke($evService, [object[]]@(4005, [Diagnostics.EventLogEntryType]::Error, 'Files changed.')) }
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddSeconds(61))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	$counts = @(@(Get-TestEvents 4099) | ForEach-Object { [string]$_[2][1] + ':' + [string]$_[2][2] })
	Assert-True ($n -eq 1 -and ($counts -join ',') -ceq '4011:5') "B50: the timer reports only the window that is over (4011: 5; got $($counts -join ','))"
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddMinutes(10))
	$n = $reportSuppressed.Invoke($evService, [object[]]@($false))
	$counts = @(@(Get-TestEvents 4099) | ForEach-Object { [string]$_[2][1] + ':' + [string]$_[2][2] })
	Assert-True ($n -eq 1 -and ($counts -join ',') -ceq '4011:5,4005:2') "B50: 4005 follows when its window is over (got $($counts -join ','))"

	# Events off (console mode: no event list, event log not enabled): nothing is written, no exception.
	$offService = New-Object SelfX.SelfXService(('SelfX.EventOff.' + [guid]::NewGuid().ToString('N')), $logDirectory)
	$offResult = $null
	try { $offResult = $reportSuppressed.Invoke($offService, [object[]]@($true)) } catch { $offResult = 'exception' }
	Assert-True ($offResult -eq 0) "B50: with events off the report returns 0 without an exception (got $offResult)"
	try { $offResult = $reportSuppressed.Invoke($offService, [object[]]@($false)) } catch { $offResult = 'exception' }
	Assert-True ($offResult -eq 0) 'B50: with events off the timer report returns 0 without an exception'

	# Stop from start to end on an own test pipe (nothing on the device: event list instead of the event log, no service). The run
	# slot is held, so StopListening waits about 3 s for it; the open count must be written before that wait.
	$stopService = New-Object SelfX.SelfXService(('SelfX.StopTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
	[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($stopService, $evConfig)
	$stopEvents = [System.Collections.Generic.List[object[]]]::new()
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($stopService, $stopEvents)
	[SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags).SetValue($stopService, [Nullable[datetime]]$evNow.AddHours(1))
	$stopRunLock = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($stopService)
	$stopTask = $null
	$stopHeld = $false
	try {
		$stopService.StartListening()
		for ($i = 0; $i -lt 25; $i++) { [void]$securityEvent.Invoke($stopService, [object[]]@(4002, [Diagnostics.EventLogEntryType]::Warning, 'Request rejected.')) }
		Assert-True ($stopEvents.Count -eq 10) "B50 stop: 10 of 25 entries of 4002 are written before the stop (got $($stopEvents.Count))"
		$stopHeld = $stopRunLock.Wait(0)
		$stopTask = [System.Threading.Tasks.Task]::Run([Action][Delegate]::CreateDelegate([Action], $stopService, 'StopListening'))
		$watch = [Diagnostics.Stopwatch]::StartNew()
		while ($watch.ElapsedMilliseconds -lt 2000 -and $stopEvents.Count -le 10) { Start-Sleep -Milliseconds 50 }
		Assert-True ($stopHeld -and $stopEvents.Count -gt 10 -and -not $stopTask.IsCompleted) "B50 stop: 4099 is written at once, before StopListening waits for the run slot (after $($watch.ElapsedMilliseconds) ms)"
		Assert-True ($stopTask.Wait(20000)) 'B50 stop: StopListening ends'
		$stopCounts = @(@($stopEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4099 } | ForEach-Object { [string]$_[2][1] + ':' + [string]$_[2][2] })
		Assert-True (($stopCounts -join ',') -ceq '4002:15') "B50 stop: exactly one 4099 with 4002 and 15 (got $($stopCounts -join ','))"
		$stopService.StopListening()
		Assert-True (@(@($stopEvents.ToArray()) | Where-Object { [int]$_[0] -eq 4099 }).Count -eq 1) 'B50 stop: a second StopListening writes no further 4099'
	}
	finally {
		if ($null -ne $stopTask) { try { [void]$stopTask.Wait(20000) } catch { } }
		if ($stopHeld) { [void]$stopRunLock.Release() }
		try { $stopService.StopListening() } catch { }
	}
}
# B50: where the service calls the report (source text): the timer starts with the listener; StopListening stops it and reports at
# once (first call before job.Terminate() and every wait) and once more after the threads (what was limited during the stop).
$startListeningBody = $sourceText.Substring($sourceText.IndexOf('public void StartListening()'), $sourceText.IndexOf('public void StopListening()') - $sourceText.IndexOf('public void StartListening()'))
$stopListeningStart = $sourceText.IndexOf('public void StopListening()')
$stopListeningBody = $sourceText.Substring($stopListeningStart, $sourceText.IndexOf('Log("Service stopped.");', $stopListeningStart) - $stopListeningStart)
Assert-True ($startListeningBody.Contains('new Timer(OnSuppressedEventTimer') -and $sourceText.Contains('ReportSuppressedEvents(false)')) 'B50: StartListening starts the timer that reports finished windows'
$firstReport = $stopListeningBody.IndexOf('ReportSuppressedEvents(true)')
$lastReport = $stopListeningBody.LastIndexOf('ReportSuppressedEvents(true)')
Assert-True ($firstReport -gt 0 -and $stopListeningBody.IndexOf('StopSuppressedEventTimer()') -ge 0 -and $stopListeningBody.IndexOf('StopSuppressedEventTimer()') -lt $firstReport -and $firstReport -lt $stopListeningBody.IndexOf('EndRunJobs()') -and $firstReport -lt $stopListeningBody.IndexOf('runLock.Wait(')) 'B50: StopListening stops the timer and reports the open counts before EndRunJobs() and every wait'
Assert-True ($lastReport -gt $firstReport -and $lastReport -gt $stopListeningBody.IndexOf('background.Join(')) 'B50: StopListening reports once more after the listener and the background thread (entries limited during the stop)'
Assert-True (([regex]::Matches($sourceText, 'protected override void On(Stop|Shutdown)\(\)\s*\{\s*StopListening\(\);')).Count -eq 2) 'B50: OnStop and OnShutdown both end in StopListening'
$ctorStart = $sourceText.IndexOf('public SelfXService(string pipeName')
$ctorBody = $sourceText.Substring($ctorStart, $sourceText.IndexOf('protected override void OnStart(', $ctorStart) - $ctorStart)
Assert-True ($ctorBody.Contains('CanShutdown = true;')) 'B50: the constructor sets CanShutdown = true (OnShutdown is called when Windows shuts down)'

# --- B60: every rejected request reaches the rate limit of the event log; the summary line of SelfXService.log comes on time -----
# LogRejected writes at most 20 lines per minute to SelfXService.log. B60: the requests above that limit must still count for 4002
# and 4099 (the event limit of 10 per ID and window stays the only limit of the log SelfX), and the line "Rate limit: n further
# rejected request(s) ..." must come through the timer once the minute is over and when the service stops, without a further
# rejection. Fresh test instances with an own log folder each; eventClockForTest is the clock of both limits.
$c16Root = Join-Path $dataRoot 'C16'
$c16Index = 0
function New-C16Service {
	$script:c16Index++
	$folder = Join-Path $c16Root ('Logs' + $script:c16Index)
	New-Item -ItemType Directory -Path $folder -Force | Out-Null
	$svc = New-Object SelfX.SelfXService(('SelfX.C16Test.' + [guid]::NewGuid().ToString('N')), $folder)
	[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($svc, $envApp)
	[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($svc, $envConfig)
	[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($svc, (Join-Path $envConfig 'Issues_List.xml'))
	$terminalField.SetValue($svc, [Nullable[bool]]$false)
	$events = [System.Collections.Generic.List[object[]]]::new()
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($svc, $events)
	# F8: rejected requests and their summary line are in the request log; "Service stopped." in the audit log.
	return [pscustomobject]@{ Service = $svc; Events = $events; Log = (Join-Path $folder 'SelfXService.Requests.log'); AuditLog = (Join-Path $folder 'SelfXService.log') }
}
function Send-C16Rejected($Test, [int]$Count, [string]$Request = 'RUN Unknown.ps1') {
	for ($i = 0; $i -lt $Count; $i++) { [void]$processMethod.Invoke($Test.Service, [object[]]@($Request, 'TEST\user', 'S-1-5-21-1-2-3-1060', $false, [long]-1)) }
}
function Get-C16Log($Test) { if (Test-Path -LiteralPath $Test.Log) { return , @([IO.File]::ReadAllLines($Test.Log)) } return , @() }
function Get-C16Summaries($Test) { return , @((Get-C16Log $Test) | Where-Object { $_ -match 'Rate limit: \d+ further rejected request\(s\) in the last minute were not logged\.' } | ForEach-Object { [int]([regex]::Match($_, 'Rate limit: (\d+) further').Groups[1].Value) }) }
function Get-C16Counts($Test) { return , @(@($Test.Events.ToArray()) | Where-Object { [int]$_[0] -eq 4099 } | ForEach-Object { [string]$_[2][1] + ':' + [string]$_[2][2] }) }
function Get-C16EventCount($Test, [int]$Id) { return @(@($Test.Events.ToArray()) | Where-Object { [int]$_[0] -eq $Id }).Count }
$c16Clock = [datetime]::new(2026, 12, 3, 16, 10, 31, [DateTimeKind]::Utc)
$onTimerC16 = [SelfX.SelfXService].GetMethod('OnSuppressedEventTimer', $instanceFlags)
$logRejectedC16 = [SelfX.SelfXService].GetMethod('LogRejected', $instanceFlags)
Assert-True ($null -ne $onTimerC16 -and $null -ne $logRejectedC16 -and $null -ne $reportSuppressed) 'B60: the service has LogRejected, the timer callback and ReportSuppressedEvents'

# a) 25 rejected RUN in one burst, then the timer after the event window (10 min): 10 x 4002 and one 4099 with 4002 and 15.
$c16a = New-C16Service
$evClock.SetValue($c16a.Service, [Nullable[datetime]]$c16Clock)
Send-C16Rejected $c16a 25
$rejectedLines = @((Get-C16Log $c16a) | Where-Object { $_ -match '\[R12\] ' })
Assert-True ($rejectedLines.Count -eq 20) "B60 a: SelfXService.log keeps 20 of 25 rejected requests (got $($rejectedLines.Count))"
Assert-True ((Get-C16EventCount $c16a 4002) -eq 10) "B60 a: 10 x 4002 for 25 rejected requests (got $(Get-C16EventCount $c16a 4002))"
$evClock.SetValue($c16a.Service, [Nullable[datetime]]$c16Clock.AddMinutes(10).AddSeconds(8))
[void]$reportSuppressed.Invoke($c16a.Service, [object[]]@($false))
Assert-True (((Get-C16Counts $c16a) -join ',') -ceq '4002:15') "B60 a: the timer writes one 4099 with 4002 and 15 (every rejection counts; got $((Get-C16Counts $c16a) -join ','))"
Assert-True ((Get-C16EventCount $c16a 4002) -eq 10) 'B60 a: still 10 x 4002 (no further event in the window)'

# b) 25 rejected RUN, then the stop (own test pipe): 4099 with 4002 and 15, and the summary line before "Service stopped.".
$c16b = New-C16Service
$evClock.SetValue($c16b.Service, [Nullable[datetime]]$c16Clock.AddHours(1))
try {
	$c16b.Service.StartListening()
	Send-C16Rejected $c16b 25
	$c16b.Service.StopListening()
}
finally { try { $c16b.Service.StopListening() } catch { } }
Assert-True (((Get-C16Counts $c16b) -join ',') -ceq '4002:15') "B60 b: the stop writes one 4099 with 4002 and 15 (got $((Get-C16Counts $c16b) -join ','))"
$stopLog = Get-C16Log $c16b
$stopAudit = @(if (Test-Path -LiteralPath $c16b.AuditLog) { [IO.File]::ReadAllLines($c16b.AuditLog) })
$summaryLine = @($stopLog | Where-Object { $_ -match 'Rate limit: 5 further rejected request\(s\) in the last minute were not logged\.' } | Select-Object -First 1)
$stoppedLine = @($stopAudit | Where-Object { $_ -match 'Service stopped\.' } | Select-Object -Last 1)
Assert-True ($summaryLine.Count -eq 1 -and $stoppedLine.Count -eq 1 -and $summaryLine[0].Substring(0, 19) -le $stoppedLine[0].Substring(0, 19)) "B60 b, F8: SelfXService.Requests.log has 'Rate limit: 5 further rejected request(s) ...' not later than 'Service stopped.' in SelfXService.log ($summaryLine / $stoppedLine)"
Assert-True (@($stopAudit | Where-Object { $_ -match '\[R12\] |Rate limit: \d+ further' }).Count -eq 0) 'F8: no rejected request and no summary line of them reaches the audit log'
Assert-True ((Get-C16Summaries $c16b).Count -eq 1) "B60 b: one summary line at the stop, the second stop writes none (got $((Get-C16Summaries $c16b) -join ','))"

# c) 25 rejected RUN, the minute of the log is over, nothing more is sent: the timer writes the summary line, once.
$c16c = New-C16Service
$evClock.SetValue($c16c.Service, [Nullable[datetime]]$c16Clock.AddHours(2))
Send-C16Rejected $c16c 25
$evClock.SetValue($c16c.Service, [Nullable[datetime]]$c16Clock.AddHours(2).AddSeconds(59))
[void]$onTimerC16.Invoke($c16c.Service, [object[]]@($null))
Assert-True ((Get-C16Summaries $c16c).Count -eq 0) 'B60 c: no summary line while the minute of the log is open'
$evClock.SetValue($c16c.Service, [Nullable[datetime]]$c16Clock.AddHours(2).AddSeconds(61))
[void]$onTimerC16.Invoke($c16c.Service, [object[]]@($null))
Assert-True (((Get-C16Summaries $c16c) -join ',') -ceq '5') "B60 c: the timer writes the summary of 5 once the minute is over, without a further rejection (got $((Get-C16Summaries $c16c) -join ','))"
[void]$onTimerC16.Invoke($c16c.Service, [object[]]@($null))
$evClock.SetValue($c16c.Service, [Nullable[datetime]]$c16Clock.AddHours(2).AddSeconds(70))
Send-C16Rejected $c16c 1
Assert-True (((Get-C16Summaries $c16c) -join ',') -ceq '5') "B60 c: a second timer run and the next rejection do not write the count again (got $((Get-C16Summaries $c16c) -join ','))"
Assert-True ((Get-C16Counts $c16c).Count -eq 0) 'B60 c: no 4099 while the window of 4002 (10 min) is open'

# e) 60 rejected RUN in one burst: at most 10 x 4002 and one 4099 with 50 (no flooding of the log SelfX).
$c16e = New-C16Service
$evClock.SetValue($c16e.Service, [Nullable[datetime]]$c16Clock.AddHours(3))
Send-C16Rejected $c16e 60
Assert-True ((Get-C16EventCount $c16e 4002) -eq 10) "B60 e: 60 rejected requests write 10 x 4002 (got $(Get-C16EventCount $c16e 4002))"
$evClock.SetValue($c16e.Service, [Nullable[datetime]]$c16Clock.AddHours(3).AddMinutes(10))
[void]$reportSuppressed.Invoke($c16e.Service, [object[]]@($false))
Assert-True (((Get-C16Counts $c16e) -join ',') -ceq '4002:50') "B60 e: one 4099 with 4002 and 50 (got $((Get-C16Counts $c16e) -join ','))"
Assert-True ($c16e.Events.Count -eq 11) "B60 e: 11 entries in the log SelfX for 60 rejected requests (got $($c16e.Events.Count))"

# d) unchanged before and after the fix: refusals logged Quiet (an empty request, R01) write no event, also above the limit of the
# log; a rejected connection (MaxConnections, MaxConnectionsPerUser, read deadline) goes through LogRejected with the default event.
$c16d = New-C16Service
$evClock.SetValue($c16d.Service, [Nullable[datetime]]$c16Clock.AddHours(4))
Send-C16Rejected $c16d 25 ''
$quietLines = @((Get-C16Log $c16d) | Where-Object { $_ -match '\[R01\] ' })
Assert-True ($quietLines.Count -eq 20 -and $c16d.Events.Count -eq 0) "B60 d: 25 Quiet refusals: 20 log lines and no event (got $($quietLines.Count) lines, $($c16d.Events.Count) events)"
$evClock.SetValue($c16d.Service, [Nullable[datetime]]$c16Clock.AddHours(4).AddMinutes(10))
[void]$reportSuppressed.Invoke($c16d.Service, [object[]]@($true))
Assert-True ($c16d.Events.Count -eq 0) 'B60 d: no 4099 for Quiet refusals'
$c16f = New-C16Service
$evClock.SetValue($c16f.Service, [Nullable[datetime]]$c16Clock.AddHours(5))
for ($i = 0; $i -lt 5; $i++) { [void]$logRejectedC16.Invoke($c16f.Service, [object[]]@('Connection limit (32) reached; a connection was refused.', 4002, $null)) }
$connLines = @((Get-C16Log $c16f) | Where-Object { $_ -match 'Connection limit \(32\) reached' })
Assert-True ($connLines.Count -eq 5 -and (Get-C16EventCount $c16f 4002) -eq 5) "B60 d: a rejected connection writes its log line and 4002 as before (got $($connLines.Count) lines, $(Get-C16EventCount $c16f 4002) events)"
Assert-True ($sourceText.Contains('LogRejected("Connection limit (" + MaxConnections + ") reached; a connection was refused.");') -and $sourceText.Contains('LogRejected("Rate limit: more than " + MaxConnectionsPerUser + " open connections from " + clientKey + "; a connection was refused.");') -and $sourceText.Contains('LogRejected("No complete request within " + (RequestReadTimeoutMs / 1000) + " s from " + clientKey + "; the connection was closed.");')) 'B60 d: the connection limits still go through LogRejected with the default event (4002)'

# --- R1: debug mode (D3, D4). Switch HKLM\SOFTWARE\SelfX\Diagnostics\DebugUntilUtc (tested in a key of the current user), SELFX_DEBUG,
# run files in Logs\Runs, pipe trace, rotation of SelfXService.log with three older files. Fresh test instances with an own log folder.
$r1Flags = [Reflection.BindingFlags]'NonPublic,Static'
$r1Read = [SelfX.SelfXService].GetMethod('ReadDebugSetting', $r1Flags)
$r1Refresh = [SelfX.SelfXService].GetMethod('RefreshDebugMode', $instanceFlags)
$r1IsActive = [SelfX.SelfXService].GetMethod('IsDebugActive', $instanceFlags)
$r1Operational = [SelfX.SelfXService].GetMethod('IsOperationalEvent', $r1Flags)
$r1Rotate = [SelfX.SelfXService].GetMethod('RotateLogFile', $r1Flags)
$r1TraceLine = [SelfX.SelfXService].GetMethod('TraceLine', $r1Flags)
$r1LogTrace = [SelfX.SelfXService].GetMethod('LogTrace', $instanceFlags)
$r1ReportTrace = [SelfX.SelfXService].GetMethod('ReportTraceLogs', $instanceFlags)
$r1Clean = [SelfX.SafeTree].GetMethod('CleanRunFiles', $r1Flags)
Assert-True ($null -ne $r1Read -and $null -ne $r1Refresh -and $null -ne $r1IsActive -and $null -ne $r1Rotate -and $null -ne $r1TraceLine -and $null -ne $r1LogTrace -and $null -ne $r1ReportTrace -and $null -ne $r1Clean) 'R1: the service has the functions of debug mode'

# Static: one rights check of a trusted key, the fixed key, no pipe command, the variable after the removal, never in Tool_Config.xml.
Assert-True (([regex]::Matches($sourceText, 'IsKeyProtected\(key, writerSids, out problem\)')).Count -eq 4 -and ([regex]::Matches($sourceText, 'foreach \(RegistryAccessRule rule in')).Count -eq 1) 'R1: the trust anchor, the diagnostics key, the policy key and (F9) the service key share one rights check (IsKeyProtected, no second version)'
Assert-True ($sourceText.Contains('const string DiagnosticsKeyPath = @"SOFTWARE\SelfX\Diagnostics";') -and $sourceText.Contains('ReadDebugSetting(RegistryHive.LocalMachine, DiagnosticsKeyPath, TrustAnchorWriterSids, now)')) 'R1: the service reads only HKLM\SOFTWARE\SelfX\Diagnostics with the writers of the trust anchor (SYSTEM, Administrators)'
Assert-True ($sourceText.Contains('static readonly TimeSpan MaxDebugDuration = TimeSpan.FromHours(72);')) 'R1: at most 72 hours'
$r1ProcessText = $sourceText.Substring($sourceText.IndexOf('string ProcessRequest('), $sourceText.IndexOf('static bool IsRetryableAppState(') - $sourceText.IndexOf('string ProcessRequest('))
Assert-True ($r1ProcessText -notmatch '(?i)debug|diagnostics|trace') 'R1: no pipe request reads or switches debug mode (no new command)'
$r1StartText = $sourceText.Substring($sourceText.IndexOf('string StartScript('), $sourceText.IndexOf('StringBuilder output = new StringBuilder();') - $sourceText.IndexOf('string StartScript('))
Assert-True ($sourceText.Contains('const string DebugVariable = "SELFX_DEBUG";') -and $sourceText.Contains('const string DebugVariableValue = "1";') -and ([regex]::Matches($sourceText, 'EnvironmentVariables\[DebugVariable\]')).Count -eq 1) 'R1: SELFX_DEBUG is a named constant with the fixed value 1, set at one place'
Assert-True ($r1StartText.IndexOf('RemoveServiceVariables(startInfo.EnvironmentVariables);') -ge 0 -and $r1StartText.IndexOf('RemoveServiceVariables(startInfo.EnvironmentVariables);') -lt $r1StartText.IndexOf('startInfo.EnvironmentVariables[DebugVariable] = DebugVariableValue;')) 'R1: SELFX_DEBUG is set after every inherited SELFX_* variable was removed'
Assert-True ($r1StartText.Contains('bool debug = !background && IsDebugActive();')) 'R1: the background check never gets debug mode'
Assert-True (-not ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Tool_Config.xml')) -match '(?i)DebugUntil|Diagnostics')) 'R1: the switch is not in Tool_Config.xml'
Assert-True ($sourceText.Contains('const int EventDebugOn = 4016;') -and $sourceText.Contains('const int EventDebugOff = 4017;') -and $sourceText.Contains('const int EventDiagnosticsUnsafe = 4018;')) 'R1: events 4016, 4017, 4018 (4009 stays free)'
Assert-True (-not ($sourceText -match 'const int \w+ = 4015;') -and [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Scripts_to_run\SelfX_Search_ResetIndex.ps1')).Contains('4015')) 'R1: 4015 stays with SelfX_Search_ResetIndex.ps1 (the service does not use it)'
Assert-True ([bool]$r1Operational.Invoke($null, [object[]]@(4016)) -and [bool]$r1Operational.Invoke($null, [object[]]@(4017)) -and -not [bool]$r1Operational.Invoke($null, [object[]]@(4018)) -and [bool]$r1Operational.Invoke($null, [object[]]@(4012)) -and -not [bool]$r1Operational.Invoke($null, [object[]]@(4008))) 'R1: 4016 and 4017 have the rate limit of the operational events, 4018 the one of the security events'

# The key of the tests: below HKCU, rights like the trust anchor plus full control for the current user.
$r1Root = 'Software\SelfXServiceTest_' + [guid]::NewGuid().ToString('N')
$r1Key = "$r1Root\Diagnostics"
$r1Writers = [string[]]@('S-1-5-18', 'S-1-5-32-544', $currentSid)
$r1Hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
$r1Format = "yyyy-MM-dd'T'HH:mm:ss'Z'"
function Set-R1Value($Value, [Microsoft.Win32.RegistryValueKind]$Kind = [Microsoft.Win32.RegistryValueKind]::String) {
	$key = $r1Hkcu.CreateSubKey($r1Key)
	try {
		if ($key.GetValueNames() -contains 'DebugUntilUtc') { $key.DeleteValue('DebugUntilUtc') }
		if ($null -ne $Value) { $key.SetValue('DebugUntilUtc', $Value, $Kind) }
	} finally { $key.Dispose() }
}
function Set-R1Rights([hashtable]$Extra = @{}) {
	$security = New-Object System.Security.AccessControl.RegistrySecurity
	$security.SetAccessRuleProtection($true, $false)
	foreach ($sid in 'S-1-5-18', 'S-1-5-32-544', $currentSid) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
	}
	$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
	foreach ($sid in $Extra.Keys) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'ContainerInherit', 'None', 'Allow')))
	}
	$key = $r1Hkcu.OpenSubKey($r1Key, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
	try { $key.SetAccessControl($security) } finally { $key.Dispose() }
}
function Read-R1([datetime]$Now = [datetime]::UtcNow) {
	$setting = $r1Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r1Key, $r1Writers, $Now))
	$type = $setting.GetType()
	return [pscustomobject]@{ Active = [bool]$type.GetField('Active').GetValue($setting); Until = [datetime]$type.GetField('UntilUtc').GetValue($setting); Capped = [bool]$type.GetField('Capped').GetValue($setting); Unsafe = [bool]$type.GetField('Unsafe').GetValue($setting); Problem = [string]$type.GetField('Problem').GetValue($setting) }
}
function New-R1Service {
	$folder = Join-Path $dataRoot ('R1Logs' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $folder -Force | Out-Null
	$svc = New-Object SelfX.SelfXService(('SelfX.R1Test.' + [guid]::NewGuid().ToString('N')), $folder)
	[SelfX.SelfXService].GetField('scriptsRoot', $instanceFlags).SetValue($svc, [string]$evScripts)
	[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($svc, $evConfig)
	$events = [System.Collections.Generic.List[object[]]]::new()
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($svc, $events)
	[SelfX.SelfXService].GetField('diagnosticsKeyForTest', $instanceFlags).SetValue($svc, [string]$r1Key)
	[SelfX.SelfXService].GetField('diagnosticsWritersForTest', $instanceFlags).SetValue($svc, $r1Writers)
	return [pscustomobject]@{ Service = $svc; Events = $events; Folder = $folder; Log = (Join-Path $folder 'SelfXService.log'); RequestLog = (Join-Path $folder 'SelfXService.Requests.log'); Runs = (Join-Path $folder 'Runs') }
}
# F8: the audit log, then the request log (pipe trace, refusals, the whole output of an action).
function Get-R1Log($Test) {
	$text = ''
	foreach ($path in $Test.Log, $Test.RequestLog) { if (Test-Path -LiteralPath $path) { $text += [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) } }
	return $text
}
function Get-R1AuditLog($Test) { if (Test-Path -LiteralPath $Test.Log) { return [IO.File]::ReadAllText($Test.Log, [Text.Encoding]::UTF8) } return '' }
function Get-R1Events($Test, [int]$Id) { return , @(@($Test.Events.ToArray()) | Where-Object { [int]$_[0] -eq $Id }) }
function Get-R1RunFiles($Test) { if (Test-Path -LiteralPath $Test.Runs) { return , @(Get-ChildItem -LiteralPath $Test.Runs -File) } return , @() }
# Reads the key again at once (as after DebugCheckInterval).
function Update-R1($Test) { [SelfX.SelfXService].GetField('lastDebugCheck', $instanceFlags).SetValue($Test.Service, [datetime]::MinValue); return [bool]$r1IsActive.Invoke($Test.Service, $null) }
function Invoke-R1Script($Test, [string]$Name, [int]$Timeout = 60) {
	return [string]$startScript.Invoke($Test.Service, [object[]]@($pwshPath, [string](Join-Path $evScripts $Name), $Name, [int]$Timeout, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, 'file check 3 ms'))
}
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_Debug.ps1') -Encoding UTF8 -Value @'
Write-Output ('debug=' + "$env:SELFX_DEBUG" + ';')
# Directly to the stream: Write-Output would lose the ESC sequence through NO_COLOR (PlainText), the run file must clean it itself.
[Console]::Out.WriteLine('ctl:' + [char]0x1B + '[31mred' + [char]0x2028 + 'x' + [char]0x85 + 'y')
Write-Output "2099-01-01 00:00:00  forged line"
[Console]::Error.WriteLine('err-line')
exit 3
'@
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_DebugSlow.ps1') -Encoding UTF8 -Value @'
Start-Sleep -Seconds 9
Write-Output ('slowdebug=' + "$env:SELFX_DEBUG" + ';')
exit 0
'@
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_DebugBig.ps1') -Encoding UTF8 -Value @'
foreach ($i in 1..3000) { Write-Output ('line ' + $i + ' ' + ('x' * 800)) }
exit 0
'@
$r1SavedDebug = $env:SELFX_DEBUG
try {
	# a) The value: missing key or value = off without a problem; valid times; cut to 72 hours after the last change; invalid values.
	$read = Read-R1
	Assert-True ((-not $read.Active) -and (-not $read.Problem)) "R1 key: a missing key is off without a problem ($($read.Problem))"
	Set-R1Value $null
	Set-R1Rights
	$read = Read-R1
	Assert-True ((-not $read.Active) -and (-not $read.Problem) -and (-not $read.Unsafe)) "R1 key: a protected key without a value is off without a problem ($($read.Problem))"
	$now = [datetime]::UtcNow
	Set-R1Value ($now.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$read = Read-R1
	Assert-True ($read.Active -and (-not $read.Capped) -and [math]::Abs(($read.Until - $now.AddHours(2)).TotalSeconds) -lt 2) "R1 key: a time in 2 hours switches debug mode on until then ($($read.Until.ToString('o')) $($read.Problem))"
	Set-R1Value ($now.AddMinutes(-1).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$read = Read-R1
	Assert-True ((-not $read.Active) -and $read.Problem -eq 'the time is over') "R1 key: a time in the past is off ($($read.Problem))"
	Set-R1Value ($now.AddHours(100).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$written = [datetime]::UtcNow
	$read = Read-R1
	Assert-True ($read.Active -and $read.Capped -and $read.Until -le $written.AddHours(72).AddSeconds(2) -and $read.Until -ge $written.AddHours(72).AddSeconds(-5)) "R1 key: a time 100 hours ahead is cut to 72 hours after the last change ($($read.Until.ToString('o')))"
	$read = Read-R1 -Now ([datetime]::UtcNow.AddHours(71))
	Assert-True ($read.Active -and $read.Until -le $written.AddHours(72).AddSeconds(2)) 'R1 key: the cut is fixed by the last change of the key, not by the time of the reading (71 hours later still the same end)'
	$read = Read-R1 -Now ([datetime]::UtcNow.AddHours(73))
	Assert-True ((-not $read.Active) -and $read.Problem -eq 'the time is over') "R1 key: 73 hours after the last change debug mode is off, although the value is later ($($read.Problem))"
	$invalid = [ordered]@{
		'no date'                = @('tomorrow', 'String')
		'local time without Z'   = @($now.AddHours(2).ToString('yyyy-MM-ddTHH:mm:ss', [Globalization.CultureInfo]::InvariantCulture), 'String')
		'another form of a date' = @($now.AddHours(2).ToString('dd.MM.yyyy HH:mm', [Globalization.CultureInfo]::InvariantCulture), 'String')
		'a number (DWORD)'       = @(1, 'DWord')
		'an expandable text'     = @($now.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture), 'ExpandString')
		'a list (REG_MULTI_SZ)'  = @([string[]]@($now.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture)), 'MultiString')
		'an empty text'          = @('', 'String')
	}
	foreach ($case in $invalid.Keys) {
		Set-R1Value $invalid[$case][0] ([Microsoft.Win32.RegistryValueKind]$invalid[$case][1])
		$read = Read-R1
		Assert-True ((-not $read.Active) -and $read.Problem -and -not $read.Unsafe) "R1 key: $case is off with a problem ($($read.Problem))"
	}
	# Unsafe keys: a normal account may change the key (also Users = S-1-5-32-545 with SetValue).
	Set-R1Value ($now.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'), @('S-1-5-32-545', 'ChangePermissions'))) {
		Set-R1Rights -Extra @{ $unsafe[0] = $unsafe[1] }
		$read = Read-R1
		Assert-True ((-not $read.Active) -and $read.Unsafe -and $read.Problem -eq "the key can be changed by $($unsafe[0])") "R1 key: $($unsafe[0]) with $($unsafe[1]) makes the key unsafe, debug mode stays off ($($read.Problem))"
	}
	$hkcuOwnerTest = $r1Read.Invoke($null, [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$r1Key, [string[]]@('S-1-5-18', 'S-1-5-32-544'), [datetime]::UtcNow))
	Assert-True ([bool]$hkcuOwnerTest.GetType().GetField('Unsafe').GetValue($hkcuOwnerTest)) 'R1 key: a key owned by a normal account is unsafe'
	Set-R1Rights

	# b) Events and log lines of the switch: on once (4016), off with the reason (4017), unsafe once (4018), a bad value logged once.
	$r1a = New-R1Service
	Assert-True ((Update-R1 $r1a) -and (Get-R1Events $r1a 4016).Count -eq 1) 'R1 events: debug mode on writes 4016'
	$on = (Get-R1Events $r1a 4016)[0]
	Assert-True (@($on[2]).Count -eq 3 -and [string]$on[2][1] -cmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$' -and [string]$on[2][2] -ceq 'False') "R1 events: 4016 = message, end time UTC, cut ($(@($on[2]) -join ' | '))"
	[void](Update-R1 $r1a)
	Assert-True ((Get-R1Events $r1a 4016).Count -eq 1) 'R1 events: a second reading without change writes no further 4016'
	Assert-True ((Get-R1Log $r1a) -match 'Debug mode is on until \d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\.') 'R1 log: the start of debug mode is in SelfXService.log'
	Set-R1Value $null
	Assert-True (-not (Update-R1 $r1a)) 'R1: a removed value switches debug mode off'
	$off = Get-R1Events $r1a 4017
	Assert-True ($off.Count -eq 1 -and [string]$off[0][2][1] -ceq 'Removed') 'R1 events: 4017 with the reason Removed'
	Set-R1Value ($now.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	Set-R1Rights -Extra @{ 'S-1-5-32-545' = 'SetValue' }
	[void](Update-R1 $r1a); [void](Update-R1 $r1a)
	Assert-True ((Get-R1Events $r1a 4018).Count -eq 1 -and (Get-R1Events $r1a 4016).Count -eq 1) 'R1 events: an unsafe key writes 4018 once (two readings) and switches nothing on'
	Set-R1Rights
	Set-R1Value 'tomorrow'
	[void](Update-R1 $r1a); [void](Update-R1 $r1a)
	Assert-True (([regex]::Matches((Get-R1Log $r1a), 'is not used \(DebugUntilUtc is not a time')).Count -eq 1) 'R1 log: a value that is not a time is logged once'
	Assert-True ((Get-R1Log $r1a) -match 'is protected again') 'R1 log: the key protected again is logged'

	# c) SELFX_DEBUG and the run file: only in debug mode; a SELFX_DEBUG of the service environment never reaches a script.
	$env:SELFX_DEBUG = 'outside'
	Set-R1Value $null
	$r1b = New-R1Service
	[void](Update-R1 $r1b)
	$answer = Invoke-R1Script $r1b 'Ev_Debug.ps1'
	Assert-True ((Test-Done $answer '3') -and (Get-R1Log $r1b) -match '(?m)^    debug=;\r?$') "R1: without debug mode a SELFX_DEBUG of the service environment does not reach the script ($answer)"
	Assert-True ((Get-R1RunFiles $r1b).Count -eq 0) 'R1: without debug mode no run file is written'
	Assert-True ((Get-R1Log $r1b) -notmatch 'Trace:') 'R1: without debug mode no trace line'
	Set-R1Value ([datetime]::UtcNow.AddHours(1).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	[void](Update-R1 $r1b)
	$answer = Invoke-R1Script $r1b 'Ev_Debug.ps1'
	$runId = Get-RunId $answer
	Assert-True ((Test-Done $answer '3') -and (Get-R1Log $r1b) -match '(?m)^    debug=1;\r?$') "R1: in debug mode the script gets SELFX_DEBUG=1, not the value of the service environment ($answer)"
	$files = Get-R1RunFiles $r1b
	Assert-True ($files.Count -eq 1 -and $files[0].Name -cmatch ('^\d{8}T\d{6}Z-' + $runId + '-Ev_Debug\.log$')) "R1: one run file named <time>-<run id>-<script>.log ($(($files | ForEach-Object Name) -join ', '))"
	if ($files.Count -eq 1) {
		$bytes = [IO.File]::ReadAllBytes($files[0].FullName)
		$runText = [Text.Encoding]::UTF8.GetString($bytes)
		Assert-True ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) 'R1 run file: UTF-8 with byte order mark'
		Assert-True ($runText.Contains("Run ID: $runId`r`n") -and $runText.Contains("Script: Ev_Debug.ps1`r`n") -and $runText.Contains("Caller SID: S-1-5-21-1-2-3-1001`r`n") -and $runText.Contains("Caller elevated: False`r`n") -and $runText.Contains("Result: DONE 3`r`n") -and $runText.Contains("Checks: file check 3 ms`r`n")) 'R1 run file: run ID, script, caller SID, elevated, result and checks'
		Assert-True ($runText -match 'Started \(UTC\): \d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3}\r\nEnded \(UTC\): ' -and $runText -match 'Process start: \d+ ms\r\nRun time: \d+ ms\r\n') 'R1 run file: start, end, process start and run time'
		Assert-True ($runText.Contains("    out | debug=1;`r`n") -and $runText.Contains("    err | err-line`r`n")) 'R1 run file: standard output and error output, marked out and err'
		Assert-True ($runText.Contains("    out | ctl:?[31mred?x?y`r`n")) 'R1 run file: ESC, U+2028 and U+0085 of the output are replaced by ? (log injection, C7)'
		Assert-True ($runText.Contains("    out | 2099-01-01 00:00:00  forged line`r`n") -and -not [regex]::IsMatch($runText, '[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F\u2028\u2029]') -and -not [regex]::IsMatch($runText, '\r(?!\n)|(?<!\r)\n')) 'R1 run file: a forged line is indented, no control character, only CRLF'
		Assert-True ((Get-Acl -LiteralPath $r1b.Runs).AreAccessRulesProtected -eq $false) 'R1 run file: Logs\Runs inherits the rights of the log folder'
		# R2-R: the report of "Send device logs" reads exactly this file of the service (SelfXOwnRuns.ps1, WriteRunFile format "    out | ").
		. (Join-Path $PSScriptRoot 'Sources\SelfXPrivacy.ps1')
		. (Join-Path $PSScriptRoot 'Sources\SelfXOwnRuns.ps1')
		$ownRuns = @(Get-SelfXOwnRunFiles -RunsRoot $r1b.Runs -Sid 'S-1-5-21-1-2-3-1001')
		Assert-True ($ownRuns.Count -eq 1 -and $ownRuns[0].RunId -ceq $runId -and $ownRuns[0].Script -ceq 'Ev_Debug.ps1' -and $ownRuns[0].ExitCode -eq 3 -and $ownRuns[0].Result -ceq 'DONE 3') "R2-R: the report reads the header of the real run file ($(@($ownRuns).Count))"
		$ownOutput = @(@($ownRuns | Select-Object -First 1).Output)
		Assert-True (($ownOutput -contains 'debug=1;') -and ($ownOutput -contains 'err-line') -and ($ownOutput -contains '2099-01-01 00:00:00  forged line')) "R2-R: the report reads the out and err lines of the real run file ($($ownOutput.Count) lines)"
		Assert-True (@(Get-SelfXOwnRunFiles -RunsRoot $r1b.Runs -Sid 'S-1-5-21-1-2-3-1002').Count -eq 0) 'R2-R: another SID gets nothing of the real run file'
	}
	Assert-True ((Get-R1Log $r1b) -match ('Debug mode: run file of run ' + $runId + ' written \(\d+ bytes\)\.')) 'R1 log: the run file is named in SelfXService.log'
	# R6a: a run that left a process names the number of ended processes and R33 in its run file; a run without has no such line.
	Assert-True (-not $runText.Contains('Processes ended:')) 'R6a run file: no line about ended processes when the script left nothing'
	$leavePid = Join-Path $evScripts 'r6a-leave.pid'
	Set-Content -LiteralPath (Join-Path $evScripts 'Ev_Leave.ps1') -Value @('$g = Start-Process -FilePath ping.exe -ArgumentList ''-n'',''300'',''127.0.0.1'' -WindowStyle Hidden -PassThru', ('Set-Content -LiteralPath ''{0}'' -Value $g.Id' -f $leavePid), 'exit 0')
	$answer = Invoke-R1Script $r1b 'Ev_Leave.ps1'
	$leaveId = Get-RunId $answer
	$leaveFile = @((Get-R1RunFiles $r1b) | Where-Object { $_.Name -cmatch ('-' + $leaveId + '-Ev_Leave\.log$') })
	$leaveText = if ($leaveFile.Count -eq 1) { [IO.File]::ReadAllText($leaveFile[0].FullName, [Text.Encoding]::UTF8) } else { '' }
	$leaveFileText = $leaveText
	Assert-True ((Test-Done $answer '0') -and $leaveText -match 'Run time: \d+ ms\r\nProcesses ended: [1-9]\d* \(R33, process\(es\) of the run still running after PowerShell ended\)\r\n') "R6a run file: the number of ended processes with R33 follows the run time ($answer)"
	Assert-True ((Get-R1Log $r1b) -match ('\[R33\] Run ' + $leaveId + " of 'Ev_Leave\.ps1'")) 'R6a: the R33 line of the run is in SelfXService.log with the same run ID'
	# R6a-R: the end line names R33 with the same number as the R33 line and the run file; a run without a rest has no addition.
	$r1Text = Get-R1Log $r1b
	$n33 = if ($r1Text -match ('\[R33\] Run ' + $leaveId + " of 'Ev_Leave\.ps1': (\d+) process")) { $Matches[1] } else { 'none' }
	$nEnd = if ($r1Text -match ("End 'Ev_Leave\.ps1' for \S+ requested by [^\r\n]*\(run " + $leaveId + ", [^\r\n]*, R33: (\d+) processes ended\)\.")) { $Matches[1] } else { 'none' }
	$nFile = if ($leaveFileText -match 'Processes ended: (\d+) ') { $Matches[1] } else { 'none' }
	Assert-True ($n33 -ne 'none' -and $n33 -eq $nEnd -and $n33 -eq $nFile) "R6a-R: the end line has ', R33: <n> processes ended' with the number of the R33 line and of the run file ($n33 / $nEnd / $nFile)"
	Assert-True ($r1Text -match ("End 'Ev_Debug\.ps1' for [^\r\n]*\(run " + $runId + ", [^\r\n]*run time \d+ ms\)\.") -and $r1Text -notmatch ("\(run " + $runId + ", [^\r\n]*R33:")) 'R6a-R: the end line of a run without a rest has no R33 addition'
	$leaveText = Get-Content -LiteralPath $leavePid -Raw -ErrorAction SilentlyContinue
	if ($null -ne $leaveText) { Stop-Process -Id ([int]$leaveText.Trim()) -Force -ErrorAction SilentlyContinue }
	# R6a-R2: a process that ends by itself shortly after PowerShell (ping with two echoes, about 1 s; the script ends after 0.8 s) is
	# neither ended nor reported: no R33 line, no line "Processes ended" in the run file.
	Set-Content -LiteralPath (Join-Path $evScripts 'Ev_LateEnd.ps1') -Value @('$g = Start-Process -FilePath ping.exe -ArgumentList ''-n'',''2'',''127.0.0.1'' -WindowStyle Hidden -PassThru', 'Start-Sleep -Milliseconds 800', 'exit 0')
	$answer = Invoke-R1Script $r1b 'Ev_LateEnd.ps1'
	$lateId = Get-RunId $answer
	$lateFile = @((Get-R1RunFiles $r1b) | Where-Object { $_.Name -cmatch ('-' + $lateId + '-Ev_LateEnd\.log$') })
	$lateText = if ($lateFile.Count -eq 1) { [IO.File]::ReadAllText($lateFile[0].FullName, [Text.Encoding]::UTF8) } else { '' }
	Assert-True ((Test-Done $answer '0') -and (Get-R1Log $r1b) -notmatch ('\[R33\] Run ' + $lateId + ' ')) "R6a-R2: a process that ends by itself shortly after PowerShell gets no R33 line ($answer)"
	Assert-True ($lateFile.Count -eq 1 -and -not $lateText.Contains('Processes ended:')) 'R6a-R2: no line "Processes ended" in the run file of that run'

	# d) The end of debug mode during a run: the run keeps SELFX_DEBUG and its run file; the next run has neither.
	Set-R1Value ([datetime]::UtcNow.AddSeconds(5).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	[void](Update-R1 $r1b)
	$before = (Get-R1RunFiles $r1b).Count
	$answer = Invoke-R1Script $r1b 'Ev_DebugSlow.ps1'
	Assert-True ((Test-Done $answer '0') -and (Get-R1Log $r1b) -match '(?m)^    slowdebug=1;\r?$' -and (Get-R1RunFiles $r1b).Count -eq $before + 1) "R1: the end of debug mode during a run changes neither SELFX_DEBUG nor the run file of that run ($answer)"
	Assert-True (-not (Update-R1 $r1b)) 'R1: after the time debug mode is off'
	$expired = @((Get-R1Events $r1b 4017) | Where-Object { [string]$_[2][1] -ceq 'Expired' })
	Assert-True ($expired.Count -eq 1) 'R1 events: 4017 with the reason Expired'
	$before = (Get-R1RunFiles $r1b).Count
	$answer = Invoke-R1Script $r1b 'Ev_Debug.ps1'
	Assert-True ((Get-R1RunFiles $r1b).Count -eq $before -and ([regex]::Matches((Get-R1Log $r1b), '(?m)^    debug=;\r?$')).Count -eq 2) 'R1: the next run after the end has no run file and no SELFX_DEBUG'

	# e) Limit of one run file: 1 MB with the line that says it was cut.
	Set-R1Value ([datetime]::UtcNow.AddHours(1).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	[void](Update-R1 $r1b)
	$answer = Invoke-R1Script $r1b 'Ev_DebugBig.ps1'
	$big = @((Get-R1RunFiles $r1b) | Where-Object { $_.Name -like ('*-' + (Get-RunId $answer) + '-Ev_DebugBig.log') })
	Assert-True ($big.Count -eq 1 -and $big[0].Length -le 1048576 -and $big[0].Length -gt 900000) "R1 run file: at most 1 MB ($(if ($big.Count) { $big[0].Length }))"
	if ($big.Count -eq 1) { Assert-True ([IO.File]::ReadAllText($big[0].FullName).EndsWith("[run file cut at its size limit]`r`n")) 'R1 run file: a cut file says so in its last line' }

	# f) Logs\Runs that is a link or gives a normal account a right: no run file, one log line.
	$r1c = New-R1Service
	[void](Update-R1 $r1c)
	$linkTarget = Join-Path $dataRoot ('R1Target' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $linkTarget -Force | Out-Null
	New-Item -ItemType Junction -Path $r1c.Runs -Target $linkTarget | Out-Null
	[void](Invoke-R1Script $r1c 'Ev_Debug.ps1')
	[void](Invoke-R1Script $r1c 'Ev_Debug.ps1')
	Assert-True (@(Get-ChildItem -LiteralPath $linkTarget -Force).Count -eq 0 -and ([regex]::Matches((Get-R1Log $r1c), 'no run file is written to Logs\\Runs \(the folder is a link\)')).Count -eq 1) 'R1: a junction Logs\Runs gets no run file (nothing in its target), logged once'
	[IO.Directory]::Delete($r1c.Runs)
	New-Item -ItemType Directory -Path $r1c.Runs -Force | Out-Null
	$acl = Get-Acl -LiteralPath $r1c.Runs
	$acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), 'Read', 'Allow')))
	Set-Acl -LiteralPath $r1c.Runs -AclObject $acl
	[void](Invoke-R1Script $r1c 'Ev_Debug.ps1')
	Assert-True ((Get-R1RunFiles $r1c).Count -eq 0 -and (Get-R1Log $r1c) -match 'no run file is written to Logs\\Runs \(the folder gives S-1-5-32-545 a right\)') 'R1: Logs\Runs readable by Users gets no run file (only SYSTEM and Administrators)'

	# g) Cleaning of Logs\Runs (SafeTree.CleanRunFiles): 200 files, 14 days, links deleted itself, never followed.
	$cleanRoot = Join-Path $dataRoot ('R1Clean' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $cleanRoot -Force | Out-Null
	foreach ($i in 1..205) { [IO.File]::WriteAllText((Join-Path $cleanRoot ('f{0:D3}.log' -f $i)), 'x') }
	$keepTarget = Join-Path $dataRoot ('R1Keep' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $keepTarget -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $keepTarget 'keep.txt'), 'keep')
	New-Item -ItemType Junction -Path (Join-Path $cleanRoot 'link') -Target $keepTarget | Out-Null
	$removed = [int]$r1Clean.Invoke($null, [object[]]@([string]$cleanRoot, [datetime]::UtcNow.AddDays(-14), [int]200))
	$left = @(Get-ChildItem -LiteralPath $cleanRoot -Force)
	Assert-True ($removed -eq 6 -and $left.Count -eq 200 -and -not (Test-Path -LiteralPath (Join-Path $cleanRoot 'link')) -and (Test-Path -LiteralPath (Join-Path $keepTarget 'keep.txt'))) "R1 cleaning: 205 files and a junction: the junction itself and 5 files go, 200 stay, the target of the junction is untouched (removed $removed, left $($left.Count))"
	Assert-True ((Test-Path -LiteralPath (Join-Path $cleanRoot 'f205.log')) -and -not (Test-Path -LiteralPath (Join-Path $cleanRoot 'f001.log'))) 'R1 cleaning: the oldest files go first'
	$removed = [int]$r1Clean.Invoke($null, [object[]]@([string]$cleanRoot, [datetime]::UtcNow.AddMinutes(1), [int]200))
	Assert-True ($removed -eq 200 -and @(Get-ChildItem -LiteralPath $cleanRoot -Force).Count -eq 0) "R1 cleaning: files older than the limit go (here: 14 days simulated by a cutoff in the future; removed $removed)"
	Assert-True ([int]$r1Clean.Invoke($null, [object[]]@([string](Join-Path $dataRoot 'R1Missing'), [datetime]::UtcNow, [int]200)) -eq 0) 'R1 cleaning: a missing folder is not an error'
	$linkRoot = Join-Path $dataRoot ('R1LinkRoot' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Junction -Path $linkRoot -Target $keepTarget | Out-Null
	Assert-True ([int]$r1Clean.Invoke($null, [object[]]@([string]$linkRoot, [datetime]::UtcNow.AddMinutes(1), [int]0)) -eq -1 -and (Test-Path -LiteralPath (Join-Path $keepTarget 'keep.txt'))) 'R1 cleaning: a root that is a link is refused, its target is untouched'
	[IO.Directory]::Delete($linkRoot)
	Assert-True ($sourceText.Contains('CleanupRunFiles(MaxRunFiles - 1);') -and $sourceText.Contains('CleanupRunFiles(MaxRunFiles);') -and $sourceText.Contains('const int MaxRunFiles = 200;') -and $sourceText.Contains('const int MaxRunFileDays = 14;') -and $sourceText.Contains('const int MaxRunFileBytes = 1024 * 1024;')) 'R1 cleaning: before every new run file (199 left) and in the daily housekeeping (200); 1 MB, 200 files, 14 days are named constants'
	Assert-True ($sourceText -match 'FileMode\.CreateNew, FileAccess\.Write, FileShare\.None' -and $sourceText.Contains('if (!RunFileNamePattern.IsMatch(name))')) 'R1 run file: CreateNew (an existing file or link is never opened) and a name in the fixed form only'

	# h) Pipe trace: fixed words only, never the text of a request; its own limit of 20 lines per minute with a summary.
	$trace = [string]$r1TraceLine.Invoke($null, [object[]]@('RUN ..\..\secret-path.ps1 token=abc', 'ERROR Invalid script name', 'R11', [long]12))
	Assert-True ($trace -ceq 'Trace: request RUN, 35 characters, answer ERROR, reason R11, 12 ms.') "R1 trace: kind, length, answer, reason, time ($trace)"
	$trace = [string]$r1TraceLine.Invoke($null, [object[]]@("HELLO`r`n2099-01-01 forged", "garbage`nline", $null, [long]0))
	Assert-True ($trace -ceq 'Trace: request other, 24 characters, answer other, 0 ms.') "R1 trace: an unknown request and answer are 'other', no text of them ($trace)"
	$trace = [string]$r1TraceLine.Invoke($null, [object[]]@('STATUS', 'STATUS NONE 15 Active -', $null, [long]3))
	Assert-True ($trace -ceq 'Trace: request STATUS, 6 characters, answer STATUS, 3 ms.') "R1 trace: an accepted request has no reason ($trace)"
	$r1d = New-R1Service
	$evClock.SetValue($r1d.Service, [Nullable[datetime]][datetime]::new(2026, 12, 3, 18, 0, 0, [DateTimeKind]::Utc))
	for ($i = 0; $i -lt 25; $i++) { [void]$r1LogTrace.Invoke($r1d.Service, [object[]]@("Trace: request PING, 4 characters, answer PONG, 1 ms.")) }
	[void]$r1ReportTrace.Invoke($r1d.Service, [object[]]@($true))
	$traceText = Get-R1Log $r1d
	Assert-True (([regex]::Matches($traceText, 'Trace: request PING')).Count -eq 20 -and $traceText.Contains('Trace: 5 further request(s) in the last minute were not traced (limit).')) 'R1 trace: at most 20 lines per minute, the rest in one summary line (no way around the limits of C16)'
	Assert-True ((Get-R1AuditLog $r1d) -notmatch 'Trace:') 'F8: the pipe trace and its summary line are in the request log, never in the audit log'
	$handleText = $sourceText.Substring($sourceText.IndexOf('void HandleConnection('), $sourceText.IndexOf('static bool GetCallerIsAdmin(') - $sourceText.IndexOf('void HandleConnection('))
	Assert-True ($handleText.Contains('LogTrace(TraceLine(request, response, lastRefusalCode, traceWatch.ElapsedMilliseconds));') -and ([regex]::Matches($sourceText, 'LogTrace\(')).Count -eq 2) 'R1 trace: written only in HandleConnection, through TraceLine'

	# j) R1-A2: one reading of the key at a time. Eight threads (plain .NET delegates, no runspace) read at the same time: one 4016 when
	#    the value is set, one 4017 when it is removed, never two and never in the wrong order.
	$refreshText = $sourceText.Substring($sourceText.IndexOf('void RefreshDebugMode()'), $sourceText.IndexOf('void RefreshDebugModeOnce()') - $sourceText.IndexOf('void RefreshDebugMode()'))
	Assert-True ($refreshText -match 'lock \(debugRefreshLock\)\s*\{\s*RefreshDebugModeOnce\(\);\s*\}' -and ([regex]::Matches($sourceText, 'RefreshDebugModeOnce\(\);')).Count -eq 1) 'R1-A2: RefreshDebugMode reads and reports under one lock, the body is called nowhere else'
	$r1e = New-R1Service
	$refreshDelegate = [Delegate]::CreateDelegate([Threading.ThreadStart], $r1e.Service, $r1Refresh)
	function Invoke-R1Parallel($Action) {
		$threads = @(1..8 | ForEach-Object { $t = New-Object Threading.Thread ($Action); $t.IsBackground = $true; $t })
		foreach ($t in $threads) { $t.Start() }
		foreach ($t in $threads) { [void]$t.Join(30000) }
	}
	Set-R1Value ([datetime]::UtcNow.AddHours(1).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	Invoke-R1Parallel $refreshDelegate
	Set-R1Value $null
	Invoke-R1Parallel $refreshDelegate
	$order = @(@($r1e.Events.ToArray()) | Where-Object { [int]$_[0] -in 4016, 4017 } | ForEach-Object { [int]$_[0] })
	Assert-True (($order -join ',') -ceq '4016,4017') "R1-A2: eight parallel readings write one 4016 and then one 4017 (got $($order -join ','))"

	# k) F8 (before: R1-A1): SelfXService.log.2.old and .3.old, and the older files of SelfXService.Requests.log, are older files of the
	#    normal rotation (three in every mode). They stay with Log_Retention_Days (default 90 days) like .old; nothing deletes them 14 days
	#    after the debug mode any more.
	$r1f = New-R1Service
	$r1fNames = @('SelfXService.log.old', 'SelfXService.log.2.old', 'SelfXService.log.3.old', 'SelfXService.Requests.log.old', 'SelfXService.Requests.log.2.old', 'SelfXService.Requests.log.3.old')
	foreach ($name in $r1fNames) { [IO.File]::WriteAllText((Join-Path $r1f.Folder $name), $name); [IO.File]::SetLastWriteTimeUtc((Join-Path $r1f.Folder $name), [datetime]::UtcNow.AddDays(-15)) }
	foreach ($name in 'SelfXService.log.3.old', 'SelfXService.Requests.log.3.old') { [IO.File]::SetLastWriteTimeUtc((Join-Path $r1f.Folder $name), [datetime]::UtcNow.AddDays(-100)) }
	$cleanupLogs = [SelfX.SelfXService].GetMethod('CleanupLogs')
	Set-R1Value $null
	[void](Update-R1 $r1f)
	[void]$cleanupLogs.Invoke($r1f.Service, $null)
	$r1fLeft = @($r1fNames | Where-Object { Test-Path -LiteralPath (Join-Path $r1f.Folder $_) })
	Assert-True (($r1fLeft -join ',') -ceq 'SelfXService.log.old,SelfXService.log.2.old,SelfXService.Requests.log.old,SelfXService.Requests.log.2.old') "F8: older files of 15 days stay after the debug mode, files older than Log_Retention_Days go (left: $($r1fLeft -join ', '))"
	Assert-True ($null -eq [SelfX.SelfXService].GetMethod('CleanupDebugLogFiles', $instanceFlags) -and $sourceText -notmatch 'CleanupDebugLogFiles\s*\(') 'F8: the cleanup of the older files of the debug mode (R1-A1) is gone (only the history names it)'

	# l) F3: a last change of the key in the future (the clock was turned back after the value was set) is invalid: off, the problem
	#    logged once, no 4016 at every reading. Within 5 minutes it still counts (small clock differences).
	Set-R1Value ([datetime]::UtcNow.AddHours(100).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$read = Read-R1 -Now ([datetime]::UtcNow.AddHours(-1))
	Assert-True ((-not $read.Active) -and $read.Problem -eq 'the time of the last change of the key is in the future') "F3: a last change one hour after the clock is off ($($read.Problem))"
	$read = Read-R1 -Now ([datetime]::UtcNow.AddMinutes(-4))
	Assert-True ($read.Active) "F3: a last change 4 minutes after the clock still counts ($($read.Problem))"
	Assert-True ($sourceText.Contains('static readonly TimeSpan MaxDebugChangeAhead = TimeSpan.FromMinutes(5);')) 'F3: the tolerance of 5 minutes is a named constant'
	$r1g = New-R1Service
	Set-R1Value ([datetime]::UtcNow.AddHours(100).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$r1gClock = [datetime]::UtcNow.AddHours(-1)
	$debugClock = [SelfX.SelfXService].GetField('debugClockForTest', $instanceFlags)
	$debugClock.SetValue($r1g.Service, [Nullable[datetime]]$r1gClock)
	$first = Update-R1 $r1g
	$debugClock.SetValue($r1g.Service, [Nullable[datetime]]$r1gClock.AddSeconds(15))
	$second = Update-R1 $r1g
	$debugClock.SetValue($r1g.Service, [Nullable[datetime]]$r1gClock.AddSeconds(30))
	$third = Update-R1 $r1g
	Assert-True ((-not $first) -and (-not $second) -and (-not $third) -and (Get-R1Events $r1g 4016).Count -eq 0) "F3: with the clock before the last change debug mode stays off, no 4016 at every reading (got $((Get-R1Events $r1g 4016).Count) x 4016)"
	Assert-True (([regex]::Matches((Get-R1Log $r1g), 'is not used \(the time of the last change of the key is in the future\)')).Count -eq 1) 'F3: the problem is logged once'
	# Review: a last change up to 5 minutes ahead still counts, but the end comes from the last change only, so it does not slide with
	# the clock and the service reports "on" once, not at every reading.
	$readA = Read-R1 -Now ([datetime]::UtcNow.AddMinutes(-4))
	$readB = Read-R1 -Now ([datetime]::UtcNow.AddMinutes(-3))
	Assert-True ($readA.Active -and $readB.Active -and $readA.Until -eq $readB.Until) "F3 review: within the 5 minutes the end is fixed by the last change of the key ($($readA.Until.ToString('o')) / $($readB.Until.ToString('o')))"
	$r1i = New-R1Service
	$r1iClock = [datetime]::UtcNow.AddMinutes(-4)
	$debugClock.SetValue($r1i.Service, [Nullable[datetime]]$r1iClock)
	$firstI = Update-R1 $r1i
	$debugClock.SetValue($r1i.Service, [Nullable[datetime]]$r1iClock.AddSeconds(15))
	$secondI = Update-R1 $r1i
	$debugClock.SetValue($r1i.Service, [Nullable[datetime]]$r1iClock.AddSeconds(30))
	$thirdI = Update-R1 $r1i
	Assert-True ($firstI -and $secondI -and $thirdI -and (Get-R1Events $r1i 4016).Count -eq 1) "F3 review: within the 5 minutes debug mode is on with one 4016, not one at every reading (got $((Get-R1Events $r1i 4016).Count) x 4016)"

	# m) R1-A2 with a forced order: reading A sees "on" and waits; the value is removed; reading B sees "off". B must wait for A, so
	#    the result is 4016 and then 4017 and debug mode ends off. Without one reading at a time B would finish first and A would
	#    switch debug mode on from an old reading.
	$r1h = New-R1Service
	Set-R1Value ([datetime]::UtcNow.AddHours(1).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture))
	$reachedField = [SelfX.SelfXService].GetField('debugReadReachedForTest', $instanceFlags)
	$resumeField = [SelfX.SelfXService].GetField('debugReadResumeForTest', $instanceFlags)
	$reached = [Threading.ManualResetEventSlim]::new($false)
	$resume = [Threading.ManualResetEventSlim]::new($false)
	$reachedField.SetValue($r1h.Service, $reached)
	$resumeField.SetValue($r1h.Service, $resume)
	$refreshH = [Delegate]::CreateDelegate([Threading.ThreadStart], $r1h.Service, $r1Refresh)
	$threadA = New-Object Threading.Thread ($refreshH); $threadA.IsBackground = $true
	$threadB = New-Object Threading.Thread ($refreshH); $threadB.IsBackground = $true
	$threadA.Start()
	$aWaits = $reached.Wait(30000)
	$reachedField.SetValue($r1h.Service, $null)
	$resumeField.SetValue($r1h.Service, $null)
	Set-R1Value $null
	$threadB.Start()
	Start-Sleep -Milliseconds 700
	$resume.Set()
	[void]$threadA.Join(30000); [void]$threadB.Join(30000)
	$orderH = @(@($r1h.Events.ToArray()) | Where-Object { [int]$_[0] -in 4016, 4017 } | ForEach-Object { [int]$_[0] })
	$activeH = [bool][SelfX.SelfXService].GetField('debugActive', $instanceFlags).GetValue($r1h.Service)
	Assert-True ($aWaits -and ($orderH -join ',') -ceq '4016,4017' -and -not $activeH) "R1-A2: an older reading is never evaluated after a newer one (got $($orderH -join ','), debug mode on: $activeH)"

	# n) F2: a key with exactly the rights of the installation (Set-SelfXDiagnosticsKey of Install.ps1, here in a key of the current user)
	#    and only the value set afterwards (no step for the rights, as with reg add or an Intune setting) switches debug mode on, no 4018.
	$installAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$null, [ref]$null)
	foreach ($name in 'Test-SelfXDiagnosticsKeyState', 'Set-SelfXDiagnosticsKey') {
		$definition = $installAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-True ($null -ne $definition) "F2: Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	$r1InstallKey = "$r1Root\InstalledDiagnostics"
	$created = Set-SelfXDiagnosticsKey -Hive CurrentUser -SubKey $r1InstallKey -OwnerSid $currentSid -FullControlSids @('S-1-5-18', 'S-1-5-32-544', $currentSid)
	$valueKey = $r1Hkcu.OpenSubKey($r1InstallKey, $true)
	try { $valueKey.SetValue('DebugUntilUtc', [datetime]::UtcNow.AddHours(2).ToString($r1Format, [Globalization.CultureInfo]::InvariantCulture), [Microsoft.Win32.RegistryValueKind]::String) } finally { $valueKey.Dispose() }
	$r1i = New-R1Service
	[SelfX.SelfXService].GetField('diagnosticsKeyForTest', $instanceFlags).SetValue($r1i.Service, [string]$r1InstallKey)
	Assert-True ($created -eq 'created' -and (Update-R1 $r1i) -and (Get-R1Events $r1i 4016).Count -eq 1 -and (Get-R1Events $r1i 4018).Count -eq 0) "F2: the key of the installation with only the value set switches debug mode on without 4018 ($created)"

	# i) D4, F8: rotation with three older files, in every mode and for both logs.
	$rotRoot = Join-Path $dataRoot ('R1Rotate' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $rotRoot -Force | Out-Null
	$rotLog = Join-Path $rotRoot 'SelfXService.log'
	foreach ($name in @('SelfXService.log', 'SelfXService.log.old', 'SelfXService.log.2.old', 'SelfXService.log.3.old')) { [IO.File]::WriteAllText((Join-Path $rotRoot $name), $name) }
	[void]$r1Rotate.Invoke($null, [object[]]@([string]$rotLog))
	Assert-True (-not (Test-Path -LiteralPath $rotLog) -and [IO.File]::ReadAllText("$rotLog.old") -ceq 'SelfXService.log' -and [IO.File]::ReadAllText("$rotRoot\SelfXService.log.2.old") -ceq 'SelfXService.log.old' -and [IO.File]::ReadAllText("$rotRoot\SelfXService.log.3.old") -ceq 'SelfXService.log.2.old' -and @(Get-ChildItem -LiteralPath $rotRoot).Count -eq 3) 'R1 rotation: three generations, every file one number up, the oldest goes'
	[IO.File]::WriteAllText($rotLog, 'new')
	[void]$r1Rotate.Invoke($null, [object[]]@([string]$rotLog))
	Assert-True ([IO.File]::ReadAllText("$rotRoot\SelfXService.log.3.old") -ceq 'SelfXService.log.old' -and @(Get-ChildItem -LiteralPath $rotRoot).Count -eq 3) 'R1 rotation: never more than three older files'
	Assert-True (-not $sourceText.Contains('MaxDebugLogBytes') -and $sourceText.Contains('const int LogOldFiles = 3;') -and $sourceText.Contains('const long MaxLogBytes = 5 * 1024 * 1024;') -and $sourceText -match 'if \(info\.Exists && info\.Length > MaxLogBytes\)\s*\{\s*RotateLogFile\(path\);') 'F8: 5 MB and three older files in every mode (named constants), the debug mode does not enlarge the log'
	# F8: both logs rotate through WriteLogEntry: a file above MaxLogBytes becomes .old, the older files move one number up.
	$rotSvcRoot = Join-Path $dataRoot ('R1RotSvc' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $rotSvcRoot -Force | Out-Null
	$rotSvc = New-Object SelfX.SelfXService(('SelfX.F8Rotate.' + [guid]::NewGuid().ToString('N')), $rotSvcRoot)
	$writeEntry = [SelfX.SelfXService].GetMethod('WriteLogEntry', $instanceFlags)
	$maxLogBytes = [long][SelfX.SelfXService].GetField('MaxLogBytes', $staticFlags).GetValue($null)
	foreach ($logName in 'SelfXService.log', 'SelfXService.Requests.log') {
		$logPath = Join-Path $rotSvcRoot $logName
		foreach ($n in '.old', '.2.old', '.3.old') { [IO.File]::WriteAllText("$logPath$n", "$logName$n") }
		$stream = [IO.File]::Create($logPath); try { $stream.SetLength($maxLogBytes + 1) } finally { $stream.Dispose() }
		[void]$writeEntry.Invoke($rotSvc, [object[]]@($logName, 'F8 rotation test'))
		Assert-True ((Get-Item -LiteralPath "$logPath.old").Length -eq $maxLogBytes + 1 -and [IO.File]::ReadAllText("$logPath.2.old") -ceq "$logName.old" -and [IO.File]::ReadAllText("$logPath.3.old") -ceq "$logName.2.old" -and [IO.File]::ReadAllText($logPath) -match '  F8 rotation test\r?\n\z' -and -not (Test-Path -LiteralPath "$logPath.4.old")) "F8: $logName rotates at MaxLogBytes and keeps three older files"
	}
	$rotOther = @(Get-ChildItem -LiteralPath $rotSvcRoot -File | Where-Object { $_.Name -notlike 'SelfXService.log*' -and $_.Name -notlike 'SelfXService.Requests.log*' })
	Assert-True ($rotOther.Count -eq 0) 'F8: the rotation writes no other file'
}
finally {
	if ($null -eq $r1SavedDebug) { Remove-Item Env:\SELFX_DEBUG -ErrorAction SilentlyContinue } else { $env:SELFX_DEBUG = $r1SavedDebug }
	try { $r1Hkcu.DeleteSubKeyTree($r1Root, $false) } catch { }
	$r1Hkcu.Dispose()
}

# --- S1: only SYSTEM, Administrators and TrustedInstaller may change the installation (checked before every start) -------------
# Test layout <S1>\Parent\SelfX\App and Config with the rights that Install.ps1 sets (inheritance off, SYSTEM and Administrators
# full control, Users read and execute) plus the own account, so the test runs without administrator rights. The check stops at
# <S1> (stopBefore), so the rights of %TEMP% and the user profile do not count; Parent stands for the folders above the install
# folder (%ProgramFiles%, the drive root).
$installMethod = [SelfX.SelfXService].GetMethod('IsInstallationProtected', $staticFlags)
$checkRights = [SelfX.SelfXService].GetMethod('CheckInstallationRights', $instanceFlags)
Assert-True ($null -ne $installMethod -and $null -ne $checkRights) 'S1: the service has the rights check of the installation'
$runScriptStart = $sourceText.IndexOf('string RunScript(')
$runScriptBody = $sourceText.Substring($runScriptStart, $sourceText.IndexOf('string StartScript(') - $runScriptStart)
# R42: the signature of PowerShell 7 is read at a handle without write and delete sharing, after the rights check, and that handle stays
# open around the checks of the installation and the start (RunCheckedScript); a failure starts nothing.
$pinAt = $runScriptBody.IndexOf('FileStream pinnedPowerShell = OpenPinnedPowerShell(powershell, scriptName);')
$signedAt = $runScriptBody.IndexOf('IsPowerShellSigned(powershell, pinnedPowerShell, out signatureReason)')
$runAt = $runScriptBody.IndexOf('return RunCheckedScript(')
$disposeAt = $runScriptBody.IndexOf('finally { pinnedPowerShell.Dispose(); }')
Assert-True ($runScriptBody.IndexOf('IsPowerShellProtected(powershell') -lt $pinAt -and $pinAt -lt $signedAt -and $signedAt -lt $runAt -and $runAt -lt $disposeAt) 'R42: RunScript checks the signature of PowerShell 7 at its pinned handle after the rights and before the start, and closes the handle afterwards'
Assert-True ($runScriptBody.LastIndexOf('return "ERROR PowerShell 7 is not trusted";') -gt $signedAt -and $runScriptBody.IndexOf('SecurityEvent(EventPowerShellUnprotected, EventLogEntryType.Warning, "PowerShell 7 is not signed by Microsoft as expected: "') -gt $signedAt) 'R42: a refused signature answers an error and writes event 4003'
$versionAt = $runScriptBody.IndexOf('FileVersionInfo.GetVersionInfo(powershell)')
Assert-True ($pinAt -gt 0 -and $versionAt -gt $pinAt -and $versionAt -lt $signedAt) 'R42: the file is opened before its version is read, so a held pwsh.exe is R42 with event 4003 and not "too old" (R25)'
# R42: pwsh.exe that cannot be opened for the check (a file of the test stands for it; the installed pwsh.exe is never locked).
$openPinned = [SelfX.SelfXService].GetMethod('OpenPinnedPowerShell', $instanceFlags)
Assert-True ($null -ne $openPinned -and $runScriptBody -match 'if \(pinnedPowerShell == null\)\s*\{\s*return "ERROR PowerShell 7 is not trusted";') 'R42: RunScript starts nothing when pwsh.exe cannot be opened'
$pinFile = Join-Path $dataRoot 'PinnedPwsh.exe'
[IO.File]::WriteAllText($pinFile, 'test')
$pinTest = New-C16Service
$pinned = $openPinned.Invoke($pinTest.Service, [object[]]@([string]$pinFile, 'Pin.ps1'))
Assert-True ($null -ne $pinned) 'R42: a file that can be opened is returned'
try {
	foreach ($access in 'Write', 'Delete') {
		$refused = $false
		try { if ($access -eq 'Write') { [IO.File]::Open($pinFile, 'Open', 'Write', 'ReadWrite, Delete').Dispose() } else { [IO.File]::Delete($pinFile) } } catch { $refused = $true }
		Assert-True $refused "R42: the open file is locked against $access"
	}
} finally { if ($null -ne $pinned) { $pinned.Dispose() } }
Assert-True ((Get-C16EventCount $pinTest 4003) -eq 0) 'R42: a file that can be opened writes no event 4003'
# Why the order matters: Windows gives no version of a file that is held without sharing, and the right one while the service holds it.
$versionCopy = [string](Join-Path $dataRoot 'VersionCopy.exe')
[IO.File]::Copy((Join-Path $env:SystemRoot 'System32\cmd.exe'), $versionCopy)
$versionFree = [Diagnostics.FileVersionInfo]::GetVersionInfo($versionCopy).FileMajorPart
$versionPin = $openPinned.Invoke($pinTest.Service, [object[]]@($versionCopy, 'Pin.ps1'))
try { $versionPinned = [Diagnostics.FileVersionInfo]::GetVersionInfo($versionCopy).FileMajorPart } finally { if ($null -ne $versionPin) { $versionPin.Dispose() } }
Assert-True ($null -ne $versionPin -and $versionFree -gt 0 -and $versionPinned -eq $versionFree) "R42: the version can be read while the service holds the file ($versionFree / $versionPinned)"
$versionHolder = [IO.File]::Open($versionCopy, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
try { $versionHeld = [Diagnostics.FileVersionInfo]::GetVersionInfo($versionCopy).FileMajorPart } finally { $versionHolder.Dispose() }
Assert-True ($versionHeld -eq 0) "R42: a file held without sharing has no version ($versionHeld)"
$holder = [IO.File]::Open($pinFile, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
try { $pinResults = @(foreach ($i in 1..12) { $null -eq $openPinned.Invoke($pinTest.Service, [object[]]@([string]$pinFile, 'Pin.ps1')) }) } finally { $holder.Dispose() }
# A user who may read the file can hold it with an oplock and never let go: the open must not wait (it would keep the slot of all users).
if (-not ('SelfXTestOplock' -as [type])) {
	Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class SelfXTestOplock
{
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(SafeFileHandle handle, uint code, IntPtr input, uint inputSize, IntPtr output, uint outputSize, IntPtr returned, IntPtr overlapped);
    static IntPtr overlapped;
    // Existing file or folder: the given access and share mode, OPEN_EXISTING, FILE_FLAG_OVERLAPPED and FILE_FLAG_BACKUP_SEMANTICS;
    // FSCTL_REQUEST_OPLOCK with OPLOCK_LEVEL_CACHE_READ and _HANDLE. 997 = the oplock is held.
    public static SafeFileHandle HoldReadHandle(string path, uint access, uint share, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, access, share, IntPtr.Zero, 3, 0x42000000, IntPtr.Zero);
        if (handle.IsInvalid) { error = Marshal.GetLastWin32Error(); return handle; }
        // The buffers stay allocated: Windows writes into them when the oplock breaks.
        IntPtr pending = Marshal.AllocHGlobal(64), input = Marshal.AllocHGlobal(12), output = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) { Marshal.WriteByte(pending, i, 0); Marshal.WriteByte(output, i, 0); }
        Marshal.WriteInt16(input, 0, 1); Marshal.WriteInt16(input, 2, 12); Marshal.WriteInt32(input, 4, 3); Marshal.WriteInt32(input, 8, 1);
        error = DeviceIoControl(handle, 0x00090240, input, 12, output, 24, IntPtr.Zero, pending) ? 0 : Marshal.GetLastWin32Error();
        return handle;
    }
    // Opens an existing file or folder (FILE_FLAG_BACKUP_SEMANTICS); error = 0 when it is possible.
    public static SafeFileHandle TryOpen(string path, uint access, uint share, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, access, share, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero);
        error = handle.IsInvalid ? Marshal.GetLastWin32Error() : 0;
        return handle;
    }
    // GENERIC_READ, share read/write/delete, CREATE_ALWAYS, FILE_FLAG_OVERLAPPED; FSCTL_REQUEST_BATCH_OPLOCK. 997 = the oplock is held.
    public static SafeFileHandle Hold(string path, out int error)
    {
        SafeFileHandle handle = CreateFileW(path, 0x80000000, 7, IntPtr.Zero, 2, 0x40000000, IntPtr.Zero);
        overlapped = Marshal.AllocHGlobal(64);
        for (int i = 0; i < 64; i++) Marshal.WriteByte(overlapped, i, 0);
        error = DeviceIoControl(handle, 0x00090008, IntPtr.Zero, 0, IntPtr.Zero, 0, IntPtr.Zero, overlapped) ? 0 : Marshal.GetLastWin32Error();
        return handle;
    }
}
"@
}
$oplockError = 0
$oplockFile = Join-Path $dataRoot 'OplockPwsh.exe'
$oplockTest = New-C16Service
$oplockHeld = [SelfXTestOplock]::Hold($oplockFile, [ref]$oplockError)
try {
	Assert-True ($oplockError -eq 997) "R42: setup, the batch oplock is held ($oplockError)"
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$oplockShell = [PowerShell]::Create()
	[void]$oplockShell.AddScript('param($Method, $Service, $File) $null -eq $Method.Invoke($Service, [object[]]@([string]$File, "Pin.ps1"))').AddArgument($openPinned).AddArgument($oplockTest.Service).AddArgument($oplockFile)
	$oplockAsync = $oplockShell.BeginInvoke()
	$oplockEnded = $oplockAsync.AsyncWaitHandle.WaitOne(15000)
	Assert-True $oplockEnded "R42: the open of a file held with an oplock does not wait ($($watch.ElapsedMilliseconds) ms)"
} finally { $oplockHeld.Dispose() }
$oplockResult = @($oplockShell.EndInvoke($oplockAsync)); $oplockShell.Dispose()
Assert-True ($oplockResult.Count -eq 1 -and $oplockResult[0] -eq $true -and (Get-C16EventCount $oplockTest 4003) -eq 1) 'R42: a file held with an oplock counts as in use: nothing is started, event 4003'
Assert-True ($pinResults.Count -eq 12 -and $pinResults -notcontains $false) 'R42: a file that another program holds without sharing is not opened'
$pinEvents = @(@($pinTest.Events.ToArray()) | Where-Object { [int]$_[0] -eq 4003 })
Assert-True ($pinEvents.Count -eq 10) "R42: 12 refused starts write 10 events 4003 (limit per event ID; got $($pinEvents.Count))"
Assert-True ($pinEvents.Count -gt 0 -and [string]$pinEvents[0][1] -eq 'Warning' -and [string]$pinEvents[0][2][0] -ceq 'PowerShell 7 could not be opened for the signature check (IOException). SelfX actions as SYSTEM are not started.') 'R42: event 4003 is a warning with a fixed text, without a path or a script name'
$pinAudit = @([IO.File]::ReadAllLines($pinTest.AuditLog) | Where-Object { $_.Contains('[R42]') })
Assert-True ($pinAudit.Count -eq 1 -and $pinAudit[0].Contains("could not be opened for the signature check (IOException); 'Pin.ps1' was not started.")) "R42: the audit log names the reason once ($($pinAudit.Count) lines)"
$pinMissing = New-C16Service
Assert-True ($null -eq $openPinned.Invoke($pinMissing.Service, [object[]]@([string](Join-Path $dataRoot 'MissingPwsh.exe'), 'Pin.ps1')) -and (Get-C16EventCount $pinMissing 4003) -eq 1) 'R42: a file that is gone at the open writes event 4003 and starts nothing'
# R42: the service holds the files of PowerShell 7 open while it runs, so nobody can lock them afterwards (a folder of the test stands for it).
$holdRoot = [string](Join-Path $dataRoot 'HoldPwsh')
$holdOutside = [string](Join-Path $dataRoot 'HoldOutside')
foreach ($folder in (Join-Path $holdRoot 'Modules\One'), $holdOutside) { [void][IO.Directory]::CreateDirectory($folder) }
foreach ($file in (Join-Path $holdRoot 'pwsh.exe'), (Join-Path $holdRoot 'pwsh.dll'), (Join-Path $holdRoot 'Modules\One\One.psd1'), (Join-Path $holdOutside 'far.txt')) { [IO.File]::WriteAllText($file, 'test') }
$null = New-Item -ItemType Junction -Path (Join-Path $holdRoot 'Link') -Target $holdOutside
$holdTest = New-C16Service
$holdPass = [SelfX.SelfXService].GetMethod('HoldPowerShell', $instanceFlags)
$holdRelease = [SelfX.SelfXService].GetMethod('ReleasePowerShell', $instanceFlags)
$holdHandles = [SelfX.SelfXService].GetField('heldPowerShell', $instanceFlags).GetValue($holdTest.Service)
function Test-HoldLock([string]$Path, [uint32]$Access = 2147483648, [uint32]$Share = 0) {
	# 32 = refused with a sharing violation, 0 = the open is possible (GENERIC_READ without sharing, also for a folder).
	$code = 0
	$handle = [SelfXTestOplock]::TryOpen($Path, $Access, $Share, [ref]$code)
	$handle.Dispose()
	return $code
}
function Test-HoldByteLock([string]$Path) {
	# FileStream.Lock locks bytes exclusively; an open for reading with full sharing is enough for it.
	$stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
	try { $stream.Lock(0, 100); $stream.Unlock(0, 100); return 'possible' } catch { return 'refused' } finally { $stream.Dispose() }
}
$holdDll = Join-Path $holdRoot 'pwsh.dll'
try {
	Assert-True ((Test-HoldLock $holdDll) -eq 0 -and (Test-HoldLock (Join-Path $holdRoot 'Modules')) -eq 0) 'Hold: setup, a file and a folder can be locked before the first pass'
	# Somebody was first with one library: everything else is held, this one in a later pass.
	$holdFirst = [IO.File]::Open($holdDll, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try {
		foreach ($i in 1..3) { [void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot)) }
		Assert-True ($holdHandles.Count -eq 5) "Hold: a locked file does not stop the others (root, Modules, One and two files; got $($holdHandles.Count))"
	} finally { $holdFirst.Dispose() }
	[void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot))
	Assert-True ($holdHandles.Count -eq 6 -and -not (@($holdHandles.Keys) -like '*Link*')) "Hold: the file is held once it is free, a link and its target never (got $($holdHandles.Count))"
	foreach ($name in 'pwsh.exe', 'pwsh.dll', 'Modules', 'Modules\One', 'Modules\One\One.psd1') { Assert-True ((Test-HoldLock (Join-Path $holdRoot $name)) -eq 32) "Hold: '$name' cannot be locked any more" }
	Assert-True ((Test-HoldByteLock (Join-Path $holdOutside 'far.txt')) -eq 'possible' -and (Test-HoldByteLock $holdDll) -eq 'refused' -and (Test-HoldByteLock (Join-Path $holdRoot 'Modules\One\One.psd1')) -eq 'refused') 'Hold: nobody can lock bytes of a held file'
	Assert-True ((Test-HoldLock (Join-Path $holdOutside 'far.txt')) -eq 0) 'Hold: a file behind a link is not held'
	Assert-True ([IO.File]::ReadAllText($holdDll) -ceq 'test' -and (Test-HoldLock $holdDll 2147483648 1) -eq 0) 'Hold: everybody can still read'
	Assert-True ((Test-HoldLock $holdDll 0x40000000 7) -eq 32 -and (Test-HoldLock $holdDll 0x10000 7) -eq 32) 'Hold: nobody can write or delete a held file'
	$holdAgain = $openPinned.Invoke($holdTest.Service, [object[]]@([string](Join-Path $holdRoot 'pwsh.exe'), 'Pin.ps1'))
	Assert-True ($null -ne $holdAgain) 'Hold: the check before a start still opens pwsh.exe'
	if ($null -ne $holdAgain) { $holdAgain.Dispose() }
	# A new file (an installation that is running) waits one pass; bytes that somebody locked first are tried again.
	$holdNew = Join-Path $holdRoot 'new.dll'
	[IO.File]::WriteAllText($holdNew, 'test')
	[void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot))
	Assert-True ((Test-HoldLock $holdNew) -eq 0) 'Hold: a new file is left alone in the first pass that sees it'
	$holdBytes = [IO.File]::Open($holdNew, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
	try {
		$holdBytes.Lock(0, 1)
		[void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot))
		Assert-True (-not $holdHandles.ContainsKey($holdNew)) 'Hold: a file with locked bytes counts as in use'
	} finally { $holdBytes.Dispose() }
	[void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot))
	Assert-True ((Test-HoldLock $holdNew) -eq 32) 'Hold: ... and is held in the next pass'
	# A user who holds a file with an oplock must not make the pass wait.
	$holdOplockFile = Join-Path $holdRoot 'oplock.dll'
	$holdOplock = [SelfXTestOplock]::Hold($holdOplockFile, [ref]$oplockError)
	try {
		Assert-True ($oplockError -eq 997) "Hold: setup, the batch oplock is held ($oplockError)"
		$holdShell = [PowerShell]::Create()
		[void]$holdShell.AddScript('param($Method, $Service, $Folder) foreach ($i in 1..2) { [void]$Method.Invoke($Service, [object[]]@([string]$Folder)) }').AddArgument($holdPass).AddArgument($holdTest.Service).AddArgument($holdRoot)
		$holdAsync = $holdShell.BeginInvoke()
		Assert-True ($holdAsync.AsyncWaitHandle.WaitOne(15000)) 'Hold: a file held with an oplock does not make the pass wait'
	} finally { $holdOplock.Dispose() }
	[void]$holdShell.EndInvoke($holdAsync); $holdShell.Dispose()
	[void]$holdPass.Invoke($holdTest.Service, [object[]]@($holdRoot))
	Assert-True ((Test-HoldLock $holdOplockFile) -eq 32) 'Hold: ... and it is held after its holder let go'
	$holdLines = @([IO.File]::ReadAllLines($holdTest.AuditLog) | Where-Object { $_.Contains('PowerShell 7') })
	Assert-True (@($holdLines | Where-Object { $_.Contains('could not be held open (first: ') -and $_.Contains('pwsh.dll') }).Count -eq 1) "Hold: one log line for a problem that lasts several passes ($($holdLines -join ' / '))"
	Assert-True (@($holdLines | Where-Object { $_.Contains('is held open for reading (6 files and folders)') }).Count -eq 1) 'Hold: one log line when everything is held'
	[void]$holdRelease.Invoke($holdTest.Service, @())
	Assert-True ($holdHandles.Count -eq 0 -and (Test-HoldLock $holdDll) -eq 0 -and (Test-HoldLock (Join-Path $holdRoot 'Modules')) -eq 0) 'Hold: the release frees every file and folder'
}
finally {
	[void]$holdRelease.Invoke($holdTest.Service, @())
	[IO.Directory]::Delete((Join-Path $holdRoot 'Link'))
}
# Windows Installer: the mutex counts only while it is held and when its owner is trusted (a user can create that name).
$installerCheck = [SelfX.SelfXService].GetMethod('IsInstallerRunning', [Reflection.BindingFlags]'NonPublic,Static')
$mutexName = 'Local\SelfXTest_' + [guid]::NewGuid().ToString('N')
Assert-True (-not $installerCheck.Invoke($null, [object[]]@($mutexName, [string[]]@('S-1-5-18')))) 'Hold: no mutex, no installation'
$mutex = [Threading.Mutex]::new($false, $mutexName)
$mutexOwner = [string[]]@([Threading.ThreadingAclExtensions]::GetAccessControl($mutex).GetOwner([Security.Principal.SecurityIdentifier]).Value)
# Another thread holds it: a mutex is free for the thread that owns it.
$mutexShell = [PowerShell]::Create()
$mutexTaken = [Threading.ManualResetEventSlim]::new($false); $mutexEnd = [Threading.ManualResetEventSlim]::new($false)
[void]$mutexShell.AddScript('param($Mutex, $Taken, $End) [void]$Mutex.WaitOne(); $Taken.Set(); [void]$End.Wait(60000); $Mutex.ReleaseMutex()').AddArgument($mutex).AddArgument($mutexTaken).AddArgument($mutexEnd)
try {
	Assert-True (-not $installerCheck.Invoke($null, [object[]]@($mutexName, $mutexOwner))) 'Hold: a mutex that nobody holds is no installation'
	$mutexAsync = $mutexShell.BeginInvoke()
	Assert-True ($mutexTaken.Wait(15000)) 'Hold: setup, the mutex is held'
	Assert-True ($installerCheck.Invoke($null, [object[]]@($mutexName, $mutexOwner))) 'Hold: a held mutex of a trusted owner is a running installation'
	Assert-True (-not $installerCheck.Invoke($null, [object[]]@($mutexName, [string[]]@('S-1-5-19')))) 'Hold: the mutex of another owner does not count'
} finally {
	$mutexEnd.Set()
	[void]$mutexShell.EndInvoke($mutexAsync); $mutexShell.Dispose(); $mutex.Dispose()
}
Assert-True ($sourceText.Contains('const string InstallerMutexName = @"Global\_MSIExecute";') -and $sourceText.Contains('IsInstallerRunning(InstallerMutexName, TrustedWriterSids)') -and $sourceText.Contains('DateTime.UtcNow - started < InstallerWaitLimit')) 'Hold: the first pass waits for Windows Installer, with a limit'
Assert-True ([SelfX.SelfXService].GetField('powerShellHolder', $instanceFlags).GetValue($holdTest.Service) -eq $null -and [regex]::Matches($sourceText, 'service\.EnablePowerShellHold\(\);').Count -eq 1) 'Hold: only the installed service holds PowerShell 7, never a test instance or the console mode'
Assert-True ($sourceText -match 'StartPowerShellHold\(\);' -and $sourceText.IndexOf('            StartPowerShellHold();') -lt $sourceText.IndexOf('listener = new Thread(ListenLoop)') -and $sourceText -match 'while \(!stopEvent\.WaitOne\(PowerShellHoldInterval\)\);\s*\}\s*finally \{ ReleasePowerShell\(\); \}') 'Hold: starts before the listener and releases the files at the stop'
# The job handle is a SafeHandle: no raw IntPtr of the job, closed by the runtime only; the stop marks the job before it ends it.
Assert-True ($sourceText.Contains('internal sealed class SafeJobHandle : SafeHandleZeroOrMinusOneIsInvalid') -and $sourceText -notmatch 'IntPtr handle;\s*\r?\n\s*ChildJob\(' -and $sourceText -notmatch 'CloseHandle\(job\)' -and $sourceText -notmatch 'IntPtr job = CreateJobObjectW' -and $sourceText.Contains('static extern SafeJobHandle CreateJobObjectW(')) 'Job: the handle of the job object is a SafeHandle'
Assert-True ($sourceText.Contains('AssignProcessToJobObject(handle, process.SafeHandle)')) 'Job: the process joins with its SafeHandle'
$endJobsBody = $sourceText.Substring($sourceText.IndexOf('void EndRunJobs()'), 400)
Assert-True ($endJobsBody.Contains('job.TerminateForStop();') -and -not $endJobsBody.Contains('job.Terminate();')) 'Job: the stop of the service marks every job it ends'
$stoppedAt = $sourceText.IndexOf('else if (result != "DONE 0" && runJob.EndedByStop)')
Assert-True ($stoppedAt -gt 0 -and $stoppedAt -lt $sourceText.IndexOf('else if (result == "DONE 0")') -and $sourceText.Substring($stoppedAt, 600).Contains('ActionEventFields(EventActionFailed, scriptName, ServiceStoppedResult, EventNoValue,')) '4012: a run that the stop ended reports ServiceStopped without an exit code; a run that ended with 0 stays a success'
$childJobType = [SelfX.SelfXService].GetNestedType('ChildJob', [Reflection.BindingFlags]'NonPublic,Public')
$job = $childJobType.GetMethod('Create').Invoke($null, @())
Assert-True ($null -ne $job -and -not $job.EndedByStop -and $job.ActiveProcesses() -eq 0) 'Job: a new job has no process and is not ended by the stop'
Assert-True ($job.TerminateForStop() -and $job.EndedByStop) 'Job: TerminateForStop ends the job and marks it'
Assert-True (-not $job.Terminate() -and $job.ActiveProcesses() -eq -1) 'Job: a closed job is not ended twice and has no count'
$probe = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\cmd.exe') -ArgumentList '/c', 'exit 0' -WindowStyle Hidden -PassThru
try { Assert-True (-not $job.Add($probe)) 'Job: no process joins a closed job' } finally { $probe.WaitForExit(5000) | Out-Null; $probe.Dispose() }
$job2 = $childJobType.GetMethod('Create').Invoke($null, @())
Assert-True ($job2.Terminate() -and -not $job2.EndedByStop) 'Job: an end that is not the stop leaves the mark off'
Assert-True ($runScriptBody.IndexOf('IsPowerShellProtected(powershell') -gt 0 -and $runScriptBody.IndexOf('IsPowerShellProtected(powershell') -lt $runScriptBody.IndexOf('CheckInstallationRights(scriptName)') -and $runScriptBody.IndexOf('CheckInstallationRights(scriptName)') -lt $runScriptBody.IndexOf('CheckInstalledFiles(scriptName, scriptPath, out pinned)')) 'S1: RunScript checks the installation after PowerShell 7 and before the file check'
Assert-True (([regex]::Matches($sourceText, '\bRunScript\(')).Count -eq 5 -and ([regex]::Matches($sourceText, '\bStartScript\(powershell')).Count -eq 1) 'S1: RUN, APPRETRY, HEALTH and the background check start only through RunScript (four calls), StartScript only from RunScript'
$checkRightsStart = $sourceText.IndexOf('bool CheckInstallationRights(')
$checkRightsBody = $sourceText.Substring($checkRightsStart, $sourceText.IndexOf('static bool IsTreeProtected(') - $checkRightsStart)
Assert-True ($checkRightsBody -notmatch 'ReadToolConfigValue|ReadTrustAnchor|CheckInstalledFiles') 'S1: the check reads neither Service_FileCheck nor the trust mode (Audit and both modes cannot let a start through)'
$s1Base = Join-Path $dataRoot 'S1'
$s1Parent = Join-Path $s1Base 'Parent'
$s1Install = Join-Path $s1Parent 'SelfX'
$s1App = Join-Path $s1Install 'App'
$s1Config = Join-Path $s1Install 'Config'
New-Item -ItemType Directory -Path (Join-Path $s1App 'Scripts_to_run'), (Join-Path $s1Config 'Scripts_to_run'), (Join-Path $s1Config 'Empty') -Force | Out-Null
$s1Script = Join-Path $s1App 'Scripts_to_run\SelfX_Test.ps1'
$s1ConfigList = Join-Path $s1Config 'SelfX.Config.json'
Set-Content -LiteralPath (Join-Path $s1App 'SelfX.Code.json') -Value '{}'
Set-Content -LiteralPath $s1Script -Value 'exit 0'
Set-Content -LiteralPath $s1ConfigList -Value '{}'
Set-Content -LiteralPath (Join-Path $s1Config 'Tool_Config.xml') -Value '<GUI_Config><Service_FileCheck>Audit</Service_FileCheck></GUI_Config>'
foreach ($folder in @($s1Parent, $s1Install)) {
	& icacls.exe $folder /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($currentSid):(OI)(CI)F" '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
}
function Test-InstallRights([string]$Code = $s1App, [string]$Config = $s1Config, [string[]]$Trusted = $testTrusted) {
	$arguments = [object[]]@([string]$Code, [string]$Config, [string]$s1Base, $Trusted, $false, $null)
	$ok = [bool]$installMethod.Invoke($null, $arguments)
	return [pscustomobject]@{ Ok = $ok; Missing = [bool]$arguments[4]; Reason = [string]$arguments[5] }
}
function Assert-InstallRefused([string]$Message, [string]$ReasonPart = 'S-1-5-32-545') {
	$r = Test-InstallRights
	Assert-True ((-not $r.Ok) -and (-not $r.Missing) -and $r.Reason.Contains($ReasonPart)) "S1: $Message (got Ok=$($r.Ok) Missing=$($r.Missing) '$($r.Reason)')"
}
$r = Test-InstallRights
Assert-True ($r.Ok -and -not $r.Missing) "S1: the rights of Install.ps1: protected (got '$($r.Reason)')"
$r = Test-InstallRights -Trusted $defaultTrusted
Assert-True ((-not $r.Ok) -and $r.Reason.Contains($currentSid)) 'S1: an account outside SYSTEM, Administrators and TrustedInstaller with full control is refused'
# Write rights of Users on the code folder, the configuration folder and the install folder above them.
foreach ($case in @(@($s1App, 'Users can modify App: refused'), @($s1Config, 'Users can modify Config: refused'), @($s1Install, 'Users can modify the install folder above App and Config: refused'))) {
	& icacls.exe $case[0] /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	Assert-InstallRefused $case[1]
	& icacls.exe $case[0] /remove:g '*S-1-5-32-545' | Out-Null
	if ($case[0] -ceq $s1Install) { & icacls.exe $s1Install /grant '*S-1-5-32-545:(OI)(CI)RX' | Out-Null }
}
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: after the rights are back: protected (got '$($r.Reason)')"
# A right on one file or one subfolder is not visible on the folders: every entry is checked.
foreach ($case in @(@($s1ConfigList, '(W)', 'Users can write SelfX.Config.json only: refused'), @($s1Script, '(M)', 'Users can modify one script only: refused'), @((Join-Path $s1App 'Scripts_to_run'), '(OI)(CI)M', 'Users can modify the subfolder Scripts_to_run: refused'))) {
	& icacls.exe $case[0] /grant ('*S-1-5-32-545:' + $case[1]) | Out-Null
	Assert-InstallRefused $case[2]
	& icacls.exe $case[0] /remove:g '*S-1-5-32-545' | Out-Null
}
# The folder above the install folder (here Parent): deleting items in it is refused, creating new folders is not (drive root).
& icacls.exe $s1Parent /grant '*S-1-5-32-545:(DC)' | Out-Null
Assert-InstallRefused 'Users may delete items in the folder above the install folder: refused'
& icacls.exe $s1Parent /remove:g '*S-1-5-32-545' | Out-Null
& icacls.exe $s1Parent /grant '*S-1-5-32-545:(DE)' | Out-Null
Assert-InstallRefused 'Users may delete (rename) the folder above the install folder itself: refused'
& icacls.exe $s1Parent /remove:g '*S-1-5-32-545' | Out-Null
& icacls.exe $s1Parent /grant '*S-1-5-32-545:(RX)' '*S-1-5-11:(AD)' | Out-Null
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: Users may only read and create folders in the folder above the install folder: protected (got '$($r.Reason)')"
# Nobody can rename or delete the root of a drive: Delete there does not count, on every other folder it does.
$trustSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SelfXService.Trust.cs'))
Assert-True ($trustSource.Contains('FileSystemRights counted = parent.Parent == null ? dangerous & ~FileSystemRights.Delete : dangerous;')) 'S1: Delete does not count on the root of the drive only'
Assert-True (-not [regex]::IsMatch($trustSource, '(?m)^[^/\r\n]*(?<!\bkey)\.GetAccessControl\(')) 'S1: the rights of files and folders that users may read are read without waiting for an oplock (ReadSecurityNoWait)'
# Rules that only apply to child items (inherit only) say nothing about the item itself.
& icacls.exe $s1Install /grant '*S-1-3-0:(OI)(CI)(IO)F' | Out-Null
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: CREATOR OWNER rule for child items only (inherit only) on the install folder: protected (got '$($r.Reason)')"
& icacls.exe $s1Install /remove:g '*S-1-3-0' | Out-Null
$s1Empty = Join-Path $s1Config 'Empty'
& icacls.exe $s1Empty /grant '*S-1-5-32-545:(OI)(CI)(IO)M' | Out-Null
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: an inherit-only rule of Users on an empty folder: protected (got '$($r.Reason)')"
Set-Content -LiteralPath (Join-Path $s1Empty 'New.xml') -Value '<x/>'
Assert-InstallRefused 'a file below that inherit-only rule (Users may modify it): refused'
Remove-Item -LiteralPath (Join-Path $s1Empty 'New.xml') -Force
& icacls.exe $s1Empty /remove:g '*S-1-5-32-545' | Out-Null
# Rights that cannot be read: nothing starts (here a folder that the own account may not list).
$s1Scripts = Join-Path $s1App 'Scripts_to_run'
& icacls.exe $s1Scripts /deny "*$($currentSid):(RD)" | Out-Null
Assert-InstallRefused 'a folder that cannot be listed: refused (fail closed)' 'could not be read'
& icacls.exe $s1Scripts /remove:d "*$currentSid" | Out-Null
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: the deny rule removed: protected (got '$($r.Reason)')"
# A missing folder (Config during an update with -ConfigOnly): refused with missing = true.
$s1ConfigAway = $s1Config + '.Away'
[IO.Directory]::Move($s1Config, $s1ConfigAway)
$r = Test-InstallRights
Assert-True ((-not $r.Ok) -and $r.Missing) "S1: Config missing: refused as missing (got Ok=$($r.Ok) Missing=$($r.Missing) '$($r.Reason)')"
# A root that is a link is refused (not missing); a link below a root is left to the file check (event 4005 there).
New-Item -ItemType Junction -Path $s1Config -Target $s1ConfigAway | Out-Null
Assert-InstallRefused 'Config is a link: refused' 'is a link'
[IO.Directory]::Delete($s1Config)
[IO.Directory]::Move($s1ConfigAway, $s1Config)
$s1Outside = Join-Path $s1Base 'Outside'
New-Item -ItemType Directory -Path $s1Outside -Force | Out-Null
& icacls.exe $s1Outside /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
$s1Link = Join-Path $s1App 'Link'
New-Item -ItemType Junction -Path $s1Link -Target $s1Outside | Out-Null
$r = Test-InstallRights
Assert-True ($r.Ok) "S1: a link below App is not followed (the file check refuses it) (got '$($r.Reason)')"
[IO.Directory]::Delete($s1Link)
Assert-True (Test-Path -LiteralPath $s1Outside) 'S1: removing the test link left its target in place'
# Code and configuration folder without a common install folder: refused. Flat layout: the folder and the folders above it.
$r = Test-InstallRights -Config $s1Outside
Assert-True ((-not $r.Ok) -and (-not $r.Missing)) 'S1: code and configuration folder in different folders: refused'
$r = Test-InstallRights -Code $s1App -Config $s1App
Assert-True ($r.Ok) "S1: flat layout (code folder = configuration folder): protected (got '$($r.Reason)')"

# The check of an instance before every start: event 4005 (Error, fixed text), also with Service_FileCheck=Audit in Config; the
# rate limit of security events applies; a missing Config writes only the log.
$s1Service = New-Object SelfX.SelfXService(('SelfX.S1Test.' + [guid]::NewGuid().ToString('N')), $logDirectory)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($s1Service, [string]$s1App)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($s1Service, [string]$s1Config)
[SelfX.SelfXService].GetField('installationStopForTest', $instanceFlags).SetValue($s1Service, [string]$s1Base)
[SelfX.SelfXService].GetField('installationTrustedForTest', $instanceFlags).SetValue($s1Service, $testTrusted)
$s1Events = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($s1Service, $s1Events)
[SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags).SetValue($s1Service, [Nullable[datetime]]$evNow)
$s1Log = Join-Path $logDirectory 'SelfXService.log'
function Get-S1LogLength { if (Test-Path -LiteralPath $s1Log) { return (Get-Content -LiteralPath $s1Log -Raw).Length } return 0 }
function Get-S1LogSince([int]$Start) { $text = Get-Content -LiteralPath $s1Log -Raw; return $text.Substring([Math]::Min($Start, $text.Length)) }
$ok = [bool]$checkRights.Invoke($s1Service, [object[]]@('SelfX_Test.ps1'))
Assert-True ($ok -and $s1Events.Count -eq 0) 'S1: protected installation: the start goes on, no event'
& icacls.exe $s1Config /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
$logStart = Get-S1LogLength
$ok = [bool]$checkRights.Invoke($s1Service, [object[]]@('SelfX_Test.ps1'))
$s1Entry = @($s1Events | Where-Object { [int]$_[0] -eq 4005 })
$s1Text = if ($s1Entry.Count -eq 1) { [string]$s1Entry[0][2][0] } else { '' }
Assert-True ((-not $ok) -and $s1Entry.Count -eq 1 -and [string]$s1Entry[0][1] -ceq 'Error') 'S1: Users can modify Config: nothing starts, one event 4005 of type Error (Service_FileCheck=Audit in Config does not change it)'
Assert-True ($s1Text.Contains('can be changed by normal users') -and -not $s1Text.Contains('S-1-5-32-545') -and -not $s1Text.Contains($s1Base)) 'S1: the event has the fixed text, without SID and path'
$s1LogText = Get-S1LogSince $logStart
Assert-True ($s1LogText.Contains('The installation is not protected') -and $s1LogText.Contains('S-1-5-32-545') -and $s1LogText.Contains("'SelfX_Test.ps1' was not started")) 'S1: the SelfX log names the reason and the script'
for ($i = 0; $i -lt 11; $i++) { [void]$checkRights.Invoke($s1Service, [object[]]@('SelfX_Test.ps1')) }
Assert-True (@($s1Events | Where-Object { [int]$_[0] -eq 4005 }).Count -eq 10) 'S1: twelve refused starts write ten events 4005 (rate limit of security events)'
& icacls.exe $s1Config /remove:g '*S-1-5-32-545' | Out-Null
$s1Events.Clear()
[SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags).SetValue($s1Service, [Nullable[datetime]]$evNow.AddHours(1))
[IO.Directory]::Move($s1Config, $s1ConfigAway)
$logStart = Get-S1LogLength
$refused = 0
for ($i = 0; $i -lt 12; $i++) { if (-not [bool]$checkRights.Invoke($s1Service, [object[]]@('SelfX_Test.ps1'))) { $refused++ } }
Assert-True ($refused -eq 12 -and $s1Events.Count -eq 0) "S1: Config missing (update): nothing starts and no security event (got $refused refused, $($s1Events.Count) events)"
Assert-True ((Get-S1LogSince $logStart).Contains('The installation is incomplete')) 'S1: Config missing: the SelfX log says that the installation is incomplete'
[IO.Directory]::Move($s1ConfigAway, $s1Config)
$ok = [bool]$checkRights.Invoke($s1Service, [object[]]@('SelfX_Test.ps1'))
Assert-True ($ok -and $s1Events.Count -eq 0) 'S1: Config back: the start goes on, no event'

# --- F15/F16/F24: the private copy System of the service ---------------------------------------------------------------------------
# Users read App and Config (window, catalog, language files). Anyone who may open a file can open it with share mode 0 or lock a byte
# range of it, and SYSTEM then cannot read it. So the service reads, checks and starts only System\App and System\Config, which only
# SYSTEM and the administrators can open (here also the account of the test), and before every start it checks that nobody else can.
$systemRootMethod = [SelfX.SelfXService].GetMethod('GetSystemCodeRoot', $staticFlags)
$privateMethod = [SelfX.SelfXService].GetMethod('IsSystemCopyPrivate', $staticFlags)
Assert-True ($null -ne $systemRootMethod -and $null -ne $privateMethod) 'F15: the service has GetSystemCodeRoot and IsSystemCopyPrivate'
foreach ($case in @(@('C:\Program Files\SelfXService\App', 'C:\Program Files\SelfXService\System\App'), @('C:\Program Files\SelfXService\app\', 'C:\Program Files\SelfXService\System\App'), @('C:\Repo\SelfX Service\Sources', 'C:\Repo\SelfX Service\Sources'), @('C:\Program Files\SelfXService\App\Sub', 'C:\Program Files\SelfXService\App\Sub'))) {
	Assert-True ($systemRootMethod.Invoke($null, [object[]]@($case[0])) -eq $case[1]) "F15: the code folder that the service reads for the program folder '$($case[0])' is '$($case[1])'"
}
Assert-True ($configRootMethod.Invoke($null, [object[]]@('C:\Program Files\SelfXService\System\App')) -eq 'C:\Program Files\SelfXService\System\Config') 'F15: the configuration folder of System\App is System\Config'
$f15Ctor = $sourceText.Substring($sourceText.IndexOf('string programRoot = Path.GetFullPath(AppContext.BaseDirectory)'), 400)
Assert-True ($f15Ctor.Contains('installRoot = GetSystemCodeRoot(programRoot);') -and $f15Ctor.Contains('configRoot = GetConfigRoot(installRoot);')) 'F15: the service takes its code and configuration folder from the private copy'
Assert-True ($checkRightsBody.Contains('if (ok && systemCopy) ok = IsSystemCopyPrivate(installRoot, installationTrustedForTest, out missing, out reason);')) 'F15: before every start the private copy is checked after the rights of the installation'
$f15Load = [SelfX.SelfXService].GetMethod('LoadSettingsDocument', $instanceFlags)
$f15System = Join-Path $s1Install 'System'
$f15App = Join-Path $f15System 'App'
$f15Config = Join-Path $f15System 'Config'
New-Item -ItemType Directory -Path $f15System | Out-Null
& icacls.exe $f15System /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($currentSid):(OI)(CI)F" | Out-Null
New-Item -ItemType Directory -Path (Join-Path $f15App 'Scripts_to_run'), (Join-Path $f15Config 'Scripts_to_run') -Force | Out-Null
function Test-PrivateCopy([string]$Code = $f15App, [string[]]$Trusted = $testTrusted) {
	$arguments = [object[]]@([string]$Code, $Trusted, $false, $null)
	$ok = [bool]$privateMethod.Invoke($null, $arguments)
	return [pscustomobject]@{ Ok = $ok; Missing = [bool]$arguments[2]; Reason = [string]$arguments[3] }
}
function Assert-PrivateRefused([string]$Message, [string]$ReasonPart) {
	$r = Test-PrivateCopy
	Assert-True ((-not $r.Ok) -and (-not $r.Missing) -and $r.Reason.Contains($ReasonPart)) "F15: $Message (got Ok=$($r.Ok) Missing=$($r.Missing) '$($r.Reason)')"
}
# The same files in both copies, with their lists (the layout check of the service and the lock test below need them).
foreach ($place in @($s1Install, $f15System)) {
	Set-Content -LiteralPath (Join-Path $place 'App\Scripts_to_run\SelfX_Test.ps1') -Value 'exit 0'
	Set-Content -LiteralPath (Join-Path $place 'App\HealthStatus.ps1') -Value 'Write-Output 1'
	Set-Content -LiteralPath (Join-Path $place 'Config\Tool_Config.xml') -Value '<GUI_Config><Service_FileCheck>Audit</Service_FileCheck></GUI_Config>'
	Set-Content -LiteralPath (Join-Path $place 'Config\Issues_List.xml') -Value '<Issues><Action Id="Test" Script="SelfX_Test.ps1" Context="System" /></Issues>'
	Write-LayoutLists $place
}
$r = Test-PrivateCopy
Assert-True ($r.Ok -and -not $r.Missing) "F15: a private copy that only SYSTEM, the administrators (and the account of the test) can open: accepted (got '$($r.Reason)')"
$r = Test-PrivateCopy -Trusted $defaultTrusted
Assert-True ((-not $r.Ok) -and (-not $r.Missing) -and $r.Reason.Contains($currentSid)) "F15: with the identities of a device the account of the test is refused (got '$($r.Reason)')"
$entryMethod = [SelfX.SelfXService].GetMethod('IsEntryPrivate', $staticFlags)
# The owner is the account of the test, or Administrators when the test runs elevated (CI): it is left out of the trusted identities.
$f15Owner = (Get-Acl -LiteralPath $f15System).GetOwner([Security.Principal.SecurityIdentifier]).Value
$arguments = [object[]]@([IO.FileSystemInfo](New-Object IO.DirectoryInfo($f15System)), [string[]]@($testTrusted | Where-Object { $_ -ne $f15Owner }), $null)
Assert-True ((-not [bool]$entryMethod.Invoke($null, $arguments)) -and ([string]$arguments[2]).EndsWith('of the private copy is owned by ' + $f15Owner)) "F15: an owner other than SYSTEM, the administrators or TrustedInstaller is refused, before any rule is read (got '$($arguments[2])')"
$r = Test-PrivateCopy -Code $s1App
Assert-True ((-not $r.Ok) -and (-not $r.Missing) -and $r.Reason.Contains('not in the folder System')) "F15: a code folder that is not System\App is refused (got '$($r.Reason)')"
# Any allow rule of another identity counts, whatever the right: reading is enough to lock a file.
foreach ($case in @(@((Join-Path $f15Config 'Issues_List.xml'), '*S-1-5-32-545:(R)', 'S-1-5-32-545', 'Users may read Issues_List.xml of the private copy: refused'),
	@((Join-Path $f15App 'Scripts_to_run\SelfX_Test.ps1'), '*S-1-5-11:(RX)', 'S-1-5-11', 'Authenticated Users may read a script of the private copy: refused'),
	@($f15System, '*S-1-1-0:(RD)', 'S-1-1-0', 'Everyone may list the folder System: refused'),
	@($f15Config, '*S-1-5-32-545:(OI)(CI)(IO)R', 'S-1-5-32-545', 'a rule of Users for child items only (inherit only) on System\Config: refused'),
	@((Join-Path $f15App 'Scripts_to_run'), '*S-1-5-4:(OI)(CI)R', 'S-1-5-4', 'Interactive users may read the folder Scripts_to_run of the private copy: refused'))) {
	& icacls.exe $case[0] /grant $case[1] | Out-Null
	Assert-PrivateRefused $case[3] $case[2]
	& icacls.exe $case[0] /remove:g ('*' + $case[2]) | Out-Null
}
& icacls.exe (Join-Path $f15Config 'Issues_List.xml') /deny '*S-1-5-32-545:(R)' | Out-Null
$r = Test-PrivateCopy
Assert-True ($r.Ok) "F15: a deny rule is not an allow rule: accepted (got '$($r.Reason)')"
& icacls.exe (Join-Path $f15Config 'Issues_List.xml') /remove:d '*S-1-5-32-545' | Out-Null
$r = Test-PrivateCopy
Assert-True ($r.Ok) "F15: after the rules are back: accepted (got '$($r.Reason)')"
# A link below System is refused (never followed); the target keeps its rights and content.
$f15Outside = Join-Path $s1Base 'F15Outside'
New-Item -ItemType Directory -Path $f15Outside -Force | Out-Null
$f15Link = Join-Path $f15Config 'Branding'
New-Item -ItemType Junction -Path $f15Link -Target $f15Outside | Out-Null
Assert-PrivateRefused 'a junction below System: refused' 'is a link'
[IO.Directory]::Delete($f15Link)
Assert-True (Test-Path -LiteralPath $f15Outside) 'F15: removing the test link left its target in place'
# Rights that cannot be read (here a folder that the own account may not list): nothing starts.
& icacls.exe (Join-Path $f15App 'Scripts_to_run') /deny "*$($currentSid):(RD)" | Out-Null
Assert-PrivateRefused 'a folder of the private copy that cannot be listed: refused (fail closed)' 'could not be read'
& icacls.exe (Join-Path $f15App 'Scripts_to_run') /remove:d "*$currentSid" | Out-Null
# The folders of the users next to System are checked only for change rights (they are never listed or read by the check).
& icacls.exe $s1Config /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
Assert-PrivateRefused 'Users can modify the folder Config of the users: refused' 'S-1-5-32-545'
& icacls.exe $s1Config /remove:g '*S-1-5-32-545' | Out-Null
# Missing folders (an update exchanges System, App and Config by renames): refused as missing.
foreach ($folder in @($f15System, $s1App)) {
	[IO.Directory]::Move($folder, $folder + '.Away')
	$r = Test-PrivateCopy
	Assert-True ((-not $r.Ok) -and $r.Missing) "F15: $(Split-Path -Leaf $folder) missing: refused as missing (got Ok=$($r.Ok) Missing=$($r.Missing) '$($r.Reason)')"
	[IO.Directory]::Move($folder + '.Away', $folder)
}
$r = Test-PrivateCopy
Assert-True ($r.Ok) "F15: the folders back: accepted (got '$($r.Reason)')"

# The check of an instance that reads the private copy: event 4005 (Error, fixed text) when the copy can be opened by users.
$f15Service = New-Object SelfX.SelfXService(('SelfX.F15Test.' + [guid]::NewGuid().ToString('N')), $logDirectory)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($f15Service, [string]$f15App)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($f15Service, [string]$f15Config)
[SelfX.SelfXService].GetField('systemCopy', $instanceFlags).SetValue($f15Service, $true)
[SelfX.SelfXService].GetField('installationStopForTest', $instanceFlags).SetValue($f15Service, [string]$s1Base)
[SelfX.SelfXService].GetField('installationTrustedForTest', $instanceFlags).SetValue($f15Service, $testTrusted)
$f15Events = [System.Collections.Generic.List[object[]]]::new()
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($f15Service, $f15Events)
[SelfX.SelfXService].GetField('eventClockForTest', $instanceFlags).SetValue($f15Service, [Nullable[datetime]]$evNow)
$ok = [bool]$checkRights.Invoke($f15Service, [object[]]@('SelfX_Test.ps1'))
Assert-True ($ok -and $f15Events.Count -eq 0) 'F15: protected installation with a private copy: the start goes on, no event'
& icacls.exe (Join-Path $f15Config 'Issues_List.xml') /grant '*S-1-5-32-545:(R)' | Out-Null
$logStart = Get-S1LogLength
$ok = [bool]$checkRights.Invoke($f15Service, [object[]]@('SelfX_Test.ps1'))
$f15Entry = @($f15Events | Where-Object { [int]$_[0] -eq 4005 })
Assert-True ((-not $ok) -and $f15Entry.Count -eq 1 -and [string]$f15Entry[0][1] -ceq 'Error') 'F15: a private copy that Users can read: nothing starts, one event 4005 of type Error (also with Service_FileCheck=Audit)'
Assert-True ($f15Entry.Count -eq 1 -and ([string]$f15Entry[0][2][0]).Contains('private copy for SYSTEM can be opened by them') -and -not ([string]$f15Entry[0][2][0]).Contains('S-1-5-32-545')) 'F15: the event has the fixed text, without SID and path'
Assert-True ((Get-S1LogSince $logStart).Contains('of the private copy can be opened by normal users (S-1-5-32-545)')) 'F15: the SelfX log names the reason'
& icacls.exe (Join-Path $f15Config 'Issues_List.xml') /remove:g '*S-1-5-32-545' | Out-Null
[IO.Directory]::Move($f15System, $f15System + '.Away')
$f15Events.Clear()
$logStart = Get-S1LogLength
$ok = [bool]$checkRights.Invoke($f15Service, [object[]]@('SelfX_Test.ps1'))
Assert-True ((-not $ok) -and $f15Events.Count -eq 0 -and (Get-S1LogSince $logStart).Contains('The installation is incomplete')) 'F15: System missing (update): nothing starts, no security event, the log says incomplete'
[IO.Directory]::Move($f15System + '.Away', $f15System)
$ok = [bool]$checkRights.Invoke($f15Service, [object[]]@('SelfX_Test.ps1'))
Assert-True ($ok -and $f15Events.Count -eq 0) 'F15: System back: the start goes on, no event'

# The finding itself: a user holds the files of the users' copy open with share mode 0 (Issues_List.xml, the list of Config) and
# locks a byte range of a script and of the code list. The same reads on the users' copy fail (the locks are real); on the private copy
# the rights check, the layout and file check, the path of the script and the read of the catalog all go on.
$f15Locks = @()
try {
	$f15Locks += [IO.File]::Open((Join-Path $s1Config 'Issues_List.xml'), 'Open', 'Read', 'None')
	$f15Locks += [IO.File]::Open((Join-Path $s1Config 'SelfX.Config.json'), 'Open', 'Read', 'None')
	foreach ($name in 'App\Scripts_to_run\SelfX_Test.ps1', 'App\SelfX.Code.json') {
		$stream = [IO.File]::Open((Join-Path $s1Install $name), 'Open', 'Read', 'ReadWrite')
		$stream.Lock(0, $stream.Length)
		$f15Locks += $stream
	}
	$readBlocked = $false
	try { [void][IO.File]::ReadAllBytes((Join-Path $s1Config 'Issues_List.xml')) } catch [IO.IOException] { $readBlocked = $true }
	Assert-True $readBlocked 'F15: (control) the share mode 0 handle blocks a read of Config\Issues_List.xml'
	$catalogBlocked = $false
	try { [void]$f15Load.Invoke($f15Service, [object[]]@([string](Join-Path $s1Config 'Issues_List.xml'), $false)) } catch { $catalogBlocked = $true }
	Assert-True $catalogBlocked "F15: (control) the service cannot read the catalog of the users' copy under the lock"
	$ok = [bool]$checkRights.Invoke($f15Service, [object[]]@('SelfX_Test.ps1'))
	Assert-True ($ok -and $f15Events.Count -eq 0) 'F15: under the locks of a user the rights check of the installation and of the private copy goes on'
	$privateLayout = Test-Layout $f15System
	Assert-True $privateLayout.Ok "F15: under the locks of a user the layout and file check of the private copy passes ($($privateLayout.Problems))"
	$resolved = $resolveMethod.Invoke($null, [object[]]@([string]$f15App, [string]$f15Config, 'Scripts_to_run', 'SelfX_Test.ps1'))
	Assert-True ($resolved -eq (Join-Path $f15App 'Scripts_to_run\SelfX_Test.ps1')) "F15: under the locks of a user the script resolves to the private copy ($resolved)"
	$document = $f15Load.Invoke($f15Service, [object[]]@([string](Join-Path $f15Config 'Issues_List.xml'), $false))
	Assert-True ($null -ne $document -and $document.SelectNodes('//Action').Count -eq 1) 'F15: under the locks of a user the service reads the catalog of the private copy'
}
finally { foreach ($handle in $f15Locks) { $handle.Dispose() } }

# Install.ps1 repairs such a device: Set-SelfXInstallFolderRights (taken out of Install.ps1) on a layout with a rule of Authenticated
# Users on the install folder and a rule of Users on App; afterwards the check passes with only the identities of a device (SYSTEM,
# Administrators, TrustedInstaller; the test account is not trusted any more and has no rule left).
$installAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$null, [ref]$null)
$rightsDefinition = $installAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Set-SelfXInstallFolderRights' }, $true)
Assert-True ($null -ne $rightsDefinition) 'S1: Install.ps1 defines Set-SelfXInstallFolderRights'
if ($rightsDefinition) {
	. ([scriptblock]::Create($rightsDefinition.Extent.Text))
	$s2Base = Join-Path $dataRoot 'S1Install'
	$s2Install = Join-Path $s2Base 'SelfX'
	New-Item -ItemType Directory -Path (Join-Path $s2Install 'App\Scripts_to_run'), (Join-Path $s2Install 'Config') -Force | Out-Null
	Set-Content -LiteralPath (Join-Path $s2Install 'App\Scripts_to_run\SelfX_Test.ps1') -Value 'exit 0'
	Set-Content -LiteralPath (Join-Path $s2Install 'Config\Tool_Config.xml') -Value '<GUI_Config />'
	& icacls.exe $s2Install /grant '*S-1-5-11:(OI)(CI)M' | Out-Null
	& icacls.exe (Join-Path $s2Install 'App') /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
	$arguments = [object[]]@([string](Join-Path $s2Install 'App'), [string](Join-Path $s2Install 'Config'), [string]$s2Base, $defaultTrusted, $false, $null)
	Assert-True (-not [bool]$installMethod.Invoke($null, $arguments)) 'S1: before the installation the weakened layout is refused'
	try {
		Set-SelfXInstallFolderRights -InstallFolder $s2Install
		$arguments = [object[]]@([string](Join-Path $s2Install 'App'), [string](Join-Path $s2Install 'Config'), [string]$s2Base, $defaultTrusted, $false, $null)
		Assert-True ([bool]$installMethod.Invoke($null, $arguments)) "S1: after Set-SelfXInstallFolderRights of Install.ps1 the installation passes the check of the service (got '$($arguments[5])')"
	}
	finally {
		# The test account gets full control back (owner), so the data folder can be removed; there is no link below it.
		& icacls.exe $s2Base /grant "*$($currentSid):(OI)(CI)F" /T /C /Q | Out-Null
	}
}

# --- APPRETRY: retry of one Intune app; the ID must be listed as not installed in the own reading of the IME cache -----------------
# The IME cache of a test instance is a key of the current user (field win32AppsKeyForTest); nothing below HKLM is read or changed.
# Every refusal ends before a script could start; a request that passes all checks ends at the file check of the test folder
# ("Installed files are not intact" or a PowerShell 7 check), so no script runs.
Assert-True ($sourceText -match 'AppRetryRequestPattern = new Regex\(\s*@"\^APPRETRY \(\[0-9A-Fa-f\]\{8\}-') 'APPRETRY: the request carries only a GUID'
Assert-True ($sourceText.Contains('const string AppRetryScript = "SelfX_Apps_RetryInstall.ps1";')) 'APPRETRY: the script is a fixed name of the service, not from the request'
$retryStart = $sourceText.IndexOf('string ProcessAppRetry(')
$retryBody = $sourceText.Substring($retryStart, $sourceText.IndexOf('static bool IsRetryableAppState(') - $retryStart)
Assert-True ($retryBody.IndexOf('return "ERROR TerminalServer"') -lt $retryBody.IndexOf('ResolveScriptPath(') -and $retryBody.IndexOf('ResolveScriptPath(') -lt $retryBody.IndexOf('FindRetryableApp(requestedId)')) 'APPRETRY: TerminalServer is checked first, the IME cache last, right before the start'
Assert-True ($retryBody.Contains('RunScript(scriptPath, AppRetryScript, timeoutSeconds, user, false, "", callerSid, false, callerIsAdmin, appId)') -and $retryBody -notmatch 'RunScript\([^;]*requestedId') 'APPRETRY: the script gets the ID of the own reading, never the text of the request'
Assert-True ($sourceText.Contains('RemoveServiceVariables(startInfo.EnvironmentVariables);') -and $sourceText.IndexOf('RemoveServiceVariables(startInfo.EnvironmentVariables);') -lt $sourceText.IndexOf('startInfo.EnvironmentVariables[AppIdVariable] = appId;')) 'APPRETRY: an inherited SELFX_APP_ID is removed (with every SELFX_* variable, B48) before the own value is set'
Assert-True ($sourceText -match 'RegistryKey\.OpenBaseKey\(RegistryHive\.LocalMachine, RegistryView\.Registry64\)' -and $sourceText -match 'OpenSubKey\(Win32AppsKeyPath, false\)' -and $sourceText -notmatch 'OpenSubKey\([^)]*, true\)') 'APPRETRY: the IME cache is opened only for reading (64-bit view)'

$appRoot = Join-Path $dataRoot 'AppRetry'
$appApp = Join-Path $appRoot 'App'
$appConfig = Join-Path $appRoot 'Config'
New-Item -ItemType Directory -Path (Join-Path $appApp 'Scripts_to_run'), $appConfig -Force | Out-Null
Set-Content -LiteralPath (Join-Path $appApp 'Scripts_to_run\SelfX_Apps_RetryInstall.ps1') -Value 'exit 0'
Set-Content -LiteralPath (Join-Path $appConfig 'Issues_List.xml') -Value '<Actions><Quick_Solution/></Actions>'
$appHealth = Join-Path $appConfig 'Health_Config.xml'
$appHealthText = '<HealthConfig><Remediations><Remediation Id="Applications" Script="SelfX_Apps_RetryInstall.ps1" When="NotOK" TimeoutSeconds="300" OtherSessions="Block" TerminalServer="Hide" /></Remediations></HealthConfig>'
Set-Content -LiteralPath $appHealth -Value $appHealthText
$appKeyName = 'Software\SelfXTest_' + [guid]::NewGuid().ToString('N') + '\Win32Apps'
$userId = '57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd'
$failedId = '046f98d8-667e-4463-b776-d69d48a632d3'
$progressId = '0675cabb-3d3d-4c3f-abfd-349fb022d5cc'
$installedId = '11111111-2222-4333-8444-555555555555'
$naId = '22222222-3333-4444-8555-666666666666'
$brokenId = '33333333-4444-4555-8666-777777777777'
$goneId = '44444444-5555-4666-8777-888888888888'
function Set-TestApp([string]$User, [string]$Key, [string]$Message) {
	$path = "HKCU:\$appKeyName\$User\$Key"
	New-Item -Path $path -Force | Out-Null
	if ($Message) { New-ItemProperty -LiteralPath $path -Name 'EnforcementStateMessage' -Value $Message -PropertyType String -Force | Out-Null }
}
try {
	Set-TestApp $userId "$($failedId)_7" '{"EnforcementState":5000,"ErrorCode":-2016345060}'
	Set-TestApp $userId "$($progressId)_2" '{"EnforcementState":2000,"ErrorCode":0}'
	Set-TestApp $userId "$($installedId)_1" '{"EnforcementState":1000,"ErrorCode":0}'
	Set-TestApp $userId "$($naId)_1" '{"EnforcementState":3000,"ErrorCode":0}'
	Set-TestApp $userId "$($brokenId)_1" 'not json'
	Set-TestApp $userId "$($goneId)_1" '{"EnforcementState":5000,"ErrorCode":-2147023293}'
	Set-TestApp $userId 'GRS\a1b2c3' ''
	# The user key itself carries a message: it must never count as an app.
	New-ItemProperty -LiteralPath "HKCU:\$appKeyName\$userId" -Name 'EnforcementStateMessage' -Value '{"EnforcementState":5000,"ErrorCode":1}' -PropertyType String -Force | Out-Null

	$appService = New-Object SelfX.SelfXService(('SelfX.AppTest.' + [guid]::NewGuid().ToString('N')), $logDirectory)
	[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($appService, $appApp)
	[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($appService, $appConfig)
	[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($appService, (Join-Path $appConfig 'Issues_List.xml'))
	$appKeyField = [SelfX.SelfXService].GetField('win32AppsKeyForTest', $instanceFlags)
	Assert-True ($null -ne $appKeyField -and $null -eq $appKeyField.GetValue($appService)) 'APPRETRY: a new service instance reads the real IME cache (no test key)'
	$appKeyField.SetValue($appService, $appKeyName)
	$terminalField.SetValue($appService, [Nullable[bool]]$false)
	function Invoke-AppRequest([string]$Request, [bool]$Admin = $true, [string]$User = 'TEST\user', [string]$Sid = 'S-1-5-21-1-2-3-1001') {
		return [string]$processMethod.Invoke($appService, [object[]]@($Request, $User, $Sid, $Admin, [long]-1))
	}
	$notStarted = @('ERROR Unknown app', 'ERROR Invalid app', 'ERROR TerminalServer', 'ERROR Action is not allowed', 'ERROR OtherSessions', 'ERROR Unknown command', 'ERROR Script not found', 'BUSY')

	# Invalid forms: only "APPRETRY <GUID>" is accepted; nothing of the text is used as a path.
	foreach ($bad in @('APPRETRY', 'APPRETRY ', 'APPRETRY not-a-guid', "APPRETRY {$failedId}", "APPRETRY $failedId extra", "APPRETRY $($failedId);RUN x.ps1",
		"APPRETRY ..\..\$failedId", "APPRETRY C:\Windows\$failedId", "APPRETRY $($failedId)_7", "APPRETRY $($failedId.Substring(0, 35))", "APPRETRY  $failedId",
		"APPRETRY $($failedId.Replace('a', 'g'))", "APPRETRY $($failedId)%00", "APPRETRY $($failedId)$([char]0)")) {
		$answer = Invoke-AppRequest $bad
		Assert-True ($answer -ceq 'ERROR Invalid app') "APPRETRY: '$($bad -replace '[\x00-\x1F]', '?')' is refused as invalid (got '$answer')"
	}
	Assert-True ((Invoke-AppRequest "appretry $failedId") -ceq 'ERROR Unknown command') 'APPRETRY: the command word is case-sensitive like the other requests'
	Assert-True ((Invoke-AppRequest "RUN SelfX_Apps_RetryInstall.ps1 $failedId") -ceq 'ERROR Invalid action') 'APPRETRY: RUN still accepts no argument'
	# IDs that the own reading does not list as not installed.
	foreach ($case in @(
		@('ffffffff-0000-4000-8000-000000000000', 'a foreign ID'), @($installedId, 'an installed app'), @($naId, 'a not applicable app'),
		@($userId, 'the user key (never an app)'), @($brokenId, 'an entry with broken JSON'), @('00000000-0000-0000-0000-000000000000', 'the empty GUID'))) {
		$answer = Invoke-AppRequest "APPRETRY $($case[0])"
		Assert-True ($answer -ceq 'ERROR Unknown app') "APPRETRY: $($case[1]) is refused (got '$answer')"
	}
	# The app disappears between the display in the window and the request.
	Remove-Item -LiteralPath "HKCU:\$appKeyName\$userId\$($goneId)_1" -Recurse -Force
	Assert-True ((Invoke-AppRequest "APPRETRY $goneId") -ceq 'ERROR Unknown app') 'APPRETRY: an app that was removed from the cache after the display is refused'
	# Mode TerminalServer: refused before anything else, also for an elevated administrator and a failed app.
	$terminalField.SetValue($appService, [Nullable[bool]]$true)
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId" $true) -ceq 'ERROR TerminalServer') 'APPRETRY: mode TerminalServer refuses, also for an administrator'
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId" $false) -ceq 'ERROR TerminalServer') 'APPRETRY: mode TerminalServer refuses a normal user'
	$terminalField.SetValue($appService, [Nullable[bool]]$false)
	# The repair must be listed; OtherSessions = Block applies to a normal user (unknown session = fail closed).
	Set-Content -LiteralPath $appHealth -Value '<HealthConfig><Remediations /></HealthConfig>'
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId") -ceq 'ERROR Action is not allowed') 'APPRETRY: without the remediation in Health_Config.xml nothing is allowed'
	Set-Content -LiteralPath $appHealth -Value $appHealthText
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId" $false) -ceq 'ERROR OtherSessions') 'APPRETRY: a normal user is blocked when the other sessions cannot be checked'
	# Without the IME cache nothing is accepted.
	$appKeyField.SetValue($appService, ($appKeyName + '_missing'))
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId") -ceq 'ERROR Unknown app') 'APPRETRY: without an IME cache every ID is refused'
	$appKeyField.SetValue($appService, $appKeyName)
	# A failed app (upper case in the request) and an app in progress pass the checks; the file check of the test folder ends them.
	$answer = Invoke-AppRequest "APPRETRY $($failedId.ToUpperInvariant())"
	Assert-True ($answer -cnotin $notStarted -and $answer -notlike 'DONE*') "APPRETRY: a failed app passes the checks and ends at the file check (got '$answer')"
	$answer = Invoke-AppRequest "APPRETRY $progressId" $true 'TEST\other' 'S-1-5-21-1-2-3-1002'
	Assert-True ($answer -cnotin $notStarted -and $answer -notlike 'DONE*') "APPRETRY: an app that is not installed yet passes the checks (got '$answer')"
	# The pause per user is shared with RUN of the same script.
	Assert-True ((Invoke-AppRequest "APPRETRY $failedId") -ceq 'BUSY') 'APPRETRY: the same user must wait before the next retry'
	Assert-True ((Invoke-AppRequest 'RUN SelfX_Apps_RetryInstall.ps1') -ceq 'BUSY') 'APPRETRY: the pause also applies to RUN of the script'
	# F10: the app retry has the same gate and queue as RUN. B is refused (R19) while A holds the slot; after A's action the freed slot is
	# kept for B: the app retry of C is BUSY with R37, the one of B passes the checks.
	[SelfX.SelfXService].GetField('rejectedWindowStart', $instanceFlags).SetValue($appService, [datetime]::UtcNow)
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($appService, 0)
	$appLogFile = Join-Path $logDirectory 'SelfXService.Requests.log'
	$appLogFrom = [IO.File]::ReadAllText($appLogFile).Length
	$appHeld = [string]$tryEnterSlot.Invoke($appService, [object[]]@('S-1-5-21-1-2-3-1005', [Enum]::Parse($slotKindType, 'Action'), $false))
	$appB = Invoke-AppRequest "APPRETRY $failedId" $true 'TEST\appB' 'S-1-5-21-1-2-3-1006'
	[void]$leaveSlot.Invoke($appService, [object[]]@('S-1-5-21-1-2-3-1005', [Enum]::Parse($slotKindType, 'Action')))
	$appC = Invoke-AppRequest "APPRETRY $failedId" $true 'TEST\appC' 'S-1-5-21-1-2-3-1007'
	$appBTurn = Invoke-AppRequest "APPRETRY $failedId" $true 'TEST\appB' 'S-1-5-21-1-2-3-1006'
	$appAdded = [IO.File]::ReadAllText($appLogFile).Substring($appLogFrom)
	Assert-True ($appHeld -ceq 'Taken' -and $appB -ceq 'BUSY' -and $appAdded -match '\[R19\] Busy: app retry from TEST\\appB refused\.') "F10: an app retry while the slot is taken is BUSY with R19 ('$appB')"
	Assert-True ($appC -ceq 'BUSY' -and $appAdded -match '\[R37\] Busy: app retry from TEST\\appC refused \(the free slot is kept for another caller') "F10: while the slot is kept for B, the app retry of C is BUSY with R37 ('$appC')"
	Assert-True ($appBTurn -cnotin $notStarted -and $appBTurn -notlike 'DONE*') "F10: B's app retry takes its turn and ends at the file check (got '$appBTurn')"
	# C waits in the queue and does not ask again here.
	Clear-TurnState $appService

	# SELFX_APP_ID reaches the script only from the service, and only for an action with a valid ID; an inherited value is removed.
	$appScript = 'if ("$env:SELFX_APP_ID" -ceq ''' + $failedId + ''') { exit 7 } elseif ("$env:SELFX_APP_ID") { exit 8 } else { exit 0 }'
	Set-Content -LiteralPath (Join-Path $evScripts 'Ev_App.ps1') -Value $appScript
	function Invoke-AppScript($AppId) {
		return [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'Ev_App.ps1'), 'Ev_App.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $AppId, $null))
	}
	$env:SELFX_APP_ID = 'inherited-value'
	try {
		$withId = Invoke-AppScript $failedId
		$without = Invoke-AppScript $null
		$invalid = Invoke-AppScript "..\$failedId"
	}
	finally { Remove-Item Env:\SELFX_APP_ID -ErrorAction SilentlyContinue }
	Assert-True (Test-Done $withId '7') "APPRETRY: the script gets the app ID of the service in SELFX_APP_ID (got '$withId')"
	Assert-True (Test-Done $without '0') "APPRETRY: without an app the variable is removed, also an inherited value (got '$without')"
	Assert-True (Test-Done $invalid '0') "APPRETRY: a value that is not a GUID is never passed (got '$invalid')"

	# --- Event 4014: an app that changed to failed, from the own reading of the IME cache ---
	$reportApps = [SelfX.SelfXService].GetMethod('ReportAppFailures', $instanceFlags)
	Assert-True ($null -ne $reportApps -and $sourceText -match 'ReportHealthChanges\(text\);\s*// Event 4014[^\n]*\n\s*ReportAppFailures\(\);') 'Event 4014: written after a successful health run'
	$appKeyField.SetValue($evService, $appKeyName)
	$evNow = $evNow.AddHours(2)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	Clear-TestEvents
	[void]$reportApps.Invoke($evService, @())
	$failedEvents = @(Get-TestEvents 4014)
	Assert-True ($failedEvents.Count -eq 1 -and @($failedEvents[0][2]).Count -eq 4 -and "$($failedEvents[0][1])" -eq 'Warning') "Event 4014: one entry with 4 fields for the failed app (got $($failedEvents.Count))"
	Assert-True ($failedEvents.Count -eq 1 -and [string]$failedEvents[0][2][1] -ceq $failedId -and [string]$failedEvents[0][2][2] -ceq '0x87D1041C' -and [string]$failedEvents[0][2][3] -ceq '-') 'Event 4014: app ID, error code as 0x and 8 hex digits, previous state - (first reading)'
	Assert-True (-not ((@($failedEvents | ForEach-Object { @($_[2]) }) -join '|') -match [regex]::Escape($userId))) 'Event 4014: the user key is not written and not taken as an app'
	Clear-TestEvents
	[void]$reportApps.Invoke($evService, @())
	Assert-True ((Get-TestEvents 4014).Count -eq 0) 'Event 4014: the same failed app is not written again'
	# The app in progress fails now: written with the previous state; a failed app without an error code is not written.
	Set-TestApp $userId "$($progressId)_2" '{"EnforcementState":5003,"ErrorCode":1603}'
	Set-TestApp $userId "$($installedId)_1" '{"EnforcementState":5000,"ErrorCode":0}'
	Clear-TestEvents
	[void]$reportApps.Invoke($evService, @())
	$failedEvents = @(Get-TestEvents 4014)
	Assert-True ($failedEvents.Count -eq 1 -and [string]$failedEvents[0][2][1] -ceq $progressId -and [string]$failedEvents[0][2][2] -ceq '0x00000643' -and [string]$failedEvents[0][2][3] -ceq '2000') "Event 4014: a change 2000 -> 5003 is written with the previous state; no entry without an error code (got $($failedEvents.Count))"
	# Error codes: 0 and values outside the 32-bit range are never written.
	$formatCode = [SelfX.SelfXService].GetMethod('FormatAppErrorCode', $staticFlags)
	foreach ($case in @(@([long]0, $null), @([long]-2016345060, '0x87D1041C'), @([long]1603, '0x00000643'), @([long]4294967295, '0xFFFFFFFF'), @([long]4294967296, $null), @([long]-2147483649, $null))) {
		$result = $formatCode.Invoke($null, [object[]]@($case[0]))
		Assert-True ($result -ceq $case[1]) "Event 4014: error code $($case[0]) = '$($case[1])' (got '$result')"
	}
	# Rate limit: at most 20 entries of 4014 per minute, the rest in 4099 (in a new window, the two entries above are in the last one).
	$evNow = $evNow.AddMinutes(5)
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow)
	1..25 | ForEach-Object { Set-TestApp $userId (('{0:x8}-aaaa-4aaa-8aaa-aaaaaaaaaaaa' -f $_) + '_1') '{"EnforcementState":5000,"ErrorCode":-2147023293}' }
	Clear-TestEvents
	[void]$reportApps.Invoke($evService, @())
	Assert-True ((Get-TestEvents 4014).Count -eq 20) "Event 4014: 20 of 25 new failed apps in one minute are written (got $((Get-TestEvents 4014).Count))"
	$evClock.SetValue($evService, [Nullable[datetime]]$evNow.AddSeconds(61))
	Set-TestApp $userId "$($naId)_1" '{"EnforcementState":5000,"ErrorCode":-2147023293}'
	[void]$reportApps.Invoke($evService, @())
	$suppressed = @(Get-TestEvents 4099 | Where-Object { [string]$_[2][1] -ceq '4014' })
	Assert-True ($suppressed.Count -eq 1 -and [string]$suppressed[0][2][2] -ceq '5') 'Event 4014: 4099 reports the 5 left-out entries of the minute before'

	# --- Event 4014 after a restart: the service records the last state per app in Cache\Apps.reported.json (Id, State) and takes it
	# over at the start (the same rules as Health.reported.json), so an app that is still failed is not reported again. ---
	$appsField = [SelfX.SelfXService].GetField('appsReportedFile', $instanceFlags)
	$appsSeed = [SelfX.SelfXService].GetMethod('SeedReportedAppStates', $instanceFlags)
	$appStatesTable = [SelfX.SelfXService].GetField('appStates', $instanceFlags).GetValue($evService)
	$appsSafe = [SelfX.SelfXService].GetField('dataFolderSafe', $instanceFlags)
	$appsCache = [string][SelfX.SelfXService].GetField('cacheFile', $instanceFlags).GetValue($evService)
	$appsReported = if ($null -ne $appsField) { [string]$appsField.GetValue($evService) } else { Join-Path (Split-Path -Parent $appsCache) 'Apps.reported.json' }
	# A restart of the service: the table of the apps is empty, then the service seeds it as at its start.
	function Invoke-AppRestart { $appStatesTable.Clear(); if ($null -eq $appsSeed) { return 0 }; return [int]$appsSeed.Invoke($evService, @()) }
	# One health run in its own window of the event limit; returns the 4014 entries of the run.
	function Invoke-AppReport { $script:evNow = $script:evNow.AddHours(1); $evClock.SetValue($evService, [Nullable[datetime]]$script:evNow); Clear-TestEvents; [void]$reportApps.Invoke($evService, @()); return ,@(Get-TestEvents 4014) }
	function Get-AppIds($Events) { return @($Events | ForEach-Object { [string]$_[2][1] }) }
	$appsWasSafe = $appsSafe.GetValue($evService)
	$appsSafe.SetValue($evService, $true)
	New-Item -ItemType Directory -Path (Split-Path -Parent $appsCache) -Force | Out-Null
	$appsUtf8 = New-Object Text.UTF8Encoding($false)
	try {
		Assert-True ($null -ne $appsSeed) '4014 restart: the service has SeedReportedAppStates'
		Assert-True ($appsReported -like '*\Cache\Apps.reported.json') "4014 restart: the file is Cache\Apps.reported.json next to the status cache ($appsReported)"
		# 1. Rate limit: of the 28 failed apps 20 are written; the other 8 do not count as reported and come with the next run.
		if (Test-Path -LiteralPath $appsReported) { Remove-Item -LiteralPath $appsReported -Force }
		$null = Invoke-AppRestart
		$firstRun = Invoke-AppReport
		$secondRun = Invoke-AppReport
		$overlap = @(Get-AppIds $secondRun | Where-Object { (Get-AppIds $firstRun) -contains $_ })
		Assert-True ($firstRun.Count -eq 20 -and $secondRun.Count -eq 8 -and $overlap.Count -eq 0) "4014 restart: an app left out by the rate limit is reported by the next run, no app twice ($($firstRun.Count) + $($secondRun.Count), $($overlap.Count) twice)"
		# 2. The file holds Id and State of every app, nothing else (no user key, no error code).
		$appsText = if (Test-Path -LiteralPath $appsReported -PathType Leaf) { [IO.File]::ReadAllText($appsReported) } else { '' }
		$appRows = @(if ($appsText) { $appsText | ConvertFrom-Json })
		Assert-True ($appRows.Count -eq 29 -and (@($appRows | ForEach-Object { @($_.PSObject.Properties.Name) -join ',' } | Sort-Object -Unique) -join ';') -ceq 'Id,State') "4014 restart: a run writes Apps.reported.json with Id and State of every app ($($appRows.Count) apps)"
		Assert-True (@($appRows | Where-Object { $_.Id -ceq $failedId -and $_.State -eq 5000 }).Count -eq 1 -and $appsText -notmatch [regex]::Escape($userId) -and $appsText -notmatch 'ErrorCode') "4014 restart: the failed app is recorded with its state; no user key, no error code ($appsText)"
		Assert-True (-not (Test-Path -LiteralPath ($appsReported + '.tmp'))) '4014 restart: no temporary file is left'
		# 3. Restart: an app that is still failed is not reported again; an app that fails after the restart is reported with its state before.
		Assert-True ((Invoke-AppRestart) -eq 29) '4014 restart: the states of all apps are taken over at the start'
		$afterRestart = Invoke-AppReport
		Assert-True ($afterRestart.Count -eq 0) "4014 restart: after a restart an app that is still failed is not reported again (got $($afterRestart.Count))"
		Assert-True (($null -eq $appsSeed) -or [int]$appsSeed.Invoke($evService, @()) -eq 0) '4014 restart: apps that are known are not seeded a second time'
		$lateId = '55555555-6666-4777-8888-999999999999'
		Set-TestApp $userId "$($lateId)_1" '{"EnforcementState":2000,"ErrorCode":0}'
		$null = Invoke-AppReport
		$null = Invoke-AppRestart
		Set-TestApp $userId "$($lateId)_1" '{"EnforcementState":5000,"ErrorCode":1603}'
		$late = Invoke-AppReport
		Assert-True ($late.Count -eq 1 -and [string]$late[0][2][1] -ceq $lateId -and [string]$late[0][2][3] -ceq '2000') "4014 restart: an app that fails after the restart is reported once with its state before the restart ($($late.Count))"
		# Apps that the IME cache no longer lists are forgotten: a file at the limit of 200 apps (the apps of the cache and apps of earlier
		# days) does not keep a new app from being reported, and the next file holds only the apps of the cache.
		$cacheEntries = @([IO.File]::ReadAllText($appsReported) | ConvertFrom-Json | ForEach-Object { '{"Id":"' + $_.Id + '","State":' + $_.State + '}' })
		$staleIds = @(1..(200 - $cacheEntries.Count) | ForEach-Object { '{0:x8}-cccc-4ccc-8ccc-cccccccccccc' -f $_ })
		[IO.File]::WriteAllText($appsReported, ('[' + ((@($cacheEntries) + @($staleIds | ForEach-Object { '{"Id":"' + $_ + '","State":5000}' })) -join ',') + ']'), $appsUtf8)
		Assert-True ((Invoke-AppRestart) -eq 200) "4014 restart: a file with the apps of the cache and $($staleIds.Count) apps of earlier days (200, the limit) is taken over"
		$newId = '66666666-7777-4888-8999-aaaaaaaaaaaa'
		Set-TestApp $userId "$($newId)_1" '{"EnforcementState":5000,"ErrorCode":1603}'
		$afterStale = Invoke-AppReport
		Assert-True ($afterStale.Count -eq 1 -and @(Get-AppIds $afterStale) -contains $newId) "4014 restart: a new failed app is reported although the file was at the limit with apps that the cache no longer lists ($($afterStale.Count) entries)"
		$prunedText = if (Test-Path -LiteralPath $appsReported -PathType Leaf) { [IO.File]::ReadAllText($appsReported) } else { '' }
		Assert-True ($prunedText -notmatch 'cccc-4ccc' -and $prunedText.Contains($newId)) '4014 restart: apps that the cache no longer lists are not written again'
		Remove-Item -LiteralPath "HKCU:\$appKeyName\$userId\$($newId)_1" -Recurse -Force
		# 4. Negative: missing, old, future, corrupt, empty or oversized file, an entry that is not as the service writes it, an unsafe data
		# folder and a link in place of the file seed nothing; the first run then reports the failed apps again.
		$goodText = if (Test-Path -LiteralPath $appsReported -PathType Leaf) { [IO.File]::ReadAllText($appsReported) } else { '[]' }
		$maxAppsCache = [int]([SelfX.SelfXService].GetField('MaxCacheLength', $staticFlags).GetValue($null))
		$appsBad = @(
			@('{not json', 'corrupt'), @('', 'empty'), (@(('[' + (' ' * $maxAppsCache) + ']'), 'oversized')), @('{"Id":"x"}', 'not an array'),
			@('[{"Id":"..\\x","State":5000}]', 'not an app ID'), @('[{"Id":"' + $failedId + '","State":"5000"}]', 'state as text'),
			@('[{"Id":"' + $failedId + '","State":5000},{"Id":"' + $failedId + '","State":1000}]', 'one ID twice'),
			@('[{"Id":"' + $failedId + '","State":5000.5}]', 'state not whole'))
		foreach ($bad in $appsBad) {
			[IO.File]::WriteAllText($appsReported, $bad[0], $appsUtf8)
			Assert-True ((Invoke-AppRestart) -eq 0) "4014 restart: a file that is $($bad[1]) seeds nothing"
		}
		$tooMany = '[' + ((1..201 | ForEach-Object { '{"Id":"' + ('{0:x8}-bbbb-4bbb-8bbb-bbbbbbbbbbbb' -f $_) + '","State":1000}' }) -join ',') + ']'
		[IO.File]::WriteAllText($appsReported, $tooMany, $appsUtf8)
		Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: a file with more than 200 apps seeds nothing'
		Remove-Item -LiteralPath $appsReported -Force
		Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: without the file nothing is seeded'
		Assert-True ((Invoke-AppReport).Count -gt 0) '4014 restart: without the file the first run reports the failed apps again'
		[IO.File]::WriteAllText($appsReported, $goodText, $appsUtf8)
		[IO.File]::SetLastWriteTimeUtc($appsReported, [datetime]::UtcNow.AddHours(-25))
		Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: a file of 25 hours is not taken over'
		[IO.File]::WriteAllText($appsReported, $goodText, $appsUtf8)
		[IO.File]::SetLastWriteTimeUtc($appsReported, [datetime]::UtcNow.AddHours(2))
		Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: a file with a time in the future is not taken over'
		[IO.File]::WriteAllText($appsReported, $goodText, $appsUtf8)
		$appsSafe.SetValue($evService, $false)
		try {
			Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: a data folder that failed the safety check seeds nothing'
			Remove-Item -LiteralPath $appsReported -Force
			$null = Invoke-AppReport
			Assert-True (-not (Test-Path -LiteralPath $appsReported)) '4014 restart: with an unsafe data folder no file is written'
		}
		finally { $appsSafe.SetValue($evService, $true) }
		$appsLinkTarget = Join-Path (Split-Path -Parent $appsCache) ('AppsTarget-' + [guid]::NewGuid().ToString('N'))
		New-Item -ItemType Directory -Path $appsLinkTarget -Force | Out-Null
		$null = New-Item -ItemType Junction -Path $appsReported -Target $appsLinkTarget
		try {
			Assert-True ((Invoke-AppRestart) -eq 0) '4014 restart: a link in place of the file seeds nothing'
			Assert-True ((Invoke-AppReport).Count -gt 0) '4014 restart: with a link in place of the file the first run reports the failed apps'
			Assert-True (@(Get-ChildItem -LiteralPath $appsLinkTarget -Force).Count -eq 0 -and ((Get-Item -LiteralPath $appsReported -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) '4014 restart: nothing is written through a link in place of the file'
		}
		finally { [IO.Directory]::Delete($appsReported); Remove-Item -LiteralPath $appsLinkTarget -Recurse -Force -ErrorAction SilentlyContinue }
		Assert-True ($sourceText -match 'SeedReportedHealthRows\(\);[\s\S]{0,200}SeedReportedAppStates\(\);[\s\S]{0,300}listener = new Thread\(ListenLoop\)') '4014 restart: the apps are seeded at the start, before the listener and the first run'
	}
	finally {
		$appStatesTable.Clear()
		if (Test-Path -LiteralPath $appsReported -PathType Leaf) { Remove-Item -LiteralPath $appsReported -Force }
		$appsSafe.SetValue($evService, $appsWasSafe)
		Clear-TestEvents
	}
}
finally {
	Remove-Item -LiteralPath ('HKCU:\' + ($appKeyName -replace '\\Win32Apps$', '')) -Recurse -Force -ErrorAction SilentlyContinue
}

# R6b-R3 (B-15): a single check of a row that does not exist. HEALTH Custom <base64 of an unknown name> passes the pattern and the slots,
# and HealthStatus.ps1 answers it with the row Collection/Unknown. The script runs from a copy of the sources (without SelfXLog.ps1, so no
# log is written) through the start path of the service. (The test before R6b-R3 sent "HEALTH NoSuchRow", which the pattern refuses long
# before the slots, so "not BUSY" was always true.)
$unknownName = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('No such check ' + [guid]::NewGuid().ToString('N')))
$b15Root = Join-Path $dataRoot ('B15-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $b15Root -Force | Out-Null
foreach ($name in 'HealthStatus.ps1', 'SelfXPaths.ps1', 'SelfXPolicy.ps1', 'SelfXEnvironment.ps1', 'SelfXDefender.ps1', 'SelfXSearch.ps1', 'SelfXDeviceSecurity.ps1', 'Health_Config.xml') {
	Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Sources\$name") -Destination $b15Root
}
# Background check: the time of a full check is kept by the service; a single check must not change it.
$fullTicksField = [SelfX.SelfXService].GetField('lastFullHealthTicks', $instanceFlags)
$ticksBeforeSingle = if ($null -ne $fullTicksField) { [long]$fullTicksField.GetValue($evService) } else { [long]-1 }
$b15Answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $b15Root 'HealthStatus.ps1'), 'HealthStatus.ps1', 60, 'TEST\b15', $true, (' -OnlyId Custom -OnlyName ' + $unknownName), $null, $false, $false, $null, $null))
$b15Rows = @()
if ($b15Answer -like 'HEALTH *') { try { $b15Rows = @([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b15Answer.Substring(7))) | ConvertFrom-Json) } catch { $b15Rows = @() } }
Assert-True ($b15Answer -like 'HEALTH *') "R6b-R3 (B-15): a single check of an unknown custom row is answered with HEALTH (got '$(if ($b15Answer.Length -gt 80) { $b15Answer.Substring(0, 80) } else { $b15Answer })')"
Assert-True ($b15Rows.Count -eq 1 -and "$($b15Rows[0].Id)" -ceq 'Collection' -and "$($b15Rows[0].Status)" -ceq 'Unknown') "R6b-R3 (B-15): the answer is the row Collection/Unknown ($(@($b15Rows | ForEach-Object { "$($_.Id)/$($_.Status)" }) -join ', '))"
Assert-True ($null -ne $fullTicksField -and [long]$fullTicksField.GetValue($evService) -eq $ticksBeforeSingle) 'Background check: a single check of a user does not count as a full check (it would delay the background check)'
# Through ProcessRequest: the request passes the pattern and the slots (it ends at the file check of the test installation, not with BUSY).
# The full check of the same user within the pause is BUSY with R05 (the window waits SelfX_HealthRetryDelayMs for it); after the pause it
# is not BUSY. The status cache is older than a minute, so the full check is not answered from it.
$b15User = 'S-1-5-21-1-2-3-3301'
Set-WhenCache '[{"Id":"Disk","Name":"C:","Status":"OK"}]' 5
$b15Single = [string]$processMethod.Invoke($whenService, [object[]]@(('HEALTH Custom ' + $unknownName), 'TEST\b15', $b15User, $false, [long]-1))
Assert-True ($b15Single -cne 'BUSY' -and $b15Single -cne 'ERROR Invalid health request') "R6b-R3 (B-15): HEALTH Custom with an unknown name passes the pattern and the slots (got '$b15Single')"
# The rate limit of logged refusals (20 a minute) must not hide the line that this case reads.
[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($whenService, 0)
$logFrom = Get-WhenLogLength
$b15Within = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH', 'TEST\b15', $b15User, $false, [long]-1))
$added = Get-WhenLogAdded $logFrom
Assert-True ($b15Within -ceq 'BUSY' -and $added -match '\[R05\] ') "R6b-R3 (B-15): the full check of the same user within the pause is BUSY with R05 (got '$b15Within')"
Start-Sleep -Milliseconds (($pauseSeconds + 1) * 1000)
$b15After = [string]$processMethod.Invoke($whenService, [object[]]@('HEALTH', 'TEST\b15', $b15User, $false, [long]-1))
Assert-True ($b15After -cne 'BUSY') "R6b-R3 (B-15): the full check of the same user after the pause ($pauseSeconds s + 1 s) is not BUSY (got '$b15After')"
# C17: the repair of the row Applications (When="NotOK") with the row in Error or Pending is started while a HEALTH request of another user
# waits for a health run in progress (the test holds healthLock): the repair is not BUSY. F10: a caller that waits for a check does not hold a
# repair back (R38 only while another caller waits for an action); the queue starts empty here.
Clear-TurnState $whenService
$null = $healthLockWhen.Wait(0)
$c17Wait = $null
try {
	$c17Wait = Start-AsyncWhenRequest 'HEALTH Applications' 'TEST\c17' 'S-1-5-21-1-2-3-3302'
	Start-Sleep -Milliseconds 1000
	Assert-True (-not $c17Wait.Handle.IsCompleted) 'R6b-R3 (C17): the HEALTH request of another user waits for the health run in progress'
	foreach ($c17Status in 'Error', 'Pending') {
		Set-WhenCache ('[{"Id":"Applications","Name":"","Status":"' + $c17Status + '","CheckedAt":"<checked>"}]')
		$c17Run = Invoke-WhenRequest 'RUN W_Apps.ps1'
		Assert-True (Test-WhenAllowed $c17Run) "R6b-R3 (C17): Applications $c17Status, the repair is started while a HEALTH request waits (got '$c17Run')"
	}
}
finally {
	[void]$healthLockWhen.Release()
	Stop-AsyncRequest $c17Wait
}
Remove-Item -LiteralPath $b15Root -Recurse -Force -ErrorAction SilentlyContinue

# R6b-R6: the line "Background health check not due yet" only until the first background run of this service process. Before R6b-R6 its
# text carried the time of the last result and changed after every run, so it came back after each run and the line "Background health
# checks active" came back with it. The decision "due or not" is a function of its own (IsBackgroundCheckDue).
$dueMethod = [SelfX.SelfXService].GetMethod('IsBackgroundCheckDue', $staticFlags)
$noteMethod = [SelfX.SelfXService].GetMethod('NoteBackgroundNotDue', $instanceFlags)
$runStartedField = [SelfX.SelfXService].GetField('backgroundRunStarted', $instanceFlags)
Assert-True ($null -ne $dueMethod -and $null -ne $noteMethod -and $null -ne $runStartedField) 'R6b-R6: the service has IsBackgroundCheckDue, NoteBackgroundNotDue and backgroundRunStarted'
if ($null -ne $dueMethod -and $null -ne $noteMethod -and $null -ne $runStartedField) {
	$t0 = [datetime]::new(2030, 1, 1, 12, 0, 0, [DateTimeKind]::Utc)
	foreach ($case in @(
		@($t0, $t0.AddMinutes(14).AddSeconds(59), 15, $false, 'one second before the interval'),
		@($t0, $t0.AddMinutes(15), 15, $true, 'exactly one interval after the last result'),
		@($t0, $t0.AddDays(1), 15, $true, 'a day later'),
		@([datetime]::MinValue, $t0, 15, $true, 'without any result'))) {
		Assert-True (([bool]$dueMethod.Invoke($null, [object[]]@($case[0], $case[1], [int]$case[2]))) -eq $case[3]) "R6b-R6: due = $($case[3]) $($case[4])"
	}
	function Get-NotDueLines { if (-not (Test-Path -LiteralPath $whenAuditLog)) { return @() }; return @([IO.File]::ReadAllLines($whenAuditLog) | Where-Object { $_ -match 'Background health check not due yet' }) }
	$runStartedField.SetValue($whenService, $false)
	$notDueBefore = @(Get-NotDueLines).Count
	[void]$noteMethod.Invoke($whenService, [object[]]@($t0, 15))
	$notDue = @(Get-NotDueLines)
	Assert-True ($notDue.Count -eq $notDueBefore + 1 -and $notDue[-1] -match '2030-01-01 12:00:00 UTC' -and $notDue[-1] -match '2030-01-01 12:15:00 UTC') "R6b-R6: after the start the line names the last full check and the next check ($($notDue[-1]))"
	Assert-True ($notDue[-1] -notmatch 'last result') 'R6b-R6: the line does not call the time "last result" (a check of a user also writes the status cache)'
	[void]$noteMethod.Invoke($whenService, [object[]]@($t0, 15))
	Assert-True (@(Get-NotDueLines).Count -eq $notDueBefore + 1) 'R6b-R6: the same line is not written again every minute'
	# The background loop sets backgroundRunStarted when a run begins; then a newer status cache writes no further line.
	$runStartedField.SetValue($whenService, $true)
	[void]$noteMethod.Invoke($whenService, [object[]]@($t0.AddMinutes(20), 15))
	Assert-True (@(Get-NotDueLines).Count -eq $notDueBefore + 1) 'R6b-R6: after the first background run the line is not written again'
	$runStartedField.SetValue($whenService, $false)
}
Assert-True ($sourceText -match 'lastBackgroundAttempt = DateTime\.UtcNow;\s*backgroundRunStarted = true;') 'R6b-R6: the background loop marks its first run where it starts it'
Assert-True ($sourceText -match 'if \(!IsBackgroundCheckDue\(last, DateTime\.UtcNow, settings\.IntervalMinutes\)\)\s*\{[^}]*NoteBackgroundNotDue\(last, settings\.IntervalMinutes\);') 'R6b-R6: the background loop uses IsBackgroundCheckDue and NoteBackgroundNotDue'

# Background check: the interval counts from the last full check (GetLastFullCheck: the latest of the last background start, the last full
# run of the process and the time of the status cache at the start). A single check writes the status cache too; before this change its time
# moved the background check, so users who checked single rows more often than the interval kept it from running.
$lastFullMethod = [SelfX.SelfXService].GetMethod('GetLastFullCheck', $staticFlags)
Assert-True ($null -ne $lastFullMethod) 'Background check: the service has GetLastFullCheck'
if ($null -ne $lastFullMethod) {
	$tb = [datetime]::new(2030, 6, 1, 12, 0, 0, [DateTimeKind]::Utc)
	$none = [datetime]::new(0, [DateTimeKind]::Utc)
	foreach ($case in @(
		@([datetime]::MinValue, $none, [datetime]::MinValue, $tb, [datetime]::MinValue, 'nothing known: due at once'),
		@([datetime]::MinValue, $none, $tb.AddMinutes(-5), $tb, $tb.AddMinutes(-5), 'after the start: the time of the status cache'),
		@($tb.AddMinutes(-20), $none, $tb.AddMinutes(-30), $tb, $tb.AddMinutes(-20), 'the last background start'),
		@($tb.AddMinutes(-20), $tb.AddMinutes(-3), $tb.AddMinutes(-30), $tb, $tb.AddMinutes(-3), 'a full check of a user'),
		@([datetime]::MinValue, $none, $tb.AddHours(5), $tb, $tb, 'a status cache from the future counts as now'))) {
		$got = [datetime]$lastFullMethod.Invoke($null, [object[]]@($case[0], $case[1], $case[2], $case[3]))
		Assert-True ($got -eq $case[4]) "Background check: last full check = $($case[4].ToString('u')) for $($case[5]) (got $($got.ToString('u')))"
	}
}
$loopText = [regex]::Match($sourceText, '(?s)void BackgroundLoop\(\).*?\r?\n        \}').Value
Assert-True ($loopText.Contains('DateTime last = GetLastFullCheck(lastBackgroundAttempt, new DateTime(Interlocked.Read(ref lastFullHealthTicks), DateTimeKind.Utc), cacheAtStart, DateTime.UtcNow);')) 'Background check: the loop takes the last full check, not the last write of the status cache'
Assert-True (([regex]::Matches($loopText, 'GetLastWriteTimeUtc\(cacheFile\)')).Count -eq 1 -and $loopText.IndexOf('GetLastWriteTimeUtc(cacheFile)') -lt $loopText.IndexOf('while (!stopping)')) 'Background check: the time of the status cache is read once, before the loop'
Assert-True ($sourceText -match 'if \(string\.IsNullOrEmpty\(healthFilter\)\)\s*\{\s*WriteInventory\(text\);\s*Interlocked\.Exchange\(ref lastFullHealthTicks, DateTime\.UtcNow\.Ticks\);\s*\}' -and ([regex]::Matches($sourceText, 'Interlocked\.Exchange\(ref lastFullHealthTicks')).Count -eq 1) 'Background check: only a successful full run sets the time of the last full check'
# The inventory file of the installed service is next to the install folder, never in ProgramData, where a standard user can create a folder.
Assert-True ($sourceText.Contains('string inventoryFolder = systemCopy ? Path.GetDirectoryName(Path.GetDirectoryName(installRoot)) + InventoryFolderSuffix') -and $sourceText.Contains('const string InventoryFolderSuffix = ".Inventory";')) 'Inventory: the installed service writes to <install folder>.Inventory'
Assert-True ($sourceText.Contains('SafeTree.EnsureProtectedFolder(folder);')) 'Inventory: the folder is created with its final rights in one step'

# R6b-R9: a health run and a repair run at the same time in StartScript, with real processes. A health run takes healthLock and runs a test
# check that needs five seconds; meanwhile a repair takes runLock directly and ends with DONE 0. Both runs have their own job object, both
# slots are free afterwards, and the status cache is valid JSON (only the health run writes it). (This test takes the locks itself and checks the run
# level only; F10 test case 3 covers a RUN next to a check through the gate TryEnterSlot.)
$healthLockEv = [SelfX.SelfXService].GetField('healthLock', $instanceFlags).GetValue($evService)
$runLockEv = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($evService)
$runJobsEv = [SelfX.SelfXService].GetField('runJobs', $instanceFlags).GetValue($evService)
$evCacheFile = [string][SelfX.SelfXService].GetField('cacheFile', $instanceFlags).GetValue($evService)
New-Item -ItemType Directory -Path $evScripts, (Split-Path -Parent $evCacheFile) -Force | Out-Null
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_SlowHealth.ps1') -Value @(
	'param([switch]$Collect, [string]$OnlyId, [string]$OnlyName, [string]$CacheFile)',
	'Start-Sleep -Seconds 5',
	'$json = ''[{"Id":"Disk","Name":"C:","Status":"OK","Detail":"slow"}]''',
	'if ($CacheFile) { [IO.File]::WriteAllText($CacheFile, $json) }',
	'Write-Output $json',
	'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'Ev_SlowRun.ps1') -Value @('Start-Sleep -Seconds 2', 'exit 0')
function Start-SlotRun($Lock, [string]$Script, [string]$Name, [bool]$Health, [string]$Sid) {
	$shell = [powershell]::Create()
	[void]$shell.AddScript({
		param($Method, $Service, $Lock, $Pwsh, $Script, $Name, $Health, $Sid)
		if (-not $Lock.Wait(0)) { return 'SLOT TAKEN' }
		try { return [string]$Method.Invoke($Service, [object[]]@($Pwsh, $Script, $Name, 60, 'TEST\concurrent', $Health, '', $Sid, $false, $false, $null, $null)) }
		finally { [void]$Lock.Release() }
	}).AddArgument($startScript).AddArgument($evService).AddArgument($Lock).AddArgument($pwshPath).AddArgument($Script).AddArgument($Name).AddArgument($Health).AddArgument($Sid)
	return [pscustomobject]@{ Shell = $shell; Handle = $shell.BeginInvoke() }
}
function Wait-SlotRun($Async) {
	if (-not $Async.Handle.AsyncWaitHandle.WaitOne(60000)) { $Async.Shell.Stop(); $Async.Shell.Dispose(); return 'NO ANSWER' }
	try { return [string](@($Async.Shell.EndInvoke($Async.Handle)) | Select-Object -Last 1) } catch { return 'EXCEPTION ' + $_.Exception.Message } finally { $Async.Shell.Dispose() }
}
Remove-Item -LiteralPath $evCacheFile -Force -ErrorAction SilentlyContinue
$healthRun = Start-SlotRun $healthLockEv (Join-Path $evScripts 'Ev_SlowHealth.ps1') 'HealthStatus.ps1' $true $null
Start-Sleep -Milliseconds 1500
Assert-True ($healthLockEv.CurrentCount -eq 0 -and $runLockEv.CurrentCount -eq 1) 'R6b-R9: while the health run is in progress its slot is taken and the run slot is free'
$repairRun = Start-SlotRun $runLockEv (Join-Path $evScripts 'Ev_SlowRun.ps1') 'Ev_SlowRun.ps1' $false 'S-1-5-21-1-2-3-3401'
$bothJobs = 0
$watch = [Diagnostics.Stopwatch]::StartNew()
while ($watch.ElapsedMilliseconds -lt 3000) {
	$jobsNow = 0
	[Threading.Monitor]::Enter($runJobsEv)
	try { $jobsNow = $runJobsEv.Count } finally { [Threading.Monitor]::Exit($runJobsEv) }
	if ($jobsNow -gt $bothJobs) { $bothJobs = $jobsNow }
	if ($bothJobs -ge 2) { break }
	Start-Sleep -Milliseconds 100
}
$repairAnswer = Wait-SlotRun $repairRun
$healthAnswer = Wait-SlotRun $healthRun
Assert-True ($bothJobs -ge 2) "R6b-R9: the health run and the repair run each have a job object at the same time ($bothJobs listed)"
Assert-True (Test-Done $repairAnswer '0') "R6b-R9: the repair of another user ends with DONE 0 while the health run is in progress (got '$repairAnswer')"
Assert-True ($healthAnswer -like 'HEALTH *') "R6b-R9: the health run ends with its answer (got '$(if ($healthAnswer.Length -gt 60) { $healthAnswer.Substring(0, 60) } else { $healthAnswer })')"
Assert-True ($healthLockEv.CurrentCount -eq 1 -and $runLockEv.CurrentCount -eq 1) 'R6b-R9: afterwards both slots are free'
$cacheOk = $false
try { $cacheOk = @([IO.File]::ReadAllText($evCacheFile) | ConvertFrom-Json).Count -eq 1 } catch { $cacheOk = $false }
Assert-True $cacheOk 'R6b-R9: the status cache is valid JSON after both runs'
$fullTicksNow = if ($null -ne $fullTicksField) { [long]$fullTicksField.GetValue($evService) } else { [long]-1 }
Assert-True ($fullTicksNow -gt $ticksBeforeSingle -and ([datetime]::UtcNow - [datetime]::new($fullTicksNow, [DateTimeKind]::Utc)).TotalMinutes -lt 2) 'Background check: a full health run counts as a full check'

# --- N5 (pass 2): an unexpected exception while a request is processed gets the fixed answer, not a timeout ---
Assert-True ($sourceText -match 'response = "ERROR Internal error";') 'N5: the service answers an unexpected exception with the fixed text ERROR Internal error'
Assert-True ($sourceText -notmatch 'ERROR Internal error"\s*\+') 'N5: the fixed answer carries no exception details'

# --- N6: the job object ends the child process and its descendants (KILL_ON_JOB_CLOSE) ---
$jobType = [SelfX.SelfXService].GetNestedType('ChildJob', [Reflection.BindingFlags]'NonPublic,Public')
Assert-True ($null -ne $jobType) 'N6: the service has the job object class ChildJob'
if ($null -ne $jobType) {
	$job = $jobType.GetMethod('Create', [Reflection.BindingFlags]'Public,Static').Invoke($null, @())
	Assert-True ($null -ne $job) 'N6: the job object can be created'
	if ($null -ne $job) {
		$pwshPath = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
		$pidFile = Join-Path ([IO.Path]::GetTempPath()) ('SelfXJobTest_' + [guid]::NewGuid().ToString('N') + '.txt')
		# The child waits one second (it is in the job by then), starts a grandchild and writes its ID.
		$childScript = "Start-Sleep -Seconds 1; `$p = Start-Process -FilePath ping.exe -ArgumentList '-n','120','127.0.0.1' -WindowStyle Hidden -PassThru; Set-Content -LiteralPath '$pidFile' -Value `$p.Id; Start-Sleep -Seconds 120"
		$startInfo = New-Object Diagnostics.ProcessStartInfo($pwshPath, "-NoLogo -NoProfile -NonInteractive -Command `"$childScript`"")
		$startInfo.UseShellExecute = $false
		$startInfo.CreateNoWindow = $true
		$child = [Diagnostics.Process]::Start($startInfo)
		$grandchildId = 0
		try {
			$added = $jobType.GetMethod('Add').Invoke($job, @($child))
			Assert-True ($added -eq $true) 'N6: a started process is added to the job'
			# Set-Content creates the file before it writes the ID: wait until the file holds a number, not only until it exists.
			for ($i = 0; $i -lt 40 -and $grandchildId -le 0; $i++) {
				Start-Sleep -Milliseconds 500
				$pidText = Get-Content -LiteralPath $pidFile -Raw -ErrorAction SilentlyContinue
				$parsedId = 0
				if ($null -ne $pidText -and [int]::TryParse($pidText.Trim(), [ref]$parsedId)) { $grandchildId = $parsedId }
			}
			Assert-True ($grandchildId -gt 0) 'N6: the test child started a grandchild process'
			$jobType.GetMethod('Terminate').Invoke($job, @()) | Out-Null
			Assert-True ($child.WaitForExit(5000)) 'N6: Terminate ends the child process'
			if ($grandchildId -gt 0) {
				Start-Sleep -Milliseconds 500
				Assert-True ($null -eq (Get-Process -Id $grandchildId -ErrorAction SilentlyContinue)) 'N6: Terminate also ends the grandchild process'
			}
			# After the end nothing is added any more (the caller then ends such a process itself).
			$late = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo($pwshPath, '-NoLogo -NoProfile -Command Start-Sleep -Seconds 30')))
			try { Assert-True ($jobType.GetMethod('Add').Invoke($job, @($late)) -eq $false) 'N6: a process is not added after the job ended' }
			finally { try { $late.Kill() } catch { } }
			$jobType.GetMethod('Terminate').Invoke($job, @()) | Out-Null
			Assert-True $true 'N6: Terminate can be called twice'
		}
		finally {
			try { if (-not $child.HasExited) { $child.Kill() } } catch { }
			if ($grandchildId -gt 0) { Stop-Process -Id $grandchildId -Force -ErrorAction SilentlyContinue }
			Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
		}
	}
}

# --- R6a (S3): one job object per run; no process of a run outlives it (timeout, normal end, stop), fail closed without a job ---
# The scripts start a child (pwsh) that starts a grandchild (ping) and ends at once, so the grandchild has no living parent: only the
# job can still find it. Nothing on the device is changed; every process belongs to this test.
$r6aPidFile = Join-Path $evScripts 'r6a-grandchild.pid'
$r6aMarker = Join-Path $evScripts 'r6a-started.txt'
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_Inner.ps1') -Value @(
	'$g = Start-Process -FilePath ping.exe -ArgumentList ''-n'',''300'',''127.0.0.1'' -WindowStyle Hidden -PassThru',
	('Set-Content -LiteralPath ''{0}'' -Value $g.Id' -f $r6aPidFile))
$r6aStartChild = '$c = Start-Process -FilePath ''{0}'' -ArgumentList ''-NoLogo'',''-NoProfile'',''-NonInteractive'',''-File'',''{1}'' -WindowStyle Hidden -PassThru; $c.WaitForExit()' -f $pwshPath, (Join-Path $evScripts 'R6a_Inner.ps1')
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_TreeSlow.ps1') -Value @($r6aStartChild, 'Start-Sleep -Seconds 120')
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_TreeEnd.ps1') -Value @($r6aStartChild, 'Write-Output "done"', 'exit 0')
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_Marker.ps1') -Value @(('Set-Content -LiteralPath ''{0}'' -Value started' -f $r6aMarker), 'exit 0')
# Start-Process -Wait of PowerShell 7 puts its process into a job of its own (nested below the job of the run): it must keep working.
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_StartWait.ps1') -Value @('$p = Start-Process -FilePath (Join-Path $env:SystemRoot ''System32\cmd.exe'') -ArgumentList ''/d'',''/c'',''exit 7'' -Wait -PassThru -WindowStyle Hidden', 'exit $p.ExitCode')
function Get-R6aGrandchild {
	for ($i = 0; $i -lt 40; $i++) {
		$text = Get-Content -LiteralPath $r6aPidFile -Raw -ErrorAction SilentlyContinue
		$id = 0
		if ($null -ne $text -and [int]::TryParse($text.Trim(), [ref]$id) -and $id -gt 0) { return $id }
		Start-Sleep -Milliseconds 250
	}
	return 0
}
function Test-R6aAlive([int]$Id) {
	if ($Id -le 0) { return $false }
	for ($i = 0; $i -lt 20; $i++) {
		if ($null -eq (Get-Process -Id $Id -ErrorAction SilentlyContinue)) { return $false }
		Start-Sleep -Milliseconds 250
	}
	return $true
}
function Clear-R6aGrandchild {
	$id = 0
	$text = Get-Content -LiteralPath $r6aPidFile -Raw -ErrorAction SilentlyContinue
	if ($null -ne $text -and [int]::TryParse($text.Trim(), [ref]$id) -and $id -gt 0) { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue }
	Remove-Item -LiteralPath $r6aPidFile, $r6aMarker -Force -ErrorAction SilentlyContinue
}
$openJobs = [SelfX.SelfXService].GetMethod('OpenRunJobCount', $instanceFlags)
$jobFailure = [SelfX.SelfXService].GetField('jobFailureForTest', $instanceFlags)
$stoppingField = [SelfX.SelfXService].GetField('stopping', $instanceFlags)
Assert-True ($null -ne $openJobs -and $null -ne $jobFailure -and $null -ne $stoppingField) 'R6a: the service has the list of run jobs and the test switch for a failing job'
try {
	# a) Timeout: the grandchild whose parent has ended is ended with the job (red before R6a: it lived on).
	Clear-R6aGrandchild
	$offset = Get-LogLength
	# CI: 20 s for the run; the test waits for the ID of the grandchild first and only then for the answer.
	$timeoutJob = Start-ThreadJob -ScriptBlock {
		param($Method, $Service, $Arguments)
		$Method.Invoke($Service, $Arguments)
	} -ArgumentList $startScript, $evService, ([object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_TreeSlow.ps1'), 'R6a_TreeSlow.ps1', 20, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
	$grandchild = Get-R6aGrandchild
	$answer = [string](Receive-Job -Job $timeoutJob -Wait -AutoRemoveJob)
	Assert-True ($answer -cmatch ('^TIMEOUT ' + $runIdRx + '\z')) "R6a timeout: the run ends with TIMEOUT and its run ID (got '$answer')"
	Assert-True ($grandchild -gt 0 -and -not (Test-R6aAlive $grandchild)) "R6a timeout: the grandchild of a timed-out run is ended (process $grandchild)"
	$failed = @(Get-TestEvents 4012)
	Assert-True ($failed.Count -ge 1 -and [string]$failed[-1][2][2] -ceq 'Timeout') 'R6a timeout: event 4012 keeps the result Timeout'
	Clear-R6aGrandchild

	# b) Normal end: what still runs after PowerShell ended is ended; R33 with the run ID; the result stays the exit code (4011).
	Clear-TestEvents
	$offset = Get-LogLength
	$answer = Invoke-EventScript 'R6a_TreeEnd.ps1'
	$grandchild = Get-R6aGrandchild
	$part = Get-LogSince $offset
	Assert-True (Test-Done $answer '0') "R6a end: the result stays the exit code of the script (got '$answer')"
	Assert-True ($grandchild -gt 0 -and -not (Test-R6aAlive $grandchild)) "R6a end: a process left by the script is ended after PowerShell ended (process $grandchild)"
	Assert-True ($part -match ('\[R33\] Run ' + (Get-RunId $answer) + " of 'R6a_TreeEnd\.ps1': [1-9]\d* process\(es\) of the run still ran after PowerShell had ended; the service ended them \(job object\)\.")) 'R6a end: the log line has R33, the run ID and the number of processes'
	# 4011 has a rate limit of its own (many runs of this test in one minute), so only the absence of 4012 is checked.
	Assert-True ((Get-TestEvents 4012).Count -eq 0) 'R6a end: no 4012 (the run succeeded; the ended processes do not change the result)'
	Clear-R6aGrandchild

	# c) A script without left processes writes no R33; Start-Process -Wait works in the job of the run (nested job).
	$offset = Get-LogLength
	$answer = Invoke-EventScript 'R6a_StartWait.ps1'
	Assert-True (Test-Done $answer '7') "R6a: Start-Process -Wait of a script works inside the job of the run (got '$answer')"
	Assert-True ((Get-LogSince $offset) -notmatch '\[R33\]') 'R6a: no R33 when the script leaves nothing behind'

	# Limit of the job (documented, same before and after R6a-R): a process that WMI starts for the script (Win32_Process.Create) is a
	# child of the WMI provider host, not of the script; it is not in the job and is not ended. Only a process of this test (ping).
	Clear-R6aGrandchild
	Set-Content -LiteralPath (Join-Path $evScripts 'R6a_Wmi.ps1') -Value @(
		'$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = (Join-Path $env:SystemRoot ''System32\PING.EXE'') + '' -n 6 127.0.0.1'' }',
		('Set-Content -LiteralPath ''{0}'' -Value $r.ProcessId' -f $r6aPidFile),
		'exit 0')
	$offset = Get-LogLength
	$answer = Invoke-EventScript 'R6a_Wmi.ps1'
	$wmiChild = Get-R6aGrandchild
	Assert-True ((Test-Done $answer '0') -and $wmiChild -gt 0 -and $null -ne (Get-Process -Id $wmiChild -ErrorAction SilentlyContinue)) "R6a limit: a process started through Win32_Process.Create is not in the job and keeps running ($answer, process $wmiChild)"
	Assert-True ((Get-LogSince $offset) -notmatch '\[R33\]') 'R6a limit: no R33 for a process outside the job'
	Clear-R6aGrandchild

	# d) Two runs in a row do not affect each other (each has its own job; the end of the first does not end the second).
	$first = Invoke-EventScript 'Ev_Ok.ps1'
	$second = Invoke-EventScript 'R6a_StartWait.ps1'
	Assert-True ((Test-Done $first '0') -and (Test-Done $second '7') -and (Get-RunId $first) -ne (Get-RunId $second)) "R6a: two runs in a row, each with its own result ($first / $second)"
	Assert-True ([int]$openJobs.Invoke($evService, $null) -eq 0) 'R6a: no job stays listed after the runs'

	# e) Stop of the service: the run in progress is ended with every process of its job (EndRunJobs, as StopListening calls it).
	Clear-R6aGrandchild
	$stopJob = Start-ThreadJob -ScriptBlock {
		param($Method, $Service, $Arguments)
		$Method.Invoke($Service, $Arguments)
	} -ArgumentList $startScript, $evService, ([object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_TreeSlow.ps1'), 'R6a_TreeSlow.ps1', 300, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
	$grandchild = Get-R6aGrandchild
	Assert-True ($grandchild -gt 0 -and [int]$openJobs.Invoke($evService, $null) -eq 1) 'R6a stop: the run is in progress with its job listed'
	$stopOffset = Get-LogLength
	$stoppingField.SetValue($evService, $true)
	$stopWatch = [Diagnostics.Stopwatch]::StartNew()
	[void][SelfX.SelfXService].GetMethod('EndRunJobs', $instanceFlags).Invoke($evService, $null)
	$stopAnswer = [string](Receive-Job -Job $stopJob -Wait -AutoRemoveJob)
	$stopWatch.Stop()
	Assert-True ($stopWatch.ElapsedMilliseconds -lt 15000 -and $stopAnswer -cmatch '^DONE ') "R6a stop: the run ends at once when its job is ended ($([int]$stopWatch.Elapsed.TotalSeconds) s, '$stopAnswer')"
	Assert-True (-not (Test-R6aAlive $grandchild)) "R6a stop: the grandchild of the run is ended with the service (process $grandchild)"
	Assert-True ((Get-LogSince $stopOffset) -match ('\[R21\] Run ' + (Get-RunId $stopAnswer) + " of 'R6a_TreeSlow\.ps1' was ended because the service is stopping\.")) "R6a-R8: the run ended by the stop has an R21 line with its run ID ('$stopAnswer')"
	# While stopping, no new job is made and nothing starts.
	Remove-Item -LiteralPath $r6aMarker -Force -ErrorAction SilentlyContinue
	$offset = Get-LogLength
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_Marker.ps1'), 'R6a_Marker.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
	Assert-True ($answer -ceq 'ERROR Service is stopping' -and -not (Test-Path -LiteralPath $r6aMarker) -and (Get-LogSince $offset) -match '\[R21\] The service is stopping') "R6a stop: no run starts while the service stops (got '$answer')"
	$stoppingField.SetValue($evService, $false)
	Assert-True ([int]$openJobs.Invoke($evService, $null) -eq 0) 'R6a stop: no job stays listed'
	Clear-R6aGrandchild

	# f) Fail closed: a job that cannot be created starts nothing (no 4010, R32); a PowerShell that cannot join is ended (4012 StartError).
	Clear-TestEvents
	$jobFailure.SetValue($evService, 1)
	$offset = Get-LogLength
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_Marker.ps1'), 'R6a_Marker.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
	Start-Sleep -Milliseconds 1500
	Assert-True ($answer -ceq 'ERROR Process control is not available') "R6a fail closed: without a job the answer is an error (got '$answer')"
	Assert-True (-not (Test-Path -LiteralPath $r6aMarker) -and (Get-TestEvents 4010).Count -eq 0) 'R6a fail closed: without a job the script does not start (no marker, no 4010)'
	Assert-True ((Get-LogSince $offset) -match "\[R32\] The job object for run $runIdRx could not be created; 'R6a_Marker\.ps1' was not started\.") 'R6a fail closed: the log line has R32 and the run ID'
	$jobFailure.SetValue($evService, 2)
	Clear-TestEvents
	$offset = Get-LogLength
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_Marker.ps1'), 'R6a_Marker.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
	Start-Sleep -Milliseconds 1500
	$failed = @(Get-TestEvents 4012)
	Assert-True ($answer -ceq 'ERROR Process control is not available' -and -not (Test-Path -LiteralPath $r6aMarker)) "R6a fail closed: a PowerShell that cannot join the job is ended before the script runs (got '$answer')"
	Assert-True ($failed.Count -eq 1 -and [string]$failed[0][2][2] -ceq 'StartError' -and (Get-LogSince $offset) -match "\[R32\] Run $runIdRx of 'R6a_Marker\.ps1': PowerShell could not join the job object") 'R6a fail closed: 4012 with StartError and a log line with R32'
	$jobFailure.SetValue($evService, 0)
	Assert-True ([int]$openJobs.Invoke($evService, $null) -eq 0) 'R6a fail closed: no job stays listed'

	# g) Handles: 30 runs leave no job and no growing number of handles (each job is closed after its run).
	$manyOffset = Get-LogLength
	for ($i = 0; $i -lt 5; $i++) { [void](Invoke-EventScript 'Ev_Ok.ps1') }
	[GC]::Collect(); [GC]::WaitForPendingFinalizers()
	$self = [Diagnostics.Process]::GetCurrentProcess(); $self.Refresh(); $handlesBefore = $self.HandleCount
	for ($i = 0; $i -lt 30; $i++) { [void](Invoke-EventScript 'Ev_Ok.ps1') }
	[GC]::Collect(); [GC]::WaitForPendingFinalizers()
	$self.Refresh(); $handlesAfter = $self.HandleCount
	Assert-True ([int]$openJobs.Invoke($evService, $null) -eq 0) 'R6a handles: no job stays listed after 30 runs'
	Assert-True ((Get-LogSince $manyOffset) -notmatch '\[R33\]') 'R6a-R2: 35 runs of a script that leaves nothing write no R33 line (console host of PowerShell)'
	Assert-True (($handlesAfter - $handlesBefore) -lt 30) "R6a handles: the handles of the test process do not grow with the runs ($handlesBefore before, $handlesAfter after 30 runs)"
}
finally {
	$jobFailure.SetValue($evService, 0)
	$stoppingField.SetValue($evService, $false)
	Clear-R6aGrandchild
}
# R6a-R2: the settle time before R33 is a named limit of the service (AGENTS.md 3.2: limit, test and docs together).
Assert-True ($sourceText.Contains('const int DescendantSettleMs = 500;') -and $sourceText.Contains('const int DescendantSettleStepMs = 50;') -and $sourceText -match 'int left = CountAfterSettle\(runJob\);') 'R6a-R: the settle time before R33 is two named constants (500 ms, steps of 50 ms) and is used after the end of PowerShell'

# R6a-R7 (4a): a script asks for CREATE_BREAKAWAY_FROM_JOB (CreateProcess through P/Invoke, only in this test file, which is not
# installed). Windows refuses the start in the job of the run (no BREAKAWAY_OK): measured ERROR_ACCESS_DENIED (5). Either way no process of
# the try outlives the run.
$r6aBreakFile = Join-Path $evScripts 'r6a-breakaway.txt'
Set-Content -LiteralPath (Join-Path $evScripts 'R6a_Breakaway.ps1') -Value @(
	'Add-Type -TypeDefinition @''',
	'using System; using System.Runtime.InteropServices; using System.Text;',
	'public static class R6aBreak {',
	'	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]',
	'	public struct StartupInfo { public int cb; public string reserved; public string desktop; public string title; public int x, y, xSize, ySize, xChars, yChars, fill, flags; public short show, reserved2; public IntPtr reserved3, stdIn, stdOut, stdErr; }',
	'	[StructLayout(LayoutKind.Sequential)]',
	'	public struct ProcessInfo { public IntPtr process, thread; public int processId, threadId; }',
	'	[DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]',
	'	static extern bool CreateProcessW(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string dir, ref StartupInfo si, out ProcessInfo pi);',
	'	public static string Start(string exe, string args) {',
	'		StartupInfo si = new StartupInfo(); si.cb = Marshal.SizeOf(typeof(StartupInfo)); ProcessInfo pi;',
	'		if (!CreateProcessW(exe, new StringBuilder("\"" + exe + "\" " + args), IntPtr.Zero, IntPtr.Zero, false, 0x09000000, IntPtr.Zero, null, ref si, out pi)) return "error " + Marshal.GetLastWin32Error();',
	'		return "pid " + pi.processId;',
	'	}',
	'}',
	'''@',
	'$r = [R6aBreak]::Start((Join-Path $env:SystemRoot ''System32\PING.EXE''), ''-n 30 127.0.0.1'')',
	('Set-Content -LiteralPath ''{0}'' -Value $r' -f $r6aBreakFile),
	'exit 0')
Remove-Item -LiteralPath $r6aBreakFile -Force -ErrorAction SilentlyContinue
$answer = Invoke-EventScript 'R6a_Breakaway.ps1'
$breakResult = [string](Get-Content -LiteralPath $r6aBreakFile -Raw -ErrorAction SilentlyContinue)
$breakResult = if ($null -ne $breakResult) { $breakResult.Trim() } else { '' }
$breakAlive = $false
if ($breakResult -match '^pid (\d+)$') { $breakAlive = Test-R6aAlive ([int]$Matches[1]); Stop-Process -Id ([int]$Matches[1]) -Force -ErrorAction SilentlyContinue }
Assert-True ((Test-Done $answer '0') -and $breakResult -ceq 'error 5') "R6a-R7: CREATE_BREAKAWAY_FROM_JOB in a run is refused by Windows with ERROR_ACCESS_DENIED (got '$breakResult', $answer)"
Assert-True (-not $breakAlive) 'R6a-R7: no process of the breakaway try outlives the run'

# R6a-R7 (4b): the stop ends the job between the start and the join (test switch 3: stopping and EndRunJobs, as StopListening does).
Remove-Item -LiteralPath $r6aMarker -Force -ErrorAction SilentlyContinue
$jobFailure.SetValue($evService, 3)
$offset = Get-LogLength
try {
	$answer = [string]$startScript.Invoke($evService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_Marker.ps1'), 'R6a_Marker.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
}
finally { $jobFailure.SetValue($evService, 0); $stoppingField.SetValue($evService, $false) }
Start-Sleep -Milliseconds 1500
Assert-True ($answer -ceq 'ERROR Service is stopping' -and -not (Test-Path -LiteralPath $r6aMarker)) "R6a-R7: a PowerShell whose job the stop ended before the join is ended before the script runs (got '$answer')"
Assert-True ((Get-LogSince $offset) -match "\[R21\] Run $runIdRx of 'R6a_Marker\.ps1' was ended because the service is stopping\." -and [int]$openJobs.Invoke($evService, $null) -eq 0) 'R6a-R7: the join path while stopping writes R21 with the run ID and leaves no job listed'

# R6a-R7 (4c): the real StopListening of a test instance (not started, no pipe listener) while a run with a grandchild is in progress.
$stopService = New-Object SelfX.SelfXService(('SelfX.R6aStop.' + [guid]::NewGuid().ToString('N')), $logDirectory)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($stopService, $evConfig)
[SelfX.SelfXService].GetField('scriptsRoot', $instanceFlags).SetValue($stopService, [string]$evScripts)
Clear-R6aGrandchild
$offset = Get-LogLength
$realStopJob = Start-ThreadJob -ScriptBlock {
	param($Method, $Service, $Arguments)
	$Method.Invoke($Service, $Arguments)
} -ArgumentList $startScript, $stopService, ([object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_TreeSlow.ps1'), 'R6a_TreeSlow.ps1', 300, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
$grandchild = Get-R6aGrandchild
$stopService.StopListening()
$realAnswer = [string](Receive-Job -Job $realStopJob -Wait -AutoRemoveJob)
$part = Get-LogSince $offset
Assert-True ($grandchild -gt 0 -and -not (Test-R6aAlive $grandchild)) "R6a-R7: StopListening ends the grandchild of the run in progress (process $grandchild)"
Assert-True ($part -match ('\[R21\] Run ' + (Get-RunId $realAnswer) + " of 'R6a_TreeSlow\.ps1' was ended because the service is stopping\.") -and $part -match 'Service stopped\.') "R6a-R7: StopListening logs the R21 line of the run and 'Service stopped' ('$realAnswer')"
Remove-Item -LiteralPath $r6aMarker -Force -ErrorAction SilentlyContinue
$answer = [string]$startScript.Invoke($stopService, [object[]]@($pwshPath, [string](Join-Path $evScripts 'R6a_Marker.ps1'), 'R6a_Marker.ps1', 60, 'TEST\user', $false, '', 'S-1-5-21-1-2-3-1001', $false, $false, $null, $null))
Assert-True ($answer -ceq 'ERROR Service is stopping' -and -not (Test-Path -LiteralPath $r6aMarker)) "R6a-R7: after StopListening nothing starts (got '$answer')"
Clear-R6aGrandchild

# Source text: one limit (KILL_ON_JOB_CLOSE), no breakaway; no taskkill and no KillProcessTree; StopListening ends the run jobs.
Assert-True ($sourceText -match 'limits\.BasicLimitInformation\.LimitFlags = JobObjectLimitKillOnJobClose;' -and $sourceText -notmatch '0x00000800|0x00001000|BREAKAWAY_OK\s*=') 'R6a: the job of a run has KILL_ON_JOB_CLOSE as its only limit, breakaway is not allowed'
Assert-True ($sourceText -notmatch 'taskkill\.exe' -and $sourceText -notmatch 'void KillProcessTree\(') 'R6a: no taskkill.exe and no KillProcessTree in the service'
$stopBody = $sourceText.Substring($sourceText.IndexOf('public void StopListening()'), 1600)
Assert-True ($stopBody.IndexOf('stopping = true;') -ge 0 -and $stopBody.IndexOf('stopping = true;') -lt $stopBody.IndexOf('EndRunJobs();')) 'R6a: StopListening sets stopping before it ends the run jobs'
Assert-True ($sourceText -match '(?s)ChildJob OpenRunJob\(out bool stoppingRefused\).*?lock \(runJobsLock\)\s*\{\s*if \(!stopping\)') 'R6a: a run job is listed only while the service is not stopping (same lock as EndRunJobs)'
Assert-True ($sourceText -match '(?s)ChildJob runJob = OpenRunJob\(out refusedStopping\);.*?finally\s*\{.*?CloseRunJob\(runJob\);') 'R6a: every run closes its job in finally'
if ($null -ne $jobType) {
	$countJob = $jobType.GetMethod('Create', [Reflection.BindingFlags]'Public,Static').Invoke($null, @())
	$countProbe = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo($pwshPath, '-NoLogo -NoProfile -NonInteractive -Command Start-Sleep -Seconds 60')))
	try {
		Assert-True ([int]$jobType.GetMethod('ActiveProcesses').Invoke($countJob, $null) -eq 0) 'R6a: an empty job counts 0 processes'
		[void]$jobType.GetMethod('Add').Invoke($countJob, @($countProbe))
		Assert-True ([int]$jobType.GetMethod('ActiveProcesses').Invoke($countJob, $null) -eq 1) 'R6a: a job with one process counts 1'
		Assert-True ($jobType.GetMethod('Terminate').Invoke($countJob, $null) -eq $true -and $countProbe.WaitForExit(10000)) 'R6a: Terminate ends the process and reports success'
		Assert-True ([int]$jobType.GetMethod('ActiveProcesses').Invoke($countJob, $null) -eq -1 -and $jobType.GetMethod('Terminate').Invoke($countJob, $null) -eq $false) 'R6a: a closed job counts -1, a second Terminate is false'
	}
	finally { try { if (-not $countProbe.HasExited) { $countProbe.Kill() } } catch { }; $countProbe.Dispose() }
}

# --- B47: SeLoadDriverPrivilege only for the restart of the network adapters (ChildPrivileges) ---
# The service keeps SeLoadDriverPrivilege (Install.ps1) and removes it for good from the token of every PowerShell it starts, except
# for the network script. A child whose privilege cannot be removed is ended before it is added to the job (fail closed).
$keepType = [SelfX.SelfXService].GetMethod('KeepsDriverPrivilege', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $keepType) 'B47: the service has KeepsDriverPrivilege'
if ($null -ne $keepType) {
	Assert-True ($keepType.Invoke($null, @('SelfX_Device_AirePlaneMode.ps1', $false)) -eq $true) 'B47: the network script keeps SeLoadDriverPrivilege'
	Assert-True ($keepType.Invoke($null, @('selfx_device_aireplanemode.PS1', $false)) -eq $true) 'B47: the script name is compared without case (as the whitelist)'
	Assert-True ($keepType.Invoke($null, @('SelfX_Device_AirePlaneMode.ps1', $true)) -eq $false) 'B47: a health run never keeps SeLoadDriverPrivilege'
	foreach ($other in 'SelfX_Device_Restart.ps1', 'SelfX_Apps_RetryInstall.ps1', 'HealthStatus.ps1', 'SelfX_Device_AirePlaneMode.ps1.ps1', 'xSelfX_Device_AirePlaneMode.ps1', '', $null) {
		Assert-True ($keepType.Invoke($null, @($other, $false)) -eq $false) "B47: '$other' does not keep SeLoadDriverPrivilege"
	}
}
# The decision "keep or remove, false on failure" is ApplyChildPrivilegeRule; StartScript calls it right after the start and (R6a) right
# after the child joined the job of the run. Measured on Windows 11 26H2: the privilege is present but disabled in the token of the
# service and of a child.
Assert-True ($sourceText -match 'if \(!ApplyChildPrivilegeRule\(process, scriptName, health, LoadDriverPrivilege\)\)') 'B47: StartScript applies the privilege rule to every child'
Assert-True ($sourceText.IndexOf('if (!AttachToJob(runJob, process))') -gt 0 -and $sourceText.IndexOf('if (!AttachToJob(runJob, process))') -lt $sourceText.IndexOf('ApplyChildPrivilegeRule(process, scriptName, health, LoadDriverPrivilege)')) 'B47, R6a: the child joins the job of the run first, then the privilege is removed (a child that keeps it is ended with the job)'
Assert-True ($sourceText -match '(?s)ApplyChildPrivilegeRule\(process, scriptName, health, LoadDriverPrivilege\)\)\s*\{\s*bool ended = HasEnded\(process\);\s*if \(!EndChild\(process, runJob\)\).*?throw new InvalidOperationException') 'B47: a child that keeps the privilege by mistake is ended and the run fails (fail closed)'
Assert-True ($sourceText -match 'const string PrivilegeErrorResult = "PrivilegeError";' -and $sourceText -match 'ended \? "StartError" : PrivilegeErrorResult') 'B47: 4012 has its own result PrivilegeError when the privilege cannot be removed; StartError when PowerShell had already ended'
Assert-True ($sourceText -match 'PowerShell ended before " \+ LoadDriverPrivilege \+ " could be removed') 'B47: an ended PowerShell has its own log line'
$ruleMethod = [SelfX.SelfXService].GetMethod('ApplyChildPrivilegeRule', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $ruleMethod) 'B47: the service has ApplyChildPrivilegeRule'
if ($null -ne $ruleMethod) {
	$pwshForRule = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
	$hasForRule = [SelfX.SelfXService].GetNestedType('ChildPrivileges', [Reflection.BindingFlags]'NonPublic,Public').GetMethod('Has')
	# One child per case: a removed privilege cannot come back. SeTimeZonePrivilege is in every interactive token.
	foreach ($case in @(
			@{ Script = 'SelfX_Device_AirePlaneMode.ps1'; Health = $false; Keeps = $true; Name = 'the network script as an action keeps the privilege' },
			@{ Script = 'SelfX_Device_SyncTime.ps1'; Health = $false; Keeps = $false; Name = 'any other script loses the privilege' },
			@{ Script = 'SelfX_Device_AirePlaneMode.ps1'; Health = $true; Keeps = $false; Name = 'a health run loses the privilege' })) {
		$ruleChild = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo($pwshForRule, '-NoLogo -NoProfile -NonInteractive -Command Start-Sleep -Seconds 60')))
		try {
			$ok = $ruleMethod.Invoke($null, @($ruleChild, $case.Script, $case.Health, 'SeTimeZonePrivilege'))
			$still = $hasForRule.Invoke($null, @($ruleChild, 'SeTimeZonePrivilege'))
			Assert-True ($ok -eq $true -and $still -eq $case.Keeps) "B47: ApplyChildPrivilegeRule on a real child: $($case.Name)"
		}
		finally { try { if (-not $ruleChild.HasExited) { $ruleChild.Kill() } } catch { }; [void]$ruleChild.WaitForExit(5000); $ruleChild.Dispose() }
	}
	$endedChild = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo($pwshForRule, '-NoLogo -NoProfile -NonInteractive -Command exit 0')))
	[void]$endedChild.WaitForExit(30000)
	Assert-True ($ruleMethod.Invoke($null, @($endedChild, 'SelfX_Device_SyncTime.ps1', $false, 'SeTimeZonePrivilege')) -eq $false) 'B47: ApplyChildPrivilegeRule on an ended process is false (fail closed)'
	$endedChild.Dispose()
}
Assert-True ($sourceText -match '(?s)ApplyChildPrivilegeRule\(process, scriptName, health, LoadDriverPrivilege\)\)\s*\{\s*bool ended = HasEnded\(process\);\s*if \(!EndChild\(process, runJob\)\)') 'B47: after a failed removal the child is ended through EndChild (with its job) and the end is checked'
Assert-True ($sourceText -match 'PowerShell could not be ended after the failed removal of') 'B47: a child that does not end has its own log line'
Assert-True ($sourceText -match '(?s)static bool EndChild\(Process process, ChildJob job\)\s*\{\s*if \(job != null && job\.Terminate\(\)\).*?WaitForExit\(ChildEndWaitMs\).*?process\.Kill\(true\);.*?WaitForExit\(ChildEndWaitMs\)') 'B47, R6a: EndChild ends the job of the run, waits, and uses Kill(true) only when the job did not end the child'
Assert-True ($sourceText -match '(?s)static bool EndChild\(Process process, ChildJob job\)\s*\{.*?try \{ process\.Kill\(true\); \}\s*catch \(AggregateException\) \{ \}') 'B47: EndChild goes on to the wait when Kill(true) could not end every process of the tree (AggregateException)'
$endMethod = [SelfX.SelfXService].GetMethod('EndChild', [Reflection.BindingFlags]'NonPublic,Static')
Assert-True ($null -ne $endMethod) 'B47: the service has EndChild'
if ($null -ne $endMethod) {
	$endProbe = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName, '-NoLogo -NoProfile -NonInteractive -Command Start-Sleep -Seconds 120')))
	try {
		Assert-True ($endMethod.Invoke($null, [object[]]@($endProbe, $null)) -eq $true -and $endProbe.HasExited) 'B47: EndChild without a job (Kill) ends a running child and reports its end'
		Assert-True ($endMethod.Invoke($null, [object[]]@($endProbe, $null)) -eq $true) 'B47: EndChild on a process that has already ended is true'
	}
	finally { try { if (-not $endProbe.HasExited) { $endProbe.Kill() } } catch { }; $endProbe.Dispose() }
}
$privType = [SelfX.SelfXService].GetNestedType('ChildPrivileges', [Reflection.BindingFlags]'NonPublic,Public')
Assert-True ($null -ne $privType) 'B47: the service has the class ChildPrivileges'
if ($null -ne $privType) {
	$hasMethod = $privType.GetMethod('Has')
	$removeMethod = $privType.GetMethod('Remove')
	$pwshPath = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
	$probe = [Diagnostics.Process]::Start((New-Object Diagnostics.ProcessStartInfo($pwshPath, '-NoLogo -NoProfile -NonInteractive -Command Start-Sleep -Seconds 60')))
	try {
		# SeTimeZonePrivilege is in the token of every interactive user (standard user and administrator, also on the CI runner);
		# the test removes it from its own child only.
		Assert-True ($hasMethod.Invoke($null, @($probe, 'SeTimeZonePrivilege')) -eq $true) 'B47: Has finds a privilege of the child token'
		Assert-True ($removeMethod.Invoke($null, @($probe, 'SeTimeZonePrivilege')) -eq $true) 'B47: Remove takes the privilege out of the child token'
		Assert-True ($hasMethod.Invoke($null, @($probe, 'SeTimeZonePrivilege')) -eq $false) 'B47: the privilege is gone from the child token for good'
		Assert-True ($removeMethod.Invoke($null, @($probe, 'SeTimeZonePrivilege')) -eq $true) 'B47: Remove of a privilege the token does not have is success (the wanted state)'
		Assert-True ($hasMethod.Invoke($null, @($probe, 'SeChangeNotifyPrivilege')) -eq $true) 'B47: other privileges of the child stay'
		Assert-True ($removeMethod.Invoke($null, @($probe, 'SeNoSuchPrivilege')) -eq $false) 'B47: an unknown privilege name fails closed'
	}
	finally {
		try { if (-not $probe.HasExited) { $probe.Kill() } } catch { }
	}
	[void]$probe.WaitForExit(5000)
	Assert-True ($removeMethod.Invoke($null, @($probe, 'SeTimeZonePrivilege')) -eq $false) 'B47: an ended process fails closed'
	$probe.Dispose()
}

# --- F9: the name of the pipe. Any local user can create a pipe under the fixed name while the service is stopped. The service never joins
# it (FirstPipeInstance) and never depends on it: its first instance gets a fallback name (the fixed name, a dot, 32 lower-case hexadecimal
# characters from the cryptographic random number generator; FirstPipeInstance and the same ACL) and the name is published in the service
# key (tested in a key of the current user, protected like the trust anchor plus the test account). Every pipe of the test denies network
# access (S-1-5-2) and allows only the current account; test pipe names only.
Add-Type -AssemblyName System.IO.Pipes.AccessControl
$f9Root = 'Software\SelfXServiceTest_' + [guid]::NewGuid().ToString('N')
$f9Key = "$f9Root\Service"
$f9Writers = [string[]]@('S-1-5-18', 'S-1-5-32-544', $currentSid)
$f9Hkcu = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
$f9WriteName = [SelfX.SelfXService].GetMethod('WritePipeName', $staticFlags)
$f9NewName = [SelfX.SelfXService].GetMethod('NewFallbackPipeName', $staticFlags)
$f9Publish = [SelfX.SelfXService].GetMethod('PublishPipeName', $instanceFlags)
Assert-True ($null -ne $f9WriteName -and $null -ne $f9NewName -and $null -ne $f9Publish) 'F9: the service has WritePipeName, NewFallbackPipeName and PublishPipeName'
function New-F9PipeSecurity {
	$security = New-Object System.IO.Pipes.PipeSecurity
	$security.AddAccessRule((New-Object System.IO.Pipes.PipeAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-2')), [System.IO.Pipes.PipeAccessRights]::FullControl, [System.Security.AccessControl.AccessControlType]::Deny)))
	$security.AddAccessRule((New-Object System.IO.Pipes.PipeAccessRule((New-Object System.Security.Principal.SecurityIdentifier($currentSid)), [System.IO.Pipes.PipeAccessRights]::FullControl, [System.Security.AccessControl.AccessControlType]::Allow)))
	return $security
}
function New-F9ServerPipe([string]$Name, [int]$Instances = 1) {
	# A pipe of "another process": created first (FirstPipeInstance), so nobody joins it unnoticed.
	return [System.IO.Pipes.NamedPipeServerStreamAcl]::Create($Name, [IO.Pipes.PipeDirection]::InOut, $Instances, [IO.Pipes.PipeTransmissionMode]::Byte, [IO.Pipes.PipeOptions]'Asynchronous, FirstPipeInstance', 0, 0, (New-F9PipeSecurity))
}
function Set-F9Key([hashtable]$Extra = @{}, $Value = $null, [switch]$Missing) {
	# The test key: rights like the trust anchor plus full control for the current account, Extra rules, and the value PipeName.
	try { $f9Hkcu.DeleteSubKeyTree($f9Key, $false) } catch { Write-Verbose "F9: no key to remove ($($_.Exception.GetType().Name))." }
	if ($Missing) { return }
	$key = $f9Hkcu.CreateSubKey($f9Key)
	try { if ($null -ne $Value) { $key.SetValue('PipeName', $Value, [Microsoft.Win32.RegistryValueKind]::String) } } finally { $key.Dispose() }
	$security = New-Object System.Security.AccessControl.RegistrySecurity
	$security.SetAccessRuleProtection($true, $false)
	foreach ($sid in $f9Writers) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]::FullControl, 'ContainerInherit', 'None', 'Allow')))
	}
	$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, 'ContainerInherit', 'None', 'Allow')))
	foreach ($sid in $Extra.Keys) {
		$security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), [System.Security.AccessControl.RegistryRights]$Extra[$sid], 'ContainerInherit', 'None', 'Allow')))
	}
	$key = $f9Hkcu.OpenSubKey($f9Key, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [System.Security.AccessControl.RegistryRights]'ChangePermissions, ReadKey')
	try { $key.SetAccessControl($security) } finally { $key.Dispose() }
}
function Get-F9Value {
	$key = $f9Hkcu.OpenSubKey($f9Key, $false)
	if ($null -eq $key) { return $null }
	try { return $key.GetValue('PipeName', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } finally { $key.Dispose() }
}
function Invoke-F9Write([string]$Name, [string[]]$Writers = $f9Writers) {
	$arguments = [object[]]@([Microsoft.Win32.RegistryHive]::CurrentUser, [string]$f9Key, $Writers, $Name, $false)
	$problem = $f9WriteName.Invoke($null, $arguments)
	return [pscustomobject]@{ Problem = [string]$problem; Unsafe = [bool]$arguments[4] }
}
function New-F9Service([string]$Name, [switch]$NoKey) {
	$folder = Join-Path $dataRoot ('F9Logs' + [guid]::NewGuid().ToString('N').Substring(0, 8))
	New-Item -ItemType Directory -Path $folder -Force | Out-Null
	$svc = New-Object SelfX.SelfXService($Name, $folder)
	$events = [System.Collections.Generic.List[object[]]]::new()
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($svc, $events)
	if (-not $NoKey) {
		[SelfX.SelfXService].GetField('serviceKeyForTest', $instanceFlags).SetValue($svc, [string]$f9Key)
		[SelfX.SelfXService].GetField('serviceKeyWritersForTest', $instanceFlags).SetValue($svc, $f9Writers)
	}
	return [pscustomobject]@{ Service = $svc; Events = $events; Log = (Join-Path $folder 'SelfXService.log') }
}
function Get-F9Log($Test) { if (Test-Path -LiteralPath $Test.Log) { return [IO.File]::ReadAllText($Test.Log, [Text.Encoding]::UTF8) } return '' }
function Get-F9Events($Test, [int]$Id) { return , @(@($Test.Events.ToArray()) | Where-Object { [int]$_[0] -eq $Id }) }
function Invoke-F9Request([string]$Name, [string]$Request) {
	$client = $null
	try {
		$client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $Name, [System.IO.Pipes.PipeDirection]::InOut,
			[System.IO.Pipes.PipeOptions]::Asynchronous, [System.Security.Principal.TokenImpersonationLevel]::Identification)
		$client.Connect(3000)
		Send-TestBytes $client ($Request + "`n")
		return Read-TestAnswer $client 5000
	}
	catch { return '' }
	finally { if ($client) { $client.Dispose() } }
}
function Wait-F9Value([string]$Before, [int]$TimeoutMs = 8000) {
	$watch = [Diagnostics.Stopwatch]::StartNew()
	while ($watch.ElapsedMilliseconds -lt $TimeoutMs) {
		$value = Get-F9Value
		if ($null -ne $value -and "$value" -cne $Before) { return "$value" }
		Start-Sleep -Milliseconds 100
	}
	return "$(Get-F9Value)"
}

# a) Static: the fallback name, the key, one rights check, the order of the instances and the wake-up.
Assert-True ($sourceText.Contains('const string ServiceKeyPath = @"SOFTWARE\SelfX\Service";') -and $sourceText.Contains('const string PipeNameValueName = "PipeName";') -and $sourceText.Contains('const int EventServiceKeyUnsafe = 4020;')) 'F9: the key HKLM\SOFTWARE\SelfX\Service, the value PipeName and event 4020 are named constants'
Assert-True ($sourceText.Contains('const int FallbackPipeNameRandomLength = 32;') -and $sourceText.Contains('RandomNumberGenerator.GetHexString(FallbackPipeNameRandomLength, true)') -and $sourceText.Contains('const int MaxFallbackPipeNameAttempts = 3;')) 'F9: a fallback name has 32 lower-case hexadecimal characters (128 bits) of the cryptographic random number generator; a collision takes a new name (at most 3 per round)'
Assert-True ($sourceText.Contains('const PipeOptions firstOptions = PipeOptions.Asynchronous | PipeOptions.FirstPipeInstance;') -and ([regex]::Matches($sourceText, 'CreatePipeInstance\((pipeName|fallback), firstOptions, security\)')).Count -eq 2 -and ([regex]::Matches($sourceText, 'CreatePipeInstance\(')).Count -eq 4 -and ([regex]::Matches($sourceText, 'NamedPipeServerStreamAcl\.Create\(')).Count -eq 1) 'F9: the fixed name and every fallback name are created with FirstPipeInstance; one factory of instances'
$f9Loop = $sourceText.Substring($sourceText.IndexOf('void ListenLoop()'), $sourceText.IndexOf('static NamedPipeServerStream CreatePipeInstance(') - $sourceText.IndexOf('void ListenLoop()'))
$f9Next = $f9Loop.IndexOf('server = CreatePipeInstance(currentPipeName, PipeOptions.Asynchronous, security);')
Assert-True ($f9Next -gt $f9Loop.IndexOf('current.WaitForConnection();') -and $f9Next -lt $f9Loop.IndexOf('current.Dispose();') -and $f9Next -lt $f9Loop.IndexOf('NamedPipeServerStream connection = current;') -and $f9Loop.Contains('server = CreateFirstPipeInstance(security);') -and $f9Loop.IndexOf('PublishPipeName();') -gt $f9Loop.IndexOf('server = CreateFirstPipeInstance(security);')) 'F9: a further instance is created only while the own instance still exists (also after a failed wait); without an own instance the next one is a first instance; the name is published after the instance exists'
Assert-True ($sourceText.Contains('new NamedPipeClientStream(".", currentPipeName, PipeDirection.InOut, PipeOptions.None, TokenImpersonationLevel.Anonymous)') -and ([regex]::Matches($sourceText, 'new NamedPipeClientStream\(')).Count -eq 1) 'F9: the wake-up of StopListening connects to the own name with the impersonation level Anonymous (the only client of the service)'
$f9WriteText = $sourceText.Substring($sourceText.IndexOf('static string WritePipeName('), 1200)
Assert-True ($f9WriteText.Contains('baseKey.OpenSubKey(subKey, RegistryKeyPermissionCheck.ReadWriteSubTree, RegistryRights.ReadKey | RegistryRights.SetValue)') -and $f9WriteText.IndexOf('IsKeyProtected(key, writerSids, out problem)') -gt 0 -and $f9WriteText.IndexOf('IsKeyProtected(key, writerSids, out problem)') -lt $f9WriteText.IndexOf('key.SetValue(PipeNameValueName, name, RegistryValueKind.String);') -and -not $f9WriteText.Contains('CreateSubKey')) 'F9: the service writes the name only into an existing key, opened with the rights to read and to set a value only, after the rights check on the same handle; it never creates the key'
Assert-True (([regex]::Matches($sourceText, 'RegistryKeyPermissionCheck\.ReadWriteSubTree')).Count -eq 1 -and ([regex]::Matches($sourceText, '\.SetValue\(')).Count -eq 1 -and $sourceText -notmatch 'CreateSubKey\(|DeleteValue\(|DeleteSubKey|\.SetAccessControl\(') 'F9: the value PipeName is the only registry value the service writes (one handle with write access, no key created, deleted or given other rights)'
Assert-True ($sourceText.Contains('else if (securityEventsEnabled && string.Equals(pipeName, DefaultPipeName, StringComparison.Ordinal))') -and $sourceText.Contains('WritePipeName(RegistryHive.LocalMachine, ServiceKeyPath, TrustAnchorWriterSids, name, out unsafeKey)')) 'F9: only the service under the Service Control Manager with the fixed name writes HKLM, with the writers of the trust anchor'
$f9ProcessText = $sourceText.Substring($sourceText.IndexOf('string ProcessRequest('), $sourceText.IndexOf('static bool IsRetryableAppState(') - $sourceText.IndexOf('string ProcessRequest('))
Assert-True ($f9ProcessText -notmatch 'currentPipeName|PipeNameValueName|serviceKey|NewFallbackPipeName') 'F9: no request reads or sets the pipe name'
$f9Assigned = @([regex]::Matches($sourceText, 'currentPipeName\s*=(?!=)\s*([^;]*);') | ForEach-Object { $_.Groups[1].Value })
Assert-True ($f9Assigned.Count -eq 3 -and @($f9Assigned | Where-Object { $_ -cnotin @('pipeName', 'fallback') }).Count -eq 0) "F9: the name of the own instances is only the fixed name or a fallback name of the service ($($f9Assigned -join ', '))"
Assert-True ($Script:SelfXFallbackPipeNamePattern -ceq '^SelfX\.Service\.[0-9a-f]{32}\z' -and $sourceText.Contains('public const string DefaultPipeName = "SelfX.Service";')) 'F9: the client accepts exactly the form of a fallback name of SelfX.Service'
$f9Names = @(for ($i = 0; $i -lt 50; $i++) { [string]$f9NewName.Invoke($null, [object[]]@('SelfX.Service')) })
Assert-True (@($f9Names | Where-Object { $_ -cmatch $Script:SelfXFallbackPipeNamePattern }).Count -eq 50 -and @($f9Names | Select-Object -Unique).Count -eq 50) "F9: 50 fallback names have the form of the client and are all different ($($f9Names[0]))"

try {
	# b) WritePipeName: a missing key is not created; a protected key gets the value; a key that another account may change or owns gets nothing.
	Set-F9Key -Missing
	$write = Invoke-F9Write 'SelfX.Service.0123456789abcdef0123456789abcdef'
	$missingKey = $f9Hkcu.OpenSubKey($f9Key, $false)
	Assert-True ($write.Problem -ceq 'the key is missing' -and -not $write.Unsafe -and $null -eq $missingKey) "F9 key: a missing key is a problem without 4020 and is not created ($($write.Problem))"
	if ($missingKey) { $missingKey.Dispose() }
	Set-F9Key
	$write = Invoke-F9Write 'SelfX.Service.0123456789abcdef0123456789abcdef'
	$valueKind = $null
	$checkKey = $f9Hkcu.OpenSubKey($f9Key, $false)
	try { $valueKind = $checkKey.GetValueKind('PipeName') } finally { $checkKey.Dispose() }
	Assert-True ($write.Problem -eq '' -and -not $write.Unsafe -and (Get-F9Value) -ceq 'SelfX.Service.0123456789abcdef0123456789abcdef' -and $valueKind -eq [Microsoft.Win32.RegistryValueKind]::String) "F9 key: a protected key gets the name as REG_SZ ($($write.Problem))"
	foreach ($unsafe in @(@('S-1-5-32-545', 'SetValue'), @('S-1-5-11', 'FullControl'), @('S-1-1-0', 'CreateSubKey'), @('S-1-5-32-545', 'ChangePermissions'))) {
		Set-F9Key -Extra @{ $unsafe[0] = $unsafe[1] } -Value 'before'
		$write = Invoke-F9Write 'SelfX.Service.0123456789abcdef0123456789abcdef'
		Assert-True ($write.Unsafe -and $write.Problem -ceq "the key can be changed by $($unsafe[0])" -and (Get-F9Value) -ceq 'before') "F9 key: $($unsafe[0]) with $($unsafe[1]) makes the key unsafe, nothing is written ($($write.Problem))"
	}
	Set-F9Key -Value 'before'
	$write = Invoke-F9Write 'SelfX.Service.0123456789abcdef0123456789abcdef' ([string[]]@('S-1-5-18', 'S-1-5-32-544'))
	# Run elevated (CI), the test key is owned by Administrators and the rule of the own account is the reason; otherwise the owner is.
	Assert-True ($write.Unsafe -and $write.Problem -match '^the key (is owned by|can be changed by) S-1-' -and (Get-F9Value) -ceq 'before') "F9 key: a key of a normal account is unsafe, nothing is written ($($write.Problem))"

	# c) PublishPipeName: an unsafe key gets nothing, one log line and 4020; a test instance without the test key (no Service Control
	# Manager, a test pipe name) writes nothing at all.
	Set-F9Key -Extra @{ 'S-1-5-32-545' = 'SetValue' } -Value 'before'
	$f9c = New-F9Service ('SelfX.F9Test.' + [guid]::NewGuid().ToString('N'))
	[SelfX.SelfXService].GetField('currentPipeName', $instanceFlags).SetValue($f9c.Service, 'SelfX.F9Test.0123456789abcdef0123456789abcdef')
	[void]$f9Publish.Invoke($f9c.Service, $null)
	$f9cEvents = Get-F9Events $f9c 4020
	Assert-True ((Get-F9Value) -ceq 'before' -and $f9cEvents.Count -eq 1 -and "$($f9cEvents[0][1])" -eq 'Warning' -and [string]$f9cEvents[0][2][0] -match 'does not publish its pipe name' -and (Get-F9Log $f9c) -match 'is not published in HKLM\\SOFTWARE\\SelfX\\Service \(the key can be changed by S-1-5-32-545\)') "F9 publish: an unsafe key gets nothing, a log line and one 4020 (events: $($f9cEvents.Count))"
	$f9n = New-F9Service ('SelfX.F9Test.' + [guid]::NewGuid().ToString('N')) -NoKey
	[void]$f9Publish.Invoke($f9n.Service, $null)
	Assert-True ((Get-F9Log $f9n) -notmatch 'published' -and (Get-F9Events $f9n 4020).Count -eq 0) 'F9 publish: a test instance (no Service Control Manager, a test pipe name) publishes nothing'

	# d) Another process holds the fixed name (with a stale fallback name of an earlier start in the key). The service serves on a new
	# fallback name, publishes it, logs it and writes 4001; a client of the fixed name reaches only the other process; the stop wakes the
	# own listener on the fallback name and never connects to the other process.
	$f9Pipe = 'SelfX.F9Test.' + [guid]::NewGuid().ToString('N')
	$f9Stale = $f9Pipe + '.' + ('0' * 32)
	Set-F9Key -Value $f9Stale
	$squatter = New-F9ServerPipe $f9Pipe 4
	$f9d = New-F9Service $f9Pipe
	$f9dStopped = $false
	try {
		$f9d.Service.StartListening()
		$published = Wait-F9Value $f9Stale
		Assert-True ($published -cmatch ('^' + [regex]::Escape($f9Pipe) + '\.[0-9a-f]{32}\z') -and $published -cne $f9Stale) "F9: with the fixed name held, the service publishes a new fallback name ('$published')"
		Assert-True ([string][SelfX.SelfXService].GetField('currentPipeName', $instanceFlags).GetValue($f9d.Service) -ceq $published) 'F9: the own instances use the published name'
		Assert-True ((Invoke-F9Request $published 'PING') -like 'PONG *') 'F9: the service answers on the fallback name'
		$f9dLog = Get-F9Log $f9d
		Assert-True ($f9dLog.Contains("is already in use by another process or cannot be created (UnauthorizedAccessException); the service accepts connections on the fallback name '$published'.") -and $f9dLog.Contains("The pipe name '$published' is published in HKLM\SOFTWARE\SelfX\Service (PipeName).")) 'F9: the log names the held fixed name, the fallback name and its publication'
		$f9dEvents = Get-F9Events $f9d 4001
		Assert-True ($f9dEvents.Count -eq 1 -and "$($f9dEvents[0][1])" -eq 'Error' -and [string]$f9dEvents[0][2][0] -match 'already in use by another process; the service accepts connections on a fallback name' -and [string]$f9dEvents[0][2][0] -notmatch [regex]::Escape($published)) "F9: one 4001 with the fallback (fixed text, without the name; got $($f9dEvents.Count))"
		$squatWait = $squatter.WaitForConnectionAsync()
		$watch = [Diagnostics.Stopwatch]::StartNew()
		$f9d.Service.StopListening()
		$f9dStopped = $true
		$listenerThread = [SelfX.SelfXService].GetField('listener', $instanceFlags).GetValue($f9d.Service)
		Assert-True ($watch.ElapsedMilliseconds -lt 5000 -and $null -ne $listenerThread -and -not $listenerThread.IsAlive) "F9: the stop wakes the listener on the fallback name ($($watch.ElapsedMilliseconds) ms)"
		Start-Sleep -Milliseconds 300
		Assert-True (-not $squatWait.IsCompleted) 'F9: the stop never connects to the pipe of the other process'
		$fixedClient = New-Object System.IO.Pipes.NamedPipeClientStream('.', $f9Pipe, [System.IO.Pipes.PipeDirection]::InOut, [System.IO.Pipes.PipeOptions]::None, [System.Security.Principal.TokenImpersonationLevel]::Identification)
		try { $fixedClient.Connect(2000) } catch { Write-Verbose "F9: no connection to the fixed name ($($_.Exception.GetType().Name))." }
		Assert-True ($squatWait.Wait(3000)) 'F9: a client of the fixed name reaches the other process (the window of an older version; the client of this version checks the server)'
		$fixedClient.Dispose()
	}
	finally {
		if (-not $f9dStopped) { try { $f9d.Service.StopListening() } catch { Write-Verbose "F9: stop failed ($($_.Exception.GetType().Name))." } }
		$squatter.Dispose()
	}

	# e) The fixed name is free: the service uses it, publishes it in place of a stale fallback name, and writes no 4001.
	$f9Free = 'SelfX.F9Test.' + [guid]::NewGuid().ToString('N')
	Set-F9Key -Value ($f9Free + '.' + ('a' * 32))
	$f9e = New-F9Service $f9Free
	try {
		$f9e.Service.StartListening()
		$published = Wait-F9Value ($f9Free + '.' + ('a' * 32))
		Assert-True ($published -ceq $f9Free -and (Invoke-F9Request $f9Free 'PING') -like 'PONG *' -and (Get-F9Events $f9e 4001).Count -eq 0) "F9: with the fixed name free, the service uses it and replaces a stale fallback name by it ('$published')"
	}
	finally { try { $f9e.Service.StopListening() } catch { Write-Verbose "F9: stop failed ($($_.Exception.GetType().Name))." } }

	# f) The key that Install.ps1 creates (Set-SelfXServiceKey, here below HKCU with the test account as owner and writer) is accepted by the
	# service and read by the client (Get-SelfXPublishedPipeName).
	$f9InstallAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$null, [ref]$null)
	foreach ($name in 'Test-SelfXServiceKeyState', 'Set-SelfXServiceKey') {
		$definition = $f9InstallAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
		Assert-True ($null -ne $definition) "F9: Install.ps1 defines $name"
		if ($definition) { . ([scriptblock]::Create($definition.Extent.Text)) }
	}
	Set-F9Key -Missing
	$created = Set-SelfXServiceKey -Hive CurrentUser -SubKey $f9Key -OwnerSid $currentSid -FullControlSids $f9Writers
	$write = Invoke-F9Write 'SelfX.Service.0123456789abcdef0123456789abcdef'
	$read = Get-SelfXPublishedPipeName -Hive CurrentUser -KeyPath $f9Key -WriterSids $f9Writers
	Assert-True ($created -eq 'created' -and $write.Problem -eq '' -and $read -ceq 'SelfX.Service.0123456789abcdef0123456789abcdef') "F9: the key of Install.ps1 is written by the service and read by the client ($created, '$($write.Problem)', '$read')"
}
finally {
	try { $f9Hkcu.DeleteSubKeyTree($f9Root, $false) } catch { Write-Verbose "F9: test key not removed ($($_.Exception.GetType().Name))." }
	$f9Hkcu.Dispose()
}

# g) The wake-up of StopListening with the impersonation level Anonymous: a pipe under the name of the listener (here a test pipe and a test
# instance that was not started) can impersonate the service only as the anonymous token, never as its account. Control: the same pipe with
# a client of the level Impersonation gets the token of the account, so the check would see it.
function Test-F9Impersonation($Server) {
	$seen = @{ Ran = $false; Sid = ''; Level = ''; Refused = $false }
	try {
		$Server.RunAsClient({
				$seen.Ran = $true
				try {
					$identity = [Security.Principal.WindowsIdentity]::GetCurrent($true)
					if ($identity) { $seen.Sid = "$($identity.User.Value)"; $seen.Level = "$($identity.ImpersonationLevel)"; $identity.Dispose() }
				}
				catch [System.Security.SecurityException] { $seen.Refused = $true }
			})
	}
	catch { Write-Verbose "F9: no impersonation ($($_.Exception.GetType().Name))." }
	return [pscustomobject]$seen
}
$f9Control = 'SelfX.F9Wake.' + [guid]::NewGuid().ToString('N')
$controlServer = New-F9ServerPipe $f9Control
try {
	$controlWait = $controlServer.WaitForConnectionAsync()
	$controlClient = New-Object System.IO.Pipes.NamedPipeClientStream('.', $f9Control, [System.IO.Pipes.PipeDirection]::InOut, [System.IO.Pipes.PipeOptions]::None, [System.Security.Principal.TokenImpersonationLevel]::Impersonation)
	$controlClient.Connect(2000); $controlClient.Dispose()
	[void]$controlWait.Wait(3000)
	$control = Test-F9Impersonation $controlServer
	Assert-True ($control.Ran -and $control.Sid -ceq $currentSid -and $control.Level -eq 'Impersonation') "F9 control: a client of the level Impersonation lets the pipe act as its account ($($control.Sid), $($control.Level))"
}
finally { $controlServer.Dispose() }
$f9Wake = 'SelfX.F9Wake.' + [guid]::NewGuid().ToString('N')
$wakeServer = New-F9ServerPipe $f9Wake
try {
	$wakeService = (New-F9Service ('SelfX.F9Unused.' + [guid]::NewGuid().ToString('N')) -NoKey).Service
	[SelfX.SelfXService].GetField('currentPipeName', $instanceFlags).SetValue($wakeService, $f9Wake)
	[SelfX.SelfXService].GetField('firstPipeInstanceCreated', $instanceFlags).SetValue($wakeService, $true)
	$wakeWait = $wakeServer.WaitForConnectionAsync()
	$wakeService.StopListening()
	Assert-True ($wakeWait.Wait(3000)) 'F9: StopListening connects to the current name of the listener (currentPipeName)'
	$wake = Test-F9Impersonation $wakeServer
	Assert-True ($wake.Ran -and $wake.Refused -and $wake.Sid -eq '' -and $wake.Level -eq '') "F9: the wake-up client allows only the anonymous token, never the account of the service (ran $($wake.Ran), sid '$($wake.Sid)', level '$($wake.Level)')"
}
finally { $wakeServer.Dispose() }

$service = New-Object SelfX.SelfXService($pipeName, $logDirectory)
$silent = New-Object System.Collections.Generic.List[object]
try {
	$service.StartListening()
	Start-Sleep -Milliseconds 500

	# 1. Basic answer.
	Assert-True ((Invoke-TestRequest 'PING') -like 'PONG *') 'PING answers PONG'

	# 2. A5: 8 silent connections of this user, the 9th is refused before anything is read.
	for ($i = 0; $i -lt 8; $i++) { $silent.Add((New-TestClient)) }
	Start-Sleep -Milliseconds 300
	$refused = Invoke-TestRequest 'PING' 2000
	Assert-True ($refused -notlike 'PONG*') "A 9th connection of the same user is refused while 8 are open (answer: '$refused')"

	# 3. A4: the service closes the silent connections after the read deadline (5 s plus grace).
	$closed = 0
	foreach ($client in $silent) {
		if ((Read-TestAnswer $client 9000) -ne $null) { $closed++ }
	}
	Assert-True ($closed -eq 8) "The service closes silent connections after the deadline ($closed of 8 closed)"
	foreach ($client in $silent) { $client.Dispose() }
	$silent.Clear()
	Start-Sleep -Milliseconds 300
	$watch = [Diagnostics.Stopwatch]::StartNew()
	$answer = Invoke-TestRequest 'PING' 2000
	Assert-True (($answer -like 'PONG *') -and $watch.ElapsedMilliseconds -lt 2000) "PING answers within 2 s after the silent connections ended (answer: '$answer')"

	# 4. A4: sending slowly does not extend the deadline (line end after 5.5 s).
	$slow = New-TestClient
	try {
		Send-TestBytes $slow 'PI'
		Start-Sleep -Milliseconds 2500
		Send-TestBytes $slow 'N'
		Start-Sleep -Milliseconds 3000
		try { Send-TestBytes $slow "G`n" } catch { }
		$slowAnswer = Read-TestAnswer $slow 4000
	}
	finally { $slow.Dispose() }
	Assert-True ($slowAnswer -notlike 'PONG*') "A request sent slowly over more than 5 s is not answered (answer: '$slowAnswer')"

	# 5. An oversized request without a line end is cut at 512 bytes and rejected.
	$big = New-TestClient
	try {
		Send-TestBytes $big ('PING' + ('A' * 2000))
		$bigAnswer = Read-TestAnswer $big 8000
	}
	finally { $big.Dispose() }
	Assert-True (($bigAnswer -ne $null) -and ($bigAnswer -notlike 'PONG*')) "An oversized request is rejected (answer: '$bigAnswer')"

	# 5b. F10: a client at the impersonation level Anonymous. The service cannot read its SID, so it gets nothing but PING and STATUS (R36);
	#     before, it got the shared key "user:unknown" next to its own SID and could take the run slot again under it. The window connects
	#     at the level Identification (SelfXServiceClient.ps1), at which the service reads the SID (R10 for an unknown command, not R36).
	[SelfX.SelfXService].GetField('rejectedWindowStart', $instanceFlags).SetValue($service, [datetime]::UtcNow)
	[SelfX.SelfXService].GetField('rejectedInWindow', $instanceFlags).SetValue($service, 0)
	$anonymousLog = Join-Path $logDirectory 'SelfXService.Requests.log'
	$anonymousFrom = if (Test-Path -LiteralPath $anonymousLog) { [IO.File]::ReadAllText($anonymousLog).Length } else { 0 }
	$anonymousAnswers = @{}
	foreach ($request in @('RUN Unknown_F10.ps1', 'HEALTH', 'PING', 'STATUS')) {
		$anonymous = New-Object System.IO.Pipes.NamedPipeClientStream('.', $pipeName, [System.IO.Pipes.PipeDirection]::InOut,
			[System.IO.Pipes.PipeOptions]::Asynchronous, [System.Security.Principal.TokenImpersonationLevel]::Anonymous)
		try {
			$anonymous.Connect(3000)
			Send-TestBytes $anonymous ($request + "`n")
			$anonymousAnswers[$request] = Read-TestAnswer $anonymous 5000
		}
		catch { $anonymousAnswers[$request] = 'EXCEPTION ' + $_.Exception.GetType().Name }
		finally { $anonymous.Dispose() }
	}
	$identifiedAnswer = Invoke-TestRequest 'NOPE_F10'
	$anonymousAdded = [IO.File]::ReadAllText($anonymousLog).Substring($anonymousFrom)
	Assert-True ($anonymousAnswers['RUN Unknown_F10.ps1'] -ceq 'ERROR Action is not allowed' -and $anonymousAnswers['HEALTH'] -ceq 'ERROR Action is not allowed') "F10: RUN and HEALTH of an Anonymous client are refused (RUN '$($anonymousAnswers['RUN Unknown_F10.ps1'])', HEALTH '$($anonymousAnswers['HEALTH'])')"
	Assert-True (([regex]::Matches($anonymousAdded, '\[R36\] Rejected request from a caller without a readable SID')).Count -eq 2) "F10: both refusals of the Anonymous client are logged with R36 ($(([regex]::Matches($anonymousAdded, '\[R36\] ')).Count))"
	Assert-True ($anonymousAnswers['PING'] -like 'PONG *' -and ($anonymousAnswers['STATUS'] -like 'STATUS *' -or $anonymousAnswers['STATUS'] -ceq 'UNAVAILABLE TerminalServer')) "F10: PING and STATUS still answer an Anonymous client (PING '$($anonymousAnswers['PING'])', STATUS '$("$($anonymousAnswers['STATUS'])".Split(' ')[0])')"
	Assert-True ($identifiedAnswer -ceq 'ERROR Unknown command' -and $anonymousAdded -match '\[R10\] Rejected unknown command from ' -and ([regex]::Matches($anonymousAdded, '\[R36\] ')).Count -eq 2) "F10: a client at the level Identification (as the window) is identified: R10, not R36 ('$identifiedAnswer')"

	# 6. The service still works.
	Assert-True ((Invoke-TestRequest 'PING') -like 'PONG *') 'PING answers PONG at the end'
}
finally {
	foreach ($client in $silent) { try { $client.Dispose() } catch { } }
	try { $service.StopListening() } catch { }
	Remove-Item -LiteralPath $dataRoot -Recurse -Force -ErrorAction SilentlyContinue
}

# R6b-R2: event 4013 after a restart. The service records what it reported in Cache\Health.reported.json (Id, Name, Status) and takes only
# that file over at the start, when it is at most 24 hours old. The status cache Health.json is not used: the script writes it before the
# service reports, so an error in it may never have been reported. Every case gets its own window of the event limit (Use-NewEventWindow).
$seedMethod = [SelfX.SelfXService].GetMethod('SeedReportedHealthRows', $instanceFlags)
$seedMethodNew = $null -ne $seedMethod
# Red proof before R6b-R2: the earlier seed from the status cache (SeedHealthRowsFromCache) stands in, so the cases show the old behaviour.
if ($null -eq $seedMethod) { $seedMethod = [SelfX.SelfXService].GetMethod('SeedHealthRowsFromCache', $instanceFlags) }
$seedCache = [SelfX.SelfXService].GetField('cacheFile', $instanceFlags).GetValue($evService)
$reportedField = [SelfX.SelfXService].GetField('healthReportedFile', $instanceFlags)
$seedReported = if ($null -ne $reportedField) { [string]$reportedField.GetValue($evService) } else { Join-Path (Split-Path -Parent $seedCache) 'Health.reported.json' }
$seedRows = [SelfX.SelfXService].GetField('healthRowStatus', $instanceFlags).GetValue($evService)
$seedSafe = [SelfX.SelfXService].GetField('dataFolderSafe', $instanceFlags)
$script:r2Clock = [datetime]::new(2031, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
function Use-NewEventWindow { $script:r2Clock = $script:r2Clock.AddHours(1); $evClock.SetValue($evService, [Nullable[datetime]]$script:r2Clock); Clear-TestEvents }
# A restart of the service: the table of the rows is empty, then the service seeds it as at its start.
function Invoke-HealthRestart { $seedRows.Clear(); if ($null -eq $seedMethod) { return 0 }; return [int]$seedMethod.Invoke($evService, @()) }
function Remove-SeedFile([string]$Path) { if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force } }
function Get-ReportedRows { if (-not (Test-Path -LiteralPath $seedReported -PathType Leaf)) { return @() }; return @([IO.File]::ReadAllText($seedReported) | ConvertFrom-Json) }
$utf8 = New-Object Text.UTF8Encoding($false)
New-Item -ItemType Directory -Path (Split-Path -Parent $seedCache) -Force | Out-Null
Assert-True $seedMethodNew 'R6b-R2: the service has SeedReportedHealthRows'
Assert-True ($seedReported -like '*\Cache\Health.reported.json') "R6b-R2: the file is Cache\Health.reported.json next to the status cache ($seedReported)"
$cacheJson = '[{"Id":"Services","Name":"Spooler","Status":"Error","Detail":"SECRET-DETAIL-1"},{"Id":"Disk","Name":"C:","Status":"OK","Detail":"SECRET-DETAIL-2"}]'
# 1. After a run the file exists and holds Id, Name and Status of every row, never a detail.
Remove-SeedFile $seedReported; Remove-SeedFile $seedCache
$null = Invoke-HealthRestart; Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
$reportedText = if (Test-Path -LiteralPath $seedReported) { [IO.File]::ReadAllText($seedReported) } else { '' }
Assert-True ($reportedText.Length -gt 0) 'R6b-R2: a run writes Health.reported.json'
Assert-True ($reportedText -notmatch 'SECRET' -and $reportedText -notmatch 'Detail') "R6b-R2: Health.reported.json holds no detail text ($reportedText)"
$rows = @(Get-ReportedRows)
Assert-True ($rows.Count -eq 2 -and @($rows | Where-Object { $_.Id -ceq 'Services' -and $_.Name -ceq 'Spooler' -and $_.Status -ceq 'Error' }).Count -eq 1) "R6b-R2: the file lists every row with its status ($reportedText)"
Assert-True (@($rows | ForEach-Object { @($_.PSObject.Properties.Name) -join ',' } | Sort-Object -Unique) -join ';' -ceq 'Id,Name,Status') 'R6b-R2: a row of the file has only Id, Name and Status'
Assert-True (-not (Test-Path -LiteralPath ($seedReported + '.tmp'))) 'R6b-R2: no temporary file is left'
# 2. Restart: a reported error is not reported again; a row that changed since is reported once with its previous status.
Assert-True ((Invoke-HealthRestart) -eq 2) 'R6b-R2: after a restart two rows are taken over from Health.reported.json'
Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
Assert-True (@(Get-TestEvents 4013).Count -eq 0) 'R6b-R2: after a restart a reported error is not reported again (no 4013)'
Assert-True (($null -eq $seedMethod) -or [int]$seedMethod.Invoke($evService, @()) -eq 0) 'R6b-R2: rows that are known are not seeded a second time'
$changedJson = '[{"Id":"Services","Name":"Spooler","Status":"Error","Detail":"x"},{"Id":"Disk","Name":"C:","Status":"Error","Detail":"z"}]'
$null = $reportChanges.Invoke($evService, [object[]]@($changedJson))
$seedEvents = @(Get-TestEvents 4013)
Assert-True ($seedEvents.Count -eq 1 -and [string]$seedEvents[0][2][1] -ceq 'Disk' -and [string]$seedEvents[0][2][3] -ceq 'OK') "R6b-R2: a row that changed to Error since then is reported once with its previous status ($($seedEvents.Count) event(s))"
# 3. The service stopped between the status cache and the event: Health.json lists the error, Health.reported.json does not. After the
# restart the error is reported (before R6b-R2 the status cache seeded the table and the error was never reported).
[IO.File]::WriteAllText($seedCache, $cacheJson, $utf8)
Remove-SeedFile $seedReported
Assert-True ((Invoke-HealthRestart) -eq 0) 'R6b-R2: without Health.reported.json nothing is seeded, also when Health.json lists an error'
Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
Assert-True (@(Get-TestEvents 4013).Count -eq 1) "R6b-R2: an error in Health.json that was never reported is reported after the restart (got $(@(Get-TestEvents 4013).Count))"
Remove-SeedFile $seedCache
# 4. A file older than 24 hours is not taken over: the first run reports the known error again.
if (Test-Path -LiteralPath $seedReported -PathType Leaf) { [IO.File]::SetLastWriteTimeUtc($seedReported, [datetime]::UtcNow.AddHours(-25)) }
Assert-True ((Invoke-HealthRestart) -eq 0) 'R6b-R2: a file of 25 hours is not taken over'
Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
Assert-True (@(Get-TestEvents 4013).Count -eq 1) "R6b-R2: after a restart with a 25 hours old file the error is reported again (got $(@(Get-TestEvents 4013).Count))"
if (Test-Path -LiteralPath $seedReported -PathType Leaf) { [IO.File]::SetLastWriteTimeUtc($seedReported, [datetime]::UtcNow.AddHours(2)) }
Assert-True ((Invoke-HealthRestart) -eq 0) 'R6b-R2: a file with a time in the future is not taken over'
# 5. An event left out by the rate limit does not count as reported: 21 rows change to Error at once, 20 events are written, the 21st row
# is not in the file as Error and is reported after the restart.
$limitRows = for ($i = 1; $i -le 21; $i++) { '{"Id":"Services","Name":"S' + $i.ToString('00') + '","Status":"Error"}' }
$limitJson = '[' + ($limitRows -join ',') + ']'
Remove-SeedFile $seedReported
$null = Invoke-HealthRestart; Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($limitJson))
Assert-True (@(Get-TestEvents 4013).Count -eq 20) "R6b-R2: the rate limit writes 20 of 21 events (got $(@(Get-TestEvents 4013).Count))"
$limitedName = @('S01', 'S02', 'S03', 'S04', 'S05', 'S06', 'S07', 'S08', 'S09', 'S10', 'S11', 'S12', 'S13', 'S14', 'S15', 'S16', 'S17', 'S18', 'S19', 'S20', 'S21') | Where-Object { $n = $_; @(Get-TestEvents 4013 | Where-Object { [string]$_[2][2] -ceq $n }).Count -eq 0 }
Assert-True (@($limitedName).Count -eq 1) "R6b-R2: exactly one row was left out by the rate limit ($(@($limitedName) -join ','))"
Assert-True (@(Get-ReportedRows | Where-Object { $_.Name -ceq "$limitedName" -and $_.Status -ceq 'Error' }).Count -eq 0) 'R6b-R2: the row whose event was left out is not recorded as reported'
$null = Invoke-HealthRestart; Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($limitJson))
$afterLimit = @(Get-TestEvents 4013)
Assert-True ($afterLimit.Count -eq 1 -and [string]$afterLimit[0][2][2] -ceq "$limitedName") "R6b-R2: after the restart exactly the row that was left out is reported ($($afterLimit.Count) event(s))"
# 6. Negative: a corrupt, empty or oversized file, an unsafe data folder and a link or folder in place of the file seed nothing; the first
# run then reports the known error. A run with an unsafe data folder writes no file.
$null = Invoke-HealthRestart; Use-NewEventWindow
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
$maxCache = [int]([SelfX.SelfXService].GetField('MaxCacheLength', $staticFlags).GetValue($null))
foreach ($bad in @('{not json', '', ('[' + (' ' * $maxCache) + ']'))) {
	[IO.File]::WriteAllText($seedReported, $bad, $utf8)
	$label = if ($bad.Length -gt 20) { "$($bad.Length) bytes" } else { "'$bad'" }
	Assert-True ((Invoke-HealthRestart) -eq 0) "R6b-R2: a file with $label seeds nothing"
}
$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
$seedSafe.SetValue($evService, $false)
try {
	Assert-True ((Invoke-HealthRestart) -eq 0) 'R6b-R2: a data folder that failed the safety check seeds nothing (a normal user cannot hide 4013 through it)'
	Remove-SeedFile $seedReported
	$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
	Assert-True (-not (Test-Path -LiteralPath $seedReported)) 'R6b-R2: with an unsafe data folder no file is written'
}
finally { $seedSafe.SetValue($evService, $true) }
$linkTarget = Join-Path $dataRoot ('ReportedTarget-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $linkTarget -Force | Out-Null
Remove-SeedFile $seedReported
$null = New-Item -ItemType Junction -Path $seedReported -Target $linkTarget
try {
	Assert-True ((Invoke-HealthRestart) -eq 0) 'R6b-R2: a link in place of the file seeds nothing'
	Use-NewEventWindow
	$null = $reportChanges.Invoke($evService, [object[]]@($cacheJson))
	Assert-True (@(Get-TestEvents 4013).Count -eq 1) 'R6b-R2: with a link in place of the file the first run reports the known error'
	Assert-True (@(Get-ChildItem -LiteralPath $linkTarget -Force).Count -eq 0 -and ((Get-Item -LiteralPath $seedReported -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) 'R6b-R2: nothing is written through a link in place of the file'
}
finally { [IO.Directory]::Delete($seedReported); Remove-Item -LiteralPath $linkTarget -Recurse -Force -ErrorAction SilentlyContinue }
$seedRows.Clear(); Remove-SeedFile $seedReported; Remove-SeedFile $seedCache; Clear-TestEvents
Assert-True ($sourceText -match 'VerifyDataFolder\(\);[\s\S]{0,400}SeedReportedHealthRows\(\);[\s\S]{0,400}listener = new Thread\(ListenLoop\)') 'R6b-R2: the table is seeded at the start, before the listener and the first run'
Assert-True ($sourceText -notmatch 'TimeSpan\.FromDays\(3650\)') 'R6b-R2: no status file is read without an age limit'

# --- Events 4024 (a Windows update failed repeatedly) and 4025 (Secure Boot certificates of 2023 not in place): from the fields FailedUpdates
# and Certificates of the health answer, only on a change, kept over a restart in Cache\Windows.reported.json. ---
function Assert-Equal($Actual, $Expected, $Message) { Assert-True ([string]$Actual -ceq [string]$Expected) "$Message (got '$Actual')" }
$winReport = [SelfX.SelfXService].GetMethod('ReportWindowsProblems', $instanceFlags)
$winSeed = [SelfX.SelfXService].GetMethod('SeedReportedWindowsStates', $instanceFlags)
$winStates = [SelfX.SelfXService].GetField('windowsStates', $instanceFlags).GetValue($evService)
$winFile = [string][SelfX.SelfXService].GetField('windowsReportedFile', $instanceFlags).GetValue($evService)
$winId = 'aaaaaaaa-1111-4222-8333-444444444444'
$winId2 = 'bbbbbbbb-1111-4222-8333-444444444444'
function Get-WinUpdate([string]$Id, [string]$Kb, [string]$Code, [string]$Failures) { return '{"Id":"' + $Id + '","Kb":"' + $Kb + '","Code":"' + $Code + '","Failures":' + $Failures + '}' }
function Get-WinJson([string]$Updates, [string]$Certificates) {
	# Each row in parentheses: the comma binds stronger than +.
	$rows = @(('{"Id":"Updates","Name":"","Status":"Pending","Detail":"SECRET-TITLE"' + $(if ($Updates) { ',"FailedUpdates":' + $Updates }) + '}'),
		('{"Id":"SecureBoot","Name":"","Status":"Pending","Detail":"SECRET-DETAIL"' + $(if ($Certificates) { ',"Certificates":' + $Certificates }) + '}'))
	return '[' + ($rows -join ',') + ']'
}
# One health run in its own window of the event limit. Returns the fields of the events of one ID, joined with '|'.
function Invoke-WinReport([string]$Json) { Use-NewEventWindow; $null = $winReport.Invoke($evService, [object[]]@($Json)) }
function Get-WinFields([int]$Id) { return @(Get-TestEvents $Id | ForEach-Object { @($_[2] | Select-Object -Skip 1) -join '|' }) }
function Invoke-WinRestart { $winStates.Clear(); return [int]$winSeed.Invoke($evService, @()) }
$winNotStarted = '{"Status":"NotStarted","Code":"0x00000000","ErrorEvent":0}'
$winFailed = '{"Status":"InProgress","Code":"0x80070002","ErrorEvent":1795}'
$winUpdated = '{"Status":"Updated","Code":"0x00000000","ErrorEvent":0}'
$winKb = Get-WinUpdate $winId 'KB5143579' '0x800F081F' '3'
Assert-True ($sourceText -match 'ReportAppFailures\(\);\s*// Events 4024[^\n]*\n\s*ReportWindowsProblems\(text\);') '4024/4025: written after a successful health run'
Assert-True ($winFile -like '*\Cache\Windows.reported.json') "4024/4025: the file is Cache\Windows.reported.json ($winFile)"
Remove-SeedFile $winFile
$seedSafe.SetValue($evService, $true)
try {
	Assert-True ((Invoke-WinRestart) -eq 0) '4024/4025: without the file nothing is seeded'
	Invoke-WinReport (Get-WinJson "[$winKb]" $winNotStarted)
	Assert-Equal ((Get-WinFields 4024) -join ';') "KB5143579|0x800F081F|3|$winId" '4024: KB number, error code, attempts, update ID'
	Assert-Equal ((Get-WinFields 4025) -join ';') 'NotStarted|-|-|-' '4025: status, no error, no event of Windows, no previous status'
	Assert-True (@(@(Get-TestEvents 4024) + @(Get-TestEvents 4025) | Where-Object { "$($_[1])" -ne 'Warning' }).Count -eq 0) '4024/4025: both are warnings'
	Assert-True (-not ((@(@(Get-TestEvents 4024) + @(Get-TestEvents 4025) | ForEach-Object { @($_[2]) }) -join '|') -match 'SECRET')) '4024/4025: no title and no detail text in an event'
	# The same state again, more attempts with the same error, and a run without the fields (check failed or switched off): no event, nothing forgotten.
	Invoke-WinReport (Get-WinJson "[$(Get-WinUpdate $winId 'KB5143579' '0x800F081F' '4')]" $winNotStarted)
	Assert-Equal (@(Get-TestEvents 4024).Count + @(Get-TestEvents 4025).Count) 0 '4024/4025: the same state is not written again'
	Invoke-WinReport (Get-WinJson '' '')
	Invoke-WinReport '[{"Id":"Disk","Name":"C:","Status":"OK"}]'
	Invoke-WinReport '{not json'
	Invoke-WinReport (Get-WinJson "[$winKb]" $winNotStarted)
	Assert-Equal (@(Get-TestEvents 4024).Count + @(Get-TestEvents 4025).Count) 0 '4024/4025: a run without the fields forgets nothing'
	# Changes: another error code, a second update without a KB number, the certificates with an error.
	Invoke-WinReport (Get-WinJson "[$(Get-WinUpdate $winId 'KB5143579' '0x80070002' '5'),$(Get-WinUpdate $winId2 '' '0x80240017' '2')]" $winFailed)
	Assert-Equal ((Get-WinFields 4024) -join ';') "KB5143579|0x80070002|5|$winId;-|0x80240017|2|$winId2" '4024: another error code and a new update are written'
	Assert-Equal ((Get-WinFields 4025) -join ';') 'InProgress|0x80070002|1795|NotStarted' '4025: a change is written with error code, event of Windows and previous status'
	# The file: Id and State only. After a restart nothing is written again.
	$winText = [IO.File]::ReadAllText($winFile)
	Assert-Equal $winText ('[{"Id":"SecureBoot","State":"InProgress 0x80070002"},{"Id":"' + $winId + '","State":"0x800F081F 0x80070002"},{"Id":"' + $winId2 + '","State":"0x80240017"}]') '4024/4025: content of Windows.reported.json'
	Assert-True ((Invoke-WinRestart) -eq 3) '4024/4025: the reported states are taken over at the start'
	Assert-True ([int]$winSeed.Invoke($evService, @()) -eq 0) '4024/4025: known states are not seeded a second time'
	Invoke-WinReport (Get-WinJson "[$(Get-WinUpdate $winId 'KB5143579' '0x80070002' '5'),$(Get-WinUpdate $winId2 '' '0x80240017' '2')]" $winFailed)
	Assert-Equal (@(Get-TestEvents 4024).Count + @(Get-TestEvents 4025).Count) 0 '4024/4025: after a restart the same state is not written again'
	# Two error codes in turn: a code that was reported is not written again. At most five codes per update.
	Invoke-WinReport (Get-WinJson "[$winKb]" $winFailed)
	Assert-Equal (@(Get-TestEvents 4024).Count) 0 '4024: an error code that was reported before is not written again'
	$winCodes = @(1..4 | ForEach-Object { Invoke-WinReport (Get-WinJson "[$(Get-WinUpdate $winId 'KB5143579' "0x8007000$($_ + 2)" '6')]" ''); @(Get-TestEvents 4024).Count })
	Assert-Equal ($winCodes -join ',') '1,1,1,0' '4024: at most five error codes per update'
	Assert-True ((Invoke-WinRestart) -eq 2) '4024/4025: an update with five error codes is taken over'
	# Solved: no event. An update that fails again and certificates that are missing again are written again.
	Invoke-WinReport (Get-WinJson '[]' $winUpdated)
	Assert-Equal (@(Get-TestEvents 4024).Count + @(Get-TestEvents 4025).Count) 0 '4024/4025: an installed update and renewed certificates write nothing'
	Invoke-WinReport (Get-WinJson "[$winKb]" $winNotStarted)
	Assert-Equal "$((Get-WinFields 4024) -join ';')/$((Get-WinFields 4025) -join ';')" "KB5143579|0x800F081F|3|$winId/NotStarted|-|-|Updated" '4024/4025: a problem that comes back is written again'
	# Invalid values never reach an event.
	Invoke-WinReport (Get-WinJson '[]' $winUpdated)
	$winBad = @((Get-WinUpdate '..\\x' 'KB5143579' '0x800F081F' '3'), (Get-WinUpdate $winId.ToUpperInvariant() 'KB5143579' '0x800F081F' '3'), (Get-WinUpdate $winId 'KB5143579' '800F081F' '3'),
		(Get-WinUpdate $winId 'KB5143579' '0x800F081F' '0'), (Get-WinUpdate $winId 'KB5143579' '0x800F081F' '"3"'), '"text"', 'null')
	foreach ($bad in $winBad) { Invoke-WinReport (Get-WinJson "[$bad]" ''); Assert-Equal (@(Get-TestEvents 4024).Count) 0 "4024: an invalid entry is left out ($bad)" }
	Invoke-WinReport (Get-WinJson "[$(Get-WinUpdate $winId 'KB1; other text' '0x800F081F' '3')]" '')
	Assert-Equal ((Get-WinFields 4024) -join ';') "-|0x800F081F|3|$winId" '4024: a text that is not a KB number is not written'
	foreach ($bad in @('{"Status":"Other","Code":"0x00000000","ErrorEvent":0}', '{"Status":"NotStarted","Code":"0","ErrorEvent":0}', '{"Status":"NotStarted"}', '"NotStarted"', '[]')) {
		Invoke-WinReport (Get-WinJson '' $bad); Assert-Equal (@(Get-TestEvents 4025).Count) 0 "4025: an invalid state is not written ($bad)"
	}
	# More than 10 updates are ignored. An event that the rate limit left out comes with the next run.
	Invoke-WinReport (Get-WinJson '[]' '')
	$winMany = '[' + ((1..60 | ForEach-Object { Get-WinUpdate ('{0:x8}-dddd-4ddd-8ddd-dddddddddddd' -f $_) '' '0x800F081F' '2' }) -join ',') + ']'
	Use-NewEventWindow
	foreach ($code in '0x80070011', '0x80070012') { $null = $winReport.Invoke($evService, [object[]]@((Get-WinJson $winMany.Replace('0x800F081F', $code) ''))) }
	Assert-Equal (@(Get-TestEvents 4024).Count) 20 '4024: at most 10 updates in one run'
	$null = $winReport.Invoke($evService, [object[]]@((Get-WinJson $winMany '')))
	Assert-Equal (@(Get-TestEvents 4024).Count) 20 '4024: 20 events in one minute'
	$winCounts = @(1..2 | ForEach-Object { Invoke-WinReport (Get-WinJson $winMany ''); @(Get-TestEvents 4024).Count })
	Assert-Equal ($winCounts -join ',') '10,0' '4024: what the rate limit left out is written by the next run'
	Assert-True ((Invoke-WinRestart) -eq 11) '4024/4025: the largest file the service writes is taken over'
	# Negative: a file that is not as the service writes it, too old, from the future, in an unsafe folder or a link seeds nothing.
	$winGood = '[{"Id":"SecureBoot","State":"NotStarted 0x00000000"}]'
	$winTooMany = '[' + ((1..12 | ForEach-Object { '{"Id":"' + ('{0:x8}-dddd-4ddd-8ddd-dddddddddddd' -f $_) + '","State":"0x800F081F"}' }) -join ',') + ']'
	foreach ($bad in @('{not json', '', '{}', '["x"]', '[{"Id":"SecureBoot","State":"0x800F081F"}]', ('[{"Id":"' + $winId + '","State":"NotStarted 0x00000000"}]'), '[{"Id":"x","State":"0x800F081F"}]',
			'[{"Id":"SecureBoot","State":"Updated 0x00000000"},{"Id":"SecureBoot","State":"Updated 0x00000000"}]', $winTooMany)) {
		[IO.File]::WriteAllText($winFile, $bad, $utf8)
		Assert-True ((Invoke-WinRestart) -eq 0) "4024/4025: an invalid file seeds nothing ($($bad.Substring(0, [Math]::Min(60, $bad.Length))))"
	}
	[IO.File]::WriteAllText($winFile, $winGood, $utf8)
	Assert-True ((Invoke-WinRestart) -eq 1) '4024/4025: a valid file is taken over'
	foreach ($hours in -25, 2) { [IO.File]::SetLastWriteTimeUtc($winFile, [datetime]::UtcNow.AddHours($hours)); Assert-True ((Invoke-WinRestart) -eq 0) "4024/4025: a file with an age of $(-$hours) hours is not taken over" }
	[IO.File]::WriteAllText($winFile, $winGood, $utf8)
	$seedSafe.SetValue($evService, $false)
	Assert-True ((Invoke-WinRestart) -eq 0) '4024/4025: an unsafe data folder seeds nothing'
	Remove-SeedFile $winFile
	Invoke-WinReport (Get-WinJson '' $winNotStarted)
	Assert-True (@(Get-TestEvents 4025).Count -eq 1 -and -not (Test-Path -LiteralPath $winFile)) '4024/4025: with an unsafe data folder the event is written, the file is not'
	$seedSafe.SetValue($evService, $true)
	$winTarget = Join-Path $dataRoot ('WindowsTarget-' + [guid]::NewGuid().ToString('N'))
	New-Item -ItemType Directory -Path $winTarget -Force | Out-Null
	$null = New-Item -ItemType Junction -Path $winFile -Target $winTarget
	try {
		Assert-True ((Invoke-WinRestart) -eq 0) '4024/4025: a link in place of the file seeds nothing'
		Invoke-WinReport (Get-WinJson '' $winNotStarted)
		Assert-True (@(Get-ChildItem -LiteralPath $winTarget -Force).Count -eq 0) '4024/4025: nothing is written through a link'
	}
	finally { [IO.Directory]::Delete($winFile); Remove-Item -LiteralPath $winTarget -Recurse -Force -ErrorAction SilentlyContinue }
}
finally { $seedSafe.SetValue($evService, $true); $winStates.Clear(); Remove-SeedFile $winFile; Clear-TestEvents }

# --- R7 (Q2): Issues_List.xml, Health_Config.xml and Tool_Config.xml are read at most once per request; nothing is kept for the next one ---
$q2Root = Join-Path $dataRoot ('Q2-' + [guid]::NewGuid().ToString('N'))
$q2App = Join-Path $q2Root 'App'
$q2Config = Join-Path $q2Root 'Config'
$q2Logs = Join-Path $q2Root 'Data\Logs'
New-Item -ItemType Directory -Path (Join-Path $q2App 'Scripts_to_run'), $q2Config, $q2Logs -Force | Out-Null
foreach ($name in 'Q_Cat.ps1', 'Q_Rem.ps1') { Set-Content -LiteralPath (Join-Path $q2App "Scripts_to_run\$name") -Value 'exit 0' }
$q2Catalog = '<Actions><Quick_Solution><Action Id="Q_Cat"><Script>Q_Cat.ps1</Script><Context>System</Context><TerminalServer>Show</TerminalServer></Action></Quick_Solution></Actions>'
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value $q2Catalog
Set-Content -LiteralPath (Join-Path $q2Config 'Health_Config.xml') -Value '<HealthConfig><Remediations><Remediation Id="Disk" Name="C:" Script="Q_Rem.ps1" When="NotOK" TerminalServer="Show" /></Remediations></HealthConfig>'
Set-Content -LiteralPath (Join-Path $q2Config 'Tool_Config.xml') -Value '<GUI_Config><EventLog_CallerSid>False</EventLog_CallerSid><Service_FileCheck>Enforce</Service_FileCheck></GUI_Config>'
$q2Service = New-Object SelfX.SelfXService(('SelfX.Q2Test.' + [guid]::NewGuid().ToString('N')), $q2Logs)
[SelfX.SelfXService].GetField('installRoot', $instanceFlags).SetValue($q2Service, $q2App)
[SelfX.SelfXService].GetField('configRoot', $instanceFlags).SetValue($q2Service, $q2Config)
[SelfX.SelfXService].GetField('catalogPath', $instanceFlags).SetValue($q2Service, (Join-Path $q2Config 'Issues_List.xml'))
$terminalField.SetValue($q2Service, [Nullable[bool]]$false)
[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($q2Service, (New-Object 'System.Collections.Generic.List[object[]]'))
$q2Reads = [SelfX.SelfXService].GetField('settingsReadsForTest', $instanceFlags).GetValue($q2Service)
$q2Scope = [SelfX.SelfXService].GetField('requestSettings', $staticFlags)
Assert-True ($null -ne $q2Reads -and $null -ne $q2Scope) 'R7 (Q2): the service has the read counter and the scope of one request'
$script:q2Caller = 9000
function Invoke-Q2Request([string]$Request, [bool]$Admin = $false) {
	$script:q2Caller++
	$q2Reads.Clear()
	return [string]$processMethod.Invoke($q2Service, [object[]]@($Request, "TEST\q$script:q2Caller", "S-1-5-21-9-9-9-$script:q2Caller", $Admin, [long]-1))
}
function Get-Q2Reads([string]$Name) { $count = 0; [void]$q2Reads.TryGetValue($Name, [ref]$count); return $count }
# A repair with When="NotOK" for a normal user without a status cache: before R7 the catalog and Health_Config.xml were read twice each
# (TryGetSystemAction, IsRemediationNeeded). The answer is the same.
$answer = Invoke-Q2Request 'RUN Q_Rem.ps1'
Assert-True ($answer -ceq 'ERROR NotNeeded') "R7 (Q2): a NotOK repair without a cache is refused as before ($answer)"
Assert-True ((Get-Q2Reads 'Issues_List.xml') -eq 1 -and (Get-Q2Reads 'Health_Config.xml') -eq 1) "R7 (Q2): one request reads the catalog and Health_Config.xml once each ($(Get-Q2Reads 'Issues_List.xml'), $(Get-Q2Reads 'Health_Config.xml'))"
Assert-True ($null -eq $q2Scope.GetValue($null)) 'R7 (Q2): the files read by a request are dropped when it ends'
# A System action of the catalog that runs up to the file check of the start (the test layout has no trust anchor): every file once.
$answer = Invoke-Q2Request 'RUN Q_Cat.ps1'
Assert-True ($answer -like 'ERROR *' -and $answer -cne 'ERROR Action is not allowed' -and $answer -cne 'ERROR NotNeeded') "R7 (Q2): an allowed action goes on to the start as before ($answer)"
foreach ($name in 'Issues_List.xml', 'Health_Config.xml', 'Tool_Config.xml') { Assert-True ((Get-Q2Reads $name) -le 1) "R7 (Q2): RUN reads $name at most once ($(Get-Q2Reads $name))" }
# A new configuration counts at the next request: nothing is kept across requests.
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value $q2Catalog.Replace('<Context>System</Context>', '<Context>User</Context>')
Assert-True ((Invoke-Q2Request 'RUN Q_Cat.ps1') -ceq 'ERROR Action is not allowed') 'R7 (Q2): a catalog changed between two requests counts at the next request'
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value $q2Catalog
Assert-True ((Invoke-Q2Request 'RUN Q_Cat.ps1') -cne 'ERROR Action is not allowed') 'R7 (Q2): the catalog changed back counts at the next request again'
# Fail closed as before: a catalog that cannot be read ends the request with the error of the read (the connection answers
# "ERROR Internal error"); a missing Health_Config.xml means no repairs; an unreadable one ends the request too.
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value '<Actions><broken'
$thrown = $null
try { $null = Invoke-Q2Request 'RUN Q_Cat.ps1' } catch { $thrown = $_.Exception.GetBaseException() }
Assert-True ($thrown -is [System.Xml.XmlException] -and (Get-Q2Reads 'Issues_List.xml') -eq 1) "R7 (Q2): an unreadable catalog throws the error of the read, read once ($($thrown.GetType().Name))"
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value $q2Catalog
Remove-Item -LiteralPath (Join-Path $q2Config 'Health_Config.xml')
Assert-True ((Invoke-Q2Request 'RUN Q_Rem.ps1') -ceq 'ERROR Action is not allowed') 'R7 (Q2): without Health_Config.xml a repair is not a System action (as before)'
Assert-True ((Invoke-Q2Request 'RUN Q_Cat.ps1') -cne 'ERROR Action is not allowed') 'R7 (Q2): without Health_Config.xml a catalog action is still allowed (as before)'
Set-Content -LiteralPath (Join-Path $q2Config 'Health_Config.xml') -Value '<HealthConfig><broken'
$thrown = $null
try { $null = Invoke-Q2Request 'RUN Q_Cat.ps1' } catch { $thrown = $_.Exception.GetBaseException() }
Assert-True ($thrown -is [System.Xml.XmlException]) "R7 (Q2): an unreadable Health_Config.xml throws the error of the read (as before) ($($thrown.GetType().Name))"
# The admin path: the same reads, and IsRemediationNeeded is not asked (an elevated administrator is not restricted).
Set-Content -LiteralPath (Join-Path $q2Config 'Health_Config.xml') -Value '<HealthConfig><Remediations><Remediation Id="Disk" Name="C:" Script="Q_Rem.ps1" When="NotOK" TerminalServer="Show" /></Remediations></HealthConfig>'
$answer = Invoke-Q2Request 'RUN Q_Rem.ps1' $true
Assert-True ($answer -cne 'ERROR NotNeeded' -and $answer -cne 'ERROR Action is not allowed') "R7 (Q2): an elevated administrator starts the NotOK repair as before ($answer)"
# Outside a request (background check, housekeeping) every reader reads the file itself: two lookups, two reads.
$q2Reads.Clear()
$q2Lookup = [SelfX.SelfXService].GetMethod('TryGetSystemAction', $instanceFlags)
foreach ($i in 1, 2) { $null = $q2Lookup.Invoke($q2Service, [object[]]@('Q_Cat.ps1', 0, $false, $false)) }
Assert-True ((Get-Q2Reads 'Issues_List.xml') -eq 2) "R7 (Q2): outside a request nothing is kept ($(Get-Q2Reads 'Issues_List.xml') reads)"
# The readers of the three files in the service go through LoadSettingsDocument; no other reader of them parses the file itself.
Assert-True (([regex]::Matches($sourceText, 'XmlReader\.Create\(catalogPath')).Count -eq 0) 'R7 (Q2): the catalog is read only through LoadSettingsDocument'
Assert-True ($sourceText -match 'requestSettings = new Dictionary<string, SettingsRead>[\s\S]{0,200}return ProcessOneRequest\([\s\S]{0,120}finally[\s\S]{0,60}requestSettings = outer;') 'R7 (Q2): the scope of one request is set and removed around the whole request'
# The report of unknown Ids of BlockedActions keeps its result for the service: it reads the catalog itself, never the copy of a request
# (it can run inside a request: RunScript -> IsDebugActive -> ReportPolicy).
$q2PolicyReader = $sourceText.Substring($sourceText.IndexOf('XmlDocument LoadCatalogForPolicy()'))
$q2PolicyReader = $q2PolicyReader.Substring(0, $q2PolicyReader.IndexOf('XmlDocument LoadPolicyCatalog()'))
Assert-True ($q2PolicyReader.Contains('ReadSettingsFile(catalogPath)') -and -not $q2PolicyReader.Contains('LoadSettingsDocument(')) 'R7 (Q2): the report of unknown Ids reads the catalog itself (its result is kept across requests)'
$q2ReadType = [SelfX.SelfXService].GetNestedType('SettingsRead', [Reflection.BindingFlags]'NonPublic')
$q2Load = [SelfX.SelfXService].GetMethod('LoadSettingsDocument', $instanceFlags)
$q2Report = [SelfX.SelfXService].GetMethod('LoadCatalogForPolicy', $instanceFlags)
$q2CatalogPath = [string](Join-Path $q2Config 'Issues_List.xml')
$q2Reads.Clear()
$q2Scope.SetValue($null, [Activator]::CreateInstance([System.Collections.Generic.Dictionary`2].MakeGenericType([string], $q2ReadType), [object[]]@([StringComparer]::OrdinalIgnoreCase)))
try {
	$null = $q2Load.Invoke($q2Service, [object[]]@($q2CatalogPath, $false))
	$null = $q2Load.Invoke($q2Service, [object[]]@($q2CatalogPath, $false))
	Assert-True ((Get-Q2Reads 'Issues_List.xml') -eq 1) 'R7 (Q2): inside a request the catalog is read once'
	$null = $q2Report.Invoke($q2Service, @())
	Assert-True ((Get-Q2Reads 'Issues_List.xml') -eq 2) 'R7 (Q2): inside a request the report of unknown Ids still reads the file itself'
}
finally { $q2Scope.SetValue($null, $null) }

# --- R7-R: readers after the file check of a start read Tool_Config.xml themselves (ReportFileProblems, WriteInventory); a request
# that threw leaves no scope behind; HEALTH reads Tool_Config.xml at most once up to its first refusal ---
$q2ToolPath = [string](Join-Path $q2Config 'Tool_Config.xml')
$q2ToolEnforce = '<GUI_Config><EventLog_CallerSid>False</EventLog_CallerSid><Service_FileCheck>Enforce</Service_FileCheck></GUI_Config>'
$q2ToolAudit = $q2ToolEnforce.Replace('>Enforce<', '>Audit<')
$q2ReportProblems = [SelfX.SelfXService].GetMethod('ReportFileProblems', $instanceFlags)
$q2ReadTool = [SelfX.SelfXService].GetMethod('ReadToolConfigValue', $instanceFlags)
$q2AccessFromFile = [SelfX.SelfXService].GetMethod('ReadHealthAccessFromFile', $instanceFlags)
Assert-True ($null -ne $q2ReportProblems -and $null -ne $q2ReadTool) 'R7-R: the service has ReportFileProblems and ReadToolConfigValue'
function New-Q2Scope {
	$q2Scope.SetValue($null, [Activator]::CreateInstance([System.Collections.Generic.Dictionary`2].MakeGenericType([string], $q2ReadType), [object[]]@([StringComparer]::OrdinalIgnoreCase)))
}
function Invoke-Q2Report([string[]]$Problems) {
	# A list made with ::new() (New-Object would hand a PSObject to Invoke).
	$list = [System.Collections.Generic.List[string]]::new()
	foreach ($item in $Problems) { $list.Add($item) }
	$arguments = [object[]]::new(2)
	$arguments[0] = 'Q_Cat.ps1'
	$arguments[1] = $list
	return [bool]$q2ReportProblems.Invoke($q2Service, $arguments)
}
# The request read Tool_Config.xml before the check (HEALTH: TerminalServer_Health); the file says Audit when the check reports a script.
# Service_FileCheck comes from the file as it is now, not from the copy of the request (as before R7).
foreach ($case in @(@{ Before = $q2ToolEnforce; Now = $q2ToolAudit; Audit = $true }, @{ Before = $q2ToolAudit; Now = $q2ToolEnforce; Audit = $false })) {
	Set-Content -LiteralPath $q2ToolPath -Value $case.Before
	$q2Reads.Clear()
	New-Q2Scope
	try {
		$null = $q2ReadTool.Invoke($q2Service, [object[]]@('TerminalServer_Health'))
		$readBefore = Get-Q2Reads 'Tool_Config.xml'
		Set-Content -LiteralPath $q2ToolPath -Value $case.Now
		$audit = Invoke-Q2Report @('changed: Scripts_to_run/Q_Cat.ps1')
		Assert-True ($readBefore -eq 1 -and (Get-Q2Reads 'Tool_Config.xml') -eq 2) "R7-R: ReportFileProblems reads Service_FileCheck itself inside a request ($readBefore, $(Get-Q2Reads 'Tool_Config.xml') reads)"
		Assert-True ($audit -eq $case.Audit) "R7-R: Service_FileCheck of the file as it is now counts, not the copy of the request (expected $($case.Audit), got $audit)"
	}
	finally { $q2Scope.SetValue($null, $null) }
}
# A problem with Tool_Config.xml or with a list, and a check that stopped early: never Audit, and the setting is not read at all.
Set-Content -LiteralPath $q2ToolPath -Value $q2ToolAudit
foreach ($problems in @(@('changed: Tool_Config.xml'), @('changed: Scripts_to_run/Q_Cat.ps1', 'missing: tool_config.xml'), @('file list: SelfX.Code.json missing'), @('changed: Scripts_to_run/Q_Cat.ps1', 'check stopped: more problems may exist'))) {
	$q2Reads.Clear()
	$audit = Invoke-Q2Report $problems
	Assert-True ((-not $audit) -and (Get-Q2Reads 'Tool_Config.xml') -eq 0) "R7-R: '$($problems -join '; ')' is never Audit and reads nothing ($audit, $(Get-Q2Reads 'Tool_Config.xml') reads)"
}
# Fail closed: an unreadable or missing Tool_Config.xml and a missing element mean "not Audit".
foreach ($content in @('<GUI_Config><broken', '<GUI_Config />', $null)) {
	if ($null -eq $content) { Remove-Item -LiteralPath $q2ToolPath } else { Set-Content -LiteralPath $q2ToolPath -Value $content }
	Assert-True (-not (Invoke-Q2Report @('changed: Scripts_to_run/Q_Cat.ps1'))) "R7-R: Tool_Config.xml '$content' (missing when empty) is not Audit"
}
Set-Content -LiteralPath $q2ToolPath -Value $q2ToolEnforce
# WriteInventory: TerminalServer_Health of the file as it is after the check (ReadHealthAccessFromFile), not the copy of the request.
Assert-True ($null -ne $q2AccessFromFile) 'R7-R: the service has ReadHealthAccessFromFile (WriteInventory)'
if ($q2AccessFromFile) {
	$terminalField.SetValue($q2Service, [Nullable[bool]]$true)
	Set-Content -LiteralPath $q2ToolPath -Value '<GUI_Config><TerminalServer_Health>AdminOnly</TerminalServer_Health></GUI_Config>'
	$q2Reads.Clear()
	New-Q2Scope
	try {
		$null = $q2ReadTool.Invoke($q2Service, [object[]]@('TerminalServer_Health'))
		Set-Content -LiteralPath $q2ToolPath -Value '<GUI_Config><TerminalServer_Health>Off</TerminalServer_Health></GUI_Config>'
		$access = [string]$q2AccessFromFile.Invoke($q2Service, @())
		Assert-True ($access -ceq 'Off' -and (Get-Q2Reads 'Tool_Config.xml') -eq 2) "R7-R: the inventory asks the file as it is now ($access, $(Get-Q2Reads 'Tool_Config.xml') reads)"
	}
	finally { $q2Scope.SetValue($null, $null); $terminalField.SetValue($q2Service, [Nullable[bool]]$false) }
	Set-Content -LiteralPath $q2ToolPath -Value $q2ToolEnforce
}
# Static: both readers use the read of their own; it goes through ReadSettingsFile, never through the copy; Service_FileCheck is not a
# value of the policy (ReadToolConfigValueFromFile asks the policy first).
function Get-Q2Body([string]$Signature) {
	# Ordinal: a culture search can treat CR LF as one unit and miss "`n" in a checkout with CR LF line ends.
	$start = $sourceText.IndexOf($Signature, [StringComparison]::Ordinal)
	if ($start -lt 0) { return '' }
	$end = $sourceText.IndexOf("`n        }", $start, [StringComparison]::Ordinal)
	if ($end -lt 0) { return '' }
	return $sourceText.Substring($start, $end - $start)
}
$q2ReportBody = Get-Q2Body 'bool ReportFileProblems('
Assert-True ($q2ReportBody.Contains('ReadToolConfigValueFromFile("Service_FileCheck")') -and -not $q2ReportBody.Contains('ReadToolConfigValue(')) 'R7-R: ReportFileProblems reads Service_FileCheck with a read of its own'
$q2InventoryBody = Get-Q2Body 'void WriteInventory('
Assert-True ($q2InventoryBody.Contains('ReadHealthAccessFromFile()') -and -not $q2InventoryBody.Contains('ReadHealthAccess()')) 'R7-R: WriteInventory reads TerminalServer_Health with a read of its own'
Assert-True ((Get-Q2Body 'HealthAccess ReadHealthAccessFromFile()').Contains('ReadToolConfigValueFromFile("TerminalServer_Health")')) 'R7-R: ReadHealthAccessFromFile reads the file itself'
Assert-True ($sourceText -match 'if \(ownRead\)\s*\{\s*SettingsRead read = ReadSettingsFile\(path\);\s*if \(read\.Error != null\) return null;') 'R7-R: the read of its own goes through ReadSettingsFile, an error is null (fail closed)'
$q2PolicyNames = @([SelfX.SelfXService].GetField('PolicyServiceValueNames', $staticFlags).GetValue($null))
Assert-True ($q2PolicyNames.Count -gt 0 -and $q2PolicyNames -notcontains 'Service_FileCheck') 'R7-R: Service_FileCheck is not a value of the policy'
# A request that throws leaves no scope behind (the next request on the thread reads the files again).
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value '<Actions><broken'
$thrown = $null
try { $null = Invoke-Q2Request 'RUN Q_Cat.ps1' } catch { $thrown = $_.Exception.GetBaseException() }
Assert-True ($null -ne $thrown -and $null -eq $q2Scope.GetValue($null)) 'R7-R: the scope of a request that threw is removed'
Set-Content -LiteralPath (Join-Path $q2Config 'Issues_List.xml') -Value $q2Catalog
# HEALTH reads Tool_Config.xml once (IsHealthAllowed) up to its first refusal: the test layout has no trust anchor and no protected
# install folder, so the request ends before a start, in RunScript (rights or file check). A single check, so no cache answers it.
Set-Content -LiteralPath (Join-Path $q2App 'HealthStatus.ps1') -Value 'exit 0'
$answer = Invoke-Q2Request 'HEALTH Disk'
Assert-True ($answer -like 'ERROR *' -and (Get-Q2Reads 'Tool_Config.xml') -eq 1) "R7-R: HEALTH reads Tool_Config.xml once up to its first refusal ($answer, $(Get-Q2Reads 'Tool_Config.xml') reads)"
Assert-True ($null -eq $q2Scope.GetValue($null)) 'R7-R: the scope of a HEALTH request is removed'
Remove-Item -LiteralPath (Join-Path $q2App 'HealthStatus.ps1')

# --- F7: once its first instance exists, the listener always holds a pipe instance of its own, so no other process can create the
# pipe under its name (FirstPipeInstance of the probe below fails). A client that connects and closes before the service waits on the
# instance (ERROR_NO_DATA) costs no pause: the instance is reset (DisconnectNamedPipe) and waits again. Own test instance and pipe name;
# the listener is held between the creation of the next instance and its wait by taking limitLock (EnterUser of the connection before).
$f7Root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXPipeTestF7_' + [guid]::NewGuid().ToString('N'))
$f7Logs = Join-Path $f7Root 'Logs'
New-Item -ItemType Directory -Path $f7Logs -Force | Out-Null
$f7NoDataField = [SelfX.SelfXService].GetField('ErrorNoDataHResult', $staticFlags)
$f7NoData = if ($null -ne $f7NoDataField) { [int]$f7NoDataField.GetValue($null) } else { 0 }
Assert-True ($f7NoData -eq [int]0x800700E8) ('F7: the service has the HResult of ERROR_NO_DATA (0x800700E8, got 0x{0:X8})' -f $f7NoData)
# .NET reports a client that connected and closed before the wait as IOException with that HResult (the listener catches exactly this).
$f7ProbeName = 'SelfX.Test.' + [guid]::NewGuid().ToString('N')
$f7ProbeServer = New-Object System.IO.Pipes.NamedPipeServerStream($f7ProbeName, [IO.Pipes.PipeDirection]::InOut, 1, [IO.Pipes.PipeTransmissionMode]::Byte, [IO.Pipes.PipeOptions]::Asynchronous)
try {
	$f7ProbeClient = New-Object System.IO.Pipes.NamedPipeClientStream('.', $f7ProbeName, [IO.Pipes.PipeDirection]::InOut)
	$f7ProbeClient.Connect(3000)
	$f7ProbeClient.Dispose()
	$f7Thrown = $null
	try { $f7ProbeServer.WaitForConnection() } catch { $f7Thrown = $_.Exception.GetBaseException() }
	Assert-True ($f7Thrown -is [IO.IOException] -and $f7Thrown.HResult -eq $f7NoData) "F7: .NET reports a client that closed before the wait as IOException with ERROR_NO_DATA (got $(if ($f7Thrown) { $f7Thrown.GetType().Name + ' 0x' + $f7Thrown.HResult.ToString('X8') } else { 'no exception' }))"
}
finally { $f7ProbeServer.Dispose() }
# 'held' when a pipe with FirstPipeInstance cannot be created under the name of the test instance (the service holds an instance),
# 'free' when it can (the takeover of F7; the probe pipe is closed at once), otherwise the type of the error.
function Test-F7PipeName {
	try {
		$probe = New-Object System.IO.Pipes.NamedPipeServerStream($pipeName, [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.NamedPipeServerStream]::MaxAllowedServerInstances,
			[IO.Pipes.PipeTransmissionMode]::Byte, ([IO.Pipes.PipeOptions]::Asynchronous -bor [IO.Pipes.PipeOptions]::FirstPipeInstance))
		$probe.Dispose()
		return 'free'
	}
	catch {
		$base = $_.Exception.GetBaseException()
		if ($base -is [UnauthorizedAccessException]) { return 'held' }
		return $base.GetType().Name
	}
}
# F8: the line of a closed client and listener errors go to SelfXService.Requests.log; both logs are read.
function Get-F7Log {
	$text = ''
	foreach ($name in @('SelfXService.log', 'SelfXService.Requests.log')) {
		$path = Join-Path $f7Logs $name
		if (Test-Path -LiteralPath $path) { $text += [IO.File]::ReadAllText($path) }
	}
	return $text
}
# New-TestClient and Invoke-TestRequest use $pipeName: the test instance gets a name of its own, the main name is restored afterwards.
$f7MainPipeName = $pipeName
$pipeName = 'SelfX.Test.' + [guid]::NewGuid().ToString('N')
$f7Service = New-Object SelfX.SelfXService($pipeName, $f7Logs)
$f7LimitLock = [SelfX.SelfXService].GetField('limitLock', $instanceFlags).GetValue($f7Service)
$f7Loops = New-Object System.Collections.Generic.List[object]
$f7Stop = New-Object System.Threading.ManualResetEvent($false)
try {
	$f7Service.StartListening()
	$f7Ready = $false
	for ($i = 0; $i -lt 30 -and -not $f7Ready; $i++) { if ((Invoke-TestRequest 'PING' 2000) -like 'PONG *') { $f7Ready = $true } else { Start-Sleep -Milliseconds 100 } }
	Assert-True $f7Ready 'F7: the test instance answers PING'
	Assert-True ((Test-F7PipeName) -ceq 'held') 'F7: while the service listens, no other pipe can be created under its name'

	# 1. ERROR_NO_DATA: connection A is held at EnterUser; a second client connects to the next instance and closes before the service
	#    waits on it; A ends too. The next instance exists already (the second client connects), and after the release the service never
	#    leaves the name without an instance (before: dispose and 1 s pause, during which the name was free).
	$f7Held = $null
	$f7Gap = $null
	$f7GapConnected = $false
	[Threading.Monitor]::Enter($f7LimitLock)
	try {
		$f7Held = New-TestClient
		try { $f7Gap = New-TestClient; $f7GapConnected = $true } catch { $f7GapConnected = $false }
		if ($f7Gap) { $f7Gap.Dispose(); $f7Gap = $null }
		$f7Held.Dispose()
		$f7Held = $null
	}
	finally {
		[Threading.Monitor]::Exit($f7LimitLock)
		if ($f7Gap) { $f7Gap.Dispose() }
		if ($f7Held) { $f7Held.Dispose() }
	}
	Assert-True $f7GapConnected 'F7: the next instance exists before a connection is handed off (a second client connects while the first one is held)'
	$f7States = New-Object System.Collections.Generic.List[string]
	$watch = [Diagnostics.Stopwatch]::StartNew()
	while ($watch.ElapsedMilliseconds -lt 1500) { $f7States.Add((Test-F7PipeName)); Start-Sleep -Milliseconds 30 }
	$f7NotHeld = @($f7States | Where-Object { $_ -cne 'held' })
	Assert-True ($f7States.Count -gt 10 -and $f7NotHeld.Count -eq 0) "F7: after a client closed before it was accepted the service holds its pipe name all the time ($($f7States.Count) probes over 1.5 s, not held: $($f7NotHeld -join ', '))"
	$answer = Invoke-TestRequest 'PING' 3000
	Assert-True ($answer -like 'PONG *') "F7: PING answers after a client closed before it was accepted (answer: '$answer')"
	$f7Text = Get-F7Log
	Assert-True ($f7Text -match 'A connection was closed by its client before the service accepted it; the pipe waits again\.') 'F7: the service logs the client that closed before it was accepted'
	Assert-True ($f7Text -notmatch 'Listener error') 'F7: a client that closed before it was accepted is no listener error (no pause of 1 s)'

	# 2. ERROR_PIPE_CONNECTED: a client connects to the next instance before the service waits on it and sends PING at once; it is a
	#    good connection and is answered.
	$f7Held = $null
	$f7Early = $null
	[Threading.Monitor]::Enter($f7LimitLock)
	try {
		$f7Held = New-TestClient
		try { $f7Early = New-TestClient; Send-TestBytes $f7Early "PING`n" } catch { if ($f7Early) { $f7Early.Dispose() }; $f7Early = $null }
		$f7Held.Dispose()
		$f7Held = $null
	}
	finally {
		[Threading.Monitor]::Exit($f7LimitLock)
		if ($f7Held) { $f7Held.Dispose() }
	}
	$f7EarlyAnswer = $null
	if ($f7Early) { try { $f7EarlyAnswer = Read-TestAnswer $f7Early 5000 } finally { $f7Early.Dispose() } }
	Assert-True ($f7EarlyAnswer -like 'PONG *') "F7: a client that connected before the service waited on the instance is served (answer: '$f7EarlyAnswer')"

	# 3. Two loops connect and close as fast as they can (the attack of F7 without a second pipe); every PING of a client with the
	#    timeout of the window (Connect 3000 ms) is answered. The log line of the closed clients is rate limited.
	for ($t = 0; $t -lt 2; $t++) {
		$shell = [powershell]::Create()
		[void]$shell.AddScript({
			param($Name, $Stop)
			$count = 0
			while (-not $Stop.WaitOne(0)) {
				$client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $Name, [System.IO.Pipes.PipeDirection]::InOut)
				try { $client.Connect(50); $count++ } catch { $null = $_ } finally { $client.Dispose() }
			}
			return $count
		}).AddArgument($pipeName).AddArgument($f7Stop)
		$f7Loops.Add([pscustomobject]@{ Shell = $shell; Handle = $shell.BeginInvoke() })
	}
	Start-Sleep -Milliseconds 300
	$f7Pings = 0
	$f7Slowest = 0
	for ($i = 0; $i -lt 5; $i++) {
		$watch = [Diagnostics.Stopwatch]::StartNew()
		if ((Invoke-TestRequest 'PING' 5000) -like 'PONG *') { $f7Pings++ }
		if ($watch.ElapsedMilliseconds -gt $f7Slowest) { $f7Slowest = $watch.ElapsedMilliseconds }
		Start-Sleep -Milliseconds 200
	}
	[void]$f7Stop.Set()
	$f7Opened = 0
	foreach ($loop in $f7Loops) {
		if ($loop.Handle.AsyncWaitHandle.WaitOne(10000)) { $f7Opened += [int](@($loop.Shell.EndInvoke($loop.Handle)) | Select-Object -Last 1) } else { $loop.Shell.Stop() }
		$loop.Shell.Dispose()
	}
	$f7Loops.Clear()
	Assert-True ($f7Opened -gt 50) "F7: the loops connected and closed ($f7Opened connections)"
	Assert-True ($f7Pings -eq 5) "F7: while the loops connect and close, every PING is answered within the client timeout ($f7Pings of 5, slowest $f7Slowest ms)"
	$f7Text = Get-F7Log
	$f7ClosedLines = ([regex]::Matches($f7Text, 'closed by its client before the service accepted it')).Count
	Assert-True ($f7Text -notmatch 'Listener error') 'F7: the loops cause no listener error and no pause'
	Assert-True ($f7ClosedLines -ge 1 -and $f7ClosedLines -le 20) "F7: the line for a client that closed before it was accepted is rate limited (1 to 20 per minute, got $f7ClosedLines)"
	Assert-True ((Test-F7PipeName) -ceq 'held') 'F7: after the loops the service still holds its pipe name'
	Write-Output "F7: $f7Opened connections of two loops; 5 PING, the slowest in $f7Slowest ms."
}
finally {
	[void]$f7Stop.Set()
	foreach ($loop in $f7Loops) { try { [void]$loop.Handle.AsyncWaitHandle.WaitOne(10000); $loop.Shell.Dispose() } catch { $null = $_ } }
	try { $f7Service.StopListening() } catch { $null = $_ }
	$pipeName = $f7MainPipeName
	Remove-Item -LiteralPath $f7Root -Recurse -Force -ErrorAction SilentlyContinue
}
# Static: the next instance is created before a connection is refused, closed or handed off and before an instance with another error is
# closed; FirstPipeInstance only while the service holds no instance; the wait after ERROR_NO_DATA has no pause.
function Get-F7Body([string]$Signature) {
	$start = $sourceText.IndexOf($Signature, [StringComparison]::Ordinal)
	if ($start -lt 0) { return '' }
	$end = $sourceText.IndexOf("`n        }", $start, [StringComparison]::Ordinal)
	if ($end -lt 0) { return '' }
	return $sourceText.Substring($start, $end - $start)
}
$sourceText = Get-SelfXServiceSourceText
$f7Listen = Get-F7Body 'void ListenLoop()'
$f7Next = $f7Listen.IndexOf('server = CreatePipeInstance(currentPipeName, PipeOptions.Asynchronous, security);', [StringComparison]::Ordinal)
Assert-True ($f7Next -gt 0 -and $f7Next -lt $f7Listen.IndexOf('Interlocked.Increment(ref activeConnections)', [StringComparison]::Ordinal) -and $f7Next -lt $f7Listen.IndexOf('connection.Dispose();', [StringComparison]::Ordinal) -and $f7Next -lt $f7Listen.IndexOf('new Thread(', [StringComparison]::Ordinal) -and $f7Next -lt $f7Listen.IndexOf('current.Dispose();', [StringComparison]::Ordinal)) 'F7: ListenLoop creates the next instance before a connection is refused, closed or handed off, and before an instance with a listener error is closed'
Assert-True ($f7Listen -match 'if \(server == null\)\s*\{[^}]*server = CreateFirstPipeInstance\(security\);') 'F7: FirstPipeInstance only for the first instance, while the service holds none (F9: CreateFirstPipeInstance)'
$f7NoDataPath = [regex]::Match($f7Listen, 'catch \(IOException ex\) when \(ex\.HResult == ErrorNoDataHResult && !stopping\)[\s\S]*?continue;').Value
Assert-True ($f7NoDataPath.Contains('DisconnectNamedPipe(current.SafePipeHandle)') -and $f7NoDataPath.Contains('server = current;') -and $f7NoDataPath.Contains('LogRejected(') -and -not $f7NoDataPath.Contains('Sleep') -and -not $f7NoDataPath.Contains('Dispose')) 'F7: after ERROR_NO_DATA the instance is reset and waits again, without a pause and without closing it'

# CheckDataFolder: the service writes only into folders that no other account may change. Rights are set with icacls on test folders only.
$dataRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-DataRights-' + [guid]::NewGuid().ToString('N'))
try {
	foreach ($name in 'Logs', 'Cache', 'Inventory') { [void][IO.Directory]::CreateDirectory((Join-Path $dataRoot $name)) }
	$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$null = & $icaclsExe $dataRoot /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' "*$($me):(OI)(CI)F" 2>&1
	Assert-True ($LASTEXITCODE -eq 0) 'Data folder rights: the rights of the test folder are set'
	$dataService = New-Object SelfX.SelfXService(('SelfX.DataTest.' + [guid]::NewGuid().ToString('N')), (Join-Path $dataRoot 'Logs'))
	$dataMethod = [SelfX.SelfXService].GetMethod('CheckDataFolder', $instanceFlags)
	function Test-DataFolder { $arguments = [object[]]@(''); $safe = $dataMethod.Invoke($dataService, $arguments); return "$safe|$($arguments[0])" }
	Assert-True ((Test-DataFolder) -eq 'True|') "Data folder rights: a protected folder passes ($(Test-DataFolder))"
	foreach ($name in '', 'Logs', 'Cache', 'Inventory') {
		$path = $(if ($name) { Join-Path $dataRoot $name } else { $dataRoot })
		foreach ($case in @(@('(W)', 'True False'), @('(OI)(IO)(W)', 'True False'), @('(DC)', 'True False'), @('(RX)', 'False True'))) {
			$null = & $icaclsExe $path /grant "*S-1-5-32-545:$($case[0])" 2>&1
			$result = Test-DataFolder
			$refused = $result.StartsWith('False|') -and $result.Contains('S-1-5-32-545')
			Assert-True ("$refused $($result -eq 'True|')" -eq $case[1]) "Data folder rights: '$name' with $($case[0]) for Users ($result)"
			$null = & $icaclsExe $path /remove:g '*S-1-5-32-545' 2>&1
		}
	}
	Assert-True ((Test-DataFolder) -eq 'True|') 'Data folder rights: passes again after the rule was removed'
	# The state of the running service follows the rights at the next check, in both directions.
	$verifyMethod = [SelfX.SelfXService].GetMethod('VerifyDataFolder', $instanceFlags)
	$dataSafeField = [SelfX.SelfXService].GetField('dataFolderSafe', $instanceFlags)
	[void]$verifyMethod.Invoke($dataService, @())
	Assert-True ($dataSafeField.GetValue($dataService) -eq $true) 'Data folder rights: the state is safe after a check of a protected folder'
	$null = & $icaclsExe (Join-Path $dataRoot 'Logs') /grant '*S-1-5-32-545:(W)' 2>&1
	[void]$verifyMethod.Invoke($dataService, @())
	Assert-True ($dataSafeField.GetValue($dataService) -eq $false) 'Data folder rights: a right given while the service runs makes the state unsafe at the next check'
	$null = & $icaclsExe (Join-Path $dataRoot 'Logs') /remove:g '*S-1-5-32-545' 2>&1
	[void]$verifyMethod.Invoke($dataService, @())
	Assert-True ($dataSafeField.GetValue($dataService) -eq $true) 'Data folder rights: after the right was removed the state is safe again without a restart'
	# T7: a log line and a read of the status cache check the folder again just before: a right given since the last check stops them at
	# once, not at the next minute check. Only the way to unsafe is taken there; the way back stays with VerifyDataFolder.
	$t7Write = [SelfX.SelfXService].GetMethod('WriteLogEntry', $instanceFlags)
	$t7Cache = [SelfX.SelfXService].GetMethod('ReadFreshHealthCache', $instanceFlags)
	$t7Log = Join-Path $dataRoot 'Logs\SelfXService.log'
	$t7CacheFile = [string][SelfX.SelfXService].GetField('cacheFile', $instanceFlags).GetValue($dataService)
	[IO.File]::WriteAllText($t7CacheFile, '[]')
	function Get-T7Log { if (Test-Path -LiteralPath $t7Log) { return [IO.File]::ReadAllText($t7Log) }; return '' }
	[void]$t7Write.Invoke($dataService, [object[]]@('SelfXService.log', 'T7 line while safe'))
	Assert-True ((Get-T7Log).Contains('T7 line while safe')) 'T7: a protected data folder gets the log line'
	Assert-True ($null -ne $t7Cache.Invoke($dataService, [object[]]@([TimeSpan]::FromMinutes(5)))) 'T7: a protected data folder gives the fresh status cache'
	$null = & $icaclsExe (Join-Path $dataRoot 'Logs') /grant '*S-1-5-32-545:(W)' 2>&1
	[void]$t7Write.Invoke($dataService, [object[]]@('SelfXService.log', 'T7 line after the right'))
	Assert-True (-not (Get-T7Log).Contains('T7 line after the right') -and $dataSafeField.GetValue($dataService) -eq $false) 'T7: a right given after the last check stops the next log line at once and makes the state unsafe'
	$null = & $icaclsExe (Join-Path $dataRoot 'Logs') /remove:g '*S-1-5-32-545' 2>&1
	[void]$t7Write.Invoke($dataService, [object[]]@('SelfXService.log', 'T7 line before the next check'))
	Assert-True (-not (Get-T7Log).Contains('T7 line before the next check') -and $dataSafeField.GetValue($dataService) -eq $false) 'T7: a log line never turns the state safe again; that is left to the next check'
	[void]$verifyMethod.Invoke($dataService, @())
	Assert-True ($dataSafeField.GetValue($dataService) -eq $true) 'T7: the next check makes the repaired folder safe again'
	$null = & $icaclsExe (Join-Path $dataRoot 'Cache') /grant '*S-1-5-32-545:(W)' 2>&1
	Assert-True ($null -eq $t7Cache.Invoke($dataService, [object[]]@([TimeSpan]::FromMinutes(5))) -and $dataSafeField.GetValue($dataService) -eq $false) 'T7: a right given after the last check stops the read of the status cache at once'
	$null = & $icaclsExe (Join-Path $dataRoot 'Cache') /remove:g '*S-1-5-32-545' 2>&1
	[void]$verifyMethod.Invoke($dataService, @())
	Assert-True ($dataSafeField.GetValue($dataService) -eq $true) 'T7: safe again after the right on Cache was removed'
} finally { Remove-Item -LiteralPath $dataRoot -Recurse -Force -ErrorAction SilentlyContinue }
$logScriptText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\SelfXLog.ps1'))
$serviceMask = [regex]::Match((Get-SelfXServiceSourceText), 'const int DataFolderChangeRights = (0x[0-9A-F]+);').Groups[1].Value
Assert-True ($serviceMask -and $logScriptText.Contains("-band $serviceMask)")) "Data folder rights: the service and SelfXLog.ps1 use the same mask ($serviceMask)"
$dfSource = Get-SelfXServiceSourceText
$dfLoop = [regex]::Match($dfSource, 'void BackgroundLoop\(\)[\s\S]*?while \(!stopping\)\s*\{([\s\S]*?)if \(DateTime\.UtcNow - lastHousekeeping').Groups[1].Value
Assert-True ($dfLoop.Contains('VerifyDataFolder();')) 'Data folder rights: the background loop checks the folder every minute, not only with the daily housekeeping'
$dfRun = [regex]::Match($dfSource, 'string RunScriptChecked\([\s\S]*?if \(health && !dataFolderSafe\)').Value
Assert-True ($dfRun.Contains('VerifyDataFolder();')) 'Data folder rights: every run checks the folder before it uses the state'
Assert-True ($dfSource -match 'void VerifyDataFolder\(\)\s*\{\s*lock \(dataFolderLock\)') 'Data folder rights: the check and its event run under one lock'

# The .NET runtime of the device: when the service restarts for a new patch, and that it never does so during a run or before a waiting caller.
$runtimeType = [SelfX.SelfXService].Assembly.GetType('SelfX.SelfXRuntime')
$runtimeFlags = [Reflection.BindingFlags]'NonPublic,Static'
Assert-True ($null -ne $runtimeType) 'Runtime: the class SelfXRuntime exists'
$parseVersion = $runtimeType.GetMethod('ParseVersion', $runtimeFlags)
foreach ($case in @(@('10.0.16', $true), @('10.0.100', $true), @('10.0.0', $true), @('10.0.016', $false), @('10.0.17-rc.1', $false), @('10.1.0', $false), @('11.0.0', $false), @('9.0.16', $false), @('10.0.16 ', $false), @("10.0.16`n", $false), @('', $false), @($null, $false))) {
	Assert-True (($null -ne $parseVersion.Invoke($null, [object[]]@($case[0]))) -eq $case[1]) "Runtime: the version '$($case[0])' is $(if ($case[1]) { 'accepted' } else { 'refused' })"
}
$supported = $runtimeType.GetMethod('IsSupported', $runtimeFlags)
Assert-True ($supported.Invoke($null, [object[]]@([version]'10.0.16')) -and $supported.Invoke($null, [object[]]@([version]'10.0.17')) -and -not $supported.Invoke($null, [object[]]@([version]'10.0.15')) -and -not $supported.Invoke($null, [object[]]@($null))) 'Runtime: supported from the minimum version on'

$due = [SelfX.SelfXService].GetMethod('IsRuntimeRestartDue', $runtimeFlags)
$nowUtc = [datetime]::new(2026, 12, 9, 12, 0, 0, [DateTimeKind]::Utc)
$old = $nowUtc.AddHours(-2)
$never = [datetime]::MinValue
function Test-RuntimeDue($Current, $Exists, $Newest, $Written, $RecordVersion, $RecordTime) {
	return $due.Invoke($null, [object[]]@($(if ($Current) { [version]$Current } else { $null }), $Exists, $(if ($Newest) { [version]$Newest } else { $null }), $Written, $RecordVersion, $RecordTime, $nowUtc))
}
foreach ($case in @(
		@('a newer patch', $true, @('10.0.16', $true, '10.0.17', $old, $null, $never)),
		@('10.0.100 is newer than 10.0.99', $true, @('10.0.99', $true, '10.0.100', $old, $null, $never)),
		@('the same patch', $false, @('10.0.17', $true, '10.0.17', $old, $null, $never)),
		@('only an older patch', $false, @('10.0.17', $true, '10.0.16', $old, $null, $never)),
		@('the own folder is gone, an older usable patch is there', $true, @('10.0.18', $false, '10.0.17', $old, $null, $never)),
		@('a patch below the minimum', $false, @('10.0.16', $false, '10.0.15', $old, $null, $never)),
		@('no runtime at all', $false, @('10.0.16', $false, $null, $old, $null, $never)),
		@('the new folder still changes', $false, @('10.0.16', $true, '10.0.17', $nowUtc.AddMinutes(-4), $null, $never)),
		@('the new folder is settled', $true, @('10.0.16', $true, '10.0.17', $nowUtc.AddMinutes(-5), $null, $never)),
		@('a restart for this version less than a day ago', $false, @('10.0.16', $true, '10.0.17', $old, '10.0.17', $nowUtc.AddHours(-23))),
		@('a restart for this version a day ago', $true, @('10.0.16', $true, '10.0.17', $old, '10.0.17', $nowUtc.AddHours(-24))),
		@('a record in the future', $false, @('10.0.16', $true, '10.0.17', $old, '10.0.17', $nowUtc.AddHours(5))),
		@('a restart for another version', $true, @('10.0.16', $true, '10.0.18', $old, '10.0.17', $nowUtc.AddHours(-1))))) {
	$a = $case[2]
	Assert-True ((Test-RuntimeDue $a[0] $a[1] $a[2] $a[3] $a[4] $a[5]) -eq $case[1]) "Runtime: $($case[0]): restart = $($case[1])"
}
$readRecord = [SelfX.SelfXService].GetMethod('TryReadRuntimeRecord', $runtimeFlags)
foreach ($case in @(@('10.0.17|2026-12-09T12:00:00Z', $true), @('10.0.17|2026-12-09', $false), @('11.0.0|2026-12-09T12:00:00Z', $false), @('10.0.17', $false), @('', $false), @('10.0.17|2026-12-09T12:00:00Z|x', $false))) {
	Assert-True ($readRecord.Invoke($null, [object[]]@($case[0], $null, [datetime]::MinValue)) -eq $case[1]) "Runtime: the record '$($case[0])' is $(if ($case[1]) { 'read' } else { 'refused' })"
}

$runtimeRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-Runtime-' + [guid]::NewGuid().ToString('N'))
try {
	[void][IO.Directory]::CreateDirectory((Join-Path $runtimeRoot 'Logs'))
	$holdService = New-Object SelfX.SelfXService(('SelfX.RuntimeTest.' + [guid]::NewGuid().ToString('N')), (Join-Path $runtimeRoot 'Logs'))
	$hold = [SelfX.SelfXService].GetMethod('TryHoldForRuntime', $instanceFlags)
	$release = [SelfX.SelfXService].GetMethod('ReleaseRuntimeHold', $instanceFlags)
	$enterSlot = [SelfX.SelfXService].GetMethod('TryEnterSlot', $instanceFlags)
	$leaveSlot = [SelfX.SelfXService].GetMethod('LeaveSlot', $instanceFlags)
	$slotKind = [SelfX.SelfXService].GetNestedType('SlotKind', [Reflection.BindingFlags]'NonPublic')
	function Enter-TestSlot([string]$Key, [string]$Kind) { return "$($enterSlot.Invoke($holdService, [object[]]@($Key, [Enum]::Parse($slotKind, $Kind), $false)))" }
	function Exit-TestSlot([string]$Key, [string]$Kind) { [void]$leaveSlot.Invoke($holdService, [object[]]@($Key, [Enum]::Parse($slotKind, $Kind))) }
	$runSlot = [SelfX.SelfXService].GetField('runLock', $instanceFlags).GetValue($holdService)
	$healthSlot = [SelfX.SelfXService].GetField('healthLock', $instanceFlags).GetValue($holdService)
	Assert-True ($hold.Invoke($holdService, @()) -and $runSlot.CurrentCount -eq 0 -and $healthSlot.CurrentCount -eq 0) 'Runtime: an idle service can be held for the restart'
	Assert-True ((Enter-TestSlot 'S-1-5-21-1' 'Action') -eq 'ActionRunning' -and (Enter-TestSlot 'S-1-5-21-2' 'Health') -eq 'ActionRunning') 'Runtime: while it is held new requests are busy'
	[void]$release.Invoke($holdService, @())
	[void]$release.Invoke($holdService, @())
	Assert-True ($runSlot.CurrentCount -eq 1 -and $healthSlot.CurrentCount -eq 1) 'Runtime: both slots are free again, also after a second release'
	Assert-True ((Enter-TestSlot 'S-1-5-21-2' 'Health') -eq 'TurnOfAnother' -and (Enter-TestSlot 'S-1-5-21-1' 'Action') -eq 'Taken') 'Runtime: without a restart the first caller that came meanwhile gets its turn'
	Assert-True (-not $hold.Invoke($holdService, @())) 'Runtime: not during an action'
	Exit-TestSlot 'S-1-5-21-1' 'Action'
	Assert-True (-not $hold.Invoke($holdService, @())) 'Runtime: not while the free slot is kept for a waiting caller'
	Assert-True ((Enter-TestSlot 'S-1-5-21-2' 'Health') -eq 'Taken' -and -not $hold.Invoke($holdService, @())) 'Runtime: not during a check'
	Exit-TestSlot 'S-1-5-21-2' 'Health'
	Assert-True ($hold.Invoke($holdService, @())) 'Runtime: again possible when nobody waits'
	[void]$release.Invoke($holdService, @())

	# The whole check does nothing in the console mode and in a test instance.
	$check = [SelfX.SelfXService].GetMethod('CheckRuntimeUpdate', $instanceFlags)
	[void]$check.Invoke($holdService, @())
	Assert-True (-not (Test-Path -LiteralPath (Join-Path $runtimeRoot 'Cache\Runtime.restart.txt'))) 'Runtime: only the service under the service control manager restarts itself'

	# Rights of the runtime: the same rule as Install.ps1.
	$protected = [SelfX.SelfXService].GetMethod('IsRuntimeProtected', $runtimeFlags)
	$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	$null = & $icaclsExe $runtimeRoot /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' "*$($me):(OI)(CI)F" '*S-1-5-32-545:(OI)(CI)RX' 2>&1
	$versionFolder = Join-Path $runtimeRoot 'dotnet\shared\Microsoft.NETCore.App\10.0.17'
	[void][IO.Directory]::CreateDirectory($versionFolder)
	[void][IO.Directory]::CreateDirectory((Join-Path $runtimeRoot 'dotnet\host\fxr\10.0.17'))
	foreach ($file in 'dotnet\shared\Microsoft.NETCore.App\10.0.17\coreclr.dll', 'dotnet\host\fxr\10.0.17\hostfxr.dll') { [IO.File]::WriteAllText((Join-Path $runtimeRoot $file), 'x') }
	$runtimeTrusted = [string[]]@('S-1-5-18', 'S-1-5-32-544', $me)
	function Test-RuntimeRights([string[]]$Sids) { $arguments = [object[]]@("$versionFolder", "$runtimeRoot", $Sids, ''); $ok = $protected.Invoke($null, $arguments); return "$ok|$($arguments[3])" }
	Assert-True ((Test-RuntimeRights $runtimeTrusted) -eq 'True|') "Runtime rights: a protected folder passes ($(Test-RuntimeRights $runtimeTrusted))"
	foreach ($part in '', '\host', '\host\fxr\10.0.17\hostfxr.dll', '\shared', '\shared\Microsoft.NETCore.App\10.0.17', '\shared\Microsoft.NETCore.App\10.0.17\coreclr.dll') {
		$path = (Join-Path $runtimeRoot 'dotnet') + $part
		$null = & $icaclsExe $path /grant '*S-1-5-32-545:(M)' 2>&1
		Assert-True ((Test-RuntimeRights $runtimeTrusted) -like 'False|*S-1-5-32-545*') "Runtime rights: users may change 'dotnet$part': refused"
		$null = & $icaclsExe $path /remove:g '*S-1-5-32-545' 2>&1
	}
	Assert-True ((Test-RuntimeRights ([string[]]@('S-1-5-18'))) -like 'False|*') 'Runtime rights: another owner is refused'
	$junction = Join-Path $runtimeRoot 'dotnet\shared\Microsoft.NETCore.App\10.0.18'
	$null = New-Item -ItemType Junction -Path $junction -Target $versionFolder
	$linkArguments = [object[]]@("$junction", "$runtimeRoot", $runtimeTrusted, '')
	Assert-True (-not $protected.Invoke($null, $linkArguments) -and "$($linkArguments[3])" -like '*is a link*') 'Runtime rights: a junction is refused'
	[IO.Directory]::Delete($junction)
}
finally { Remove-Item -LiteralPath $runtimeRoot -Recurse -Force -ErrorAction SilentlyContinue }

# No variable that influences a .NET program reaches a script, the probe or the restart helper.
$removeRuntime = $runtimeType.GetMethod('RemoveRuntimeVariables', $runtimeFlags)
$dictionary = (New-Object Diagnostics.ProcessStartInfo).EnvironmentVariables
foreach ($name in 'DOTNET_STARTUP_HOOKS', 'dotnet_root', 'CORECLR_PROFILER', 'COMPlus_JitName', 'COREHOST_TRACE', 'DOTNETX', 'MY_DOTNET_X') { $dictionary[$name] = 'x' }
[void]$removeRuntime.Invoke($null, [object[]]@(, $dictionary))
$left = @($dictionary.Keys | Where-Object { $_ -match 'dotnet|coreclr|complus|corehost' } | Sort-Object)
Assert-True (($left -join ',') -ieq 'DOTNETX,MY_DOTNET_X') "Runtime: exactly the variables with the four prefixes are removed (left: $($left -join ', '))"
$runtimeSource = Get-SelfXServiceSourceText
Assert-True ([regex]::Matches($runtimeSource, 'RemoveRuntimeVariables\(start(Info)?\.EnvironmentVariables\);').Count -eq 2) 'Runtime: the variables are removed for scripts and for the own program'
Assert-True (-not ([regex]::Match($runtimeSource, '(?s)string ProcessRequest\(.*?\n        \}').Value -match 'Runtime')) 'Runtime: no request reaches the restart'
Assert-True ($runtimeSource.Contains('if (args.Length == 1 && args[0] == SelfXRuntime.RestartSwitch) return SelfXRuntime.RunRestart();')) 'Runtime: the restart switch has no value'

# Review of the .NET runtime: the rights of the running runtime, the folders above it, the end of the restart helper and the machine variables.
$review = [string](Join-Path ([IO.Path]::GetTempPath()) ('SelfX-RuntimeReview-' + [guid]::NewGuid().ToString('N')))
try {
	$icaclsExe = Join-Path ([Environment]::SystemDirectory) 'icacls.exe'
	$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
	[void][IO.Directory]::CreateDirectory((Join-Path $review 'Data\Logs'))
	$null = & $icaclsExe $review /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' "*$($me):(OI)(CI)F" '*S-1-5-32-545:(OI)(CI)RX' 2>&1
	$reviewVersion = [string](Join-Path $review 'top\dotnet\shared\Microsoft.NETCore.App\10.0.17')
	[void][IO.Directory]::CreateDirectory($reviewVersion)
	[void][IO.Directory]::CreateDirectory((Join-Path $review 'top\dotnet\host\fxr\10.0.17'))
	foreach ($file in 'top\dotnet\shared\Microsoft.NETCore.App\10.0.17\coreclr.dll', 'top\dotnet\host\fxr\10.0.17\hostfxr.dll') { [IO.File]::WriteAllText((Join-Path $review $file), 'x') }
	$reviewTrusted = [string[]]@('S-1-5-18', 'S-1-5-32-544', $me)
	$reviewProtected = [SelfX.SelfXService].GetMethod('IsRuntimeProtected', $runtimeFlags)
	function Test-ReviewRights([string]$Folder) { $arguments = [object[]]@($Folder, $review, $reviewTrusted, ''); $ok = $reviewProtected.Invoke($null, $arguments); return "$ok|$($arguments[3])" }
	Assert-True ((Test-ReviewRights $reviewVersion) -eq 'True|') "Runtime review: the protected test runtime passes ($(Test-ReviewRights $reviewVersion))"
	# A folder above the .NET folder: Delete alone is enough to rename it away and put another one in its place.
	foreach ($right in 'D', 'GA') {
		$null = & $icaclsExe (Join-Path $review 'top') /grant "*S-1-5-32-545:($right)" 2>&1
		Assert-True ((Test-ReviewRights $reviewVersion) -like 'False|*S-1-5-32-545*') "Runtime review: users with '$right' on a folder above the .NET folder: refused"
		$null = & $icaclsExe (Join-Path $review 'top') /remove:g '*S-1-5-32-545' 2>&1
		$null = & $icaclsExe (Join-Path $review 'top') /grant '*S-1-5-32-545:(RX)' 2>&1
	}
	Assert-True ((Test-ReviewRights $reviewVersion) -eq 'True|') 'Runtime review: read and execute on a folder above is no problem'
	# An update of .NET removed the folder of the running version: the folders above decide.
	Assert-True ((Test-ReviewRights ([string](Join-Path $review 'top\dotnet\shared\Microsoft.NETCore.App\10.0.16'))) -eq 'True|') 'Runtime review: a version folder that is gone is judged by the folders above it'
	$null = & $icaclsExe (Join-Path $review 'top\dotnet\shared\Microsoft.NETCore.App') /grant '*S-1-5-32-545:(M)' 2>&1
	Assert-True ((Test-ReviewRights (Join-Path $review 'top\dotnet\shared\Microsoft.NETCore.App\10.0.16')) -like 'False|*S-1-5-32-545*') 'Runtime review: ... and refused when users could create it again'
	$null = & $icaclsExe (Join-Path $review 'top\dotnet\shared\Microsoft.NETCore.App') /remove:g '*S-1-5-32-545' 2>&1

	# The running runtime: unprotected at the start and while the service runs, then protected again.
	$reviewService = New-Object SelfX.SelfXService(('SelfX.RuntimeReview.' + [guid]::NewGuid().ToString('N')), (Join-Path $review 'Data\Logs'))
	$reviewEvents = [System.Collections.Generic.List[object[]]]::new()
	[SelfX.SelfXService].GetField('eventsForTest', $instanceFlags).SetValue($reviewService, $reviewEvents)
	foreach ($pair in @(@('runtimeFolderForTest', $reviewVersion), @('runtimeStopBeforeForTest', $review), @('runtimeTrustedForTest', $reviewTrusted))) { [SelfX.SelfXService].GetField($pair[0], $instanceFlags).SetValue($reviewService, $pair[1]) }
	$verifyRuntime = [SelfX.SelfXService].GetMethod('VerifyRuntime', $instanceFlags)
	$safeField = [SelfX.SelfXService].GetField('runtimeSafe', $instanceFlags)
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($true))
	Assert-True ($safeField.GetValue($reviewService) -and $reviewEvents.Count -eq 0) 'Runtime review: a test instance checks nothing before EnableRuntimeCheck'
	[void][SelfX.SelfXService].GetMethod('EnableRuntimeCheck').Invoke($reviewService, @())
	$null = & $icaclsExe $reviewVersion /grant '*S-1-5-32-545:(M)' 2>&1
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($true))
	Assert-True (-not $safeField.GetValue($reviewService) -and @($reviewEvents | Where-Object { $_[0] -eq 4021 }).Count -eq 1) 'Runtime review: an unprotected runtime blocks the starts and writes event 4021 once'
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($true))
	Assert-True (@($reviewEvents | Where-Object { $_[0] -eq 4021 }).Count -eq 1) 'Runtime review: no second event while it stays unprotected'
	$null = & $icaclsExe $reviewVersion /remove:g '*S-1-5-32-545' 2>&1
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($false))
	Assert-True (-not $safeField.GetValue($reviewService)) 'Runtime review: between two checks the state stays (at most RuntimeCheckInterval)'
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($true))
	Assert-True ($safeField.GetValue($reviewService)) 'Runtime review: protected again, the starts are allowed'
	[SelfX.SelfXService].GetField('runtimeFolderForTest', $instanceFlags).SetValue($reviewService, [string](Join-Path $review 'nothing\a\b\10.0.17'))
	[void]$verifyRuntime.Invoke($reviewService, [object[]]@($true))
	Assert-True (-not $safeField.GetValue($reviewService)) 'Runtime review: rights that cannot be read count as unprotected (fail closed)'
	[void][SelfX.SelfXService].GetField('runtimeSafe', $instanceFlags).SetValue($reviewService, $false)
	$reviewRun = [SelfX.SelfXService].GetMethod('RunScriptChecked', $instanceFlags)
	$reviewAnswer = "$($reviewRun.Invoke($reviewService, [object[]]@([string](Join-Path $review 'x.ps1'), 'x.ps1', 60, 'test', $false, '', 'S-1-5-21-1', $false, $false, '')))"
	Assert-True ($reviewAnswer -eq 'ERROR The .NET runtime is not protected') "Runtime review: no run while the runtime is not protected ($reviewAnswer)"
	$reviewSource = Get-SelfXServiceSourceText
	Assert-True ($reviewSource -match 'VerifyDataFolder\(\);\s*VerifyRuntime\(true\);[\s\S]*?listener = new Thread\(ListenLoop\)') 'Runtime review: the start checks the runtime before the listener'
	Assert-True ($reviewSource -match 'VerifyRuntime\(false\);\s*CheckRuntimeUpdate\(\);') 'Runtime review: the background loop checks it again'
	Assert-True ([regex]::Matches($reviewSource, 'service\.EnableRuntimeCheck\(\);').Count -eq 2) 'Runtime review: the service and the console mode check it'

	# The restart helper changed nothing (exit code 2): the record of the restart goes, so the next check can try again.
	$reviewRecord = Join-Path $review 'Data\Cache\Runtime.restart.txt'
	[void][IO.Directory]::CreateDirectory((Split-Path -Parent $reviewRecord))
	[IO.File]::WriteAllText($reviewRecord, '10.0.17|2026-12-09T12:00:00Z')
	[void][SelfX.SelfXService].GetMethod('RemoveRuntimeRecord', $instanceFlags).Invoke($reviewService, @())
	Assert-True (-not (Test-Path -LiteralPath $reviewRecord)) 'Runtime review: the record is removed after a restart that did not happen'
	$restartBody = [regex]::Match($reviewSource, '(?s)void RestartForRuntime\(Version newest\).*?\n        \}').Value
	Assert-True ($restartBody.Contains('helper.ExitCode') -and $restartBody -match 'if \(code == 2\)\s*\{[^}]*RemoveRuntimeRecord\(\);\s*return;' -and $restartBody.Contains('catch (InvalidOperationException')) 'Runtime review: the service reads the exit code of the helper and frees its slots at once'
	$checkBody = [regex]::Match($reviewSource, '(?s)void CheckRuntimeUpdate\(\).*?\n        \}').Value
	Assert-True ($checkBody.Contains('catch (Exception ex)') -and $checkBody.Contains('SelfXRuntime.ReadRollForwardProblem()')) 'Runtime review: no exception of the check ends the service; no restart with a roll forward variable'
	Assert-True ([regex]::Match($reviewSource, '(?s)static bool ProbeRuntime\(.*?\n        \}').Value.Contains('catch (AggregateException)')) 'Runtime review: a failed read of the probe is an unexpected answer'
	Assert-True ($reviewSource.Contains('SelfXRuntime.TryWriteEvent(SelfXService.EventRuntimeUnsupported') -and $reviewSource.Contains('TryWriteEvent(SelfXService.EventRuntimeRestartFailed')) 'Runtime review: events 4022 and 4023 are written by the program itself'

	# The lock of the restart helper: the same behaviour as Enter-SelfXInstallLock.
	$openLock = $runtimeType.GetMethod('OpenInstallLock', $runtimeFlags)
	$lockPath = [string](Join-Path $review 'SelfXService.InstallLock')
	$held = $openLock.Invoke($null, [object[]]@($lockPath))
	try {
		Assert-True ($null -ne $held) 'Runtime review: the helper takes a free lock'
		Assert-True ($null -eq $openLock.Invoke($null, [object[]]@($lockPath))) 'Runtime review: a held lock is busy (exit code 2)'
	} finally { if ($held) { $held.Dispose() } }
	Assert-True (-not (Test-Path -LiteralPath $lockPath)) 'Runtime review: the lock goes when it is closed'
	[IO.File]::WriteAllText($lockPath, 'left over')
	$again = $openLock.Invoke($null, [object[]]@($lockPath))
	Assert-True ($null -ne $again) 'Runtime review: a file left at the name is deleted once and the lock is taken'
	if ($again) { $again.Dispose() }
	[void][IO.Directory]::CreateDirectory($lockPath)
	Assert-True ($null -eq $openLock.Invoke($null, [object[]]@($lockPath)) -and (Test-Path -LiteralPath $lockPath -PathType Container)) 'Runtime review: a folder at the name is never opened or removed'
	[IO.Directory]::Delete($lockPath)
	$null = New-Item -ItemType Junction -Path $lockPath -Target $reviewVersion
	Assert-True ($null -eq $openLock.Invoke($null, [object[]]@($lockPath)) -and (Test-Path -LiteralPath (Join-Path $reviewVersion 'coreclr.dll'))) 'Runtime review: a junction at the name is never followed'
	[IO.Directory]::Delete($lockPath)

	# DOTNET_ROLL_FORWARD and its two companions of the machine or the service.
	$rollForward = $runtimeType.GetMethod('FindRollForwardProblem', $runtimeFlags)
	function Get-RollForward($Machine, $Service) {
		$dictionary = [System.Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
		foreach ($key in $Machine.Keys) { $dictionary[$key] = $Machine[$key] }
		return "$($rollForward.Invoke($null, [object[]]@($dictionary, [string[]]$Service)))"
	}
	foreach ($case in @(
			@('nothing set', @{}, @(), ''),
			@('LatestPatch of the machine', @{ DOTNET_ROLL_FORWARD = 'LatestPatch' }, @(), ''),
			@('latestpatch in another case', @{ dotnet_roll_forward = 'latestpatch' }, @(), ''),
			@('LatestMajor of the machine', @{ DOTNET_ROLL_FORWARD = 'LatestMajor' }, @(), 'machine variable DOTNET_ROLL_FORWARD'),
			@('Disable of the machine', @{ DOTNET_ROLL_FORWARD = 'Disable' }, @(), 'machine variable DOTNET_ROLL_FORWARD'),
			@('previews of the machine', @{ DOTNET_ROLL_FORWARD_TO_PRERELEASE = '1' }, @(), 'DOTNET_ROLL_FORWARD_TO_PRERELEASE'),
			@('the old variable of the machine', @{ DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX = '2' }, @(), 'DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX'),
			@('an empty value', @{ DOTNET_ROLL_FORWARD = '' }, @('DOTNET_ROLL_FORWARD='), ''),
			@('LatestMajor of the service', @{}, @('PATH=x', 'Dotnet_Roll_Forward=Major'), 'of the service'),
			@('another variable of the service', @{}, @('DOTNET_ROLL_FORWARDX=Major', '=Major', 'x'), ''))) {
		$found = Get-RollForward $case[1] $case[2]
		if ($case[3]) { Assert-True ($found -like "*$($case[3])*") "Runtime review: $($case[0]) is a problem ($found)" }
		else { Assert-True ($found -eq '') "Runtime review: $($case[0]) is no problem ($found)" }
	}
}
finally {
	Remove-Item -LiteralPath $review -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
