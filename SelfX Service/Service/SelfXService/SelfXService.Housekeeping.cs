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
    }
}
