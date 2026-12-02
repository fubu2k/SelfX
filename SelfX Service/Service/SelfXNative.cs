/*
.SYNOPSIS
    SelfXNative.dll - the native Windows calls of the window and the status icon (PowerShell 7, user context).
.DESCRIPTION
    Three small groups of calls that the window (Self_X.ps1), the status icon (SelfX_Tray.ps1) and the pipe client
    (SelfXServiceClient.ps1) need and that PowerShell cannot make on its own. Until 3.1.0 they were compiled on the device with
    Add-Type; now they are built once with tools\Build-SelfXBinaries.ps1 like SelfXDisturb.dll.

    SetProcessAppId / SetWindowIdentity  own taskbar identity of the window: AppUserModelID of the process
                                         (SetCurrentProcessExplicitAppUserModelID) and the ID and relaunch data of one window
                                         (SHGetPropertyStoreForWindow, IPropertyStore). shell32.dll, documented.
    DestroyIcon                          releases an icon handle that the status icon created (user32.dll).
    GetPipeServerState                   1 when the server of an open pipe is the running service, 0 when it is another
                                         process, -1 when it cannot be determined: the process ID of the pipe server
                                         (GetNamedPipeServerProcessId, kernel32.dll) is compared with the process ID that the
                                         service control manager reports for the service (QueryServiceStatusEx with
                                         SERVICE_QUERY_STATUS, advapi32.dll). Authenticated users may query the status of the
                                         service (default service ACL), so no process is opened.
    EnsurePerMonitorV2Thread             DPI awareness Per Monitor v2 for the calling thread (SetThreadDpiAwarenessContext,
    GetThreadDpiLevel, GetWindowDpiLevel user32.dll). pwsh.exe starts system aware and its process awareness cannot be changed any
                                         more (SetProcessDpiAwarenessContext fails with error 5), but windows created by a Per Monitor
                                         v2 thread are sharp on every monitor and get WM_DPICHANGED. Called on the UI thread before its
                                         first window. The two Get methods return the level as a name for the log.
    SetBackdrop, SetDarkFrame,           Window frame of Windows 11 (DwmSetWindowAttribute, dwmapi.dll): Mica as the system backdrop
    SetRoundCorners, SetCaptionColor     (DWMWA_SYSTEMBACKDROP_TYPE, build 22621), dark or light frame (DWMWA_USE_IMMERSIVE_DARK_MODE,
                                         build 22000), rounded corners (DWMWA_WINDOW_CORNER_PREFERENCE) and the color of the caption
                                         band behind the caption buttons (DWMWA_CAPTION_COLOR, build 22000). Windows draws its caption
                                         buttons only where the window is transparent and picks their glyph color from the caption color.
    GetCaptionButtonBounds               Position of the caption buttons that Windows draws (DWMWA_CAPTION_BUTTON_BOUNDS, window
                                         relative, physical pixels), so the title bar of the window can be exactly as high as they are.
    AllowForeground                      lets one process of the same session bring its window to the front (AllowSetForegroundWindow,
                                         user32.dll; ProcessIdToSessionId, kernel32.dll). The status icon calls it right after a click of
                                         the user, for the SelfX window of that user; Windows grants it only to a caller that may set the
                                         foreground window itself and only until the next input of the user. ASFW_ANY is never used.
    GetCaptionFrameMetrics               Caption height, sizing border and padded border of a standard window at the DPI of the window
                                         (GetDpiForWindow, GetSystemMetricsForDpi, user32.dll) and the visible frame border
                                         (DWMWA_VISIBLE_FRAME_BORDER_THICKNESS, build 22000): Windows paints the caption color in this
                                         band, which is higher than the caption buttons.

    The library takes no path, starts no process, reads no file and no registry value, writes nothing to disk and needs no
    administrator rights. It only acts on the calling process, on the calling thread, on a window of that process (the window
    methods refuse a window of another process), on an icon handle of that process and on a pipe handle that the caller already
    opened; AllowForeground passes the right of the caller to set the foreground window to one process of the same session. Every input is checked; an invalid one is refused (false or -1), the
    methods never throw for a failing Windows call. The system DLLs are loaded from the system folder only
    (DefaultDllImportSearchPaths). The library is listed with its SHA256 in Bin\SelfX.Binaries.json and SelfX.Code.json and
    installed by Install.ps1 into the folder Native of the install folder (writable only by administrators); SelfXNative.ps1
    checks the hash before it loads the library. Nothing is compiled on the device.

    Name    : SelfXNative.cs
    Package : SelfX Service
    Context : Loaded by PowerShell 7 as the user (window Self_X.ps1, status icon SelfX_Tray.ps1)

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces Add-Type with source text in Self_X.ps1, SelfX_Tray.ps1 and
                                              SelfXServiceClient.ps1).
    3.1.0    2026-11-30  fubu2k               DPI awareness Per Monitor v2 of the UI thread (EnsurePerMonitorV2Thread, GetThreadDpiLevel,
                                              GetWindowDpiLevel) and the window frame of Windows 11 (SetBackdrop, SetDarkFrame,
                                              SetRoundCorners, SetCaptionColor, GetCaptionButtonBounds); window methods only for windows of
                                              this process.
    3.1.0    2026-11-30  fubu2k               GetCaptionFrameMetrics (height of the caption band of Windows); the check of the own window is
                                              inside the try block of every window method; constants of the DWM attributes in one group.
    3.1.1    2026-12-02  fubu2k               AllowForeground (B33): the status icon lets the open SelfX window come to the front.
*/
using System;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Text.RegularExpressions;

namespace SelfX
{
    // Windows only: every call goes to a Windows system DLL.
    [SupportedOSPlatform("windows")]
    public static class SelfXNative
    {
        // An AppUserModelID has at most 128 characters (Application User Model IDs, Microsoft Learn).
        private const int MaxAppIdLength = 128;
        // Relaunch command, display name and icon resource: one path or text each; longer values are refused.
        private const int MaxRelaunchTextLength = 1024;
        // Service names have at most 256 characters (CreateService, Microsoft Learn).
        private const int MaxServiceNameLength = 256;
        private const uint ScManagerConnect = 0x0001;    // SC_MANAGER_CONNECT
        private const uint ServiceQueryStatus = 0x0004;  // SERVICE_QUERY_STATUS
        private const int ScStatusProcessInfo = 0;       // SC_STATUS_PROCESS_INFO
        private const ushort VtLpwstr = 31;              // VT_LPWSTR
        // Property IDs of the format System.AppUserModel (propkey.h).
        private const uint PidRelaunchCommand = 2;
        private const uint PidRelaunchIconResource = 3;
        private const uint PidRelaunchDisplayNameResource = 4;
        private const uint PidAppUserModelId = 5;
        private static readonly Guid AppUserModelKeys = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3");
        // Letters, digits, '.', '_' and '-' only: the ID is a fixed value of the window, never text of a user.
        private static readonly Regex AppIdPattern = new Regex("^[A-Za-z0-9._-]+$", RegexOptions.CultureInvariant);
        private static readonly Regex ServiceNamePattern = new Regex("^[A-Za-z0-9._-]+$", RegexOptions.CultureInvariant);

        // Predefined DPI_AWARENESS_CONTEXT values (windef.h): pseudo handles, not pointers.
        private static readonly IntPtr DpiContextUnaware = new IntPtr(-1);
        private static readonly IntPtr DpiContextSystemAware = new IntPtr(-2);
        private static readonly IntPtr DpiContextPerMonitorAware = new IntPtr(-3);
        private static readonly IntPtr DpiContextPerMonitorAwareV2 = new IntPtr(-4);
        private static readonly IntPtr DpiContextUnawareGdiScaled = new IntPtr(-5);
        // Results of EnsurePerMonitorV2Thread.
        private const int DpiResultPerMonitorV2 = 0;
        private const int DpiResultOtherLevel = 1;
        private const int DpiResultFailed = 2;
        // DWMWINDOWATTRIBUTE (dwmapi.h).
        private const int DwmwaCaptionButtonBounds = 5;
        private const int DwmwaUseImmersiveDarkMode = 20;
        private const int DwmwaWindowCornerPreference = 33;
        private const int DwmwaCaptionColor = 35;
        private const int DwmwaVisibleFrameBorderThickness = 37;
        private const int DwmwaSystemBackdropType = 38;
        // DWMWA_COLOR_DEFAULT: the caption color of Windows (with Mica: the backdrop).
        private const int DwmwaColorDefault = unchecked((int)0xFFFFFFFF);
        // Largest color of SetCaptionColor (0xRRGGBB).
        private const int MaxRgb = 0xFFFFFF;
        // GetSystemMetricsForDpi (winuser.h): SM_CYCAPTION, SM_CYSIZEFRAME, SM_CXPADDEDBORDER.
        private const int SmCyCaption = 4;
        private const int SmCySizeFrame = 33;
        private const int SmCxPaddedBorder = 92;
        // A metric above this value (physical pixels) is not a real frame size and is refused.
        private const int MaxFrameMetric = 1024;
        // DWM_SYSTEMBACKDROP_TYPE: DWMSBT_NONE (no backdrop) and DWMSBT_MAINWINDOW (Mica).
        private const int DwmsbtNone = 1;
        private const int DwmsbtMainWindow = 2;
        // DWM_WINDOW_CORNER_PREFERENCE: DWMWCP_ROUND.
        private const int DwmwcpRound = 2;

        [StructLayout(LayoutKind.Sequential)]
        private struct Rect
        {
            public int Left, Top, Right, Bottom;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct ServiceStatusProcess
        {
            public uint ServiceType, CurrentState, ControlsAccepted, Win32ExitCode, ServiceSpecificExitCode, CheckPoint, WaitHint, ProcessId, ServiceFlags;
        }

        [StructLayout(LayoutKind.Sequential, Pack = 4)]
        private struct PropertyKey
        {
            public Guid FormatId;
            public uint PropertyId;
        }

        // PROPVARIANT with a string (VT_LPWSTR): 8 bytes of type and reserved fields, then the union (16 bytes on x64).
        [StructLayout(LayoutKind.Sequential)]
        private struct PropVariant
        {
            public ushort VarType;
            public ushort Reserved1;
            public ushort Reserved2;
            public ushort Reserved3;
            public IntPtr Value;
            public IntPtr Value2;
        }

        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IPropertyStore
        {
            [PreserveSig] int GetCount(out uint count);
            [PreserveSig] int GetAt(uint index, out PropertyKey key);
            [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value);
            [PreserveSig] int SetValue(ref PropertyKey key, ref PropVariant value);
            [PreserveSig] int Commit();
        }

        [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int SetCurrentProcessExplicitAppUserModelID(string appId);

        [DllImport("shell32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int SHGetPropertyStoreForWindow(IntPtr hwnd, ref Guid riid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore store);

        [DllImport("user32.dll", EntryPoint = "AllowSetForegroundWindow", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool AllowSetForegroundWindowNative(uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool ProcessIdToSessionId(uint processId, out uint sessionId);

        [DllImport("user32.dll", EntryPoint = "DestroyIcon", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern bool DestroyIconNative(IntPtr handle);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern bool GetNamedPipeServerProcessId(SafeHandle pipe, out uint processId);

        [DllImport("advapi32.dll", EntryPoint = "OpenSCManagerW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr OpenSCManager(string machine, string database, uint access);

        [DllImport("advapi32.dll", EntryPoint = "OpenServiceW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr OpenService(IntPtr manager, string name, uint access);

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern bool QueryServiceStatusEx(IntPtr service, int infoLevel, out ServiceStatusProcess status, uint size, out uint needed);

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern bool CloseServiceHandle(IntPtr handle);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetThreadDpiAwarenessContext();

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetWindowDpiAwarenessContext(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool AreDpiAwarenessContextsEqual(IntPtr a, IntPtr b);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsWindow(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetCurrentProcessId();

        [DllImport("dwmapi.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);

        [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int DwmGetWindowAttributeRect(IntPtr hwnd, int attribute, out Rect value, int size);

        [DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int DwmGetWindowAttributeUInt(IntPtr hwnd, int attribute, out uint value, int size);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetDpiForWindow(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int GetSystemMetricsForDpi(int index, uint dpi);

        private static bool IsValidAppId(string appId)
        {
            return !string.IsNullOrEmpty(appId) && appId.Length <= MaxAppIdLength && AppIdPattern.IsMatch(appId);
        }

        // A relaunch text must not be longer than the limit and must hold no control character (also no line break or NUL).
        private static bool IsValidRelaunchText(string text)
        {
            if (text == null) return true;
            if (text.Length > MaxRelaunchTextLength) return false;
            foreach (char c in text) { if (char.IsControl(c)) return false; }
            return true;
        }

        /// <summary>Sets the AppUserModelID of the calling process (before its first window). False when the ID is invalid or the
        /// call fails.</summary>
        public static bool SetProcessAppId(string appId)
        {
            if (!IsValidAppId(appId)) return false;
            try { return SetCurrentProcessExplicitAppUserModelID(appId) == 0; }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Sets the AppUserModelID of one window of the calling process and, when a command is given, its relaunch
        /// command, display name and icon (used when the window is pinned). The values are stored on the window at once. False when
        /// an input is invalid or a call fails.</summary>
        public static bool SetWindowIdentity(IntPtr hwnd, string appId, string command, string name, string icon)
        {
            if (hwnd == IntPtr.Zero || !IsValidAppId(appId)) return false;
            if (!IsValidRelaunchText(command) || !IsValidRelaunchText(name) || !IsValidRelaunchText(icon)) return false;
            IPropertyStore store = null;
            try
            {
                Guid iid = typeof(IPropertyStore).GUID;
                if (SHGetPropertyStoreForWindow(hwnd, ref iid, out store) != 0 || store == null) return false;
                bool ok = true;
                // RelaunchCommand and RelaunchDisplayNameResource are used only together (Microsoft Learn): without a name the
                // window gets its ID only.
                if (!string.IsNullOrEmpty(command) && !string.IsNullOrEmpty(name))
                {
                    ok &= SetText(store, PidRelaunchCommand, command);
                    ok &= SetText(store, PidRelaunchDisplayNameResource, name);
                    if (!string.IsNullOrEmpty(icon)) ok &= SetText(store, PidRelaunchIconResource, icon);
                }
                ok &= SetText(store, PidAppUserModelId, appId);
                return ok;
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
            catch (COMException) { return false; }
            catch (InvalidCastException) { return false; }
            finally
            {
                if (store != null) Marshal.ReleaseComObject(store);
            }
        }

        private static bool SetText(IPropertyStore store, uint id, string text)
        {
            PropertyKey key = new PropertyKey { FormatId = AppUserModelKeys, PropertyId = id };
            PropVariant value = new PropVariant { VarType = VtLpwstr };
            value.Value = Marshal.StringToCoTaskMemUni(text);
            try { return store.SetValue(ref key, ref value) == 0; }
            finally { Marshal.FreeCoTaskMem(value.Value); }
        }

        /// <summary>Releases an icon handle of the calling process (created with Bitmap.GetHicon). False for a zero handle or when
        /// the call fails.</summary>
        public static bool DestroyIcon(IntPtr handle)
        {
            if (handle == IntPtr.Zero) return false;
            try { return DestroyIconNative(handle); }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Lets one other process of the same session set the foreground window (AllowSetForegroundWindow): the status icon
        /// calls it right after a click of the user, for the SelfX window of that user. False for an ID of 0 or below (ASFW_ANY, which
        /// would allow every process, cannot be passed), the own process, a process of another session or one whose session cannot be
        /// read, and when Windows refuses (the caller may not set the foreground window itself).</summary>
        public static bool AllowForeground(int processId)
        {
            if (processId <= 0 || processId == Environment.ProcessId) return false;
            try
            {
                if (!ProcessIdToSessionId((uint)Environment.ProcessId, out uint ownSession)) return false;
                if (!ProcessIdToSessionId((uint)processId, out uint otherSession) || otherSession != ownSession) return false;
                return AllowSetForegroundWindowNative((uint)processId);
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>1 = the server of the open pipe is the running service, 0 = it is another process (also: the service is not
        /// running), -1 = cannot be determined (invalid input, the service is unknown or cannot be queried, a call fails). Same
        /// result as the former Add-Type check in SelfXServiceClient.ps1.</summary>
        public static int GetPipeServerState(SafeHandle pipe, string serviceName)
        {
            if (pipe == null || pipe.IsInvalid || pipe.IsClosed) return -1;
            if (string.IsNullOrEmpty(serviceName) || serviceName.Length > MaxServiceNameLength || !ServiceNamePattern.IsMatch(serviceName)) return -1;
            try
            {
                uint serverPid;
                if (!GetNamedPipeServerProcessId(pipe, out serverPid)) return -1;
                IntPtr manager = OpenSCManager(null, null, ScManagerConnect);
                if (manager == IntPtr.Zero) return -1;
                try
                {
                    IntPtr service = OpenService(manager, serviceName, ServiceQueryStatus);
                    if (service == IntPtr.Zero) return -1;
                    try
                    {
                        ServiceStatusProcess status;
                        uint needed;
                        if (!QueryServiceStatusEx(service, ScStatusProcessInfo, out status, (uint)Marshal.SizeOf<ServiceStatusProcess>(), out needed)) return -1;
                        // A stopped service has process ID 0: then any process that serves the pipe is another process (0).
                        return (status.ProcessId != 0 && status.ProcessId == serverPid) ? 1 : 0;
                    }
                    finally { CloseServiceHandle(service); }
                }
                finally { CloseServiceHandle(manager); }
            }
            catch (DllNotFoundException) { return -1; }
            catch (EntryPointNotFoundException) { return -1; }
            catch (ObjectDisposedException) { return -1; }
        }

        // Name of a DPI awareness context for the log; "Unknown" for a context that is none of the predefined ones (or zero).
        private static string GetDpiLevelName(IntPtr context)
        {
            if (context == IntPtr.Zero) return "Unknown";
            if (AreDpiAwarenessContextsEqual(context, DpiContextPerMonitorAwareV2)) return "PerMonitorV2";
            if (AreDpiAwarenessContextsEqual(context, DpiContextPerMonitorAware)) return "PerMonitor";
            if (AreDpiAwarenessContextsEqual(context, DpiContextSystemAware)) return "System";
            if (AreDpiAwarenessContextsEqual(context, DpiContextUnawareGdiScaled)) return "UnawareGdiScaled";
            if (AreDpiAwarenessContextsEqual(context, DpiContextUnaware)) return "Unaware";
            return "Unknown";
        }

        /// <summary>Sets the DPI awareness of the calling thread to Per Monitor v2. Call it on the UI thread before its first window:
        /// a window keeps the awareness of the thread that created it. 0 = the thread is Per Monitor v2 (now or before), 1 = Windows kept
        /// another level, 2 = the call failed. Never throws.</summary>
        public static int EnsurePerMonitorV2Thread()
        {
            try
            {
                if (AreDpiAwarenessContextsEqual(GetThreadDpiAwarenessContext(), DpiContextPerMonitorAwareV2)) return DpiResultPerMonitorV2;
                // The old context is returned on success; zero means the context was refused and the thread is unchanged.
                if (SetThreadDpiAwarenessContext(DpiContextPerMonitorAwareV2) == IntPtr.Zero) return DpiResultFailed;
                return AreDpiAwarenessContextsEqual(GetThreadDpiAwarenessContext(), DpiContextPerMonitorAwareV2) ? DpiResultPerMonitorV2 : DpiResultOtherLevel;
            }
            catch (DllNotFoundException) { return DpiResultFailed; }
            catch (EntryPointNotFoundException) { return DpiResultFailed; }
        }

        /// <summary>DPI awareness of the calling thread as a name (PerMonitorV2, PerMonitor, System, Unaware, UnawareGdiScaled or
        /// Unknown).</summary>
        public static string GetThreadDpiLevel()
        {
            try { return GetDpiLevelName(GetThreadDpiAwarenessContext()); }
            catch (DllNotFoundException) { return "Unknown"; }
            catch (EntryPointNotFoundException) { return "Unknown"; }
        }

        /// <summary>DPI awareness of a window of the calling process as a name; "Unknown" for another process, a zero or invalid
        /// handle.</summary>
        public static string GetWindowDpiLevel(IntPtr hwnd)
        {
            try { return IsOwnWindow(hwnd) ? GetDpiLevelName(GetWindowDpiAwarenessContext(hwnd)) : "Unknown"; }
            catch (DllNotFoundException) { return "Unknown"; }
            catch (EntryPointNotFoundException) { return "Unknown"; }
        }

        // True only for an existing top-level or child window that belongs to the calling process: the window methods never change
        // a window of another program.
        private static bool IsOwnWindow(IntPtr hwnd)
        {
            if (hwnd == IntPtr.Zero || !IsWindow(hwnd)) return false;
            uint processId;
            if (GetWindowThreadProcessId(hwnd, out processId) == 0) return false;
            return processId == GetCurrentProcessId();
        }

        private static bool SetIntAttribute(IntPtr hwnd, int attribute, int value)
        {
            try { return IsOwnWindow(hwnd) && DwmSetWindowAttribute(hwnd, attribute, ref value, sizeof(int)) == 0; }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Mica (true) or no system backdrop (false) behind the whole window (DWMWA_SYSTEMBACKDROP_TYPE). The window must
        /// extend its frame into the client area and draw a transparent background where Mica shall show. False when the window is not
        /// a window of this process or Windows refuses the value.</summary>
        public static bool SetBackdrop(IntPtr hwnd, bool mica)
        {
            return SetIntAttribute(hwnd, DwmwaSystemBackdropType, mica ? DwmsbtMainWindow : DwmsbtNone);
        }

        /// <summary>Dark (true) or light (false) window frame, caption buttons and Mica tint (DWMWA_USE_IMMERSIVE_DARK_MODE).</summary>
        public static bool SetDarkFrame(IntPtr hwnd, bool dark)
        {
            return SetIntAttribute(hwnd, DwmwaUseImmersiveDarkMode, dark ? 1 : 0);
        }

        /// <summary>Rounded window corners where Windows allows them (DWMWCP_ROUND; not maximized, not in a remote session).</summary>
        public static bool SetRoundCorners(IntPtr hwnd)
        {
            return SetIntAttribute(hwnd, DwmwaWindowCornerPreference, DwmwcpRound);
        }

        /// <summary>Color of the caption band behind the caption buttons as 0xRRGGBB, or -1 for the default of Windows (with Mica the
        /// backdrop shows). Windows chooses light or dark button glyphs for this color. False for another value, a window of another
        /// process or when Windows refuses the value.</summary>
        public static bool SetCaptionColor(IntPtr hwnd, int rgb)
        {
            if (rgb < -1 || rgb > MaxRgb) return false;
            // COLORREF is 0x00BBGGRR.
            int value = rgb == -1 ? DwmwaColorDefault : ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF);
            return SetIntAttribute(hwnd, DwmwaCaptionColor, value);
        }

        /// <summary>Bounds of the caption buttons that Windows draws, relative to the window, in physical pixels
        /// (DWMWA_CAPTION_BUTTON_BOUNDS). False when the window is not a window of this process, the call fails or the rectangle is
        /// empty (Windows documents it as undefined while the window is minimized or not visible).</summary>
        public static bool GetCaptionButtonBounds(IntPtr hwnd, out int left, out int top, out int right, out int bottom)
        {
            left = 0; top = 0; right = 0; bottom = 0;
            try
            {
                if (!IsOwnWindow(hwnd)) return false;
                Rect bounds;
                if (DwmGetWindowAttributeRect(hwnd, DwmwaCaptionButtonBounds, out bounds, Marshal.SizeOf<Rect>()) != 0) return false;
                if (bounds.Right <= bounds.Left || bounds.Bottom <= bounds.Top) return false;
                left = bounds.Left; top = bounds.Top; right = bounds.Right; bottom = bounds.Bottom;
                return true;
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Caption height (SM_CYCAPTION), sizing border (SM_CYSIZEFRAME) and padded border (SM_CXPADDEDBORDER) at the DPI of
        /// the window, and the visible frame border of DWM (DWMWA_VISIBLE_FRAME_BORDER_THICKNESS), all in physical pixels. Windows paints
        /// the caption color of a window in the band of a standard caption, which is higher than the caption buttons. False (all zero)
        /// when the window is not a window of this process, a call fails or a value is out of range.</summary>
        public static bool GetCaptionFrameMetrics(IntPtr hwnd, out int caption, out int sizeFrame, out int paddedBorder, out int visibleBorder)
        {
            caption = 0; sizeFrame = 0; paddedBorder = 0; visibleBorder = 0;
            try
            {
                if (!IsOwnWindow(hwnd)) return false;
                uint dpi = GetDpiForWindow(hwnd);
                if (dpi == 0) return false;
                // GetSystemMetricsForDpi returns 0 on failure: caption and sizing border are never 0 for a window with a caption. The
                // padded border may be 0 by design, so 0 is accepted there.
                int c = GetSystemMetricsForDpi(SmCyCaption, dpi);
                int f = GetSystemMetricsForDpi(SmCySizeFrame, dpi);
                int p = GetSystemMetricsForDpi(SmCxPaddedBorder, dpi);
                uint b;
                if (DwmGetWindowAttributeUInt(hwnd, DwmwaVisibleFrameBorderThickness, out b, sizeof(uint)) != 0) return false;
                if (c <= 0 || c > MaxFrameMetric || f <= 0 || f > MaxFrameMetric || p < 0 || p > MaxFrameMetric || b > MaxFrameMetric) return false;
                caption = c; sizeFrame = f; paddedBorder = p; visibleBorder = (int)b;
                return true;
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }
    }
}
