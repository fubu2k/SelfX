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
        static readonly Regex StableVersionPattern = new Regex(@"^10\.0\.(0|[1-9][0-9]{0,4})\z", RegexOptions.CultureInvariant);
        // Variables that change which runtime a .NET program uses or that load code into it (DOTNET_ROLL_FORWARD, DOTNET_STARTUP_HOOKS,
        // CORECLR_PROFILER_PATH and others). No program that the service starts gets one of them.
        static readonly string[] VariablePrefixes = { "DOTNET_", "CORECLR_", "COMPLUS_", "COREHOST_" };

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
        /// 0 = restarted, 2 = nothing was done, 1 = the service was stopped but did not start again.
        /// </summary>
        internal static int RunRestart()
        {
            string program = Environment.ProcessPath;
            string folder = Path.GetDirectoryName(program);
            if (!string.Equals(Path.GetFileName(folder), "App", StringComparison.OrdinalIgnoreCase) || !IsRegisteredProgram(program)) return 2;
            try
            {
                using (OpenInstallLock(Path.GetDirectoryName(folder) + ".InstallLock"))
                using (ServiceController service = new ServiceController(SelfXService.DefaultServiceName))
                {
                    if (service.Status != ServiceControllerStatus.Running) return 2;
                    service.Stop();
                    return StartAgain(service);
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
                Thread.Sleep(250);
                service.Refresh();
            }
            for (int attempt = 0; attempt < StartAttempts; attempt++)
            {
                try
                {
                    service.Start();
                    service.WaitForStatus(ServiceControllerStatus.Running, TimeSpan.FromSeconds(60));
                    return 0;
                }
                catch (InvalidOperationException) { Thread.Sleep(5000); }
                catch (System.ServiceProcess.TimeoutException) { Thread.Sleep(5000); }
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

        /// <summary>The same lock as Enter-SelfXInstallLock of Install.ps1: created new, no sharing, deleted on close, only SYSTEM and Administrators.</summary>
        static FileStream OpenInstallLock(string path)
        {
            FileSecurity security = new FileSecurity();
            security.SetAccessRuleProtection(true, false);
            foreach (string sid in new string[] { "S-1-5-18", "S-1-5-32-544" })
            {
                security.AddAccessRule(new FileSystemAccessRule(new SecurityIdentifier(sid), FileSystemRights.FullControl, AccessControlType.Allow));
            }
            return new FileInfo(path).Create(FileMode.CreateNew, FileSystemRights.FullControl, FileShare.None, 4096, FileOptions.DeleteOnClose, security);
        }
    }
}
