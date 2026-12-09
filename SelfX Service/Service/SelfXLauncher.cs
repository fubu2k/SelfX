/*
Summary:
    Start SelfX or the SelfX status icon without any console window.

Description:
    Built as SelfX.exe (no console window, see below) with tools\Build-SelfXBinaries.ps1; Install.ps1
    copies it from Bin into the install folder. The desktop and Start Menu shortcuts start "SelfX.exe"; the HKLM Run entry
    "SelfXTray" starts "SelfX.exe /tray" at every sign-in.
    A shortcut or Run entry that starts powershell.exe directly always creates a console
    window first: "-WindowStyle Hidden" hides it only after PowerShell has started (the
    window flashes), and on Windows 11 with Windows Terminal as default terminal a terminal
    window can even stay open. SelfX.exe starts the PowerShell 7 (pwsh.exe) of the system
    with CREATE_NO_WINDOW, so no console is created at all. For the window it exits immediately; with /tray it
    stays until PowerShell ends (see below).
    Only the two scripts next to SelfX.exe can be started: Self_X.ps1 (default, optional
    /page:<Troubleshooting|Status|SystemInfo|SendLogs>) and SelfX_Tray.ps1 (/tray). Other
    arguments are ignored. Runs with the rights of the signed-in user; nothing is elevated.
    The status icon gets the Windows folder as working directory so that it does not lock
    the install folder during updates. Exit code 0 when PowerShell was started, otherwise 1.
    /tray: SelfX.exe stays running as long as the status icon runs (B32). Windows names a notification area icon in
    Settings > Personalization > Taskbar after the program that owns the window of the icon; with PowerShell as the
    owner every PowerShell icon shared the name "PowerShell 7" and one setting. SelfX.exe keeps a hidden window, gives its
    handle to PowerShell in the environment variable SELFX_TRAY_HOST, and SelfX_Tray.ps1 adds the icon on that window
    (SelfXNative.dll, class SelfXTrayIcon). The window accepts exactly one kind of registration: a window of the started
    PowerShell process (process ID compared), and passes only the callback message of the icon on to it, after it let that
    process set the foreground window (Windows gave that right to SelfX.exe for the click). When PowerShell ends, SelfX.exe
    ends. Without the window (CreateWindowEx failed) PowerShell is started as before and SelfX.exe exits.
    Built with the .NET 10 SDK (Projects\SelfXLauncher\SelfXLauncher.csproj); no remote API is used.
    .NET: SelfX.exe uses the .NET 10 runtime of the device. Without it the native starter shows a window with an error for a Windows
    application, here at every sign-in. SelfX.exe is therefore built as a console program whose manifest (SelfX.manifest,
    consoleAllocationPolicy = detached) tells Windows 11 and Windows Server 2025 to open no console: without the runtime it ends
    silently. Windows Server 2022 does not know the setting and opens a console; SelfX.exe leaves it at once (FreeConsole).
    /tray loads all its assemblies at the start, because an update of .NET removes the old files while the status icon runs.

Notes:
    Name    : SelfXLauncher.cs
    Package : SelfX Service
    Context : User (shortcut, HKLM Run entry)
    Version : 2.7.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    2.6.0    2026-12-03  fubu2k               B32: /tray keeps a hidden window for the status icon (host) until PowerShell ends;
                                              the icon belongs to SelfX.exe ("SelfX Service" in Settings)
    2.6.1    2026-12-03  fubu2k               B32 review: the registered window is checked again (process of the child) before every callback;
                                              header: built by Build-SelfXBinaries.ps1, not compiled by Install.ps1; stays running with /tray
    2.7.0    2026-12-09  fubu2k               Uses the .NET 10 runtime of the device; console program without a console (manifest, FreeConsole), so no error
                                              window without the runtime; /tray loads all assemblies at the start
    */

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;

namespace SelfX
{
    /// <summary>
    /// Start Self_X.ps1 or SelfX_Tray.ps1 with a hidden PowerShell 7 and no console.
    /// </summary>
    public static class Launcher
    {
        static readonly string[] Pages = { "Troubleshooting", "Status", "SystemInfo", "SendLogs" };

        [DllImport("kernel32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool FreeConsole();

        /// <summary>Loads every assembly that the program can need; one that cannot be loaded now is left out.</summary>
        static void LoadAll()
        {
            HashSet<string> seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            Queue<Assembly> open = new Queue<Assembly>();
            open.Enqueue(typeof(Launcher).Assembly);
            while (open.Count > 0)
            {
                foreach (AssemblyName reference in open.Dequeue().GetReferencedAssemblies())
                {
                    if (!seen.Add(reference.Name)) { continue; }
                    try { open.Enqueue(Assembly.Load(reference)); }
                    catch (IOException) { }
                    catch (BadImageFormatException) { }
                }
            }
        }

        [STAThread]
        public static int Main(string[] args)
        {
            // Only Windows Server 2022 gives the program a console of its own; in a command prompt it leaves the one of the caller.
            FreeConsole();
            try
            {
                string folder = AppDomain.CurrentDomain.BaseDirectory;
                bool tray = false;
                string page = "";
                foreach (string arg in args)
                {
                    string value = (arg ?? "").Trim();
                    if (value.Equals("/tray", StringComparison.OrdinalIgnoreCase))
                    {
                        tray = true;
                    }
                    else if (value.StartsWith("/page:", StringComparison.OrdinalIgnoreCase))
                    {
                        // Only known page names are passed on, nothing else reaches the command line.
                        string requested = value.Substring(6);
                        foreach (string known in Pages)
                        {
                            if (known.Equals(requested, StringComparison.OrdinalIgnoreCase)) { page = known; }
                        }
                    }
                }

                string script = Path.Combine(folder, tray ? "SelfX_Tray.ps1" : "Self_X.ps1");
                if (!File.Exists(script)) { return 1; }

                string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
                // PowerShell 7 at its fixed machine-wide location; without it nothing is started (exit code 1).
                string pwsh = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"PowerShell\7\pwsh.exe");
                if (!File.Exists(pwsh)) { return 1; }
                ProcessStartInfo start = new ProcessStartInfo();
                start.FileName = pwsh;
                start.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"" + script + "\"" +
                    (page.Length > 0 ? " -Page " + page : "");
                start.WorkingDirectory = tray ? windows : folder;
                start.UseShellExecute = false;
                start.CreateNoWindow = true;
                start.WindowStyle = ProcessWindowStyle.Hidden;
                // Never passed on from the caller: only the host below sets it.
                start.Environment.Remove(TrayHost.EnvironmentName);
                if (tray) { LoadAll(); return TrayHost.Run(start); }
                using (Process process = Process.Start(start)) { }
                return 0;
            }
            catch
            {
                return 1;
            }
        }
    }

    /// <summary>
    /// Hidden window of SelfX.exe /tray that owns the status icon (B32), see the description at the top.
    /// </summary>
    internal static class TrayHost
    {
        internal const string EnvironmentName = "SELFX_TRAY_HOST";
        // Same values as SelfXTrayIcon in SelfXNative.cs: WM_APP + 0x101 (registration, wParam = window, answer 1 = accepted) and
        // WM_APP + 0x102 (callback of the icon, passed on unchanged).
        const uint RegisterMessage = 0x8101;
        const uint CallbackMessage = 0x8102;
        const uint WmClose = 0x0010;
        const uint WmDestroy = 0x0002;
        const uint WsPopup = 0x80000000;
        const string WindowClassName = "SelfX.TrayHostWindow";

        delegate IntPtr WindowProcedure(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct WindowClassEx
        {
            public int Size;
            public uint Style;
            public WindowProcedure Procedure;
            public int ClassExtra;
            public int WindowExtra;
            public IntPtr Instance;
            public IntPtr Icon;
            public IntPtr Cursor;
            public IntPtr Background;
            public string MenuName;
            public string ClassName;
            public IntPtr SmallIcon;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct Msg
        {
            public IntPtr Window;
            public uint Message;
            public IntPtr WParam;
            public IntPtr LParam;
            public uint Time;
            public int X;
            public int Y;
            public uint Private;
        }

        [DllImport("user32.dll", EntryPoint = "RegisterClassExW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern ushort RegisterClassEx(ref WindowClassEx windowClass);

        [DllImport("user32.dll", EntryPoint = "CreateWindowExW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern IntPtr CreateWindowEx(uint exStyle, string className, string windowName, uint style, int x, int y, int width,
            int height, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool DestroyWindow(IntPtr hwnd);

        [DllImport("user32.dll", EntryPoint = "DefWindowProcW", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern IntPtr DefWindowProc(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", EntryPoint = "GetMessageW", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern int GetMessage(out Msg message, IntPtr hwnd, uint first, uint last);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool TranslateMessage(ref Msg message);

        [DllImport("user32.dll", EntryPoint = "DispatchMessageW", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern IntPtr DispatchMessage(ref Msg message);

        [DllImport("user32.dll", EntryPoint = "PostMessageW", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool PostMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern void PostQuitMessage(int exitCode);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool IsWindow(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint processId);

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool AllowSetForegroundWindow(uint processId);

        [DllImport("kernel32.dll", EntryPoint = "GetModuleHandleW", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern IntPtr GetModuleHandle(string name);

        // Referenced for the life of the process: Windows calls it as long as the window exists.
        static readonly WindowProcedure Procedure = WndProc;
        static uint childProcessId;
        static IntPtr target = IntPtr.Zero;

        /// <summary>Starts PowerShell with the handle of the host window and keeps the window until PowerShell ends. 0 = PowerShell was
        /// started, 1 = not started.</summary>
        internal static int Run(ProcessStartInfo start)
        {
            IntPtr window = IntPtr.Zero;
            try
            {
                IntPtr instance = GetModuleHandle(null);
                WindowClassEx windowClass = new WindowClassEx { Size = Marshal.SizeOf<WindowClassEx>(), Procedure = Procedure, Instance = instance, ClassName = WindowClassName };
                if (RegisterClassEx(ref windowClass) != 0)
                {
                    // Top-level and never shown: the Shell sends the messages of the icon here.
                    window = CreateWindowEx(0, WindowClassName, "", WsPopup, 0, 0, 0, 0, IntPtr.Zero, IntPtr.Zero, instance, IntPtr.Zero);
                }
            }
            catch (DllNotFoundException) { window = IntPtr.Zero; }
            catch (EntryPointNotFoundException) { window = IntPtr.Zero; }
            if (window == IntPtr.Zero)
            {
                // No host: the status icon falls back to its own icon (named after PowerShell).
                using (Process process = Process.Start(start)) { }
                return 0;
            }
            start.Environment[EnvironmentName] = window.ToInt64().ToString(CultureInfo.InvariantCulture);
            Process child;
            try { child = Process.Start(start); }
            catch (Exception)
            {
                DestroyWindow(window);
                return 1;
            }
            if (child == null) { DestroyWindow(window); return 1; }
            childProcessId = (uint)child.Id;
            // Ends the message loop when PowerShell ends (also when it is ended from outside, for example by an update).
            Thread watcher = new Thread(() =>
            {
                try { child.WaitForExit(); } catch (Exception) { }
                PostMessage(window, WmClose, IntPtr.Zero, IntPtr.Zero);
            });
            watcher.IsBackground = true;
            watcher.Start();
            Msg message;
            while (GetMessage(out message, IntPtr.Zero, 0, 0) > 0)
            {
                TranslateMessage(ref message);
                DispatchMessage(ref message);
            }
            child.Dispose();
            return 0;
        }

        static IntPtr WndProc(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam)
        {
            if (message == RegisterMessage)
            {
                // Only a window of the PowerShell process that this host started.
                uint owner;
                if (childProcessId != 0 && IsWindow(wParam) && GetWindowThreadProcessId(wParam, out owner) != 0 && owner == childProcessId)
                {
                    target = wParam;
                    return new IntPtr(1);
                }
                return IntPtr.Zero;
            }
            if (message == CallbackMessage)
            {
                // The window is checked again: a handle can be reused by another process after the window of the child ended.
                uint owner;
                if (target != IntPtr.Zero && IsWindow(target) && GetWindowThreadProcessId(target, out owner) != 0 && owner == childProcessId)
                {
                    // The Shell lets the owner of the icon set the foreground window for the click; pass that to the status icon,
                    // which needs it for its menu and passes it on to the SelfX window (B33). Never ASFW_ANY.
                    AllowSetForegroundWindow(childProcessId);
                    PostMessage(target, CallbackMessage, wParam, lParam);
                }
                else { target = IntPtr.Zero; }
                return IntPtr.Zero;
            }
            if (message == WmClose) { DestroyWindow(hwnd); return IntPtr.Zero; }
            if (message == WmDestroy) { PostQuitMessage(0); return IntPtr.Zero; }
            return DefWindowProc(hwnd, message, wParam, lParam);
        }
    }
}
