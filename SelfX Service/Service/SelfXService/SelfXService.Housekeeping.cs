/*
Summary:
    Part of the service SelfXService.exe: Housekeeping: retention of logs, run files and reports.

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
                // F8: SelfXService.log.2.old and .3.old are older files of the normal rotation now (LogOldFiles in every mode) and stay
                // with Log_Retention_Days like .old (before: deleted 14 days after debug mode, R1-A1).
            }
            catch (Exception ex)
            {
                Log("Log housekeeping error: " + ex.Message);
            }
            return deleted;
        }

        // F27: the report housekeeping. A user can hold an own report or the own folder Reports\<SID> (the collect action gives that user
        // read rights there) so that an open or a delete of the service waits for good (an oplock that is never acknowledged). So the
        // housekeeping runs on a thread of its own (StartReportHousekeeping), never on the thread of the background loop, and every folder
        // of a user on a further thread with the time limit ReportFolderTimeLimitSeconds. A folder whose thread is still busy after that
        // limit is left and named in reportFoldersWaiting until that thread ends; later runs leave it at once, so at most one thread waits
        // per folder and the other folders are cleaned every day.
        int reportHousekeepingRunning;
        readonly object reportFolderLock = new object();
        readonly HashSet<string> reportFoldersWaiting = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        // Tests only (Test-ServicePipe.ps1 sets it through reflection on a test instance): a shorter time limit per folder. Null in the service.
        TimeSpan? reportFolderLimitForTest;

        // F27: the result of the thread of one folder; written and read under reportFolderLock.
        sealed class ReportFolderRun
        {
            public int Removed;
            public string Error;
            public bool Done;
            public bool Overran;
        }

        /// <summary>
        /// F27: starts the daily report housekeeping (CleanupReports) on a thread of its own and returns at once, so the background loop
        /// (health check, rights of the data folder and of the runtime, retention, restart for a .NET update) never waits for it. Nothing
        /// is started while a run still goes on; a run ends after at most one time limit per folder.
        /// </summary>
        void StartReportHousekeeping()
        {
            if (Interlocked.CompareExchange(ref reportHousekeepingRunning, 1, 0) != 0) return;
            try
            {
                Thread thread = new Thread(delegate()
                {
                    try { CleanupReports(); }
                    finally { Interlocked.Exchange(ref reportHousekeepingRunning, 0); }
                });
                thread.IsBackground = true;
                thread.Name = "SelfXReportHousekeeping";
                thread.Start();
            }
            catch (Exception ex)
            {
                Interlocked.Exchange(ref reportHousekeepingRunning, 0);
                Log("Report housekeeping error: " + ex.Message);
            }
        }

        /// <summary>
        /// Delete old device log reports: ProgramData\SelfXService\Reports\(user SID)\DeviceLogs-*.txt and .zip older than
        /// ReportRetentionDays, then empty user folders. Only folders named like a SID, only files named like a report, no links,
        /// and only folders owned by SYSTEM or administrators (the collect action creates them with a protected ACL), so
        /// a manipulated folder can never make SYSTEM delete other files.
        /// F27: through handles that do not follow a link (SafeTree.ListReportFolders, SafeTree.CleanReportFolder). Every folder of a user is
        /// cleaned on a thread of its own and waited for at most ReportFolderTimeLimitSeconds; a folder or report in use is left for a later
        /// day and the other folders are still cleaned.
        /// </summary>
        public int CleanupReports()
        {
            if (!dataFolderSafe) return 0;
            int deleted = 0;
            int left = 0;
            try
            {
                string dataRoot = Path.GetDirectoryName(logDirectory.TrimEnd('\\'));
                if (string.IsNullOrEmpty(dataRoot)) return 0;
                string root = Path.Combine(dataRoot, "Reports");
                // Owners of Reports and of its folders: SYSTEM, the administrator group, the service account and the account of this process.
                HashSet<string> trusted = new HashSet<string>(TrustedOwnerSids, StringComparer.OrdinalIgnoreCase);
                using (WindowsIdentity identity = WindowsIdentity.GetCurrent()) trusted.Add(identity.User.Value);
                int listError;
                List<string> names = SafeTree.ListReportFolders(root, trusted, out listError);
                if (names == null)
                {
                    // A missing folder, a link or a folder of another owner is no error (as before); a folder that cannot be listed is.
                    if (listError != 0) Log("Report housekeeping error: the folder Reports cannot be listed (Windows error " + listError + ").");
                    return 0;
                }
                DateTime limit = DateTime.UtcNow.AddDays(-ReportRetentionDays);
                TimeSpan folderLimit = reportFolderLimitForTest ?? TimeSpan.FromSeconds(ReportFolderTimeLimitSeconds);
                foreach (string name in names)
                {
                    if (stopping) break;
                    if (!Regex.IsMatch(name, @"\AS-1-[0-9]+(-[0-9]+)+\z")) continue;
                    lock (reportFolderLock)
                    {
                        // A thread of an earlier run still waits in this folder: no second one.
                        if (reportFoldersWaiting.Contains(name)) { left++; continue; }
                    }
                    ReportFolderRun run = new ReportFolderRun();
                    Thread worker = new Thread(delegate() { RunReportFolder(root, name, limit, trusted, run); });
                    worker.IsBackground = true;
                    worker.Name = "SelfXReportFolder";
                    worker.Start();
                    worker.Join(folderLimit);
                    string error = null;
                    lock (reportFolderLock)
                    {
                        if (run.Done) { deleted += run.Removed; error = run.Error; }
                        else
                        {
                            run.Overran = true;
                            reportFoldersWaiting.Add(name);
                            left++;
                        }
                    }
                    if (error != null) Log("Report housekeeping error: " + error);
                }
                if (deleted > 0) Log("Report housekeeping: " + deleted + " report file(s) older than " + ReportRetentionDays + " days deleted.");
                if (left > 0) Log("Report housekeeping: " + left + " folder(s) of users left for a later day (a report or the folder is in use; time limit " + (int)folderLimit.TotalSeconds + " s per folder).");
            }
            catch (Exception ex)
            {
                Log("Report housekeeping error: " + ex.Message);
            }
            return deleted;
        }

        /// <summary>
        /// F27: the thread of one folder of CleanupReports. Never throws (an exception would end the service); the result goes to run, and a
        /// folder that was left because this thread overran its time limit is free again for later runs when it ends.
        /// </summary>
        void RunReportFolder(string root, string name, DateTime limit, HashSet<string> trusted, ReportFolderRun run)
        {
            int removed = 0;
            string error = null;
            try { removed = SafeTree.CleanReportFolder(root, name, limit, trusted); }
            catch (Exception ex) { error = ex.GetType().Name; }
            lock (reportFolderLock)
            {
                run.Removed = removed;
                run.Error = error;
                run.Done = true;
                if (run.Overran) reportFoldersWaiting.Remove(name);
            }
        }
    }
}
