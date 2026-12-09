/*
Summary:
    Part of the service SelfXService.exe: The .NET runtime of the device: version, complete load, probe and ordered restart.

Notes:
    SelfXService.exe brings no .NET runtime: it uses the .NET 10 runtime (x64) that is installed on the device and is patched by
    Microsoft Update or WSUS. Description, version and history of the service are in SelfXService.cs.
*/
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Principal;
using System.ServiceProcess;
using System.Text.RegularExpressions;
using System.Threading;
using Microsoft.Win32;

namespace SelfX
{
    /// <summary>
    /// What the program knows about the installed .NET runtime. The version is the name of the folder that the host chose
    /// (shared\Microsoft.NETCore.App\10.0.x): the same name that the host, Install.ps1 and Detection.ps1 compare.
    /// </summary>
    internal static class SelfXRuntime
    {
        // The oldest accepted patch. The same value is in Directory.Build.props (SelfXMinimumRuntime: what the host of the program asks
        // for), Install.ps1, Uninstall.ps1 and Detection.ps1; Test-DotNetRuntime.ps1 compares them.
        internal const string MinimumVersion = "10.0.16";
        // Fixed switches without a value. /runtimeprobe changes nothing; /restartservice is started only by the service itself.
        internal const string ProbeSwitch = "/runtimeprobe";
        internal const string ProbeMarker = "SELFX-RUNTIME-OK ";
        internal const string RestartSwitch = "/restartservice";
        internal const int UnsupportedExitCode = 3;
        // The host ignores a version folder without this file (an empty or half removed folder).
        internal const string FrameworkDepsFile = "Microsoft.NETCore.App.deps.json";
        // At most this long the helper waits for the state Stopped. It starts the service again in every case.
        const int StopWaitSeconds = 300;
        const int StartAttempts = 3;
        // How often the helper looks at the state while the service stops, how long one start may take, and the pause before the next try.
        const int StopPollMs = 250;
        const int StartWaitSeconds = 60;
        const int StartRetryPauseMs = 5000;
        static readonly Regex StableVersionPattern = new Regex(@"^10\.0\.(0|[1-9][0-9]{0,4})\z", RegexOptions.CultureInvariant);
        // Variables that change which runtime a .NET program uses or that load code into it (DOTNET_ROLL_FORWARD, DOTNET_STARTUP_HOOKS,
        // CORECLR_PROFILER_PATH and others). No program that the service starts gets one of them.
        static readonly string[] VariablePrefixes = { "DOTNET_", "CORECLR_", "COMPLUS_", "COREHOST_" };
        // Variables of the machine or of the service that choose another runtime than the one the probes found. The probes run without
        // them, the service under the service control manager does not: with one of them it could start on another major version than the
        // probe, or not start at all after an update of .NET removed the old patch. LatestPatch is the value of the programs themselves.
        internal static readonly string[] RollForwardVariables = { "DOTNET_ROLL_FORWARD", "DOTNET_ROLL_FORWARD_TO_PRERELEASE", "DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX" };
        internal const string AcceptedRollForward = "LatestPatch";
        const string MachineEnvironmentKey = @"SYSTEM\CurrentControlSet\Control\Session Manager\Environment";
        const string ServiceEnvironmentValue = "Environment";

        /// <summary>The version of a folder name: only a stable 10.0.x, otherwise null (10.0.10 is newer than 10.0.9).</summary>
        internal static Version ParseVersion(string name)
        {
            return name != null && StableVersionPattern.IsMatch(name) ? new Version(name) : null;
        }

        /// <summary>The folder of the runtime that this process uses.</summary>
        internal static string CurrentFolder()
        {
            return Path.GetFullPath(RuntimeEnvironment.GetRuntimeDirectory()).TrimEnd('\\');
        }

        /// <summary>The version of the runtime of this process, or null when it is no stable 10.0.x.</summary>
        internal static Version CurrentVersion()
        {
            return ParseVersion(Path.GetFileName(CurrentFolder()));
        }

        /// <summary>
        /// True for a stable 10.0.x from MinimumVersion on. The host already asks for it, but DOTNET_ROLL_FORWARD of the machine overrides
        /// the host, and without a stable version the host also takes a preview.
        /// </summary>
        internal static bool IsSupported(Version version)
        {
            return version != null && version >= new Version(MinimumVersion);
        }

        /// <summary>
        /// Loads every assembly that the program can need. An update of .NET removes the folder of the old version while the program
        /// runs; an assembly that was not loaded by then could no longer be loaded. Returns the names that could not be loaded.
        /// </summary>
        internal static List<string> LoadAll()
        {
            List<string> missing = new List<string>();
            HashSet<string> seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            Queue<Assembly> open = new Queue<Assembly>();
            open.Enqueue(typeof(SelfXRuntime).Assembly);
            while (open.Count > 0)
            {
                foreach (AssemblyName reference in open.Dequeue().GetReferencedAssemblies())
                {
                    if (!seen.Add(reference.Name)) continue;
                    try { open.Enqueue(Assembly.Load(reference)); }
                    catch (IOException) { missing.Add(reference.Name); }
                    catch (BadImageFormatException) { missing.Add(reference.Name); }
                }
            }
            return missing;
        }

        /// <summary>Removes the variables of VariablePrefixes (any case) from the environment of a child process.</summary>
        internal static void RemoveRuntimeVariables(System.Collections.Specialized.StringDictionary variables)
        {
            List<string> names = new List<string>();
            foreach (string name in variables.Keys)
            {
                foreach (string prefix in VariablePrefixes)
                {
                    if (name != null && name.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) { names.Add(name); break; }
                }
            }
            foreach (string name in names) variables.Remove(name);
        }

        /// <summary>
        /// The probe of Install.ps1, Uninstall.ps1 and the service (/runtimeprobe): loads everything and writes one marker line with the
        /// version. It opens no pipe, writes no file and changes nothing. 0 = the runtime can be used.
        /// </summary>
        internal static int RunProbe()
        {
            List<string> missing = LoadAll();
            if (missing.Count > 0)
            {
                Console.Error.WriteLine("The .NET runtime is not complete: " + string.Join(", ", missing));
                return 1;
            }
            Console.Out.WriteLine(ProbeMarker + CurrentVersion());
            return 0;
        }

        /// <summary>The highest stable 10.0.x below shared\Microsoft.NETCore.App that the host would use, or null.</summary>
        internal static Version FindNewest(string frameworkRoot)
        {
            Version newest = null;
            foreach (DirectoryInfo folder in new DirectoryInfo(frameworkRoot).EnumerateDirectories())
            {
                Version version = ParseVersion(folder.Name);
                if (version == null || (newest != null && version <= newest)) continue;
                if (File.Exists(Path.Combine(folder.FullName, FrameworkDepsFile))) newest = version;
            }
            return newest;
        }

        /// <summary>
        /// /restartservice: stops and starts the service through the service control manager, so the start uses the new runtime. The
        /// service starts this helper itself and waits; no request leads here. The helper holds the lock of Install.ps1 during the restart
        /// (an installation and a restart never work on the service at the same time) and does nothing when an installation holds it, or
        /// when the registered service is not this program. A normal user cannot create the lock and cannot control the service.
        /// 0 = restarted, 2 = nothing was done (the service reads it and frees its slots), 1 = the service was stopped but did not start
        /// again (event 4022 in the log SelfX, because the stopped service cannot log it).
        /// </summary>
        internal static int RunRestart()
        {
            string program = Environment.ProcessPath;
            string folder = Path.GetDirectoryName(program);
            if (!string.Equals(Path.GetFileName(folder), "App", StringComparison.OrdinalIgnoreCase) || !IsRegisteredProgram(program)) return 2;
            try
            {
                using (FileStream installLock = OpenInstallLock(Path.GetDirectoryName(folder) + ".InstallLock"))
                using (ServiceController service = new ServiceController(SelfXService.DefaultServiceName))
                {
                    if (installLock == null || service.Status != ServiceControllerStatus.Running) return 2;
                    service.Stop();
                    int result = StartAgain(service);
                    // The service that would log this is stopped: the entry in the log SelfX is the only trace.
                    if (result != 0) TryWriteEvent(SelfXService.EventRuntimeRestartFailed, EventLogEntryType.Error, "SelfXService was stopped to use a new .NET runtime and could not be started again. Start the service SelfXService or restart the device; until then no SelfX action runs as SYSTEM.");
                    return result;
                }
            }
            catch (IOException) { return 2; }
            catch (UnauthorizedAccessException) { return 2; }
            catch (InvalidOperationException) { return 2; }
        }

        static int StartAgain(ServiceController service)
        {
            Stopwatch watch = Stopwatch.StartNew();
            service.Refresh();
            while (service.Status != ServiceControllerStatus.Stopped && watch.Elapsed.TotalSeconds < StopWaitSeconds)
            {
                Thread.Sleep(StopPollMs);
                service.Refresh();
            }
            for (int attempt = 0; attempt < StartAttempts; attempt++)
            {
                try
                {
                    service.Start();
                    service.WaitForStatus(ServiceControllerStatus.Running, TimeSpan.FromSeconds(StartWaitSeconds));
                    return 0;
                }
                catch (InvalidOperationException) { Thread.Sleep(StartRetryPauseMs); }
                catch (System.ServiceProcess.TimeoutException) { Thread.Sleep(StartRetryPauseMs); }
                service.Refresh();
                if (service.Status == ServiceControllerStatus.Running) return 0;
            }
            return 1;
        }

        static bool IsRegisteredProgram(string program)
        {
            using (RegistryKey key = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\" + SelfXService.DefaultServiceName, false))
            {
                string path = key == null ? null : key.GetValue("ImagePath", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
                return path != null && string.Equals(path, "\"" + program + "\"", StringComparison.OrdinalIgnoreCase);
            }
        }

        /// <summary>
        /// The same lock as Enter-SelfXInstallLock of Install.ps1: created new, no sharing, deleted on close, only SYSTEM and Administrators.
        /// Null when it cannot be taken: another run holds it, or a folder or a link to a folder has its name (never opened or followed). A
        /// file left at the name (the device lost power while the lock was held) is deleted once and the lock is taken again: DeleteFile
        /// removes a link itself, never its target, and fails with a sharing violation while another run holds the file.
        /// </summary>
        static FileStream OpenInstallLock(string path)
        {
            FileSecurity security = new FileSecurity();
            security.SetAccessRuleProtection(true, false);
            foreach (string sid in new string[] { "S-1-5-18", "S-1-5-32-544" })
            {
                security.AddAccessRule(new FileSystemAccessRule(new SecurityIdentifier(sid), FileSystemRights.FullControl, AccessControlType.Allow));
            }
            for (int attempt = 0; attempt < 2; attempt++)
            {
                try
                {
                    return new FileInfo(path).Create(FileMode.CreateNew, FileSystemRights.FullControl, FileShare.None, 4096, FileOptions.DeleteOnClose, security);
                }
                // A folder at the name gives UnauthorizedAccessException, a file at the name IOException.
                catch (Exception ex) when (attempt == 0 && (ex is IOException || ex is UnauthorizedAccessException))
                {
                    FileAttributes attributes;
                    try { attributes = File.GetAttributes(path); }
                    catch (FileNotFoundException) { continue; }
                    catch (DirectoryNotFoundException) { return null; }
                    // GetAttributes does not follow a link: a junction or a link to a folder has the attribute Directory.
                    if ((attributes & FileAttributes.Directory) != 0) return null;
                    try { File.Delete(path); }
                    catch (IOException) { return null; }
                    catch (UnauthorizedAccessException) { return null; }
                }
            }
            return null;
        }

        /// <summary>
        /// Pure: '' when none of RollForwardVariables is set to another value than AcceptedRollForward, otherwise the reason. machine holds
        /// the variables of the machine (name, value), service the lines NAME=VALUE of the value Environment of the service key. Names are
        /// compared without case, as Windows does; an empty value counts as not set.
        /// </summary>
        internal static string FindRollForwardProblem(IDictionary<string, string> machine, string[] service)
        {
            foreach (string name in RollForwardVariables)
            {
                if (machine != null)
                {
                    foreach (KeyValuePair<string, string> pair in machine)
                    {
                        if (string.Equals(pair.Key, name, StringComparison.OrdinalIgnoreCase) && !string.IsNullOrEmpty(pair.Value) && !string.Equals(pair.Value, AcceptedRollForward, StringComparison.OrdinalIgnoreCase))
                        {
                            return "the machine variable " + name + " is set";
                        }
                    }
                }
                foreach (string line in service ?? new string[0])
                {
                    int equals = line == null ? -1 : line.IndexOf('=');
                    if (equals <= 0 || !string.Equals(line.Substring(0, equals), name, StringComparison.OrdinalIgnoreCase)) continue;
                    string value = line.Substring(equals + 1);
                    if (value.Length > 0 && !string.Equals(value, AcceptedRollForward, StringComparison.OrdinalIgnoreCase)) return "the variable " + name + " of the service is set";
                }
            }
            return "";
        }

        /// <summary>
        /// FindRollForwardProblem with the variables of the machine (Session Manager\Environment) and the value Environment of the service
        /// key, never with those of this process. Fail closed: values that cannot be read are a problem.
        /// </summary>
        internal static string ReadRollForwardProblem()
        {
            try
            {
                Dictionary<string, string> machine = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
                using (RegistryKey key = Registry.LocalMachine.OpenSubKey(MachineEnvironmentKey, false))
                {
                    if (key != null)
                    {
                        foreach (string name in RollForwardVariables)
                        {
                            object value = key.GetValue(name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
                            if (value != null) machine[name] = Convert.ToString(value, System.Globalization.CultureInfo.InvariantCulture);
                        }
                    }
                }
                string[] service = null;
                using (RegistryKey key = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\" + SelfXService.DefaultServiceName, false))
                {
                    object value = key == null ? null : key.GetValue(ServiceEnvironmentValue, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
                    if (value is string[]) service = (string[])value;
                    else if (value != null) service = new string[] { Convert.ToString(value, System.Globalization.CultureInfo.InvariantCulture) };
                }
                return FindRollForwardProblem(machine, service);
            }
            catch (Exception ex) when (ex is System.Security.SecurityException || ex is UnauthorizedAccessException || ex is IOException)
            {
                return "the variables of the machine could not be read (" + ex.GetType().Name + ")";
            }
        }

        /// <summary>
        /// One entry in the log SelfX (source SelfXService), for the program itself when the service cannot write it: the restart helper and a
        /// start on a runtime that the program does not accept. A failure changes nothing (the source can be missing before the installation).
        /// </summary>
        internal static void TryWriteEvent(int id, EventLogEntryType type, string message)
        {
            try { WriteEventCore(id, type, message); }
            catch (Exception)
            {
                // Nothing else can report it: the program ends with its exit code in any case, which the service control manager records.
            }
        }

        // Its own method, so that a missing assembly of the event log ends in the catch above and not in the caller.
        [MethodImpl(MethodImplOptions.NoInlining)]
        static void WriteEventCore(int id, EventLogEntryType type, string message)
        {
            using (EventLog log = new EventLog(SelfXService.EventLogName, ".", SelfXService.EventSourceName))
            {
                log.WriteEvent(new EventInstance(id, 0, type), message);
            }
        }
    }
}
