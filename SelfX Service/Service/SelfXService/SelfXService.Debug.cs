/*
Summary:
    Part of the service SelfXService.exe: Debug mode (R1): the switch of the administrator, the pipe trace.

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
    }
}
