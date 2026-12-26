/*
Summary:
    Part of the service SelfXService.exe: Entry point: service host, console mode and the installer helpers.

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
    /// <summary>
    /// Provide service-host and interactive troubleshooting entry points.
    /// </summary>
    public static class Program
    {
        /// <summary>
        /// Run under the Service Control Manager or wait for Ctrl+C in console mode.
        /// </summary>
        public static int Main(string[] args)
        {
            // The program runs only on the runtime that it was made for, also when a variable of the machine chose another one.
            if (!SelfXRuntime.IsSupported(SelfXRuntime.CurrentVersion()))
            {
                string unsupported = "SelfX Service needs the .NET 10 runtime " + SelfXRuntime.MinimumVersion + " or newer (10.0.x, x64), found: " + SelfXRuntime.CurrentFolder();
                Console.Error.WriteLine(unsupported);
                // Started as the service (no argument): the restarts that Windows makes after this failure get an explanation in the log SelfX.
                if (args.Length == 0) SelfXRuntime.TryWriteEvent(SelfXService.EventRuntimeUnsupported, System.Diagnostics.EventLogEntryType.Error, unsupported + ". The service does not start. Remove the machine variables DOTNET_ROLL_FORWARD* or install the .NET 10 runtime (x64) again.");
                return SelfXRuntime.UnsupportedExitCode;
            }
            // Fixed switches without a value, only as the single argument.
            if (args.Length == 1 && args[0] == SelfXRuntime.ProbeSwitch) return SelfXRuntime.RunProbe();
            if (args.Length == 1 && args[0] == SelfXRuntime.RestartSwitch) return SelfXRuntime.RunRestart();

            string pipeName = SelfXService.DefaultPipeName;
            // F34: ProgramData\SelfXService or the fallback that Install.ps1 published (SelfXService.ResolveDataFolder).
            string logDirectory = Path.Combine(SelfXService.ResolveDataFolder(), "Logs");
            bool console = false;

            // Installer helper (Install.ps1, Uninstall.ps1): delete folders without following links. No service is started.
            string treeMode = null, treePath = null, treeTrusted = null, treeSkip = null;
            foreach (string arg in args)
            {
                if (arg.StartsWith("/removetree:", StringComparison.OrdinalIgnoreCase)) { treeMode = "removetree"; treePath = arg.Substring(12); }
                else if (arg.StartsWith("/cleandata:", StringComparison.OrdinalIgnoreCase)) { treeMode = "cleandata"; treePath = arg.Substring(11); }
                // F1: the data folder (Install.ps1): judged, locked and cleaned on one handle (SafeTree.SecureData).
                else if (arg.StartsWith("/securedata:", StringComparison.OrdinalIgnoreCase)) { treeMode = "securedata"; treePath = arg.Substring(12); }
                else if (arg.StartsWith("/trusted:", StringComparison.OrdinalIgnoreCase)) { treeTrusted = arg.Substring(9); }
                else if (arg.StartsWith("/skip:", StringComparison.OrdinalIgnoreCase)) { treeSkip = arg.Substring(6); }
            }
            if (treeMode != null) return SafeTree.Run(treeMode, treePath, treeTrusted, treeSkip);

            // Free disk space (SelfX_Device_FreeSpace.ps1): delete old entries below one fixed folder. No service is started.
            string oldKey = null, oldPath = null, oldAge = null;
            bool oldMode = false;
            foreach (string arg in args)
            {
                if (arg.StartsWith("/cleanold:", StringComparison.OrdinalIgnoreCase)) { oldMode = true; oldKey = arg.Substring(10); }
                else if (arg.StartsWith("/cleanoldpath:", StringComparison.OrdinalIgnoreCase)) { oldMode = true; oldPath = arg.Substring(14); }
                else if (arg.StartsWith("/minage:", StringComparison.OrdinalIgnoreCase)) { oldAge = arg.Substring(8); }
            }
            if (oldMode) return SafeTree.RunCleanOld(oldKey, oldPath, oldAge);

            // Printer queue (SelfX_Printer_ClearQueue.ps1): delete the waiting print jobs in the fixed spool folder. No service is started.
            foreach (string arg in args)
            {
                if (arg.StartsWith("/cleanspool", StringComparison.OrdinalIgnoreCase)) return SafeTree.RunCleanSpool(args);
            }

            foreach (string arg in args)
            {
                if (arg.Equals("/console", StringComparison.OrdinalIgnoreCase))
                {
                    console = true;
                }
                else if (arg.StartsWith("/pipe:", StringComparison.OrdinalIgnoreCase))
                {
                    pipeName = arg.Substring(6);
                }
                else if (arg.StartsWith("/logdir:", StringComparison.OrdinalIgnoreCase))
                {
                    logDirectory = arg.Substring(8);
                }
            }

            // Before anything else of the service: an update of .NET removes the files of the running version.
            System.Collections.Generic.List<string> missing = SelfXRuntime.LoadAll();
            SelfXService service = new SelfXService(pipeName, logDirectory);
            service.NoteMissingRuntimeFiles(missing);
            if (!console)
            {
                service.EnableSecurityEvents();
                service.EnableRuntimeCheck();
                service.EnableRuntimeRestart();
                service.EnablePowerShellHold();
                ServiceBase.Run(service);
                return 0;
            }

            // Console mode for troubleshooting: runs with the rights of the current user.
            ManualResetEvent done = new ManualResetEvent(false);
            Console.CancelKeyPress += delegate(object sender, ConsoleCancelEventArgs e)
            {
                e.Cancel = true;
                done.Set();
            };
            // The console mode runs scripts with the runtime of the device as well: the same check of its rights.
            service.EnableRuntimeCheck();
            service.StartListening();
            Console.WriteLine("SelfX service " + SelfXService.Version + " listening on pipe '" + pipeName + "'. Press Ctrl+C to stop.");
            Console.WriteLine(".NET runtime: " + SelfXRuntime.CurrentFolder());
            done.WaitOne();
            service.StopListening();
            return 0;
        }
    }
}
