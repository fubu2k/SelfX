/*
Summary:
    Part of the service SelfXService.exe: Restart of the service after an update of the .NET runtime.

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
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text;
using System.Threading;

namespace SelfX
{
    public partial class SelfXService
    {
        // How often the background loop looks for a newer patch, and how long a new version folder must be unchanged (an installation of
        // .NET may still be copying into it).
        static readonly TimeSpan RuntimeCheckInterval = TimeSpan.FromMinutes(5);
        static readonly TimeSpan RuntimeSettleTime = TimeSpan.FromMinutes(5);
        // At most one restart for the same version in this time, kept over a restart (Cache\Runtime.restart.txt): never a restart loop.
        static readonly TimeSpan RuntimeRestartRepeat = TimeSpan.FromHours(24);
        const string RuntimeRestartFileName = "Runtime.restart.txt";
        const int RuntimeRestartRecordMaxBytes = 100;
        const int RuntimeProbeTimeoutMs = 60000;
        // How long one check waits for a moment without a run and without a waiting caller, and for the stop by the helper.
        const int RuntimeIdleWaitMs = 30000;
        const int RuntimeStopWaitMs = 120000;
        const int RuntimeHelperPollMs = 250;
        // The probe has ended: how long its output may still take, and how often the hold of both slots is tried again.
        const int RuntimeProbeOutputWaitMs = 5000;
        const int RuntimeHoldPollMs = 500;
        // GENERIC_ALL and GENERIC_WRITE: rules can carry them instead of the single rights.
        const FileSystemRights GenericChangeRights = (FileSystemRights)0x50000000;
        // The folders above the .NET folder: rights that remove, replace or take over the folder below them. Unlike ParentChangeRights of
        // PowerShell 7 also Delete (rename the folder away and create a new one) and GENERIC_ALL. The same mask as -Parent in the block
        // SELFX-RUNTIME of Install.ps1 and Uninstall.ps1 (0x100D0040).
        const FileSystemRights RuntimeParentChangeRights = FileSystemRights.DeleteSubdirectoriesAndFiles | FileSystemRights.Delete |
            FileSystemRights.ChangePermissions | FileSystemRights.TakeOwnership | (FileSystemRights)0x10000000;

        // Only the real service restarts itself (EnableRuntimeRestart), never the console mode or a test instance.
        bool runtimeRestartEnabled;
        // The rights of the runtime that this process uses (VerifyRuntime): checked only in the programs on the runtime of the device
        // (EnableRuntimeCheck: service and console mode), never in a test instance inside PowerShell 7. Until a check found a problem it is
        // true; the first check runs in StartListening before the listener.
        bool runtimeCheckEnabled;
        volatile bool runtimeSafe = true;
        DateTime lastRuntimeRightsCheck = DateTime.MinValue;
        readonly object runtimeRightsLock = new object();
        // Tests only: the version folder, the first folder above that is not checked, and the trusted SIDs (null = the real values).
        string runtimeFolderForTest;
        string runtimeStopBeforeForTest;
        string[] runtimeTrustedForTest;
        bool runtimeRestartHold;
        DateTime lastRuntimeCheck = DateTime.MinValue;
        string lastRuntimeNote = "";
        string missingRuntimeFiles = "";

        /// <summary>Called by Program for the service under the service control manager.</summary>
        public void EnableRuntimeRestart()
        {
            runtimeRestartEnabled = true;
        }

        /// <summary>Called by Program for the service and the console mode: the rights of the runtime are checked (VerifyRuntime).</summary>
        public void EnableRuntimeCheck()
        {
            runtimeCheckEnabled = true;
        }

        /// <summary>
        /// The rights of the runtime that this process uses: at the start (force) and then at most every RuntimeCheckInterval. While normal
        /// users may change it, or while its rights cannot be read, no script starts (R43, RunScriptChecked); event 4021 when it becomes
        /// unprotected, a line of the audit log when it is protected again. A missing version folder (an update of .NET removed it while the
        /// service runs) is judged by the folders above it: nothing can be loaded from it, and only who may change them could create it again.
        /// </summary>
        void VerifyRuntime(bool force)
        {
            if (!runtimeCheckEnabled) return;
            lock (runtimeRightsLock)
            {
                DateTime now = DateTime.UtcNow;
                if (!force && lastRuntimeRightsCheck <= now && now - lastRuntimeRightsCheck < RuntimeCheckInterval) return;
                lastRuntimeRightsCheck = now;
                string reason;
                bool safe = IsRuntimeProtected(runtimeFolderForTest ?? SelfXRuntime.CurrentFolder(), runtimeStopBeforeForTest, runtimeTrustedForTest, out reason);
                bool was = runtimeSafe;
                runtimeSafe = safe;
                if (!safe && was)
                {
                    Log("The .NET runtime of the service is not protected: " + reason + ". No SelfX action or check runs as SYSTEM until it is protected again.");
                    SecurityEvent(EventRuntimeUnprotected, EventLogEntryType.Error, "The .NET runtime that the SelfX service uses is not protected: " + reason + ". No SelfX action or check runs as SYSTEM until only SYSTEM, administrators and TrustedInstaller may change the .NET folder.");
                }
                else if (safe && !was)
                {
                    LogAudit("The .NET runtime of the service is protected again.");
                }
            }
        }

        /// <summary>Called by Program: assemblies that could not be loaded at the start (normally none), for the log.</summary>
        internal void NoteMissingRuntimeFiles(List<string> missing)
        {
            missingRuntimeFiles = missing == null || missing.Count == 0 ? "" : string.Join(", ", missing);
        }

        /// <summary>One line in the log says which runtime the service uses.</summary>
        void LogRuntime()
        {
            if (missingRuntimeFiles.Length > 0) Log("Warning: files of the .NET runtime could not be loaded: " + missingRuntimeFiles + ".");
            Version version = SelfXRuntime.CurrentVersion();
            Log(".NET runtime " + (version != null ? version.ToString() : Environment.Version.ToString()) + " ('" + SelfXRuntime.CurrentFolder() + "').");
        }

        void LogRuntimeNote(string note)
        {
            if (note == lastRuntimeNote) return;
            lastRuntimeNote = note;
            Log(note);
        }

        /// <summary>
        /// Pure: true when the service should restart to use newest. That is the case when newest is newer than the running version, or
        /// when the folder of the running version is gone and another usable version is there. Not while the new folder still changes, and
        /// not again for the same version within RuntimeRestartRepeat. A record in the future (the clock was changed) counts as just now.
        /// </summary>
        static bool IsRuntimeRestartDue(Version current, bool currentExists, Version newest, DateTime newestWrittenUtc, string recordVersion, DateTime recordUtc, DateTime now)
        {
            if (!SelfXRuntime.IsSupported(newest)) return false;
            if (currentExists && current != null && newest <= current) return false;
            if (newestWrittenUtc <= now && now - newestWrittenUtc < RuntimeSettleTime) return false;
            if (string.Equals(recordVersion, newest.ToString(), StringComparison.Ordinal) && (recordUtc > now || now - recordUtc < RuntimeRestartRepeat)) return false;
            return true;
        }

        /// <summary>Pure: the record "version|time UTC"; false for any other text.</summary>
        static bool TryReadRuntimeRecord(string text, out string version, out DateTime utc)
        {
            version = null;
            utc = DateTime.MinValue;
            string[] parts = (text ?? "").Split('|');
            if (parts.Length != 2 || SelfXRuntime.ParseVersion(parts[0]) == null) return false;
            if (!DateTime.TryParseExact(parts[1], "yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out utc)) return false;
            version = parts[0];
            return true;
        }

        string RuntimeRecordPath()
        {
            return Path.Combine(Path.GetDirectoryName(cacheFile), RuntimeRestartFileName);
        }

        /// <summary>
        /// Reads the record of the last restart. No file = no restart yet (true, version null). A file that is a link, too large, not
        /// readable or of another form returns false: without a reliable record the service does not restart itself.
        /// </summary>
        bool ReadRuntimeRecord(out string version, out DateTime utc)
        {
            version = null;
            utc = DateTime.MinValue;
            string path = RuntimeRecordPath();
            try
            {
                if (IsLinkOrFolder(path)) return false;
                if (!File.Exists(path)) return true;
                using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete))
                {
                    if (stream.Length == 0 || stream.Length > RuntimeRestartRecordMaxBytes) return false;
                    byte[] bytes = new byte[stream.Length];
                    stream.ReadExactly(bytes);
                    return TryReadRuntimeRecord(Encoding.ASCII.GetString(bytes), out version, out utc);
                }
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
        }

        /// <summary>
        /// Called by the background loop. When a newer patch of .NET 10 is installed (or the folder of the running one is gone), the
        /// service restarts through the service control manager: only while no run is in progress and nobody waits in the queue, only
        /// after the rights of the new runtime and a probe with it are in order. A run in progress is never ended for this. Nothing of
        /// this can be started through the pipe. A stop through the service control manager is no failure, so the restarts that Windows
        /// allows after a failure are not used up.
        /// </summary>
        void CheckRuntimeUpdate()
        {
            if (!runtimeRestartEnabled || !dataFolderSafe) return;
            DateTime now = DateTime.UtcNow;
            if (lastRuntimeCheck <= now && now - lastRuntimeCheck < RuntimeCheckInterval) return;
            lastRuntimeCheck = now;
            try
            {
                string currentFolder = SelfXRuntime.CurrentFolder();
                string frameworkRoot = Path.GetDirectoryName(currentFolder);
                Version newest = SelfXRuntime.FindNewest(frameworkRoot);
                bool currentExists = File.Exists(Path.Combine(currentFolder, SelfXRuntime.FrameworkDepsFile));
                if (newest == null)
                {
                    LogRuntimeNote("The .NET 10 runtime is no longer installed. The running service goes on; it cannot start again without the runtime.");
                    return;
                }
                string newestFolder = Path.Combine(frameworkRoot, newest.ToString());
                string recordVersion;
                DateTime recordUtc;
                if (!ReadRuntimeRecord(out recordVersion, out recordUtc))
                {
                    LogRuntimeNote("The record of the last restart (" + RuntimeRestartFileName + ") cannot be read: a new .NET runtime is used after the next restart of the device.");
                    return;
                }
                if (!IsRuntimeRestartDue(SelfXRuntime.CurrentVersion(), currentExists, newest, Directory.GetLastWriteTimeUtc(newestFolder), recordVersion, recordUtc, now)) return;
                // The probe runs without these variables, the service under the service control manager with them.
                string rollForward = SelfXRuntime.ReadRollForwardProblem();
                if (rollForward.Length > 0)
                {
                    LogRuntimeNote("The .NET runtime " + newest + " is not used: " + rollForward + " (only " + SelfXRuntime.AcceptedRollForward + " is accepted). The service does not restart itself.");
                    return;
                }
                string reason;
                if (!IsRuntimeProtected(newestFolder, null, null, out reason))
                {
                    LogRuntimeNote("The .NET runtime " + newest + " is not used: " + reason + ".");
                    return;
                }
                if (!ProbeRuntime(newest, out reason))
                {
                    LogRuntimeNote("The .NET runtime " + newest + " is not used: the probe failed (" + reason + ").");
                    return;
                }
                if (!WaitForRuntimeHold())
                {
                    if (!stopping) LogRuntimeNote("The .NET runtime " + newest + " is installed. The service restarts as soon as no run is in progress and nobody waits.");
                    return;
                }
                try { RestartForRuntime(newest); }
                finally { ReleaseRuntimeHold(); }
            }
            catch (IOException ex) { LogRuntimeNote("The .NET runtime could not be checked: " + ex.GetType().Name + "."); }
            catch (UnauthorizedAccessException ex) { LogRuntimeNote("The .NET runtime could not be checked: " + ex.GetType().Name + "."); }
            catch (Exception ex)
            {
                // The check runs on the thread of the background loop: no exception of it may end the service (and use up a restart after a
                // failure). The next check comes after RuntimeCheckInterval.
                LogRuntimeNote("The .NET runtime could not be checked: " + ex.GetType().Name + ".");
            }
        }

        /// <summary>
        /// With both slots held: writes the record, reads it back, starts the helper and waits for the stop that it sends or for its end. Exit
        /// code 2 (an installation holds the lock, the registered service is another program, the service could not be stopped): nothing was
        /// done, the record is removed and the slots are freed at once; the next check tries again. A stop is reported by OnStop (stopEvent).
        /// </summary>
        void RestartForRuntime(Version newest)
        {
            string record = newest + "|" + DateTime.UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture);
            WriteReportedFile(RuntimeRecordPath(), Encoding.ASCII.GetBytes(record), RuntimeRestartFileName, "the last restart for a new .NET runtime");
            string writtenVersion;
            DateTime writtenUtc;
            if (!ReadRuntimeRecord(out writtenVersion, out writtenUtc) || !string.Equals(writtenVersion, newest.ToString(), StringComparison.Ordinal))
            {
                LogRuntimeNote("The record of the restart could not be written: the service does not restart for the .NET runtime " + newest + ".");
                return;
            }
            Log("The .NET runtime " + newest + " is installed (the service runs with " + SelfXRuntime.CurrentVersion() + "): the service restarts.");
            Process helper;
            try
            {
                helper = Process.Start(OwnProgramStart(SelfXRuntime.RestartSwitch, false));
            }
            catch (System.ComponentModel.Win32Exception ex)
            {
                Log("The restart helper could not be started (error " + ex.NativeErrorCode + ").");
                return;
            }
            catch (InvalidOperationException ex)
            {
                Log("The restart helper could not be started (" + ex.GetType().Name + ").");
                return;
            }
            using (helper)
            {
                Stopwatch watch = Stopwatch.StartNew();
                while (!stopEvent.WaitOne(RuntimeHelperPollMs))
                {
                    if (helper.HasExited) break;
                    if (watch.ElapsedMilliseconds >= RuntimeStopWaitMs)
                    {
                        Log("The service was not restarted within " + (RuntimeStopWaitMs / 1000) + " s. The new runtime is used after the next start.");
                        return;
                    }
                }
                // The helper ends only after the stop that it sent: a set stopEvent means the service stops now.
                if (stopEvent.WaitOne(0)) return;
                int code = helper.ExitCode;
                if (code == 2)
                {
                    Log("The restart helper changed nothing (an installation holds its lock, or the registered service is not this program). The service goes on; the next check tries again.");
                    RemoveRuntimeRecord();
                    return;
                }
                Log("The restart helper ended with exit code " + code + " without a stop of the service. The new runtime is used after the next start.");
            }
        }

        /// <summary>Removes Cache\Runtime.restart.txt after a restart that did not happen (only while the data folder is safe, never through a link).</summary>
        void RemoveRuntimeRecord()
        {
            string path = RuntimeRecordPath();
            try
            {
                if (dataFolderSafe && !IsLinkOrFolder(path) && File.Exists(path)) File.Delete(path);
            }
            catch (IOException ex) { Log(RuntimeRestartFileName + " could not be removed (" + ex.GetType().Name + "); the next restart for this version waits for its time."); }
            catch (UnauthorizedAccessException ex) { Log(RuntimeRestartFileName + " could not be removed (" + ex.GetType().Name + "); the next restart for this version waits for its time."); }
        }

        /// <summary>This program with one fixed switch, without a window and without the variables that influence a .NET program.</summary>
        static ProcessStartInfo OwnProgramStart(string fixedSwitch, bool readOutput)
        {
            ProcessStartInfo start = new ProcessStartInfo(Environment.ProcessPath);
            start.ArgumentList.Add(fixedSwitch);
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.RedirectStandardOutput = readOutput;
            start.RedirectStandardError = readOutput;
            start.WorkingDirectory = Environment.SystemDirectory;
            SelfXRuntime.RemoveRuntimeVariables(start.EnvironmentVariables);
            RemoveServiceVariables(start.EnvironmentVariables);
            return start;
        }

        /// <summary>Starts this program with the probe switch: the host takes the newest patch, so the marker must name expected.</summary>
        static bool ProbeRuntime(Version expected, out string reason)
        {
            reason = "";
            try
            {
                using (Process probe = Process.Start(OwnProgramStart(SelfXRuntime.ProbeSwitch, true)))
                {
                    System.Threading.Tasks.Task<string> output = probe.StandardOutput.ReadToEndAsync();
                    System.Threading.Tasks.Task<string> error = probe.StandardError.ReadToEndAsync();
                    if (!probe.WaitForExit(RuntimeProbeTimeoutMs))
                    {
                        probe.Kill();
                        reason = "no answer within " + (RuntimeProbeTimeoutMs / 1000) + " s";
                        return false;
                    }
                    if (probe.ExitCode != 0) { reason = "exit code " + probe.ExitCode; return false; }
                    string text;
                    try { text = output.Wait(RuntimeProbeOutputWaitMs) ? output.Result : null; }
                    catch (AggregateException) { text = null; }
                    if (text == null || !string.Equals(text.Trim(), SelfXRuntime.ProbeMarker + expected, StringComparison.Ordinal)) { reason = "unexpected answer"; return false; }
                    return true;
                }
            }
            catch (System.ComponentModel.Win32Exception ex) { reason = "error " + ex.NativeErrorCode; return false; }
            catch (InvalidOperationException ex) { reason = ex.GetType().Name; return false; }
        }

        /// <summary>Tries for RuntimeIdleWaitMs to take both slots in one step; false when the service stays busy or stops.</summary>
        bool WaitForRuntimeHold()
        {
            Stopwatch watch = Stopwatch.StartNew();
            while (!stopping)
            {
                if (TryHoldForRuntime()) return true;
                if (watch.ElapsedMilliseconds >= RuntimeIdleWaitMs || stopEvent.WaitOne(RuntimeHoldPollMs)) return false;
            }
            return false;
        }

        /// <summary>
        /// Takes the action slot and the health slot under limitLock when both are free, the free slot is kept for nobody and no caller
        /// waits in the queue (an entry of the background check itself does not count: it belongs to this thread). While they are held,
        /// every new request gets BUSY; the windows ask again.
        /// </summary>
        bool TryHoldForRuntime()
        {
            lock (limitLock)
            {
                PruneTurnsLocked(DateTime.UtcNow);
                if (turnReservedFor != null || runLock.CurrentCount == 0 || healthLock.CurrentCount == 0) return false;
                foreach (TurnEntry entry in turnQueue)
                {
                    if (!string.Equals(entry.Key, BackgroundTurnKey, StringComparison.Ordinal)) return false;
                }
                if (!runLock.Wait(0)) return false;
                if (!healthLock.Wait(0)) { runLock.Release(); return false; }
                runtimeRestartHold = true;
                return true;
            }
        }

        /// <summary>Gives both slots back (also at the stop of the service); a caller that came meanwhile gets its turn.</summary>
        void ReleaseRuntimeHold()
        {
            lock (limitLock)
            {
                if (!runtimeRestartHold) return;
                runtimeRestartHold = false;
                DateTime now = DateTime.UtcNow;
                PruneTurnsLocked(now);
                if (turnReservedFor == null) ReserveForFirstLocked(now);
                healthLock.Release();
                runLock.Release();
            }
        }

        /// <summary>
        /// Only SYSTEM, Administrators and TrustedInstaller may own or change what the host loads: the dotnet folder, host\fxr, shared and
        /// the version folder with every entry; nothing there may be a link. The folders above with RuntimeParentChangeRights. The same rule
        /// as Test-SelfXDotNetRuntime of Install.ps1. Tests only: stopBefore and trustedSids as in IsPathChainProtected.
        /// </summary>
        static bool IsRuntimeProtected(string versionFolder, string stopBefore, string[] trustedSids, out string reason)
        {
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                DirectoryInfo version = new DirectoryInfo(versionFolder);
                DirectoryInfo framework = version.Parent;
                DirectoryInfo shared = framework.Parent;
                DirectoryInfo root = shared.Parent;
                DirectoryInfo host = new DirectoryInfo(Path.Combine(root.FullName, "host"));
                foreach (DirectoryInfo folder in new DirectoryInfo[] { root, host, shared, framework })
                {
                    if (!IsRuntimeEntryProtected(folder, trustedSids, out reason)) return false;
                }
                Stack<DirectoryInfo> open = new Stack<DirectoryInfo>();
                open.Push(new DirectoryInfo(Path.Combine(host.FullName, "fxr")));
                // A version folder that is gone (VerifyRuntime after an update of .NET) is judged by the folders above it.
                if (version.Exists) open.Push(version);
                while (open.Count > 0)
                {
                    DirectoryInfo folder = open.Pop();
                    if (!IsRuntimeEntryProtected(folder, trustedSids, out reason)) return false;
                    foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
                    {
                        DirectoryInfo subfolder = entry as DirectoryInfo;
                        if (subfolder != null) open.Push(subfolder);
                        else if (!IsRuntimeEntryProtected(entry, trustedSids, out reason)) return false;
                    }
                }
                return AreParentsProtected(root, stopBefore, trustedSids, RuntimeParentChangeRights, out reason);
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, the new runtime is not used.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        static bool IsRuntimeEntryProtected(FileSystemInfo entry, string[] trustedSids, out string reason)
        {
            reason = "";
            if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { reason = "'" + entry.FullName + "' is a link"; return false; }
            DirectoryInfo folder = entry as DirectoryInfo;
            FileSystemSecurity security = folder != null ? (FileSystemSecurity)folder.GetAccessControl() : ((FileInfo)entry).GetAccessControl();
            IdentityReference owner = security.GetOwner(typeof(SecurityIdentifier));
            if (owner == null || Array.IndexOf(trustedSids, owner.Value) < 0)
            {
                reason = "'" + entry.FullName + "' belongs to another account (" + (owner == null ? "unknown" : owner.Value) + ")";
                return false;
            }
            return IsProtectedAgainstChange(security, entry.FullName, DirectChangeRights | GenericChangeRights, trustedSids, out reason);
        }
    }
}
