/*
Summary:
    Part of the service SelfXService.exe: Script start: environment of the child, start in the job of the run, output, end line and events.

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
        /// Run PowerShell under the service identity and log bounded output and completion.
        /// </summary>
        string RunScript(string scriptPath, string scriptName, int timeoutSeconds, string user, bool health = false, string healthFilter = "", string callerSid = null, bool background = false, bool callerIsAdmin = false, string appId = null)
        {
            // F8: the lines of an action go to the audit log, the lines of a HEALTH run of a request to SelfXService.Requests.log.
            LogScope previousScope = EnterRunScope(health, background);
            try
            {
                return RunScriptChecked(scriptPath, scriptName, timeoutSeconds, user, health, healthFilter, callerSid, background, callerIsAdmin, appId);
            }
            finally
            {
                logScope = previousScope;
            }
        }

        /// <summary>The body of RunScript, in the log scope of the run.</summary>
        string RunScriptChecked(string scriptPath, string scriptName, int timeoutSeconds, string user, bool health, string healthFilter, string callerSid, bool background, bool callerIsAdmin, string appId)
        {
            // N6: no new process while the service stops (it would outlive the job object that was just ended).
            if (stopping)
            {
                LogCheckProblem(ReasonServiceStopping, ReasonTag(ReasonServiceStopping) + "The service is stopping; '" + scriptName + "' was not started.");
                return "ERROR Service is stopping";
            }
            // The rights of the data folder as they are now, not as at the last check of the background loop.
            VerifyDataFolder();
            // PowerShell 7 at its fixed machine-wide location (no PATH search, no user-writable folder). A missing
            // installation fails the action with a clear text instead of running anything else.
            if (health && !dataFolderSafe)
            {
                // Log writes nothing while the data folder is not protected (event 4004 reports it); the line is kept for the list of codes.
                LogCheckProblem(ReasonDataFolderUnsafe, ReasonTag(ReasonDataFolderUnsafe) + "The data folder is not protected; '" + scriptName + "' was not started.");
                return "ERROR Data folder is not protected";
            }
            // The .NET runtime of the service as of the last check (start, then every RuntimeCheckInterval): a SYSTEM process must not go on
            // loading code that normal users can change.
            if (!runtimeSafe)
            {
                LogCheckProblem(ReasonRuntimeUnprotected, ReasonTag(ReasonRuntimeUnprotected) + "The .NET runtime of the service is not protected; '" + scriptName + "' was not started.");
                return "ERROR The .NET runtime is not protected";
            }
            string powershell = PowerShellPath;
            if (!File.Exists(powershell))
            {
                LogCheckProblem(ReasonPowerShellMissing, ReasonTag(ReasonPowerShellMissing) + "PowerShell 7 not found at '" + powershell + "'; '" + scriptName + "' was not started.");
                return "ERROR PowerShell 7 is not installed";
            }
            string unprotectedReason;
            // Never waits for a user who holds pwsh.exe or a folder above it with an oplock (SafeTree.ReadSecurityNoWait): the caller holds the
            // only slot for actions or checks here, so a wait would keep every other user out.
            if (!IsPowerShellProtected(powershell, out unprotectedReason))
            {
                LogCheckProblem(ReasonPowerShellUnprotected, ReasonTag(ReasonPowerShellUnprotected) + "PowerShell 7 is not protected: " + unprotectedReason + "; '" + scriptName + "' was not started.");
                SecurityEvent(EventPowerShellUnprotected, EventLogEntryType.Warning, "PowerShell 7 is not protected against changes by normal users: " + unprotectedReason + ". SelfX actions as SYSTEM are not started.");
                return "ERROR PowerShell 7 is not protected";
            }
            // PowerShell 7 must be signed by Microsoft (the same rule as Install.ps1). The file is opened once without write and delete
            // sharing; the signature is read through that handle, and the handle stays open until the script has ended, so nobody can
            // exchange pwsh.exe between the check and the start. The open comes before the version check: Windows reads version 0.0 from a
            // file that another program holds without sharing, which would look like an old PowerShell 7 (R25) and write no event.
            FileStream pinnedPowerShell = OpenPinnedPowerShell(powershell, scriptName);
            if (pinnedPowerShell == null)
            {
                return "ERROR PowerShell 7 is not trusted";
            }
            try
            {
                FileVersionInfo version = FileVersionInfo.GetVersionInfo(powershell);
                if (version.FileMajorPart < MinimumPowerShellMajor || (version.FileMajorPart == MinimumPowerShellMajor && version.FileMinorPart < MinimumPowerShellMinor))
                {
                    LogCheckProblem(ReasonPowerShellTooOld, ReasonTag(ReasonPowerShellTooOld) + "PowerShell " + version.FileMajorPart + "." + version.FileMinorPart + " found; " + MinimumPowerShellMajor + "." +
                        MinimumPowerShellMinor + " or newer is required; '" + scriptName + "' was not started.");
                    return "ERROR Your PowerShell 7 is too old";
                }
                string signatureReason;
                if (!IsPowerShellSigned(powershell, pinnedPowerShell, out signatureReason))
                {
                    LogCheckProblem(ReasonPowerShellUntrusted, ReasonTag(ReasonPowerShellUntrusted) + "PowerShell 7 is not trusted: " + signatureReason + "; '" + scriptName + "' was not started.");
                    SecurityEvent(EventPowerShellUnprotected, EventLogEntryType.Warning, "PowerShell 7 is not signed by Microsoft as expected: " + signatureReason + ". SelfX actions as SYSTEM are not started.");
                    return "ERROR PowerShell 7 is not trusted";
                }
                return RunCheckedScript(powershell, scriptPath, scriptName, timeoutSeconds, user, health, healthFilter, callerSid, background, callerIsAdmin, appId);
            }
            finally { pinnedPowerShell.Dispose(); }
        }

        /// <summary>
        /// Open pwsh.exe for the signature check without write and delete sharing (RunScript keeps the handle until the script has ended).
        /// Returns null when it cannot be opened, for example because another program holds it without sharing: log line R42 and event
        /// 4003 (rate limited per event ID, so a user who holds the file in a loop cannot flood the event log). A file held with an oplock
        /// counts as in use at once (SafeTree.OpenReadNoWait): a normal open would wait for its holder without end, in the slot of all users.
        /// </summary>
        FileStream OpenPinnedPowerShell(string powershell, string scriptName)
        {
            try { return SafeTree.OpenReadNoWait(powershell); }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException)
            {
                LogCheckProblem(ReasonPowerShellUntrusted, ReasonTag(ReasonPowerShellUntrusted) + "PowerShell 7 is not trusted: it could not be opened for the signature check (" + ex.GetType().Name + "); '" + scriptName + "' was not started.");
                SecurityEvent(EventPowerShellUnprotected, EventLogEntryType.Warning, "PowerShell 7 could not be opened for the signature check (" + ex.GetType().Name + "). SelfX actions as SYSTEM are not started.");
                return null;
            }
        }

        /// <summary>
        /// The checks of the installation and the start, after PowerShell 7 was checked and pinned (RunScript). Split from RunScript so
        /// the handle of pwsh.exe stays open around both.
        /// </summary>
        string RunCheckedScript(string powershell, string scriptPath, string scriptName, int timeoutSeconds, string user, bool health, string healthFilter, string callerSid, bool background, bool callerIsAdmin, string appId)
        {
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
            // F8: the same scope as RunScript (a test can call StartScript on its own).
            LogScope previousScope = EnterRunScope(health, background);
            string runId = NewRunId();
            try
            {
                // R6a: the job object of this run, before anything starts. Without it nothing starts (fail closed): processes of the
                // script could not be ended at a timeout or a stop.
                bool refusedStopping;
                ChildJob runJob = OpenRunJob(out refusedStopping);
                if (runJob == null)
                {
                    if (refusedStopping)
                    {
                        LogCheckProblem(ReasonServiceStopping, ReasonTag(ReasonServiceStopping) + "The service is stopping; '" + scriptName + "' was not started (run " + runId + ").");
                        return "ERROR Service is stopping";
                    }
                    LogCheckProblem(ReasonJobUnavailable, ReasonTag(ReasonJobUnavailable) + "The job object for run " + runId + " could not be created; '" + scriptName + "' was not started.");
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
            finally
            {
                logScope = previousScope;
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
            // PowerShell 7 is a .NET program: DOTNET_STARTUP_HOOKS or a profiler of the environment would load code into it.
            SelfXRuntime.RemoveRuntimeVariables(startInfo.EnvironmentVariables);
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
                        // R6a-R: the stop ended the job (EndRunJobs) and with it PowerShell. The answer stays DONE with the exit code;
                        // event 4012 names the result ServiceStopped (below).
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
                    // Events 4024 and 4025 from the rows Updates and SecureBoot.
                    ReportWindowsProblems(text);
                    // Only a full collection describes the whole device (a single check has only its own rows).
                    if (string.IsNullOrEmpty(healthFilter))
                    {
                        WriteInventory(text);
                        Interlocked.Exchange(ref lastFullHealthTicks, DateTime.UtcNow.Ticks);
                    }
                }
            }
            else if (result != "DONE 0" && runJob.EndedByStop)
            {
                // The stop of the service ended the run (EndRunJobs): the exit code is the one TerminateJobObject set, not one of the
                // script, so 4012 says ServiceStopped without an exit code. A run that ended with 0 before the stop stays a success.
                WriteEventRecord(EventActionFailed, EventLogEntryType.Warning,
                    ActionEventFields(EventActionFailed, scriptName, ServiceStoppedResult, EventNoValue, seconds, eventSid, callerIsAdmin, runId));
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
            // the answer and the status cache; it is not copied into the log. F8: an action keeps a short part of the output in the audit
            // log and its whole output in SelfXService.Requests.log (LogRunEnd).
            string endLine = "End '" + scriptName + "' for " + LogSid(callerSid) + " requested by " + user + ": " + result + " after " + (int)watch.Elapsed.TotalSeconds + " s (" + times + ").";
            if (health && result == "DONE 0" && !outputOverflow)
            {
                Log(endLine + (text.Length > 0 ? " Status data: " + text.Length + " characters." : ""));
            }
            else
            {
                LogRunEnd(endLine, runId, scriptName, callerSid, text, outputOverflow);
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
    }
}
