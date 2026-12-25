/*
Summary:
    Part of the service SelfXService.exe: Requests: PING, STATUS, HEALTH, RUN and APPRETRY, the states of the Intune apps (event 4014).

Notes:
    The service is one class (SelfX.SelfXService, partial) in the files of this folder; all files of the folder are built
    into SelfXService.exe (Projects\SelfXService\SelfXService.csproj). Description, version and history of the service are
    in SelfXService.cs.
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
    public partial class SelfXService
    {
        /// <summary>
        /// Validate a request and run one approved action, or return a protocol rejection. Every rejection goes through Refuse with
        /// its reason code. The only answer without a code is UNAVAILABLE to STATUS: it is the normal state answer on a terminal
        /// server and the status icon of every user asks regularly, so it is not logged.
        /// </summary>
        string ProcessRequest(string request, string user, string callerSid, bool callerIsAdmin, long callerSession)
        {
            // F8: the lines of a request go to SelfXService.Requests.log (rate limited); RunScript sets the scope of an action run.
            LogScope outerScope = logScope;
            logScope = LogScope.Request;
            // R7 (Q2): Issues_List.xml, Health_Config.xml and Tool_Config.xml are read at most once during this request
            // (LoadSettingsDocument). The results live only until the request ends; the next request reads the files again.
            Dictionary<string, SettingsRead> outer = requestSettings;
            requestSettings = new Dictionary<string, SettingsRead>(StringComparer.OrdinalIgnoreCase);
            try
            {
                return ProcessOneRequest(request, user, callerSid, callerIsAdmin, callerSession);
            }
            finally
            {
                requestSettings = outer;
                logScope = outerScope;
            }
        }

        /// <summary>
        /// F8: the text of an invalid request for its log line (R11): cleaned, at most MaxRequestTextLogLength characters in quotes,
        /// and the length when it was longer.
        /// </summary>
        static string QuoteRequestText(string text)
        {
            if (text == null) text = "";
            string shown = "'" + CleanLogLine(text, MaxRequestTextLogLength) + "'";
            return text.Length > MaxRequestTextLogLength ? shown + " (" + text.Length.ToString(CultureInfo.InvariantCulture) + " characters)" : shown;
        }

        string ProcessOneRequest(string request, string user, string callerSid, bool callerIsAdmin, long callerSession)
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
            // F10: every limit per user (pauses, HEALTH in progress) and the queue of the slot are keyed by the SID of the caller's token.
            // A caller whose SID cannot be read (a client at the impersonation level Anonymous, a failed impersonation) would otherwise get
            // a second set of limits and a second place in the queue next to its own; it gets nothing but PING and STATUS, which take no
            // slot and have no limit per user. The window connects at the level Identification (SelfXServiceClient.ps1), at which the SID
            // can be read.
            if (!IsCallerSidKnown(callerSid))
            {
                return Refuse(ReasonCallerWithoutSid, "ERROR Action is not allowed", "Rejected request from a caller without a readable SID (" + user + ").", RefusalLog.Rejected);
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
                        if (!IsHealthCheckName(healthMatch.Groups[2].Value))
                        {
                            return Refuse(ReasonHealthInvalidName, "ERROR Invalid health check name", "HEALTH request from " + user + " refused: the check name is not valid base64 of a plain text.", RefusalLog.Quiet);
                        }
                        filter += " -OnlyName " + healthMatch.Groups[2].Value;
                    }
                }
                // A full check that ran in the last minute is not run again. The write time of the cache alone does not say that: a check of a
                // single row writes the file too, and the other rows in it can be old.
                TimeSpan sinceFullCheck = DateTime.UtcNow - new DateTime(Interlocked.Read(ref lastFullHealthTicks), DateTimeKind.Utc);
                if (filter.Length == 0 && sinceFullCheck >= TimeSpan.Zero && sinceFullCheck <= TimeSpan.FromSeconds(HealthCacheReuseSeconds))
                {
                    string cached = ReadFreshHealthCache(TimeSpan.FromSeconds(HealthCacheReuseSeconds));
                    if (cached != null) return "HEALTH " + Convert.ToBase64String(Encoding.UTF8.GetBytes(cached));
                }
                // Per user, a short pause after each check.
                string healthKey = "HEALTH|" + LimitKey(callerSid);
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
                    // R6b (S5): HEALTH does not take the run slot (runLock) of RUN and APPRETRY. It has its own slot (healthLock). A repair
                    // that is running keeps HEALTH away (as before). A single-check request has no cache (the status after a repair must be
                    // fresh), so a limit of its own is needed: one run and at most MaxWaitingHealthRequests waiting request, every other
                    // request is BUSY at once (no pipe connection waits for minutes).
                    // F10: HEALTH passes the same gate as RUN and APPRETRY (TryEnterSlot): it is refused while an action runs (R06) and while
                    // the free slot is kept for another caller (R37), and it waits for its turn in the same queue. A repair still runs next
                    // to a check, unless another caller waits in the queue for an action before it (R38), so neither can push the other out
                    // for good. The waiting place behind a health run goes only to the first caller of the queue (otherwise R34).
                    string healthTurnKey = LimitKey(callerSid);
                    bool healthQueueFull;
                    SlotResult healthSlot = TryEnterSlot(healthTurnKey, SlotKind.Health, out healthQueueFull);
                    string healthFull = healthQueueFull ? TurnQueueFullNote() : "";
                    if (healthSlot == SlotResult.TurnOfAnother)
                    {
                        return Refuse(ReasonTurnOfAnother, "BUSY", "Busy: HEALTH request from " + user + " refused (the free slot is kept for another caller for at most " + TurnReservationSeconds + " s)." + healthFull, RefusalLog.Quiet);
                    }
                    if (healthSlot == SlotResult.ActionRunning)
                    {
                        return Refuse(ReasonHealthSlotBusy, "BUSY", "Busy: HEALTH request from " + user + " refused (an action is running)." + healthFull, RefusalLog.Quiet);
                    }
                    if (healthSlot == SlotResult.HealthRunning)
                    {
                        return Refuse(ReasonHealthWaitingFull, "BUSY", "Busy: HEALTH request from " + user + " refused (a health run is in progress; the waiting place is taken or other callers wait before this one)." + healthFull, RefusalLog.Quiet);
                    }
                    if (healthSlot == SlotResult.WaitForHealth)
                    {
                        // A health run (of a user or the background check) is in progress: wait for it in the one waiting place, as the first
                        // caller of the queue.
                        bool acquired = false;
                        try
                        {
                            // A running background collection finishes first (at most HealthTimeoutSeconds).
                            acquired = healthLock.Wait(TimeSpan.FromSeconds(HealthTimeoutSeconds + 10));
                        }
                        finally
                        {
                            healthWaiting.Release();
                            healthSlot = FinishHealthWait(healthTurnKey, acquired);
                        }
                        if (healthSlot == SlotResult.HealthRunning)
                        {
                            StartCooldown(healthKey, HealthCooldownSeconds);
                            return Refuse(ReasonHealthLockTimeout, "BUSY", "Busy: HEALTH request from " + user + " refused (a health run did not end in time).", RefusalLog.Quiet);
                        }
                        // A request that waited for the slot checks again (FinishHealthWait): a repair keeps HEALTH away (R06), also after the
                        // wait, and so does the turn of another caller (R37).
                        if (healthSlot == SlotResult.ActionRunning)
                        {
                            StartCooldown(healthKey, HealthCooldownSeconds);
                            return Refuse(ReasonHealthSlotBusy, "BUSY", "Busy: HEALTH request from " + user + " refused (an action started while the request waited).", RefusalLog.Quiet);
                        }
                        if (healthSlot != SlotResult.Taken)
                        {
                            StartCooldown(healthKey, HealthCooldownSeconds);
                            return Refuse(ReasonTurnOfAnother, "BUSY", "Busy: HEALTH request from " + user + " refused (the free slot is kept for another caller for at most " + TurnReservationSeconds + " s).", RefusalLog.Quiet);
                        }
                    }
                    try
                    {
                        return RunScript(healthScript, "HealthStatus.ps1", HealthTimeoutSeconds, user, true, filter);
                    }
                    finally
                    {
                        LeaveSlot(healthTurnKey, SlotKind.Health);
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
                // F8: only the start of the text (MaxRequestTextLogLength) and its length.
                return Refuse(ReasonInvalidScriptName, "ERROR Invalid action", "Rejected invalid request from " + user + ": " + QuoteRequestText(scriptName) + ".", RefusalLog.Rejected);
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
            PolicySnapshot policy = ReadCurrentPolicy();
            if (IsBlockedByPolicy(scriptName, policy))
            {
                return Refuse(ReasonPolicyBlocked, "ERROR Action is not allowed", "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: the action is blocked by the policy (BlockedActions).", RefusalLog.Rejected);
            }
            // F20: while group policy writes BlockedActions again (or the key cannot be read) the reading above may miss the Id; an Id that
            // a protected reading listed still blocks the script until a settled reading no longer lists it, for every caller.
            if (IsHeldByPolicy(scriptName, policy))
            {
                return Refuse(ReasonPolicyHeld, "ERROR Action is not allowed", "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: BlockedActions of the policy listed the action and is not settled (changed or missing less than " + PolicyListSettleSeconds + " s ago, written in the future, or it cannot be read).", RefusalLog.Rejected);
            }

            // Mode TerminalServer (from Windows, IsTerminalServer): an action that is not classified TerminalServer Show is refused for
            // every caller, also for elevated administrators. The window hides these actions, but the window is no security boundary.
            // No file, setting or request can switch the mode; version data that cannot be read count as TerminalServer (fail closed).
            if (hideOnTerminalServer && IsTerminalServer())
            {
                return Refuse(ReasonTerminalServer, "ERROR TerminalServer",
                    "Request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: the action is not available on a terminal server (mode TerminalServer).",
                    RefusalLog.Rejected, EventTerminalServerRefused, "A SelfX action that is not available on a terminal server or session host (mode TerminalServer) was requested and refused. Details are in SelfXService.Requests.log in the protected log folder.");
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
            string runKey = "RUN|" + LimitKey(callerSid) + "|" + scriptName.ToLowerInvariant();
            if (InCooldown(runKey))
            {
                return Refuse(ReasonRunRateLimit, "BUSY", "Rate limit: request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused.", RefusalLog.Rejected);
            }
            // F8: at most MaxActionStartsPerUserPerHour starts of System actions per caller SID in the last hour; each start adds its lines
            // to the audit log. Checked before the run slot (a refused caller does not hold it) and taken with it.
            string limitLine = "Rate limit: request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ") refused: at most " +
                MaxActionStartsPerUserPerHour + " System actions per hour.";
            if (!TryTakeActionStart(LimitKey(callerSid), false))
            {
                return Refuse(ReasonActionStartLimit, "BUSY", limitLine, RefusalLog.Rejected);
            }
            // Refuse concurrent repairs rather than queueing potentially conflicting changes. F10: one gate for actions and checks; a
            // caller refused because the slot is busy waits in the queue for its turn (TryEnterSlot), so one user cannot keep the slot by
            // starting the next action right after the last one.
            string turnKey = LimitKey(callerSid);
            bool queueFull;
            SlotResult slot = TryEnterSlot(turnKey, SlotKind.Action, out queueFull);
            if (slot != SlotResult.Taken)
            {
                return RefuseActionSlot(slot, queueFull, "request for '" + scriptName + "' from " + LogSid(callerSid) + " (" + user + ")");
            }
            // The start is taken inside the try block, so the slot is freed (LeaveSlot) on every way out.
            bool started = false;
            try
            {
                if (!TryTakeActionStart(turnKey, true))
                {
                    // Another request of the same caller took the last start meanwhile.
                    return Refuse(ReasonActionStartLimit, "BUSY", limitLine, RefusalLog.Rejected);
                }
                started = true;
                return RunScript(scriptPath, scriptName, timeoutSeconds, user, false, "", callerSid, false, callerIsAdmin);
            }
            finally
            {
                LeaveSlot(turnKey, SlotKind.Action);
                if (started) StartCooldown(runKey, RunCooldownSeconds);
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
            PolicySnapshot policy = ReadCurrentPolicy();
            if (IsBlockedByPolicy(AppRetryScript, policy))
            {
                return Refuse(ReasonPolicyBlocked, "ERROR Action is not allowed", "App retry from " + user + " refused: the action is blocked by the policy (BlockedActions).", RefusalLog.Rejected);
            }
            // F20: as RUN, a kept Id still blocks the script while the list is not settled.
            if (IsHeldByPolicy(AppRetryScript, policy))
            {
                return Refuse(ReasonPolicyHeld, "ERROR Action is not allowed", "App retry from " + user + " refused: BlockedActions of the policy listed the action and is not settled (changed or missing less than " + PolicyListSettleSeconds + " s ago, written in the future, or it cannot be read).", RefusalLog.Rejected);
            }
            // Intune installs no apps on Windows Server; the repair is classified Hide there and refused for every caller.
            if (hideOnTerminalServer && IsTerminalServer())
            {
                return Refuse(ReasonTerminalServer, "ERROR TerminalServer",
                    "App retry from " + user + " refused: the action is not available on a terminal server (mode TerminalServer).",
                    RefusalLog.Rejected, EventTerminalServerRefused, "A SelfX action that is not available on a terminal server or session host (mode TerminalServer) was requested and refused. Details are in SelfXService.Requests.log in the protected log folder.");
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
            string runKey = "RUN|" + LimitKey(callerSid) + "|" + AppRetryScript.ToLowerInvariant();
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
            // F8: the same start limit per caller SID as RUN (both together).
            string limitLine = "Rate limit: app retry from " + LogSid(callerSid) + " (" + user + ") refused: at most " + MaxActionStartsPerUserPerHour + " System actions per hour.";
            if (!TryTakeActionStart(LimitKey(callerSid), false))
            {
                return Refuse(ReasonActionStartLimit, "BUSY", limitLine, RefusalLog.Rejected);
            }
            // F10: the same gate and queue of the slot as RUN.
            string turnKey = LimitKey(callerSid);
            bool queueFull;
            SlotResult slot = TryEnterSlot(turnKey, SlotKind.Action, out queueFull);
            if (slot != SlotResult.Taken)
            {
                return RefuseActionSlot(slot, queueFull, "app retry from " + user);
            }
            // The start is taken inside the try block, so the slot is freed (LeaveSlot) on every way out.
            bool started = false;
            try
            {
                if (!TryTakeActionStart(turnKey, true))
                {
                    return Refuse(ReasonActionStartLimit, "BUSY", limitLine, RefusalLog.Rejected);
                }
                started = true;
                // F8: part of the start of an action (bounded by the start limit), so in the audit log.
                LogAudit("App retry for " + appId + " requested by " + user + ".");
                return RunScript(scriptPath, AppRetryScript, timeoutSeconds, user, false, "", callerSid, false, callerIsAdmin, appId);
            }
            finally
            {
                LeaveSlot(turnKey, SlotKind.Action);
                if (started) StartCooldown(runKey, RunCooldownSeconds);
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

        /// <summary>
        /// The name of a check in a HEALTH request (base64): valid UTF-8 without control characters and line breaks. The name reaches the
        /// log of the collector; a line break in it would be written with the indent of a whole line.
        /// </summary>
        static bool IsHealthCheckName(string encoded)
        {
            try
            {
                string name = new UTF8Encoding(false, true).GetString(Convert.FromBase64String(encoded));
                foreach (char c in name)
                {
                    UnicodeCategory category = CharUnicodeInfo.GetUnicodeCategory(c);
                    if (category == UnicodeCategory.Control || category == UnicodeCategory.LineSeparator || category == UnicodeCategory.ParagraphSeparator) return false;
                }
                return name.Trim().Length > 0;
            }
            catch (FormatException) { return false; }
            catch (ArgumentException) { return false; }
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
    }
}
