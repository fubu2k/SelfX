/*
Summary:
    Part of the service SelfXService.exe: Child processes: privileges of the child, the job object of a run.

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
        /// B47: true only for an action run (not a health run) of the network script, which needs SeLoadDriverPrivilege for
        /// MSFT_NetAdapter.Restart. The name is the checked file name of the whitelist; the comparison ignores case like the whitelist.
        /// </summary>
        internal static bool KeepsDriverPrivilege(string scriptName, bool health)
        {
            return !health && string.Equals(scriptName, DriverPrivilegeScript, StringComparison.OrdinalIgnoreCase);
        }

        /// <summary>
        /// B47: the rule for one privilege of a started child: true when the child may run (it keeps the privilege by
        /// KeepsDriverPrivilege, or the privilege is no longer in its token); false on every failure, also for a process that has
        /// already ended (the caller ends the run, fail closed).
        /// </summary>
        internal static bool ApplyChildPrivilegeRule(Process process, string scriptName, bool health, string privilege)
        {
            if (KeepsDriverPrivilege(scriptName, health)) return true;
            return ChildPrivileges.Remove(process, privilege);
        }

        /// <summary>
        /// Ends a started child and every process of its run and waits for the end; true when the child has ended. With the job of
        /// the run (R6a) the job is ended (TerminateJobObject), which also ends a process whose parent has already ended. Without a
        /// job (the child could not join it) Kill(true) ends the child and the descendants that Windows still lists below it. No
        /// taskkill: the job covers every case it covered.
        /// </summary>
        static bool EndChild(Process process, ChildJob job)
        {
            if (job != null && job.Terminate())
            {
                try { if (process.WaitForExit(ChildEndWaitMs)) return true; }
                catch (InvalidOperationException) { return true; }
                catch (System.ComponentModel.Win32Exception) { }
            }
            // Kill(true) throws AggregateException when not every process of the tree could be ended; the wait below decides.
            try { process.Kill(true); }
            catch (AggregateException) { }
            catch (InvalidOperationException) { }
            catch (System.ComponentModel.Win32Exception) { }
            catch (NotSupportedException) { }
            try { return process.WaitForExit(ChildEndWaitMs); }
            catch (InvalidOperationException) { return true; }
            catch (System.ComponentModel.Win32Exception) { return false; }
        }

        /// <summary>True when the process has ended or its state cannot be read.</summary>
        static bool HasEnded(Process process)
        {
            try { return process.HasExited; }
            catch (InvalidOperationException) { return true; }
            catch (System.ComponentModel.Win32Exception) { return true; }
        }

        /// <summary>
        /// B47: removes one privilege for good from the primary token of a child process (AdjustTokenPrivileges with
        /// SE_PRIVILEGE_REMOVED; it cannot be enabled again). The service runs as SYSTEM and started the child itself, so it may open
        /// the token of the child. Every failure counts as "not removed" (fail closed); a privilege the token never had is the wanted
        /// state. Has reads the privileges of the token (GetTokenInformation, TokenPrivileges), also for the check after the removal.
        /// </summary>
        internal static class ChildPrivileges
        {
            const uint TokenQuery = 0x0008;
            const uint TokenAdjustPrivileges = 0x0020;
            const uint SePrivilegeRemoved = 0x00000004;
            const int TokenPrivilegesClass = 3;
            const int ErrorNotAllAssigned = 1300;
            const int ErrorInsufficientBuffer = 122;
            // TOKEN_PRIVILEGES: a DWORD count, then LUID_AND_ATTRIBUTES entries of 12 bytes (LUID 8, attributes 4).
            const int PrivilegeEntrySize = 12;

            [StructLayout(LayoutKind.Sequential)]
            struct Luid
            {
                public uint LowPart;
                public int HighPart;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct SinglePrivilege
            {
                public uint PrivilegeCount;
                public Luid Luid;
                public uint Attributes;
            }

            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool OpenProcessToken(IntPtr process, uint desiredAccess, out IntPtr token);
            [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
            static extern bool LookupPrivilegeValueW(string systemName, string name, out Luid luid);
            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAllPrivileges, ref SinglePrivilege newState, uint bufferLength, IntPtr previousState, IntPtr returnLength);
            [DllImport("advapi32.dll", SetLastError = true)]
            static extern bool GetTokenInformation(IntPtr token, int infoClass, IntPtr info, uint infoLength, out uint returnLength);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool CloseHandle(IntPtr handle);

            /// <summary>True when the privilege is no longer in the token of the running process (removed now or never there).</summary>
            public static bool Remove(Process process, string privilege)
            {
                Luid luid;
                if (!TryLookup(privilege, out luid)) return false;
                IntPtr token;
                if (!TryOpen(process, TokenAdjustPrivileges | TokenQuery, out token)) return false;
                try
                {
                    SinglePrivilege state = new SinglePrivilege();
                    state.PrivilegeCount = 1;
                    state.Luid = luid;
                    state.Attributes = SePrivilegeRemoved;
                    if (!AdjustTokenPrivileges(token, false, ref state, 0, IntPtr.Zero, IntPtr.Zero)) return false;
                    int error = Marshal.GetLastWin32Error();
                    if (error != 0 && error != ErrorNotAllAssigned) return false;
                    // Read back: only a token without the privilege counts.
                    bool present;
                    return TryContains(token, luid, out present) && !present;
                }
                finally { CloseHandle(token); }
            }

            /// <summary>True when the token of the running process has the privilege (enabled or not); false also when it cannot be read.</summary>
            public static bool Has(Process process, string privilege)
            {
                Luid luid;
                if (!TryLookup(privilege, out luid)) return false;
                IntPtr token;
                if (!TryOpen(process, TokenQuery, out token)) return false;
                try
                {
                    bool present;
                    return TryContains(token, luid, out present) && present;
                }
                finally { CloseHandle(token); }
            }

            static bool TryLookup(string privilege, out Luid luid)
            {
                luid = new Luid();
                return !string.IsNullOrEmpty(privilege) && LookupPrivilegeValueW(null, privilege, out luid);
            }

            static bool TryOpen(Process process, uint access, out IntPtr token)
            {
                token = IntPtr.Zero;
                try
                {
                    if (process == null || process.HasExited) return false;
                    return OpenProcessToken(process.Handle, access, out token) && token != IntPtr.Zero;
                }
                catch (InvalidOperationException) { return false; }
                catch (System.ComponentModel.Win32Exception) { return false; }
            }

            static bool TryContains(IntPtr token, Luid luid, out bool present)
            {
                present = false;
                uint length;
                GetTokenInformation(token, TokenPrivilegesClass, IntPtr.Zero, 0, out length);
                if (Marshal.GetLastWin32Error() != ErrorInsufficientBuffer || length < 4) return false;
                IntPtr buffer = Marshal.AllocHGlobal((int)length);
                try
                {
                    if (!GetTokenInformation(token, TokenPrivilegesClass, buffer, length, out length)) return false;
                    uint count = (uint)Marshal.ReadInt32(buffer);
                    if (4 + (long)count * PrivilegeEntrySize > length) return false;
                    for (int i = 0; i < count; i++)
                    {
                        int offset = 4 + i * PrivilegeEntrySize;
                        if ((uint)Marshal.ReadInt32(buffer, offset) == luid.LowPart && Marshal.ReadInt32(buffer, offset + 4) == luid.HighPart)
                        {
                            present = true;
                            break;
                        }
                    }
                    return true;
                }
                finally { Marshal.FreeHGlobal(buffer); }
            }
        }

        /// <summary>
        /// Job object of one run (N6, R6a: one per run). The job ends all its processes when it is terminated or when its last
        /// handle is closed (KILL_ON_JOB_CLOSE, also if the service process itself dies). Processes started by a process of the job
        /// belong to it automatically; breakaway is not allowed (neither BREAKAWAY_OK nor SILENT_BREAKAWAY_OK): CreateProcess with
        /// CREATE_BREAKAWAY_FROM_JOB in a run fails with ERROR_ACCESS_DENIED (5, measured on Windows 11), and a job of its own below it cannot take a child out of this job
        /// (Nested Jobs). Processes that another component starts for the script (Win32_Process.Create, Task Scheduler, services,
        /// COM servers out of process) or that are started with another parent process are not in the job: the job cleans up after a
        /// checked script, it is no boundary against code that already runs as SYSTEM. The job has no name (nothing to open or squat) and no UI limits (a script may nest its own
        /// job below it, as Start-Process -Wait of PowerShell 7 does; AssignProcessToJobObject allows that since Windows 8).
        /// The only gap is the time between the start of PowerShell and AssignProcessToJobObject: a process that PowerShell
        /// started before would not be in the job. StartScript joins first, before anything else; PowerShell needs far longer
        /// before the first line of a script runs (measured, docs\Architecture.md).
        /// </summary>
        internal sealed class ChildJob
        {
            const int JobObjectExtendedLimitInformationClass = 9;
            const uint JobObjectLimitKillOnJobClose = 0x00002000;

            [StructLayout(LayoutKind.Sequential)]
            struct IoCounters
            {
                public ulong ReadOperationCount;
                public ulong WriteOperationCount;
                public ulong OtherOperationCount;
                public ulong ReadTransferCount;
                public ulong WriteTransferCount;
                public ulong OtherTransferCount;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct BasicLimitInformation
            {
                public long PerProcessUserTimeLimit;
                public long PerJobUserTimeLimit;
                public uint LimitFlags;
                public UIntPtr MinimumWorkingSetSize;
                public UIntPtr MaximumWorkingSetSize;
                public uint ActiveProcessLimit;
                public UIntPtr Affinity;
                public uint PriorityClass;
                public uint SchedulingClass;
            }

            [StructLayout(LayoutKind.Sequential)]
            struct ExtendedLimitInformation
            {
                public BasicLimitInformation BasicLimitInformation;
                public IoCounters IoInfo;
                public UIntPtr ProcessMemoryLimit;
                public UIntPtr JobMemoryLimit;
                public UIntPtr PeakProcessMemoryUsed;
                public UIntPtr PeakJobMemoryUsed;
            }

            /// <summary>
            /// The handle of the job as a SafeHandle: the runtime closes it exactly once (also when a thread is aborted between
            /// CreateJobObjectW and the store), and a call that uses it keeps it from being closed and its number reused by another
            /// handle at the same time (reference count of SafeHandle). A raw IntPtr had neither.
            /// </summary>
            internal sealed class SafeJobHandle : SafeHandleZeroOrMinusOneIsInvalid
            {
                public SafeJobHandle() : base(true) { }
                protected override bool ReleaseHandle() { return CloseHandle(handle); }
            }

            [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
            static extern SafeJobHandle CreateJobObjectW(IntPtr attributes, string name);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool SetInformationJobObject(SafeJobHandle job, int infoClass, IntPtr info, uint infoLength);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool AssignProcessToJobObject(SafeJobHandle job, SafeProcessHandle process);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool TerminateJobObject(SafeJobHandle job, uint exitCode);
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool QueryInformationJobObject(SafeJobHandle job, int infoClass, IntPtr info, uint infoLength, IntPtr returnLength);
            const int JobObjectBasicAccountingInformationClass = 1;
            // JOBOBJECT_BASIC_ACCOUNTING_INFORMATION: four LARGE_INTEGER times (32 bytes), then TotalPageFaultCount,
            // TotalProcesses, ActiveProcesses and TotalTerminatedProcesses (DWORD each).
            const int AccountingInformationLength = 48;
            const int ActiveProcessesOffset = 40;
            [DllImport("kernel32.dll", SetLastError = true)]
            static extern bool CloseHandle(IntPtr handle);

            readonly object sync = new object();
            SafeJobHandle handle;
            // Set by TerminateForStop (EndRunJobs): the stop of the service ended this job, not the run itself.
            volatile bool endedByStop;

            ChildJob(SafeJobHandle jobHandle) { handle = jobHandle; }

            /// <summary>True when the stop of the service ended this job (EndRunJobs); the run then reports ServiceStopped (4012).</summary>
            public bool EndedByStop { get { return endedByStop; } }

            /// <summary>
            /// Create the job with KILL_ON_JOB_CLOSE as its only limit (no breakaway). Returns null when Windows refuses; the run
            /// then does not start (R32).
            /// </summary>
            public static ChildJob Create()
            {
                SafeJobHandle job = CreateJobObjectW(IntPtr.Zero, null);
                if (job == null || job.IsInvalid)
                {
                    if (job != null) job.Dispose();
                    return null;
                }
                ExtendedLimitInformation limits = new ExtendedLimitInformation();
                limits.BasicLimitInformation.LimitFlags = JobObjectLimitKillOnJobClose;
                int length = Marshal.SizeOf(typeof(ExtendedLimitInformation));
                IntPtr buffer = Marshal.AllocHGlobal(length);
                try
                {
                    Marshal.StructureToPtr(limits, buffer, false);
                    if (!SetInformationJobObject(job, JobObjectExtendedLimitInformationClass, buffer, (uint)length))
                    {
                        job.Dispose();
                        return null;
                    }
                }
                finally { Marshal.FreeHGlobal(buffer); }
                return new ChildJob(job);
            }

            /// <summary>
            /// Put a started process into the job. False when the job is already ended or Windows refuses.
            /// </summary>
            public bool Add(Process process)
            {
                lock (sync)
                {
                    if (handle == null || handle.IsClosed) return false;
                    try { return AssignProcessToJobObject(handle, process.SafeHandle); }
                    catch (InvalidOperationException) { return false; }
                }
            }

            /// <summary>
            /// Number of processes in the job now (ActiveProcesses of JobObjectBasicAccountingInformation); -1 when the job is
            /// closed or the number cannot be read.
            /// </summary>
            public int ActiveProcesses()
            {
                lock (sync)
                {
                    if (handle == null || handle.IsClosed) return -1;
                    IntPtr buffer = Marshal.AllocHGlobal(AccountingInformationLength);
                    try
                    {
                        if (!QueryInformationJobObject(handle, JobObjectBasicAccountingInformationClass, buffer, AccountingInformationLength, IntPtr.Zero)) return -1;
                        return Marshal.ReadInt32(buffer, ActiveProcessesOffset);
                    }
                    finally { Marshal.FreeHGlobal(buffer); }
                }
            }

            /// <summary>
            /// End all processes of the job at once and close the handle. Safe to call more than once. True when this call ended
            /// the job (TerminateJobObject succeeded); false when it was already closed or Windows refused (the handle is closed in
            /// both cases, so KILL_ON_JOB_CLOSE still applies).
            /// </summary>
            public bool Terminate()
            {
                lock (sync)
                {
                    if (handle == null || handle.IsClosed) return false;
                    bool ended = TerminateJobObject(handle, 1);
                    handle.Dispose();
                    return ended;
                }
            }

            /// <summary>
            /// Terminate for the stop of the service (EndRunJobs): marks the job first, so the thread of the run, which wakes up when
            /// PowerShell ends, already sees that the stop ended it.
            /// </summary>
            public bool TerminateForStop()
            {
                endedByStop = true;
                return Terminate();
            }
        }

        /// <summary>
        /// R6a-R: the number of processes in the job of a run right after PowerShell ended. When it is above 0, counts again every
        /// DescendantSettleStepMs until it is 0 or DescendantSettleMs are over; returns the last count (-1 when the job is closed or the
        /// count cannot be read). No wait while the service stops.
        /// </summary>
        int CountAfterSettle(ChildJob job)
        {
            int left = job.ActiveProcesses();
            if (left <= 0 || stopping) return left;
            Stopwatch settle = Stopwatch.StartNew();
            while (left > 0 && settle.ElapsedMilliseconds < DescendantSettleMs && !stopping)
            {
                Thread.Sleep(DescendantSettleStepMs);
                left = job.ActiveProcesses();
            }
            return left;
        }

        /// <summary>
        /// R6a: creates the job object of a run and lists it for StopListening. Null when the job cannot be created (stoppingRefused =
        /// false) or the service is stopping (stoppingRefused = true; a job is never listed after EndRunJobs ended the list).
        /// </summary>
        ChildJob OpenRunJob(out bool stoppingRefused)
        {
            stoppingRefused = false;
            ChildJob job = jobFailureForTest == 1 ? null : ChildJob.Create();
            if (job == null) return null;
            lock (runJobsLock)
            {
                if (!stopping)
                {
                    runJobs.Add(job);
                    return job;
                }
            }
            job.Terminate();
            stoppingRefused = true;
            return null;
        }

        /// <summary>R6a: takes the job of a finished run off the list and closes it (KILL_ON_JOB_CLOSE ends what is left).</summary>
        void CloseRunJob(ChildJob job)
        {
            lock (runJobsLock)
            {
                runJobs.Remove(job);
            }
            job.Terminate();
        }

        /// <summary>
        /// R6a: ends the job of every run in progress (StopListening, after stopping = true). The thread of each run sees its
        /// PowerShell end, logs the end of the run and takes its job off the list.
        /// </summary>
        void EndRunJobs()
        {
            List<ChildJob> jobs;
            lock (runJobsLock)
            {
                jobs = new List<ChildJob>(runJobs);
            }
            foreach (ChildJob job in jobs)
            {
                job.TerminateForStop();
            }
        }

        /// <summary>Number of runs whose job is open (tests: no job stays listed after a run).</summary>
        int OpenRunJobCount()
        {
            lock (runJobsLock)
            {
                return runJobs.Count;
            }
        }

        /// <summary>
        /// R6a: puts a started PowerShell into the job of its run. False when the job is already ended (service stopping) or Windows
        /// refuses; the caller then ends the child and the run fails (fail closed).
        /// </summary>
        bool AttachToJob(ChildJob job, Process process)
        {
            if (jobFailureForTest == 2) return false;
            if (jobFailureForTest == 3)
            {
                stopping = true;
                EndRunJobs();
            }
            return job.Add(process);
        }
    }
}
