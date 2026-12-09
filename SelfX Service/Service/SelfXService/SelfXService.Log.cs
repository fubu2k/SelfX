/*
Summary:
    Part of the service SelfXService.exe: Service log: cleaning of log text, refused requests, trace summary, data folder, rotation.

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
        /// F8: where a line of Log goes. Service (the default of every thread: start, stop, timer, housekeeping, background check) and
        /// ActionRun (a RUN or APPRETRY run, bounded by MaxActionStartsPerUserPerHour) write to the audit log AuditLogName. Request (a
        /// pipe request is handled) and HealthRun (a HEALTH run of a request) write to RequestLogName through the rate limit of the
        /// rejected requests: a user can repeat them at will.
        /// </summary>
        enum LogScope { Service, Request, ActionRun, HealthRun }

        // F8: the scope of the current thread (HandleConnection, ProcessRequest and RunScript set it and put the previous one back).
        [ThreadStatic] static LogScope logScope;

        /// <summary>F8: true while the lines of this thread go to RequestLogName (a pipe request, a HEALTH run of a request).</summary>
        static bool InRequestScope()
        {
            return logScope == LogScope.Request || logScope == LogScope.HealthRun;
        }

        /// <summary>
        /// F8: sets the scope of a run (RunScript, StartScript) and returns the previous one for the finally block. The background check
        /// keeps the scope of its thread (Service); a HEALTH run of a request is HealthRun, every other run ActionRun.
        /// </summary>
        static LogScope EnterRunScope(bool health, bool background)
        {
            LogScope previous = logScope;
            if (!background) logScope = health ? LogScope.HealthRun : LogScope.ActionRun;
            return previous;
        }

        /// <summary>
        /// Log a rejected request to RequestLogName, at most MaxRejectedLogsPerWindow per minute; the rest is only counted and named in
        /// one summary line: by the next rejection after the minute, by the timer (ReportRejectedLogs) or when the service stops. B60:
        /// the event (eventId other than 0) is written for every rejection, also when its line is left out; the rate limit of the
        /// event log (MaxSecurityEventsPerWindow per ID, then 4099 with the count) is the only limit of the log SelfX, so 4099 names
        /// every rejection and no more entries are written than before. eventId 0 writes no event (Quiet refusals).
        /// </summary>
        void LogRejected(string message, int eventId = EventRejected, string eventText = null)
        {
            WriteRequestEntryLimited(CleanLogText(message));
            // The text of the event is fixed (nothing from the request); WriteEventRecord applies the limit of the event log.
            if (eventId != 0) SecurityEvent(eventId, EventLogEntryType.Warning, eventText ?? "A request or connection to the SelfX service was rejected. Details are in SelfXService.Requests.log in the protected log folder.");
        }

        /// <summary>
        /// F8: append an entry (already cleaned) to RequestLogName within the limit of the rejected requests (MaxRejectedLogsPerWindow
        /// per RejectedLogWindow, shared by every line a request can cause); an entry over the limit is only counted for the summary
        /// line (RejectedSummary).
        /// </summary>
        void WriteRequestEntryLimited(string entry)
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
                WriteLogEntry(RequestLogName, summary);
            }
            if (write)
            {
                WriteLogEntry(RequestLogName, entry);
            }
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
        /// R1: write a trace line to RequestLogName (F8), at most MaxTraceLogsPerWindow per minute (own window, so the trace neither uses
        /// up nor goes around the limit of the rejected requests of B60); the rest is counted and named in one summary line by the next
        /// trace line after the minute, by the timer (ReportTraceLogs) or when the service stops.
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
            if (summary != null) WriteLogEntry(RequestLogName, CleanLogText(summary));
            if (write) WriteLogEntry(RequestLogName, CleanLogText(line));
        }

        /// <summary>The summary line for the trace lines that SelfXService.Requests.log left out.</summary>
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
            WriteLogEntry(RequestLogName, CleanLogText(summary));
            return true;
        }

        /// <summary>The summary line for the rejected requests that SelfXService.Requests.log left out.</summary>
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
            WriteLogEntry(RequestLogName, CleanLogText(summary));
            return true;
        }

        /// <summary>
        /// The rights to change a folder of the data folder (or, through a rule for its entries, a file in it): WriteData, AppendData,
        /// WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions, TakeOwnership and the generic
        /// rights. The same mask as in Sources\SelfXLog.ps1 (Test-SelfXLogMachineFolder); Test-ServicePipe.ps1 compares both.
        /// </summary>
        const int DataFolderChangeRights = 0x520D0156;

        /// <summary>
        /// Check ProgramData\SelfXService: no link, an owner that only administrators can set, and no right for any other account to
        /// change the folder or its entries (every allow rule counts). The installer prepares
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
                    DirectorySecurity security = directory.GetAccessControl();
                    SecurityIdentifier owner = (SecurityIdentifier)security.GetOwner(typeof(SecurityIdentifier));
                    string ownerSid = owner == null ? "" : owner.Value;
                    if (ownerSid != current && Array.IndexOf(TrustedOwnerSids, ownerSid) < 0)
                    {
                        reason = "'" + path + "' is owned by an account that is not trusted";
                        return false;
                    }
                    foreach (FileSystemAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
                    {
                        if (rule.AccessControlType != AccessControlType.Allow || ((int)rule.FileSystemRights & DataFolderChangeRights) == 0) continue;
                        string writer = rule.IdentityReference.Value;
                        if (writer == current || Array.IndexOf(TrustedOwnerSids, writer) >= 0) continue;
                        reason = "'" + path + "' can be changed by an account that is not trusted (" + writer + ")";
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

        /// <summary>
        /// T7: the folder checked again just before it is used (a log line, the status cache), so a right that a user got since the last
        /// check (at most a minute ago) is found before the write or read, not after. Only the change to unsafe is taken here; the way
        /// back to safe stays with the check of the background loop and of a run, so a line or a read never turns the state safe.
        /// </summary>
        bool DataFolderStillSafe()
        {
            if (!dataFolderSafe) return false;
            VerifyDataFolder();
            return dataFolderSafe;
        }

        void VerifyDataFolder()
        {
            lock (dataFolderLock)
            {
                string reason;
                bool safe = CheckDataFolder(out reason);
                bool was = dataFolderSafe;
                dataFolderSafe = safe;
                if (!safe && was)
                {
                    // Nothing is written to the folder while it is not safe, so this goes to the Windows event log only.
                    SecurityEvent(EventDataFolderUnsafe, EventLogEntryType.Error, "The SelfX data folder is not protected: " + reason + ". The service writes no log, cache or report there until an administrator repairs it: remove the right of the other account; for a link or a foreign owner reinstall SelfX.");
                }
                else if (safe && !was)
                {
                    LogAudit("The data folder is protected again.");
                }
            }
        }

        /// <summary>
        /// Log one timestamped line: the text is cleaned and cut at MaxLogMessageLength (text from requests, user names, errors).
        /// F8: in the scope of a request or of a HEALTH run of a request the line goes to RequestLogName through the rate limit of the
        /// rejected requests; otherwise (service, action run) to the audit log AuditLogName.
        /// </summary>
        void Log(string message)
        {
            string entry = CleanLogText(message);
            if (InRequestScope()) WriteRequestEntryLimited(entry);
            else WriteLogEntry(AuditLogName, entry);
        }

        /// <summary>
        /// F8: a line for the audit log whatever the scope: lines that are written once per change (debug mode, policy, a broken event
        /// log) or once per action start (bounded by MaxActionStartsPerUserPerHour).
        /// </summary>
        void LogAudit(string message)
        {
            WriteLogEntry(AuditLogName, CleanLogText(message));
        }

        /// <summary>
        /// F8: a problem of the checks before a start. reasonCode is its fixed code (one of CheckProblemReasons); message starts with the
        /// tag of that code (or with none for Service_FileCheck=Audit). Events point to these lines, so the first line of a code in
        /// CheckProblemRepeatInterval goes to the audit log, in every scope (action, HEALTH request, background check): who caused the
        /// problem does not matter. Every further line of that code in the interval, and a line of a code that is not in the list, goes
        /// to RequestLogName through the rate limit. The table is keyed by the fixed code only, never by the text: another file, script
        /// or run ID gives no further line in the audit log, and the table never grows beyond CheckProblemReasons.Length. The time is
        /// kept over a restart (SaveAuditLimits).
        /// </summary>
        void LogCheckProblem(string reasonCode, string message)
        {
            string entry = CleanLogText(message);
            bool audit = false;
            if (Array.IndexOf(CheckProblemReasons, reasonCode) >= 0)
            {
                lock (logLock)
                {
                    DateTime now = eventClockForTest ?? DateTime.UtcNow;
                    DateTime last;
                    // A time after now: the clock was set back (only an administrator can); the line is written.
                    audit = !checkProblemLogged.TryGetValue(reasonCode, out last) || now - last >= CheckProblemRepeatInterval || now < last;
                    if (audit) checkProblemLogged[reasonCode] = now;
                }
            }
            if (!audit)
            {
                WriteRequestEntryLimited(entry);
                return;
            }
            WriteLogEntry(AuditLogName, entry);
            SaveAuditLimits();
        }

        /// <summary>
        /// F8 (R40): the check before a start met a file that another program holds (IsFileInUse). One line of fixed text, without the
        /// name of the file (every user who may read the file can cause it, as often as requests allow), through the rate limit of the
        /// rejected requests in RequestLogName and without an event of its own: never a line of the audit log. started: the start goes on
        /// anyway (Service_FileCheck=Audit); the line then has no reason code, as the line of R30.
        /// </summary>
        void LogFilesInUse(string scriptName, bool started)
        {
            LogRejected((started ? "" : ReasonTag(ReasonFileInUse)) + "An installed file of SelfX is in use by another program and could not be checked; '" + scriptName +
                (started ? "' is started anyway (Service_FileCheck=Audit)." : "' was not started."), 0);
        }

        /// <summary>F8: seconds since 1970-01-01 of a time of the service (UTC; the kind is not used), for AuditLimitsFileName.</summary>
        static long ToUnixSeconds(DateTime time)
        {
            return (time.Ticks - DateTime.UnixEpoch.Ticks) / TimeSpan.TicksPerSecond;
        }

        /// <summary>F8: the time (UTC) of seconds since 1970-01-01, or false when they are outside the range of DateTime.</summary>
        static bool TryFromUnixSeconds(long seconds, out DateTime time)
        {
            time = DateTime.MinValue;
            if (seconds < 0 || seconds > (DateTime.MaxValue.Ticks - DateTime.UnixEpoch.Ticks) / TimeSpan.TicksPerSecond) return false;
            time = new DateTime(DateTime.UnixEpoch.Ticks + seconds * TimeSpan.TicksPerSecond, DateTimeKind.Utc);
            return true;
        }

        /// <summary>
        /// F8: the record of both limits of the audit log, {"CheckProblems":{"&lt;code&gt;":&lt;seconds&gt;},"ActionStarts":{"&lt;SID&gt;":[&lt;seconds&gt;,..]}}
        /// (seconds since 1970-01-01 UTC). Nothing else: no user name, no script, no text. The codes are sorted; the callers come with the
        /// latest start first, and a caller that would make the record larger than maxBytes is left out together with every caller whose
        /// latest start is older (only with more than about 150 callers who started actions in the same hour).
        /// </summary>
        static byte[] BuildAuditLimits(Dictionary<string, List<DateTime>> starts, Dictionary<string, DateTime> problems, int maxBytes)
        {
            List<string> codes = new List<string>(problems.Keys);
            codes.Sort(StringComparer.Ordinal);
            List<KeyValuePair<string, List<DateTime>>> callers = new List<KeyValuePair<string, List<DateTime>>>(starts);
            foreach (KeyValuePair<string, List<DateTime>> caller in callers) caller.Value.Sort();
            callers.Sort(delegate(KeyValuePair<string, List<DateTime>> a, KeyValuePair<string, List<DateTime>> b)
            {
                int order = b.Value[b.Value.Count - 1].CompareTo(a.Value[a.Value.Count - 1]);
                return order != 0 ? order : string.CompareOrdinal(a.Key, b.Key);
            });
            using (MemoryStream buffer = new MemoryStream())
            {
                using (Utf8JsonWriter writer = new Utf8JsonWriter(buffer))
                {
                    writer.WriteStartObject();
                    writer.WriteStartObject("CheckProblems");
                    foreach (string code in codes) writer.WriteNumber(code, ToUnixSeconds(problems[code]));
                    writer.WriteEndObject();
                    writer.WriteStartObject("ActionStarts");
                    foreach (KeyValuePair<string, List<DateTime>> caller in callers)
                    {
                        // The SID, quotes, colon, brackets and comma, at most 21 characters per start, and the end of both objects.
                        long size = writer.BytesCommitted + writer.BytesPending + caller.Key.Length + 6 + 21L * caller.Value.Count + 2;
                        if (size > maxBytes) break;
                        writer.WriteStartArray(caller.Key);
                        foreach (DateTime start in caller.Value) writer.WriteNumberValue(ToUnixSeconds(start));
                        writer.WriteEndArray();
                    }
                    writer.WriteEndObject();
                    writer.WriteEndObject();
                }
                return buffer.ToArray();
            }
        }

        /// <summary>
        /// F8: reads the record of BuildAuditLimits into starts and problems. False when anything is not in that form: not an object of
        /// exactly CheckProblems and ActionStarts, a code that is not one of CheckProblemReasons, a name that is not a SID, a value that is
        /// not a whole number of seconds in the range of DateTime, a code or SID twice, no start or more than MaxActionStartsPerUserPerHour
        /// starts of one SID. Only times in the window before now are taken (a time after now - the clock was set back - is dropped, as
        /// in TryTakeActionStart); the starts of a SID are sorted.
        /// </summary>
        static bool ParseAuditLimits(string text, DateTime now, Dictionary<string, Queue<DateTime>> starts, Dictionary<string, DateTime> problems)
        {
            try
            {
                using (JsonDocument document = JsonDocument.Parse(text, new JsonDocumentOptions { MaxDepth = 4 }))
                {
                    JsonElement root = document.RootElement;
                    if (root.ValueKind != JsonValueKind.Object) return false;
                    bool sawProblems = false, sawStarts = false;
                    HashSet<string> seen = new HashSet<string>(StringComparer.Ordinal);
                    foreach (JsonProperty part in root.EnumerateObject())
                    {
                        if (part.Value.ValueKind != JsonValueKind.Object) return false;
                        if (part.NameEquals("CheckProblems") && !sawProblems)
                        {
                            sawProblems = true;
                            foreach (JsonProperty item in part.Value.EnumerateObject())
                            {
                                long seconds;
                                DateTime time;
                                if (Array.IndexOf(CheckProblemReasons, item.Name) < 0 || !seen.Add("C|" + item.Name) || item.Value.ValueKind != JsonValueKind.Number ||
                                    !item.Value.TryGetInt64(out seconds) || !TryFromUnixSeconds(seconds, out time)) return false;
                                if (time <= now && now - time < CheckProblemRepeatInterval) problems[item.Name] = time;
                            }
                        }
                        else if (part.NameEquals("ActionStarts") && !sawStarts)
                        {
                            sawStarts = true;
                            foreach (JsonProperty item in part.Value.EnumerateObject())
                            {
                                if (!SidFormPattern.IsMatch(item.Name) || !seen.Add("S|" + item.Name) || item.Value.ValueKind != JsonValueKind.Array) return false;
                                int count = item.Value.GetArrayLength();
                                if (count < 1 || count > MaxActionStartsPerUserPerHour) return false;
                                List<DateTime> kept = new List<DateTime>();
                                foreach (JsonElement value in item.Value.EnumerateArray())
                                {
                                    long seconds;
                                    DateTime time;
                                    if (value.ValueKind != JsonValueKind.Number || !value.TryGetInt64(out seconds) || !TryFromUnixSeconds(seconds, out time)) return false;
                                    if (time <= now && now - time < ActionStartWindow) kept.Add(time);
                                }
                                if (kept.Count == 0) continue;
                                kept.Sort();
                                starts[item.Name] = new Queue<DateTime>(kept);
                            }
                        }
                        else return false;
                    }
                    return sawProblems && sawStarts;
                }
            }
            catch (JsonException) { return false; }
        }

        /// <summary>
        /// F8: writes the record of both limits of the audit log (AuditLimitsFileName): the start times of actionStarts in the last
        /// ActionStartWindow and the times of checkProblemLogged in the last CheckProblemRepeatInterval, with the rules of WriteReportedFile
        /// (only while the data folder is safe, through a temporary file and a rename, never through a link, at most MaxCacheLength bytes;
        /// a failure is a log line). Called after a start was taken (TryTakeActionStart) and after a check problem went to the audit log,
        /// never under limitLock or logLock. The snapshot is taken under auditLimitsWriteLock, so the last write holds the newest state.
        /// </summary>
        void SaveAuditLimits()
        {
            if (!dataFolderSafe) return;
            lock (auditLimitsWriteLock)
            {
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                Dictionary<string, List<DateTime>> starts = new Dictionary<string, List<DateTime>>(StringComparer.Ordinal);
                lock (limitLock)
                {
                    foreach (KeyValuePair<string, Queue<DateTime>> entry in actionStarts)
                    {
                        List<DateTime> kept = new List<DateTime>();
                        foreach (DateTime start in entry.Value)
                        {
                            if (start <= now && now - start < ActionStartWindow) kept.Add(start);
                        }
                        if (kept.Count > 0) starts[entry.Key] = kept;
                    }
                }
                Dictionary<string, DateTime> problems = new Dictionary<string, DateTime>(StringComparer.Ordinal);
                lock (logLock)
                {
                    foreach (KeyValuePair<string, DateTime> entry in checkProblemLogged)
                    {
                        if (entry.Value <= now && now - entry.Value < CheckProblemRepeatInterval) problems[entry.Key] = entry.Value;
                    }
                }
                WriteReportedFile(auditLimitsFile, BuildAuditLimits(starts, problems, MaxCacheLength), AuditLimitsFileName, "the record of the hourly limits of the audit log");
            }
        }

        /// <summary>
        /// F8: takes both limits of the audit log from AuditLimitsFileName when the service starts (StartListening, after the check of the
        /// data folder, before the listener), so a restart of the service or of the device gives nobody new starts (R36) or new check
        /// problem lines in the audit log. Only while the data folder is safe (the folder Cache can be changed by SYSTEM and administrators
        /// only) and only into empty tables. No file: nothing to take, no line. A link or folder, a file larger than MaxCacheLength, text
        /// that is not UTF-8 or not in the form of BuildAuditLimits, or a read error: both limits start empty and one line says so (fail
        /// safe: the service starts). Read once through one handle. Returns the number of callers and codes taken over.
        /// </summary>
        int SeedAuditLimits()
        {
            if (!dataFolderSafe) return 0;
            DateTime now = eventClockForTest ?? DateTime.UtcNow;
            string problem;
            try
            {
                if (IsLinkOrFolder(auditLimitsFile))
                {
                    problem = "a link or a folder";
                }
                else if (!File.Exists(auditLimitsFile))
                {
                    return 0;
                }
                else
                {
                    string text = null;
                    using (FileStream stream = new FileStream(auditLimitsFile, FileMode.Open, FileAccess.Read, FileShare.Read))
                    {
                        if (stream.Length <= MaxCacheLength)
                        {
                            byte[] bytes = new byte[stream.Length];
                            stream.ReadExactly(bytes, 0, bytes.Length);
                            text = new UTF8Encoding(false, true).GetString(bytes);
                        }
                    }
                    Dictionary<string, Queue<DateTime>> starts = new Dictionary<string, Queue<DateTime>>(StringComparer.Ordinal);
                    Dictionary<string, DateTime> problems = new Dictionary<string, DateTime>(StringComparer.Ordinal);
                    if (text == null)
                    {
                        problem = "larger than " + MaxCacheLength.ToString(CultureInfo.InvariantCulture) + " bytes";
                    }
                    else if (!ParseAuditLimits(text, now, starts, problems))
                    {
                        problem = "not in the form that the service writes";
                    }
                    else
                    {
                        int taken = 0;
                        lock (limitLock)
                        {
                            if (actionStarts.Count == 0)
                            {
                                foreach (KeyValuePair<string, Queue<DateTime>> entry in starts) { actionStarts[entry.Key] = entry.Value; taken++; }
                            }
                        }
                        lock (logLock)
                        {
                            if (checkProblemLogged.Count == 0)
                            {
                                foreach (KeyValuePair<string, DateTime> entry in problems) { checkProblemLogged[entry.Key] = entry.Value; taken++; }
                            }
                        }
                        return taken;
                    }
                }
            }
            catch (Exception ex)
            {
                problem = "not readable (" + ex.GetType().Name + ")";
            }
            Log("The record of the hourly limits of the audit log (Cache\\" + AuditLimitsFileName + ") is " + problem + "; both limits start empty.");
            return 0;
        }

        /// <summary>
        /// D1: the output of a script as log lines: every output line is cleaned on its own (control characters, U+2028, U+2029 and
        /// U+0085 become '?') and cut at MaxOutputLineLength. Empty lines are left out.
        /// </summary>
        static List<string> OutputLogLines(string output)
        {
            List<string> lines = new List<string>();
            if (string.IsNullOrEmpty(output)) return lines;
            foreach (string line in output.Split(new string[] { "\r\n", "\n", "\r" }, StringSplitOptions.None))
            {
                if (line.Trim().Length == 0) continue;
                lines.Add(CleanLogLine(line, MaxOutputLineLength));
            }
            return lines;
        }

        /// <summary>
        /// D1: one entry of a first line (already cleaned) and the output lines below it, each indented by four spaces, so no output can
        /// start a line that looks like an entry with a time stamp; cut output is marked.
        /// </summary>
        static string OutputEntry(string firstLine, List<string> lines, bool outputCut)
        {
            StringBuilder entry = new StringBuilder(firstLine);
            foreach (string line in lines)
            {
                entry.Append(Environment.NewLine).Append("    ").Append(line);
            }
            if (outputCut)
            {
                entry.Append(Environment.NewLine).Append("    [output cut at ").Append(MaxOutputLength).Append(" characters]");
            }
            return entry.ToString();
        }

        /// <summary>
        /// F8 (before D1, LogWithOutput): the end line of a run and its output. A HEALTH run of a request writes both to RequestLogName
        /// through the rate limit. An action writes the end line to the audit log with at most MaxAuditOutputChars characters of the
        /// output in at most MaxAuditOutputLines lines; when that is not the whole output, a marker line follows and the whole output
        /// (up to MaxOutputLength) goes to RequestLogName as "Output of run <id> of '<script>' for <SID>: <n> characters." with the
        /// output lines below it. That entry is not rate limited: the starts of actions are (MaxActionStartsPerUserPerHour).
        /// </summary>
        void LogRunEnd(string endLine, string runId, string scriptName, string callerSid, string output, bool outputCut)
        {
            string end = CleanLogText(endLine);
            List<string> lines = OutputLogLines(output);
            if (InRequestScope())
            {
                WriteRequestEntryLimited(OutputEntry(end, lines, outputCut));
                return;
            }
            StringBuilder entry = new StringBuilder(end);
            bool shortened = outputCut;
            int chars = 0;
            int shown = 0;
            foreach (string line in lines)
            {
                if (shown >= MaxAuditOutputLines || chars >= MaxAuditOutputChars)
                {
                    shortened = true;
                    break;
                }
                string part = line;
                int room = MaxAuditOutputChars - chars;
                if (part.Length > room)
                {
                    // Never between the two halves of a surrogate pair.
                    if (room > 0 && char.IsHighSurrogate(part[room - 1])) room--;
                    part = part.Substring(0, room) + "...";
                    shortened = true;
                }
                entry.Append(Environment.NewLine).Append("    ").Append(part);
                chars += Math.Min(line.Length, room);
                shown++;
                if (part.Length != line.Length) break;
            }
            if (shortened)
            {
                entry.Append(Environment.NewLine).Append("    [output shortened; the whole output of run ").Append(CleanLogText(runId))
                    .Append(" is in ").Append(RequestLogName).Append("]");
            }
            WriteLogEntry(AuditLogName, entry.ToString());
            if (shortened)
            {
                string header = CleanLogText("Output of run " + runId + " of '" + scriptName + "' for " + LogSid(callerSid) + ": " +
                    (output ?? "").Length.ToString(CultureInfo.InvariantCulture) + " characters.");
                WriteLogEntry(RequestLogName, OutputEntry(header, lines, outputCut));
            }
        }

        /// <summary>
        /// D4, F8: the name of the older file number n of a log: 1 = <name>.old, n = <name>.n.old. Every name ends in .old, so the
        /// housekeeping (CleanupLogs, Log_Retention_Days) deletes them.
        /// </summary>
        static string LogGenerationName(string path, int number)
        {
            return number <= 1 ? path + ".old" : path + "." + number.ToString(CultureInfo.InvariantCulture) + ".old";
        }

        /// <summary>
        /// D4, F8: rotation of one log (AuditLogName or RequestLogName), called under logLock: the oldest file (number LogOldFiles) is
        /// deleted, every other older file moves one number up, the current file becomes <name>.old. A link is never followed: File.Move
        /// and File.Delete act on the name, and the log folder is checked before (dataFolderSafe).
        /// </summary>
        static void RotateLogFile(string path)
        {
            string oldest = LogGenerationName(path, LogOldFiles);
            if (File.Exists(oldest)) File.Delete(oldest);
            for (int number = LogOldFiles - 1; number >= 1; number--)
            {
                string from = LogGenerationName(path, number);
                if (File.Exists(from)) File.Move(from, LogGenerationName(path, number + 1));
            }
            File.Move(path, LogGenerationName(path, 1));
        }

        /// <summary>
        /// Append a timestamped entry (already cleaned by the caller) to one log of the log folder (fileName: AuditLogName or
        /// RequestLogName) with serialized size-based rotation. F8: both files rotate at MaxLogBytes in every mode and keep LogOldFiles
        /// older files.
        /// </summary>
        void WriteLogEntry(string fileName, string message)
        {
            if (!DataFolderStillSafe()) return;
            try
            {
                lock (logLock)
                {
                    Directory.CreateDirectory(logDirectory);
                    string path = Path.Combine(logDirectory, fileName);
                    FileInfo info = new FileInfo(path);
                    if (info.Exists && info.Length > MaxLogBytes)
                    {
                        RotateLogFile(path);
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
}
