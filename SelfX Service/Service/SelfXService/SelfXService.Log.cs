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
}
