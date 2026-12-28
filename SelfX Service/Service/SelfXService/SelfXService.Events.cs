/*
Summary:
    Part of the service SelfXService.exe: Event log, reported health rows and inventory file.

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
        /// Enable the Windows event log entries (called only when running under the Service Control Manager).
        /// </summary>
        public void EnableSecurityEvents()
        {
            securityEventsEnabled = true;
        }

        /// <summary>
        /// Write a security-relevant event (4001-4008, 4018, 4019, 4020, 4021) to the log SelfX: one field, a fixed text. Returns true only when the
        /// entry was written (see WriteEventRecord).
        /// </summary>
        bool SecurityEvent(int id, EventLogEntryType type, string message)
        {
            return WriteEventRecord(id, type, new string[] { message });
        }

        /// <summary>True for the operational events 4010-4014, (R1) 4016-4017 and 4024-4025 (own rate limit), false for the security events
        /// (4001-4008, 4018, 4019, 4020, 4021).</summary>
        static bool IsOperationalEvent(int id)
        {
            return (id >= EventActionStarted && id <= EventAppInstallFailed) || id == EventDebugOn || id == EventDebugOff
                || id == EventUpdateFailed || id == EventSecureBootCertificates;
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
        /// SelfXService.Requests.log. Never throws (it would end the process).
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
                    LogAudit("Warning: an entry could not be written to the event log " + EventLogName + " (" + ex.GetType().Name + "). Install SelfX again.");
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
        /// Fields of 4011 (succeeded) and 4012 (failed): message, script, result (ExitCode, Timeout, StartError, PrivilegeError, ServiceStopped), exit code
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

        /// <summary>The text of a file of reported states (Health.reported.json, Apps.reported.json, Windows.reported.json) when it may be used, null otherwise:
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

        /// <summary>One Windows update of the field FailedUpdates: update ID, KB number ("-" without one), error code, failed attempts.</summary>
        sealed class FailedUpdate { public string Id; public string Kb; public string Code; public int Failures; }

        /// <summary>State of the Secure Boot certificates (field Certificates): status, error code and the ID of the event Windows wrote (0 = none).</summary>
        sealed class SecureBootCertificates { public string Status; public string Code; public int ErrorEvent; }

        /// <summary>
        /// Reads FailedUpdates of the row Updates and Certificates of the row SecureBoot from the JSON answer of HealthStatus.ps1. A field
        /// that is missing gives null: nothing is known (the check did not run, is switched off or could not read), which is not the same as an
        /// empty list. An entry in another form is left out. Title, detail and name of a row are never read.
        /// </summary>
        static void ReadWindowsProblems(string json, out List<FailedUpdate> updates, out SecureBootCertificates certificates)
        {
            updates = null;
            certificates = null;
            if (string.IsNullOrEmpty(json)) return;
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
                        JsonElement field;
                        if (id == "Updates" && row.TryGetProperty("FailedUpdates", out field) && field.ValueKind == JsonValueKind.Array)
                        {
                            updates = ReadFailedUpdates(field);
                        }
                        else if (id == "SecureBoot" && row.TryGetProperty("Certificates", out field) && field.ValueKind == JsonValueKind.Object)
                        {
                            string status = JsonText(field, "Status");
                            string code = JsonText(field, "Code");
                            int errorEvent = JsonNumber(field, "ErrorEvent");
                            if (!SecureBootStatePattern.IsMatch(status + " " + code)) continue;
                            certificates = new SecureBootCertificates { Status = status, Code = code, ErrorEvent = errorEvent > 0 && errorEvent <= ushort.MaxValue ? errorEvent : 0 };
                        }
                    }
                }
            }
            catch (JsonException) { }
        }

        /// <summary>The valid entries of the array FailedUpdates, each update ID once, at most MaxFailedUpdatesTracked.</summary>
        static List<FailedUpdate> ReadFailedUpdates(JsonElement list)
        {
            List<FailedUpdate> updates = new List<FailedUpdate>();
            HashSet<string> known = new HashSet<string>(StringComparer.Ordinal);
            foreach (JsonElement entry in list.EnumerateArray())
            {
                if (updates.Count >= MaxFailedUpdatesTracked) break;
                if (entry.ValueKind != JsonValueKind.Object) continue;
                string id = JsonText(entry, "Id");
                string code = JsonText(entry, "Code");
                string kb = JsonText(entry, "Kb");
                int failures = JsonNumber(entry, "Failures");
                // The update ID has the form of an app ID: a GUID in lower case.
                if (!AppIdPattern.IsMatch(id) || !InventoryAppCodePattern.IsMatch(code) || failures < 1 || !known.Add(id)) continue;
                updates.Add(new FailedUpdate { Id = id, Kb = UpdateKbPattern.IsMatch(kb) ? kb : EventNoValue, Code = code, Failures = failures });
            }
            return updates;
        }

        /// <summary>A whole number of a JSON object, or 0 when it is missing or something else.</summary>
        static int JsonNumber(JsonElement element, string name)
        {
            JsonElement value;
            int number;
            return element.TryGetProperty(name, out value) && value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out number) ? number : 0;
        }

        /// <summary>
        /// Writes event 4024 (fields: message, KB number, error code, failed attempts, update ID) for every update that failed repeatedly and was
        /// not reported with this error code, and event 4025 (fields: message, status, error code, event ID of Windows, previous status) when the
        /// Secure Boot certificates are not in place and status or error code changed. An update that is no longer in the list is forgotten, so it
        /// is reported again when it fails again. As with 4013, an event that was not written does not count as reported.
        /// </summary>
        void ReportWindowsProblems(string json)
        {
            List<FailedUpdate> updates;
            SecureBootCertificates certificates;
            ReadWindowsProblems(json, out updates, out certificates);
            lock (windowsStateLock)
            {
                if (updates != null)
                {
                    HashSet<string> listed = new HashSet<string>(StringComparer.Ordinal);
                    foreach (FailedUpdate update in updates) listed.Add(update.Id);
                    foreach (string key in new List<string>(windowsStates.Keys))
                    {
                        if (key != WindowsSecureBootKey && !listed.Contains(key)) windowsStates.Remove(key);
                    }
                    foreach (FailedUpdate update in updates)
                    {
                        // All reported codes count, so an update that fails with two codes in turn is not written again each time.
                        string reported;
                        if (!windowsStates.TryGetValue(update.Id, out reported)) reported = null;
                        string[] codes = reported == null ? new string[0] : reported.Split(' ');
                        if (codes.Length >= MaxCodesPerUpdate || Array.IndexOf(codes, update.Code) >= 0) continue;
                        if (WriteEventRecord(EventUpdateFailed, EventLogEntryType.Warning, new string[] {
                            "Windows could not install an update several times.", update.Kb, update.Code,
                            update.Failures.ToString(CultureInfo.InvariantCulture), update.Id })) windowsStates[update.Id] = reported == null ? update.Code : reported + " " + update.Code;
                    }
                }
                if (certificates != null)
                {
                    string state = certificates.Status + " " + certificates.Code;
                    string reported;
                    if (!windowsStates.TryGetValue(WindowsSecureBootKey, out reported)) reported = null;
                    if (reported != state && (certificates.Status == "Updated" || WriteEventRecord(EventSecureBootCertificates, EventLogEntryType.Warning, new string[] {
                        "The Secure Boot certificates of 2023 are not in place on this device.", certificates.Status,
                        certificates.Code == WindowsNoErrorCode ? EventNoValue : certificates.Code,
                        certificates.ErrorEvent == 0 ? EventNoValue : certificates.ErrorEvent.ToString(CultureInfo.InvariantCulture),
                        reported == null ? EventNoValue : reported.Substring(0, reported.IndexOf(' ')) }))) windowsStates[WindowsSecureBootKey] = state;
                }
            }
            WriteReportedWindowsStates();
        }

        /// <summary>
        /// Takes over what was reported with 4024 and 4025 from Windows.reported.json, with the rules of SeedReportedAppStates: a missing, old,
        /// future, oversized, empty, invalid or linked file seeds nothing (the first run then reports the state again). Returns the number of entries.
        /// </summary>
        int SeedReportedWindowsStates()
        {
            try
            {
                lock (windowsStateLock) { if (windowsStates.Count > 0) return 0; }
                string text = ReadReportedFile(windowsReportedFile);
                if (text == null) return 0;
                Dictionary<string, string> states = ParseReportedWindowsStates(text);
                if (states == null)
                {
                    Log("Windows.reported.json is not valid; failed updates and the Secure Boot certificates are reported again by the first run.");
                    return 0;
                }
                lock (windowsStateLock)
                {
                    if (windowsStates.Count > 0) return 0;
                    foreach (KeyValuePair<string, string> state in states) windowsStates[state.Key] = state.Value;
                    return windowsStates.Count;
                }
            }
            catch (Exception ex)
            {
                Log("What was reported with the events 4024 and 4025 could not be read (" + ex.GetType().Name + "); it is reported again by the first run.");
                return 0;
            }
        }

        /// <summary>The content of Windows.reported.json as key and state, or null when anything in it is not as the service writes it.</summary>
        static Dictionary<string, string> ParseReportedWindowsStates(string text)
        {
            try
            {
                using (JsonDocument document = JsonDocument.Parse(text, new JsonDocumentOptions { MaxDepth = 4 }))
                {
                    if (document.RootElement.ValueKind != JsonValueKind.Array) return null;
                    Dictionary<string, string> states = new Dictionary<string, string>(StringComparer.Ordinal);
                    foreach (JsonElement item in document.RootElement.EnumerateArray())
                    {
                        if (item.ValueKind != JsonValueKind.Object) return null;
                        string id = JsonText(item, "Id");
                        string state = JsonText(item, "State");
                        bool valid = id == WindowsSecureBootKey ? SecureBootStatePattern.IsMatch(state) : AppIdPattern.IsMatch(id) && UpdateCodesPattern.IsMatch(state);
                        // The updates and one entry for the certificates.
                        if (!valid || states.ContainsKey(id) || states.Count > MaxFailedUpdatesTracked) return null;
                        states[id] = state;
                    }
                    return states;
                }
            }
            catch (JsonException) { return null; }
        }

        /// <summary>Writes what was reported with 4024 and 4025 to Windows.reported.json ({Id, State}, sorted) with the rules of WriteReportedFile.</summary>
        void WriteReportedWindowsStates()
        {
            byte[] bytes;
            lock (windowsStateLock)
            {
                List<string> keys = new List<string>(windowsStates.Keys);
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
                            writer.WriteString("State", windowsStates[key]);
                            writer.WriteEndObject();
                        }
                        writer.WriteEndArray();
                    }
                    bytes = buffer.ToArray();
                }
            }
            WriteReportedFile(windowsReportedFile, bytes, "Windows.reported.json", "what was reported with the events 4024 and 4025");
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
                // R7 (Q2): during a HEALTH request the Health_Config.xml of that request (LoadSettingsDocument).
                XmlDocument document = LoadSettingsDocument(GetConfigFilePath("Health_Config.xml"), true);
                if (document == null) return 0;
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
        /// Appends one line (BuildInventoryLine) to ProgramFiles\SelfXService.Inventory\SelfX.Inventory.json after a full health run, when
        /// Health_Config.xml switches the inventory on. Nothing is written while the data folder is not safe or the device status is
        /// off (mode TerminalServer with TerminalServer_Health Off). The folder inherits the rights of ProgramData\SelfXService (SYSTEM and
        /// administrators), like the cache. A folder or file that is a link is not used. When the file would grow above MaxSizeKB,
        /// it is renamed to SelfX.Inventory.json.old (an older .old is deleted first): the name does not match the file pattern
        /// SelfX.Inventory.json of a collector, so no line is read twice. UTF-8 without byte order mark, one line per run.
        /// </summary>
        void WriteInventory(string json)
        {
            long maxBytes = ReadInventoryMaxBytes();
            if (maxBytes <= 0 || !dataFolderSafe) return;
            // R7-R: a read of its own; in a HEALTH request this runs after the file check, and the copy of the request is from before it.
            if (ReadHealthAccessFromFile() == HealthAccess.Off) return;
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
                    // F12: created with its final rights in one step (SYSTEM and administrators only).
                    SafeTree.EnsureProtectedFolder(folder);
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
    }
}
