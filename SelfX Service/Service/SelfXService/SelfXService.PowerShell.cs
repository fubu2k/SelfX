/*
Summary:
    Part of the service SelfXService.exe: holds the files of PowerShell 7 open, so no user can lock them.

Notes:
    The service is one class (SelfX.SelfXService, partial) in the files of this folder; all files of the folder are built
    into SelfXService.exe (Projects\SelfXService\SelfXService.csproj). Description, version and history of the service are
    in SelfXService.cs.
*/
using System;
using System.Collections.Generic;
using System.IO;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Threading;
using Microsoft.Win32.SafeHandles;

namespace SelfX
{
    public partial class SelfXService
    {
        // Every user may read the folder of PowerShell 7, and who may read a file can open it without read sharing. Then PowerShell 7 does
        // not start any more: no action, no app retry and no health check for all users of the device (R42 for pwsh.exe; a library that
        // cannot be loaded for the others). While the service itself holds a file open for reading, Windows refuses such an open. The
        // handles are taken at the start and kept until the service stops; new files and files that somebody else held are taken later.
        // Limits: a file that a user locked before the service came first (start of Windows, restart of the service) stays locked until
        // that user lets go. An update of PowerShell 7 with its MSI finds the service as a user of the files: Windows Installer stops it,
        // exchanges the files and starts it again. Copying files over the folder by hand and a change of powershell.config.json (for example
        // Set-ExecutionPolicy for the whole device) need a stop of the service.
        static readonly TimeSpan PowerShellHoldInterval = TimeSpan.FromSeconds(60);

        // A service that starts while Windows Installer works (it was stopped when the installer looked for users of the files) must not take
        // the old files in the middle of an update of PowerShell 7. The first pass waits for the end of the installation, but not longer
        // than the limit: a user can keep Windows Installer busy.
        const string InstallerMutexName = @"Global\_MSIExecute";
        static readonly TimeSpan InstallerRetry = TimeSpan.FromSeconds(5);
        static readonly TimeSpan InstallerWaitLimit = TimeSpan.FromMinutes(5);

        // Only the thread PowerShellHoldLoop (and a test) uses these; no lock is needed.
        readonly Dictionary<string, SafeFileHandle> heldPowerShell = new Dictionary<string, SafeFileHandle>(StringComparer.OrdinalIgnoreCase);
        HashSet<string> seenPowerShell;
        int loggedPowerShellHeld;
        bool loggedPowerShellProblem;
        bool powerShellHoldEnabled;
        Thread powerShellHolder;

        /// <summary>Called by Program for the installed service only, never in the console mode or a test instance.</summary>
        public void EnablePowerShellHold()
        {
            powerShellHoldEnabled = true;
        }

        /// <summary>On a thread of its own: neither the start of the service nor the background check waits for it.</summary>
        void StartPowerShellHold()
        {
            if (!powerShellHoldEnabled) return;
            powerShellHolder = new Thread(PowerShellHoldLoop);
            powerShellHolder.IsBackground = true;
            powerShellHolder.Name = "SelfXPowerShellHold";
            powerShellHolder.Start();
        }

        void PowerShellHoldLoop()
        {
            try
            {
                DateTime started = DateTime.UtcNow;
                while (IsInstallerRunning(InstallerMutexName, TrustedWriterSids) && DateTime.UtcNow >= started && DateTime.UtcNow - started < InstallerWaitLimit)
                {
                    if (stopEvent.WaitOne(InstallerRetry)) return;
                }
                do
                {
                    try
                    {
                        string reason;
                        // A folder that users may change is not held: nothing is started from it (R24), and it has to be repaired first.
                        if (!File.Exists(PowerShellPath)) { if (seenPowerShell == null) seenPowerShell = new HashSet<string>(StringComparer.OrdinalIgnoreCase); }
                        else if (IsPowerShellProtected(PowerShellPath, out reason)) HoldPowerShell(Path.GetDirectoryName(PowerShellPath));
                    }
                    catch (Exception ex)
                    {
                        // Never ends the service: without the handles the checks before every start still apply.
                        if (!loggedPowerShellProblem) Log("PowerShell 7 could not be held open: " + ex.GetType().Name + ".");
                        loggedPowerShellProblem = true;
                    }
                }
                while (!stopEvent.WaitOne(PowerShellHoldInterval));
            }
            finally { ReleasePowerShell(); }
        }

        /// <summary>
        /// True while Windows Installer changes files: it holds this mutex during its execute sequence. Every user can create a mutex with
        /// that name, so it counts only when its owner is trusted. Never throws and never waits; a mutex that cannot be read counts as free.
        /// </summary>
        static bool IsInstallerRunning(string name, string[] trustedOwners)
        {
            try
            {
                Mutex mutex;
                if (!MutexAcl.TryOpenExisting(name, MutexRights.Synchronize | MutexRights.ReadPermissions, out mutex)) return false;
                using (mutex)
                {
                    IdentityReference owner = mutex.GetAccessControl().GetOwner(typeof(SecurityIdentifier));
                    if (owner == null || Array.IndexOf(trustedOwners, owner.Value) < 0) return false;
                    bool free;
                    try { free = mutex.WaitOne(0); } catch (AbandonedMutexException) { free = true; }
                    if (free) mutex.ReleaseMutex();
                    return !free;
                }
            }
            catch (Exception ex) when (ex is SystemException || ex is ApplicationException)
            {
                return false;
            }
        }

        /// <summary>
        /// One pass over the folder of PowerShell 7 (SafeTree.HoldTree). The first pass after the start takes everything at once; later
        /// passes take a new entry only when the pass before saw it too. The log gets a line when entries cannot be held and when all are
        /// held (again), not one per pass: a held entry stays held, so a user cannot cause more lines than that.
        /// </summary>
        void HoldPowerShell(string folder)
        {
            HashSet<string> seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            SafeTree.HoldResult result = SafeTree.HoldTree(folder, heldPowerShell, seenPowerShell, seen);
            seenPowerShell = seen;
            if (result.Failed > 0)
            {
                if (!loggedPowerShellProblem)
                {
                    Log("PowerShell 7: " + result.Failed + " files or folders are in use by another program and could not be held open (first: " + result.FirstProblem +
                        "). A user who holds them can stop the actions of SelfX. The service tries again every minute.");
                }
                loggedPowerShellProblem = true;
                return;
            }
            if (result.Waiting > 0 || heldPowerShell.Count == loggedPowerShellHeld && !loggedPowerShellProblem) return;
            loggedPowerShellProblem = false;
            loggedPowerShellHeld = heldPowerShell.Count;
            Log("PowerShell 7 is held open for reading (" + heldPowerShell.Count + " files and folders), so no user can lock it.");
        }

        void ReleasePowerShell()
        {
            foreach (SafeFileHandle handle in heldPowerShell.Values) handle.Dispose();
            heldPowerShell.Clear();
            seenPowerShell = null;
            loggedPowerShellHeld = 0;
            loggedPowerShellProblem = false;
        }
    }
}
