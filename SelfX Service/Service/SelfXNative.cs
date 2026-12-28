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
    ResyncWindowSize, GetClientSize      Size of a window of the calling thread after a change of the display scaling (B34). pwsh.exe
                                         is system aware, only the UI thread is Per Monitor v2; WPF then lays the content out with the old
                                         pixel size of the window (measured on Windows 11 build 26300). ResyncWindowSize makes the window
                                         one pixel narrower (or wider, when Windows refuses narrower) and sets it back at once
                                         (SetWindowPos with SWP_NOMOVE, SWP_NOZORDER, SWP_NOACTIVATE, SWP_NOOWNERZORDER, user32.dll): the
                                         size of the window stays, but WPF gets a real WM_SIZE and lays the content out again. A call with
                                         the same size sends no WM_SIZE (measured). GetClientSize returns the client size in physical
                                         pixels (GetClientRect) for the check of the layout. Both run in the DPI awareness of the window
                                         (SetThreadDpiAwarenessContext, set back afterwards): in a callback of WPF the UI thread runs
                                         system aware (measured), and sizes would otherwise be scaled to the system DPI of the process.
    ResendMaximizedSize                  B67: the same for a maximized window of the calling thread. Windows keeps the size of a maximized
                                         window, so the step of ResyncWindowSize has no effect (measured on Windows 11 build 26300); the
                                         window is sent its own WM_SIZE (SIZE_MAXIMIZED with its client size from GetClientRect, SendMessage,
                                         user32.dll) in the DPI awareness of the window. Nothing is moved, resized or activated.
    GetDriveRemoteName                   F5: state (connected, remembered) and network path of a drive letter of the calling logon session
                                         (WNetGetConnectionW, mpr.dll, documented). The method opens no file and makes no connection
                                         itself; whether Windows uses the network was not measured. Also for a remembered drive that is not connected.
    GetEntraJoinState                    1 when the device is joined to Microsoft Entra ID (also hybrid joined), 0 when it is not (nothing
                                         or only a work account added), -1 when Windows does not tell (NetGetAadJoinInformation,
                                         netapi32.dll, documented). Only the kind of the join is read, no account and no tenant.
    ActivateInputLocale                  F12: makes the keyboard layout of the display language the active input locale of the session after
                                         the action "The keyboard types wrong characters" (LoadKeyboardLayoutW with KLF_ACTIVATE and
                                         KLF_REORDER, user32.dll, documented: since Windows 8 for the whole system when the calling process
                                         owns the window with the keyboard focus). Only from the thread of a SelfX window while a window of
                                         this process is in the foreground and the input settings are those of the session
                                         (SPI_GETTHREADLOCALINPUTSETTINGS); only layout IDs of the default device of a language (0000xxxx).
    SelfXTrayIcon (class)                The status icon in the notification area on the hidden window of SelfX.exe /tray (B32): Windows
                                         names the icon in Settings > Taskbar after the program that owns its window ("SelfX Service"
                                         instead of "PowerShell 7"). Shell_NotifyIcon with a fixed GUID (shell32.dll), a hidden window of
                                         this process that the host passes the messages of the icon on to, and TaskbarCreated. The host
                                         window is accepted only when it belongs to another process of the same session whose program file
                                         is the expected SelfX.exe (QueryFullProcessImageName with PROCESS_QUERY_LIMITED_INFORMATION) and
                                         when the host accepts the window of this class within 2 seconds.

    SelfXUserStart (class)               StartAsShellUser: a user action of an elevated window runs with the unelevated token of the desktop
                                         shell of the same user and session (GetShellWindow, OpenProcessToken, DuplicateTokenEx,
                                         CreateProcessWithTokenW, advapi32.dll); SelfXUserProcess is the started process (Id, HasExited,
                                         ExitCode, StandardOutput, Dispose).

    Apart from StartAsShellUser the library starts no process. It reads no file and no registry value, writes nothing to disk and needs no administrator rights.
    The only path it takes is the expected program file of the host of SelfXTrayIcon, which it only compares. It only acts on the
    calling process, on the calling thread, on a window of that process (the window methods refuse a window of another process), on
    an icon handle of that process, on a pipe handle that the caller already opened and on the icon of the status icon on the checked
    host window; AllowForeground passes the right of the caller to set the foreground window to one process of the same session;
    ActivateInputLocale changes only the active keyboard layout of the own session (Windows loads the layout from its system folder). Every input is checked; an invalid one is refused (false or -1), the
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
    3.1.1    2026-12-03  fubu2k               SelfXTrayIcon (B32): the status icon on the window of SelfX.exe with a fixed GUID, so Windows shows
                                              it as "SelfX Service" with a setting of its own.
    3.1.1    2026-12-03  fubu2k               B32 review: SelfXTrayIcon raises Select for NIN_SELECT (Enter, Space, click; measured) and a double
                                              click, once within the lock time; the event DoubleClick is replaced by Select.
    3.1.1    2026-12-03  fubu2k               B32 review: every NIM_MODIFY sends the tooltip along (a change without NIF_TIP left the name of the
                                              icon for screen readers empty; measured).
    3.1.1    2026-12-03  fubu2k               B34: ResyncWindowSize and GetClientSize (layout of the window after a change of the display
                                              scaling); only for a window of the calling thread, size only, never moved or activated.
    3.1.1    2026-12-03  fubu2k               B67: ResendMaximizedSize (layout of a maximized window after a change of the display scaling): its own
                                              WM_SIZE with the real client size, only for a maximized window of the calling thread.
    3.1.3    2026-12-07  fubu2k               F5: GetDriveRemoteName (state and network path of a drive letter, also of a drive that a group policy connected).
    3.1.4    2026-12-10  fubu2k               F12: ActivateInputLocale (keyboard layout of the display language in the running session).
    3.1.5    2026-12-13  fubu2k               F1, F22, F37, F38, F39: SelfXUserStart.StartAsShellUser starts a user action of an elevated window with the
                                              unelevated token of the desktop shell of the same user and session (fail closed).
    3.1.6    2026-12-25  fubu2k               SelfXUserStart.OpenUriAsShellUser (links of an elevated window open with the token of the desktop) and
                                              IsShellToken.
    3.1.7    2026-12-28  fubu2k               GetEntraJoinState (actions that need a device joined to Microsoft Entra ID).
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
        // SetWindowPos flags (winuser.h): size only, the position, the Z order and the activation stay as they are.
        private const uint SwpNoMove = 0x0002;
        private const uint SwpNoZOrder = 0x0004;
        private const uint SwpNoActivate = 0x0010;
        private const uint SwpNoOwnerZOrder = 0x0200;
        private const uint SwpResizeOnly = SwpNoMove | SwpNoZOrder | SwpNoActivate | SwpNoOwnerZOrder;
        // The size of a window is a 16 bit value for Windows (the coordinates of WM_SIZE); a larger value is not a real window size.
        private const int MaxWindowSize = 32767;
        // WM_SIZE with SIZE_MAXIMIZED (Microsoft Learn, WM_SIZE): the low word of lParam is the width, the high word the height of the
        // client area (16 bits each).
        private const uint WmSize = 0x0005;
        private const int SizeMaximized = 2;
        private const int MaxWmSizeValue = 0xFFFF;
        // GetDriveRemoteName: longest path that is taken (a share path of a drive is far shorter) and the results of WNetGetConnectionW
        // (winerror.h): success, and a remembered connection that is not connected at the moment.
        private const int MaxRemoteNameLength = 1024;
        private const int NoError = 0;
        private const int ErrorConnectionUnavail = 1201;
        private const int ErrorMoreData = 234;
        // Results of GetDriveRemoteName.
        private const int DriveStateNone = 0;
        private const int DriveStateConnected = 1;
        private const int DriveStateRemembered = 2;
        // GetEntraJoinState: DSREG_JOIN_TYPE (lmjoin.h) and the results of the method.
        private const int HResultOk = 0;       // S_OK
        private const int HResultFalse = 1;    // S_FALSE
        private const int DsregDeviceJoin = 1;
        private const int DsregWorkplaceJoin = 2;
        private const int EntraNotReadable = -1;
        private const int EntraNotJoined = 0;
        private const int EntraJoined = 1;
        // Step of ResyncWindowSize: one physical pixel, then back to the old size.
        private const int ResyncStepPx = 1;
        // ActivateInputLocale (F12). LoadKeyboardLayoutW flags (winuser.h): KLF_ACTIVATE, KLF_SUBSTITUTE_OK, KLF_REORDER. Since Windows 8
        // KLF_ACTIVATE and KLF_REORDER make the layout the active one for the system (the session), and LoadKeyboardLayout does so when the
        // calling process owns the window with the keyboard focus (Microsoft Learn, LoadKeyboardLayoutW).
        private const uint KlfActivate = 0x00000001;
        private const uint KlfSubstituteOk = 0x00000002;
        private const uint KlfReorder = 0x00000008;
        // SPI_GETTHREADLOCALINPUTSETTINGS (Windows 8): TRUE when every app window keeps its own input method ("Let me use a different
        // input method for each app window"); then there is no input method of the session to set.
        private const uint SpiGetThreadLocalInputSettings = 0x104E;
        // A keyboard layout ID of the default device of a language: "0000" and the language ID (for example 00000407). Its input locale
        // (HKL) is the language ID in both words; layouts of another device (00010407) have a handle that cannot be known beforehand.
        private static readonly Regex DefaultLayoutPattern = new Regex("\\A0000[0-9A-Fa-f]{4}\\z", RegexOptions.CultureInvariant);
        // Results of ActivateInputLocale.
        private const int LayoutActivated = 0;
        private const int LayoutAlreadyActive = 1;
        private const int LayoutNotForeground = 2;
        private const int LayoutPerWindow = 3;
        private const int LayoutInvalid = 4;
        private const int LayoutNotConfirmed = 5;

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

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetWindowPos(IntPtr hwnd, IntPtr insertAfter, int x, int y, int width, int height, uint flags);

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetClientRect(IntPtr hwnd, out Rect rect);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsIconic(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsZoomed(IntPtr hwnd);

        [DllImport("user32.dll", EntryPoint = "SendMessageW", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr SendMessageNative(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [DllImport("kernel32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetCurrentThreadId();

        [DllImport("mpr.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int WNetGetConnectionW(string localName, [Out] char[] remoteName, ref int length);

        [DllImport("netapi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int NetGetAadJoinInformation(string tenantId, out IntPtr joinInfo);

        [DllImport("netapi32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern void NetFreeAadJoinInformation(IntPtr joinInfo);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetKeyboardLayout(uint threadId);

        [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr LoadKeyboardLayoutW(string layoutId, uint flags);

        [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SystemParametersInfoBool(uint action, uint uiParam, [MarshalAs(UnmanagedType.Bool)] out bool value, uint winIni);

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

        /// <summary>State and network path (\\server\share) of a drive letter ("H:") in the logon session of the caller: 1 = connected,
        /// 2 = remembered but not connected, 0 = no network drive, anything that is not one letter and a colon, or the call failed. The path
        /// is empty with 0, when it is no UNC path or too long, and when Windows gives none. Opens no file and makes no connection itself.</summary>
        public static int GetDriveRemoteName(string drive, out string remoteName)
        {
            remoteName = string.Empty;
            if (drive == null || drive.Length != 2 || drive[1] != ':' || !char.IsAsciiLetter(drive[0])) return DriveStateNone;
            try
            {
                char[] buffer = new char[MaxRemoteNameLength];
                int length = buffer.Length;
                int result = WNetGetConnectionW(drive, buffer, ref length);
                // A path that does not fit still belongs to a connected drive: the state counts, the path is left out.
                if (result == ErrorMoreData) return DriveStateConnected;
                if (result != NoError && result != ErrorConnectionUnavail) return DriveStateNone;
                int end = Array.IndexOf(buffer, '\0');
                string name = end > 0 ? new string(buffer, 0, end) : string.Empty;
                if (name.StartsWith("\\\\", StringComparison.Ordinal)) remoteName = name;
                return result == NoError ? DriveStateConnected : DriveStateRemembered;
            }
            catch (DllNotFoundException) { return DriveStateNone; }
            catch (EntryPointNotFoundException) { return DriveStateNone; }
        }

        /// <summary>State of the device in Microsoft Entra ID: 1 = joined (also hybrid joined), 0 = not joined (also when only a work
        /// account was added), -1 = Windows does not tell. Reads the local registration only, no network.</summary>
        public static int GetEntraJoinState()
        {
            IntPtr info = IntPtr.Zero;
            try
            {
                int result = NetGetAadJoinInformation(null, out info);
                if (result != HResultOk && result != HResultFalse) return EntraNotReadable;
                // A device that is not joined gives S_FALSE and no data (measured on Windows 11 build 26300).
                if (info == IntPtr.Zero) return EntraNotJoined;
                // joinType is the first member of DSREG_JOIN_INFO; the rest (names, IDs) is not read.
                int joinType = Marshal.ReadInt32(info);
                if (joinType == DsregDeviceJoin) return EntraJoined;
                return joinType == DsregWorkplaceJoin ? EntraNotJoined : EntraNotReadable;
            }
            catch (DllNotFoundException) { return EntraNotReadable; }
            catch (EntryPointNotFoundException) { return EntraNotReadable; }
            finally
            {
                if (info != IntPtr.Zero) NetFreeAadJoinInformation(info);
            }
        }

        /// <summary>F12: makes the keyboard layout of the default device of a language ("00000407") the active input locale of the session, as
        /// Windows documents it: LoadKeyboardLayoutW with KLF_ACTIVATE and KLF_REORDER, from the thread of a window of this process while a
        /// window of this process has the keyboard focus. 0 = activated, 1 = it was already active, 2 = no window of this process is in the
        /// foreground (nothing is changed), 3 = every app window keeps its own input method (nothing is changed), 4 = invalid input (a window of
        /// another thread or process, a layout ID that is not of this form), 5 = Windows did not confirm it (the call failed, or another layout
        /// is active afterwards, for example a substitute of the user). Sends no message to any window and changes no setting of the user.</summary>
        public static int ActivateInputLocale(IntPtr hwnd, string layoutId)
        {
            if (layoutId == null || !DefaultLayoutPattern.IsMatch(layoutId)) return LayoutInvalid;
            try
            {
                if (!IsOwnThreadWindow(hwnd)) return LayoutInvalid;
                if (!IsOwnWindow(GetForegroundWindow())) return LayoutNotForeground;
                bool perWindow;
                if (!SystemParametersInfoBool(SpiGetThreadLocalInputSettings, 0, out perWindow, 0)) return LayoutNotConfirmed;
                if (perWindow) return LayoutPerWindow;
                uint language = Convert.ToUInt32(layoutId.Substring(4), 16);
                uint expected = (language << 16) | language;
                if (LowBits(GetKeyboardLayout(0)) == expected) return LayoutAlreadyActive;
                IntPtr loaded = LoadKeyboardLayoutW(layoutId, KlfActivate | KlfSubstituteOk | KlfReorder);
                if (loaded == IntPtr.Zero) return LayoutNotConfirmed;
                // Compared with the layout that was asked for, not with the returned handle: with a substitute of the user
                // (HKCU\Keyboard Layout\Substitutes, KLF_SUBSTITUTE_OK) Windows returns and activates the substitute, which is not the
                // layout of the language list.
                return LowBits(GetKeyboardLayout(0)) == expected ? LayoutActivated : LayoutNotConfirmed;
            }
            catch (DllNotFoundException) { return LayoutNotConfirmed; }
            catch (EntryPointNotFoundException) { return LayoutNotConfirmed; }
        }

        // An input locale (HKL) is a 32 bit value in a handle: language ID in the low word, device in the high word.
        private static uint LowBits(IntPtr handle)
        {
            return unchecked((uint)handle.ToInt64());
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

        // True only for an existing window of the calling process that the calling thread owns: ResyncWindowSize changes the size of
        // a window, so it never acts on a window of another thread (whose messages it would wait for) or of another program.
        private static bool IsOwnThreadWindow(IntPtr hwnd)
        {
            if (hwnd == IntPtr.Zero || !IsWindow(hwnd)) return false;
            uint processId;
            uint threadId = GetWindowThreadProcessId(hwnd, out processId);
            return threadId != 0 && processId == GetCurrentProcessId() && threadId == GetCurrentThreadId();
        }

        // Runs a size call in the DPI awareness of the window. Measured on Windows 11 build 26300: in a callback of WPF (DispatcherTimer)
        // the UI thread runs system aware, although it was set to Per Monitor v2 before the window was created; GetWindowRect,
        // GetClientRect and SetWindowPos then use the system DPI of the process (virtualized sizes) instead of physical pixels. The
        // awareness of the thread is set back afterwards.
        private static T InWindowDpiContext<T>(IntPtr hwnd, Func<T> action)
        {
            IntPtr windowContext = GetWindowDpiAwarenessContext(hwnd);
            IntPtr previous = windowContext == IntPtr.Zero ? IntPtr.Zero : SetThreadDpiAwarenessContext(windowContext);
            try { return action(); }
            finally { if (previous != IntPtr.Zero) SetThreadDpiAwarenessContext(previous); }
        }

        private static bool TryGetWindowSize(IntPtr hwnd, out int width, out int height)
        {
            width = 0; height = 0;
            Rect rect;
            if (!GetWindowRect(hwnd, out rect)) return false;
            width = rect.Right - rect.Left;
            height = rect.Bottom - rect.Top;
            return width > 0 && height > 0 && width <= MaxWindowSize && height <= MaxWindowSize;
        }

        /// <summary>Lets the window lay out its content again at its current size (B34): one pixel narrower (or wider, when Windows
        /// keeps the width, for example at the minimum width) and back, both synchronously on the calling thread. Only the size changes
        /// for a moment: no move, no Z order, no activation. True when the window changed its size and ended at its old size. False for
        /// a window of another thread or process, a zero or invalid handle, a minimized window, a size out of range or a failing call;
        /// when the second call fails the old size is set again.</summary>
        public static bool ResyncWindowSize(IntPtr hwnd)
        {
            try
            {
                if (!IsOwnThreadWindow(hwnd) || IsIconic(hwnd)) return false;
                return InWindowDpiContext(hwnd, () => ResyncInPixels(hwnd));
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        // Physical pixels (the caller set the DPI awareness of the window): one step narrower, else wider, then the old size again.
        private static bool ResyncInPixels(IntPtr hwnd)
        {
            int width, height;
            if (!TryGetWindowSize(hwnd, out width, out height) || width <= ResyncStepPx) return false;
            bool changed = false;
            foreach (int step in new[] { -ResyncStepPx, ResyncStepPx })
            {
                if (!SetWindowPos(hwnd, IntPtr.Zero, 0, 0, width + step, height, SwpResizeOnly)) continue;
                int stepWidth, stepHeight;
                if (TryGetWindowSize(hwnd, out stepWidth, out stepHeight) && stepWidth != width) { changed = true; break; }
            }
            bool back = SetWindowPos(hwnd, IntPtr.Zero, 0, 0, width, height, SwpResizeOnly);
            int endWidth, endHeight;
            return changed && back && TryGetWindowSize(hwnd, out endWidth, out endHeight) && endWidth == width && endHeight == height;
        }

        /// <summary>B67: lets a maximized window of the calling thread lay out its content again at its size after a change of the
        /// display scaling. Windows keeps the size of a maximized window, so the window gets its own WM_SIZE (SIZE_MAXIMIZED and the
        /// client size from GetClientRect, in physical pixels in the DPI awareness of the window), sent synchronously on the calling
        /// thread. Nothing is moved, resized or activated. False for a window of another thread or process, a zero or invalid handle,
        /// a window that is not maximized, a client size out of range or a failing call.</summary>
        public static bool ResendMaximizedSize(IntPtr hwnd)
        {
            try
            {
                if (!IsOwnThreadWindow(hwnd) || !IsZoomed(hwnd)) return false;
                return InWindowDpiContext(hwnd, () =>
                {
                    Rect rect;
                    if (!GetClientRect(hwnd, out rect)) return false;
                    int width = rect.Right - rect.Left, height = rect.Bottom - rect.Top;
                    if (width <= 0 || height <= 0 || width > MaxWmSizeValue || height > MaxWmSizeValue) return false;
                    SendMessageNative(hwnd, WmSize, new IntPtr(SizeMaximized), new IntPtr((height << 16) | width));
                    return true;
                });
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Client size of a window of this process in physical pixels (GetClientRect). False (both zero) for a window of
        /// another process, a zero or invalid handle, a failing call or a size out of range.</summary>
        public static bool GetClientSize(IntPtr hwnd, out int width, out int height)
        {
            width = 0; height = 0;
            try
            {
                if (!IsOwnWindow(hwnd)) return false;
                Rect rect = new Rect();
                if (!InWindowDpiContext(hwnd, () => GetClientRect(hwnd, out rect))) return false;
                int w = rect.Right - rect.Left, h = rect.Bottom - rect.Top;
                if (w < 0 || h < 0 || w > MaxWindowSize || h > MaxWindowSize) return false;
                width = w; height = h;
                return true;
            }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }
    }

    // Status icon of the notification area that belongs to SelfX.exe (B32). Windows names an icon in Settings > Personalization >
    // Taskbar > Other system tray icons after the program that owns the window of the icon, and keeps one setting per program and
    // icon ID (measured on Windows 11 26H2, build 26300: a PowerShell window gives "PowerShell 7", the same icon on a window of a
    // program with the file description "SelfX Service" gives "SelfX Service"). SelfX.exe /tray therefore keeps a hidden window (the
    // host) while the status icon runs, and this class adds the icon on that window with a fixed GUID (NOTIFYICONDATA guidItem:
    // the setting of the user stays as long as path and GUID stay the same). The host passes the messages of the icon on to a hidden
    // window of this class, but only to a window of its own child process. The class only acts on the window handle of the host that
    // the caller passes, after it checked that the window belongs to a process of this session whose program file is the expected
    // SelfX.exe; it reads no file and no registry value and starts no process.
    [SupportedOSPlatform("windows")]
    public sealed class SelfXTrayIcon : IDisposable
    {
        // Messages between SelfX.exe (SelfXLauncher.cs, same values) and this class: WM_APP + 0x101 (register the window of this class
        // at the host, wParam = window, answer 1 = accepted) and WM_APP + 0x102 (callback of the icon, sent by the Shell to the host
        // and passed on unchanged).
        public const int RegisterMessage = 0x8101;
        public const int CallbackMessage = 0x8102;
        // Wait for the answer of the host (SendMessageTimeout with SMTO_ABORTIFHUNG): a host that hangs is not used.
        private const uint RegisterTimeoutMs = 2000;
        private const uint SmtoAbortIfHung = 0x0002;
        private const int MaxPathLength = 1024;
        private const int MaxTip = 127;     // szTip: 128 characters with the terminating null
        private const int MaxInfo = 255;    // szInfo: 256 characters
        private const int MaxTitle = 63;    // szInfoTitle: 64 characters
        private const uint NimAdd = 0, NimModify = 1, NimDelete = 2, NimSetVersion = 4;
        private const uint NifMessage = 0x01, NifIcon = 0x02, NifTip = 0x04, NifInfo = 0x10, NifGuid = 0x20, NifShowTip = 0x80;
        private const uint NotifyIconVersion4 = 4;
        private const uint NiifInfo = 0x01, NiifWarning = 0x02;
        // Fallback ID on the host window when the GUID is refused (for example SelfX.exe in another folder than at the first use).
        private const uint FallbackId = 1;
        // LOWORD(lParam) of a callback with NOTIFYICON_VERSION_4. Measured on Windows 11 26H2 (build 26300): Enter and Space on the icon
        // (keyboard focus) and a single click each send WM_LBUTTONDOWN, WM_LBUTTONUP and NIN_SELECT (WM_USER + 0, 0x400), once per key or
        // click; NIN_KEYSELECT never came. A double click sends NIN_SELECT, then WM_LBUTTONDBLCLK and NIN_SELECT again.
        private const int WmContextMenu = 0x007B;
        private const int WmLButtonDblClk = 0x0203;
        private const int NinSelect = 0x0400;
        private const int NinBalloonUserClick = 0x0405;
        // After a selection the next one is ignored for this time or the double click time of the user, whichever is longer: a double click
        // sends two NIN_SELECT within the double click time (500 ms measured), and SelfX opens once.
        private const int MinSelectLockMs = 1000;
        private const uint ProcessQueryLimitedInformation = 0x1000;
        private const uint WsPopup = 0x80000000;
        private const string WindowClassName = "SelfX.TrayIconWindow";

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct NotifyIconData
        {
            public int Size;
            public IntPtr Window;
            public uint Id;
            public uint Flags;
            public uint CallbackMessage;
            public IntPtr Icon;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Tip;
            public uint State;
            public uint StateMask;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string Info;
            public uint Version;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string InfoTitle;
            public uint InfoFlags;
            public Guid Item;
            public IntPtr BalloonIcon;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct WindowClassEx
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

        private delegate IntPtr WindowProcedure(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [DllImport("shell32.dll", EntryPoint = "Shell_NotifyIconW", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool ShellNotifyIcon(uint message, ref NotifyIconData data);

        [DllImport("user32.dll", EntryPoint = "RegisterClassExW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern ushort RegisterClassEx(ref WindowClassEx windowClass);

        [DllImport("user32.dll", EntryPoint = "CreateWindowExW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr CreateWindowEx(uint exStyle, string className, string windowName, uint style, int x, int y, int width,
            int height, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool DestroyWindow(IntPtr hwnd);

        [DllImport("user32.dll", EntryPoint = "DefWindowProcW", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr DefWindowProc(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", EntryPoint = "RegisterWindowMessageW", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint RegisterWindowMessage(string name);

        [DllImport("user32.dll", EntryPoint = "SendMessageTimeoutW", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam, uint flags, uint timeout, out IntPtr result);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsWindow(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint processId);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetForegroundWindow(IntPtr hwnd);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetDoubleClickTime();

        [DllImport("kernel32.dll", EntryPoint = "GetModuleHandleW", CharSet = CharSet.Unicode, ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetModuleHandle(string name);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherit, uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CloseHandle(IntPtr handle);

        [DllImport("kernel32.dll", EntryPoint = "QueryFullProcessImageNameW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool QueryFullProcessImageName(IntPtr process, uint flags, char[] name, ref uint size);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool ProcessIdToSessionId(uint processId, out uint sessionId);

        // The window procedure stays referenced for the life of the process (Windows keeps calling it); one icon per process.
        private static readonly WindowProcedure Procedure = WndProc;
        private static bool classRegistered;
        private static SelfXTrayIcon current;
        private static uint taskbarCreated;

        private readonly IntPtr host;
        private readonly uint hostProcessId;
        private readonly Guid item;
        private IntPtr window;
        private IntPtr icon;
        private string tip = "";
        private bool useGuid = true;
        private bool visible;
        private bool disposed;
        private long lastSelect = long.MinValue;

        /// <summary>The icon was chosen: Enter or Space with the keyboard on it, a click or a double click (once per double click).</summary>
        public event EventHandler Select;
        /// <summary>Click on a notification of the icon.</summary>
        public event EventHandler BalloonClick;
        /// <summary>Shortcut menu asked for (right click, Shift+F10 or the menu key); MenuX and MenuY are the anchor in screen pixels.</summary>
        public event EventHandler ContextMenu;
        /// <summary>The icon was added again after a restart of the taskbar (explorer.exe).</summary>
        public event EventHandler Restored;

        /// <summary>Anchor of the last ContextMenu event (screen pixels).</summary>
        public int MenuX { get; private set; }
        public int MenuY { get; private set; }
        /// <summary>True while the icon is shown.</summary>
        public bool Visible { get { return visible; } }
        /// <summary>"Guid" when the icon uses the fixed GUID, "Id" when Windows refused the GUID and the icon uses ID 1 of the host.</summary>
        public string Identity { get { return useGuid ? "Guid" : "Id"; } }
        /// <summary>True while the window of the host exists and still belongs to the same process.</summary>
        public bool HostAlive
        {
            get
            {
                try
                {
                    uint processId;
                    return IsWindow(host) && GetWindowThreadProcessId(host, out processId) != 0 && processId == hostProcessId;
                }
                catch (DllNotFoundException) { return false; }
                catch (EntryPointNotFoundException) { return false; }
            }
        }

        private SelfXTrayIcon(IntPtr host, uint hostProcessId, Guid item)
        {
            this.host = host;
            this.hostProcessId = hostProcessId;
            this.item = item;
        }

        /// <summary>Creates the icon object for the host window of SelfX.exe, or returns null: invalid handle or GUID, a window of this
        /// process or of another session, a program file other than expectedHostPath (full path, compared without case), a host that
        /// does not accept the window of this class within 2 seconds, or a second icon in this process. Shows nothing yet.</summary>
        public static SelfXTrayIcon Create(long hostHandle, string expectedHostPath, string iconGuid)
        {
            if (hostHandle <= 0 || current != null) return null;
            Guid guid;
            if (string.IsNullOrEmpty(iconGuid) || !Guid.TryParseExact(iconGuid, "D", out guid) || guid == Guid.Empty) return null;
            string expected = NormalizePath(expectedHostPath);
            if (expected == null) return null;
            IntPtr hostWindow = new IntPtr(hostHandle);
            SelfXTrayIcon created = null;
            try
            {
                uint processId;
                if (!IsWindow(hostWindow) || GetWindowThreadProcessId(hostWindow, out processId) == 0) return null;
                if (processId == (uint)Environment.ProcessId) return null;
                uint ownSession, hostSession;
                if (!ProcessIdToSessionId((uint)Environment.ProcessId, out ownSession) || !ProcessIdToSessionId(processId, out hostSession) || ownSession != hostSession) return null;
                string image = GetImagePath(processId);
                if (image == null || !string.Equals(NormalizePath(image), expected, StringComparison.OrdinalIgnoreCase)) return null;
                created = new SelfXTrayIcon(hostWindow, processId, guid);
                if (!created.CreateOwnWindow()) { created.DestroyOwnWindow(); return null; }
                IntPtr answer;
                if (SendMessageTimeout(hostWindow, RegisterMessage, created.window, IntPtr.Zero, SmtoAbortIfHung, RegisterTimeoutMs, out answer) == IntPtr.Zero || answer != new IntPtr(1))
                {
                    created.DestroyOwnWindow();
                    return null;
                }
                current = created;
                return created;
            }
            catch (DllNotFoundException) { if (created != null) created.DestroyOwnWindow(); return null; }
            catch (EntryPointNotFoundException) { if (created != null) created.DestroyOwnWindow(); return null; }
        }

        // Full path without "." or ".." parts; null for an empty, relative, too long path or one with a control character.
        private static string NormalizePath(string path)
        {
            if (string.IsNullOrEmpty(path) || path.Length > MaxPathLength) return null;
            foreach (char c in path) { if (char.IsControl(c)) return null; }
            try
            {
                if (!System.IO.Path.IsPathFullyQualified(path)) return null;
                return System.IO.Path.GetFullPath(path);
            }
            catch (ArgumentException) { return null; }
            catch (NotSupportedException) { return null; }
            catch (System.IO.PathTooLongException) { return null; }
        }

        private static string GetImagePath(uint processId)
        {
            IntPtr process = OpenProcess(ProcessQueryLimitedInformation, false, processId);
            if (process == IntPtr.Zero) return null;
            try
            {
                char[] buffer = new char[MaxPathLength + 1];
                uint size = (uint)buffer.Length;
                if (!QueryFullProcessImageName(process, 0, buffer, ref size) || size == 0 || size > MaxPathLength) return null;
                return new string(buffer, 0, (int)size);
            }
            finally { CloseHandle(process); }
        }

        private bool CreateOwnWindow()
        {
            IntPtr instance = GetModuleHandle(null);
            if (!classRegistered)
            {
                WindowClassEx windowClass = new WindowClassEx
                {
                    Size = Marshal.SizeOf<WindowClassEx>(),
                    Procedure = Procedure,
                    Instance = instance,
                    ClassName = WindowClassName
                };
                // 1410 = ERROR_CLASS_ALREADY_EXISTS (an earlier object of this process registered it).
                if (RegisterClassEx(ref windowClass) == 0 && Marshal.GetLastWin32Error() != 1410) return false;
                classRegistered = true;
                taskbarCreated = RegisterWindowMessage("TaskbarCreated");
            }
            // A hidden top-level window (never shown): it gets the messages that the host passes on and the broadcast TaskbarCreated.
            window = CreateWindowEx(0, WindowClassName, "", WsPopup, 0, 0, 0, 0, IntPtr.Zero, IntPtr.Zero, instance, IntPtr.Zero);
            return window != IntPtr.Zero;
        }

        private void DestroyOwnWindow()
        {
            if (window != IntPtr.Zero) { DestroyWindow(window); window = IntPtr.Zero; }
        }

        private NotifyIconData NewData(uint flags)
        {
            NotifyIconData data = new NotifyIconData();
            data.Size = Marshal.SizeOf<NotifyIconData>();
            data.Window = host;
            data.Flags = flags;
            if (useGuid) { data.Flags |= NifGuid; data.Item = item; }
            else { data.Id = FallbackId; }
            return data;
        }

        private static string Cut(string text, int length)
        {
            text = text ?? "";
            return text.Length > length ? text.Substring(0, length) : text;
        }

        private bool Add()
        {
            NotifyIconData data = NewData(NifMessage | NifIcon | NifTip | NifShowTip);
            data.CallbackMessage = CallbackMessage;
            data.Icon = icon;
            // Added with an empty tooltip, then the text is set (B31: a screen reader names the icon after the first and the current text).
            data.Tip = "";
            if (!ShellNotifyIcon(NimAdd, ref data))
            {
                // An icon with the same GUID can be left from an earlier status icon that ended without removing it: remove it and try
                // once more. When Windows still refuses the GUID (it belongs to another path), use ID 1 of the host window.
                NotifyIconData stale = NewData(0);
                ShellNotifyIcon(NimDelete, ref stale);
                if (!ShellNotifyIcon(NimAdd, ref data))
                {
                    if (!useGuid) return false;
                    useGuid = false;
                    data = NewData(NifMessage | NifIcon | NifTip | NifShowTip);
                    data.CallbackMessage = CallbackMessage;
                    data.Icon = icon;
                    data.Tip = "";
                    if (!ShellNotifyIcon(NimAdd, ref data)) { useGuid = true; return false; }
                }
            }
            NotifyIconData version = NewData(0);
            version.Version = NotifyIconVersion4;
            ShellNotifyIcon(NimSetVersion, ref version);
            visible = true;
            if (tip.Length > 0) Modify(NifTip | NifShowTip);
            return true;
        }

        // Every change sends the tooltip along, as Windows Forms does: a NIM_MODIFY without NIF_TIP (for example only a new icon image on
        // every status read) leaves the name of the icon for screen readers empty (measured on Windows 11 26H2, build 26300).
        private bool Modify(uint flags)
        {
            NotifyIconData data = NewData(flags | NifTip | NifShowTip);
            data.Icon = icon;
            data.Tip = tip;
            return ShellNotifyIcon(NimModify, ref data);
        }

        /// <summary>Shows the icon with the given icon handle and tooltip (cut to 127 characters). False when the object is disposed, the
        /// handle is zero or Windows refuses the icon.</summary>
        public bool Show(IntPtr iconHandle, string text)
        {
            if (disposed || iconHandle == IntPtr.Zero) return false;
            icon = iconHandle;
            tip = Cut(text, MaxTip);
            if (visible) return Modify(NifIcon | NifTip | NifShowTip);
            try { return Add(); }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Sets the tooltip (cut to 127 characters).</summary>
        public bool SetText(string text)
        {
            if (disposed) return false;
            tip = Cut(text, MaxTip);
            return !visible || Modify(NifTip | NifShowTip);
        }

        /// <summary>Sets the icon handle (the caller keeps and releases its handles).</summary>
        public bool SetIcon(IntPtr iconHandle)
        {
            if (disposed || iconHandle == IntPtr.Zero) return false;
            icon = iconHandle;
            return !visible || Modify(NifIcon);
        }

        /// <summary>Shows a notification of the icon (Windows 11 shows it as a banner). Title cut to 63, text to 255 characters.</summary>
        public bool ShowBalloon(string title, string text, bool warning)
        {
            if (disposed || !visible) return false;
            // With the tooltip, like every change (see Modify).
            NotifyIconData data = NewData(NifInfo | NifTip | NifShowTip);
            data.Tip = tip;
            data.InfoTitle = Cut(title, MaxTitle);
            data.Info = Cut(text, MaxInfo);
            data.InfoFlags = warning ? NiifWarning : NiifInfo;
            try { return ShellNotifyIcon(NimModify, ref data); }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Removes the icon from the notification area (Show adds it again).</summary>
        public bool Hide()
        {
            if (!visible) return true;
            visible = false;
            NotifyIconData data = NewData(0);
            try { return ShellNotifyIcon(NimDelete, ref data); }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Makes the hidden window of this class the foreground window before a shortcut menu opens, so the menu closes when
        /// the user clicks elsewhere (Windows allows it right after the click; the host passes that right on).</summary>
        public bool PrepareMenu()
        {
            if (disposed || window == IntPtr.Zero) return false;
            try { return SetForegroundWindow(window); }
            catch (DllNotFoundException) { return false; }
            catch (EntryPointNotFoundException) { return false; }
        }

        /// <summary>Removes the icon and the hidden window.</summary>
        public void Dispose()
        {
            if (disposed) return;
            Hide();
            disposed = true;
            DestroyOwnWindow();
            if (current == this) current = null;
        }

        private static IntPtr WndProc(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam)
        {
            SelfXTrayIcon target = current;
            if (target != null && !target.disposed && hwnd == target.window)
            {
                try
                {
                    if (message == CallbackMessage)
                    {
                        int code = (int)(lParam.ToInt64() & 0xFFFF);
                        if (code == NinSelect || code == WmLButtonDblClk)
                        {
                            long now = Environment.TickCount64;
                            long lockMs = Math.Max(MinSelectLockMs, (long)GetDoubleClickTime());
                            if (target.lastSelect == long.MinValue || now - target.lastSelect >= lockMs)
                            {
                                target.lastSelect = now;
                                EventHandler handler = target.Select;
                                if (handler != null) handler(target, EventArgs.Empty);
                            }
                        }
                        else if (code == NinBalloonUserClick) { EventHandler handler = target.BalloonClick; if (handler != null) handler(target, EventArgs.Empty); }
                        else if (code == WmContextMenu)
                        {
                            // wParam holds the anchor: GET_X_LPARAM / GET_Y_LPARAM (signed 16 bits each).
                            long anchor = wParam.ToInt64();
                            target.MenuX = (short)(anchor & 0xFFFF);
                            target.MenuY = (short)((anchor >> 16) & 0xFFFF);
                            EventHandler handler = target.ContextMenu;
                            if (handler != null) handler(target, EventArgs.Empty);
                        }
                        return IntPtr.Zero;
                    }
                    if (taskbarCreated != 0 && message == taskbarCreated && target.visible)
                    {
                        // The taskbar was started again (explorer.exe): add the icon again.
                        target.visible = false;
                        if (target.Add()) { EventHandler handler = target.Restored; if (handler != null) handler(target, EventArgs.Empty); }
                        return IntPtr.Zero;
                    }
                }
                catch (Exception)
                {
                    // An error of a handler must not end the process inside a window procedure; the status icon logs its own errors.
                    return IntPtr.Zero;
                }
            }
            return DefWindowProc(hwnd, message, wParam, lParam);
        }
    }

    // F1, F22, F37, F38, F39: a user action never runs with an elevated token. When the window runs elevated (an administrator
    // started SelfX with "Run as administrator"), a user script would otherwise run with administrator rights on paths that
    // unelevated code of the same account can bend (environment variables in HKCU, junctions in the profile). StartAsShellUser starts
    // the script with the token of the desktop shell of the same session (explorer.exe, GetShellWindow), which is the unelevated token of
    // the same user. It is used only when the shell token belongs to the same user (EqualSid with the token of this process), is in the
    // same session and is not elevated (TokenElevation); otherwise nothing starts (fail closed). CreateProcessWithTokenW needs
    // SeImpersonatePrivilege, which an elevated administrator holds. The environment of the new process is built from the profile of
    // the user (lpEnvironment = null), the same as a normal start by the shell. Every failure throws an InvalidOperationException with a
    // fixed text (no path, no user name).
    [SupportedOSPlatform("windows")]
    public sealed class SelfXUserProcess : IDisposable
    {
        private IntPtr process;
        private System.IO.StreamReader output;
        public int Id { get; private set; }

        internal SelfXUserProcess(IntPtr processHandle, int processId, System.IO.StreamReader standardOutput)
        {
            process = processHandle;
            Id = processId;
            output = standardOutput;
        }

        // Same names as System.Diagnostics.Process, so the callers of the window need no second code path.
        public bool HasExited
        {
            get
            {
                if (process == IntPtr.Zero) return true;
                return SelfXUserStart.WaitForSingleObject(process, 0) == 0; // WAIT_OBJECT_0
            }
        }

        public int ExitCode
        {
            get
            {
                if (process == IntPtr.Zero || !HasExited) throw new InvalidOperationException("The process has not ended.");
                uint code;
                if (!SelfXUserStart.GetExitCodeProcess(process, out code)) throw new InvalidOperationException("The exit code could not be read.");
                return unchecked((int)code);
            }
        }

        public System.IO.StreamReader StandardOutput
        {
            get
            {
                if (output == null) throw new InvalidOperationException("The output of the process was not redirected.");
                return output;
            }
        }

        public void Dispose()
        {
            if (output != null) { output.Dispose(); output = null; }
            if (process != IntPtr.Zero) { SelfXUserStart.CloseHandle(process); process = IntPtr.Zero; }
        }
    }

    [SupportedOSPlatform("windows")]
    public static class SelfXUserStart
    {
        private const uint ProcessQueryLimitedInformation = 0x1000; // PROCESS_QUERY_LIMITED_INFORMATION
        private const uint TokenQuery = 0x0008;                    // TOKEN_QUERY
        private const uint TokenDuplicate = 0x0002;                // TOKEN_DUPLICATE
        private const uint TokenAssignPrimary = 0x0001;            // TOKEN_ASSIGN_PRIMARY
        private const uint TokenAdjustDefault = 0x0080;            // TOKEN_ADJUST_DEFAULT
        private const uint TokenAdjustSessionId = 0x0100;          // TOKEN_ADJUST_SESSIONID
        private const int TokenUserClass = 1;                      // TokenUser
        private const int TokenSessionIdClass = 12;                // TokenSessionId
        private const int TokenElevationClass = 20;                // TokenElevation
        private const int SecurityImpersonation = 2;               // SECURITY_IMPERSONATION_LEVEL
        private const int TokenPrimary = 1;                        // TOKEN_TYPE
        private const uint CreateNoWindow = 0x08000000;            // CREATE_NO_WINDOW
        private const uint StartfUseShowWindow = 0x00000001;       // STARTF_USESHOWWINDOW
        private const uint StartfUseStdHandles = 0x00000100;       // STARTF_USESTDHANDLES
        private const ushort SwHide = 0;                           // SW_HIDE
        private const ushort SwShowNormal = 1;                     // SW_SHOWNORMAL
        private static readonly string[] UriSchemes = { "https", "mailto", "ms-settings", "ms-quick-assist", "intunemanagementextension" };
        private const uint HandleFlagInherit = 0x00000001;         // HANDLE_FLAG_INHERIT
        private const uint OutputPipeSize = 65536;                 // the one captured script writes a single short line
        private const int MaxCommandLineLength = 1024;             // lpCommandLine of CreateProcessWithTokenW (Microsoft Learn)
        private const int MaxPathLength = 32767;

        [StructLayout(LayoutKind.Sequential)]
        private struct StartupInfo
        {
            public int cb;
            public IntPtr lpReserved, lpDesktop, lpTitle;
            public uint dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
            public ushort wShowWindow, cbReserved2;
            public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct ProcessInformation
        {
            public IntPtr hProcess, hThread;
            public uint dwProcessId, dwThreadId;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct SecurityAttributes
        {
            public int nLength;
            public IntPtr lpSecurityDescriptor;
            public int bInheritHandle;
        }

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetShellWindow();

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherit, uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern IntPtr GetCurrentProcess();

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetTokenInformation(IntPtr token, int infoClass, IntPtr info, uint length, out uint returned);

        [DllImport("advapi32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool EqualSid(IntPtr sid1, IntPtr sid2);

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool DuplicateTokenEx(IntPtr token, uint access, IntPtr attributes, int level, int type, out IntPtr newToken);

        [DllImport("advapi32.dll", EntryPoint = "CreateProcessWithTokenW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CreateProcessWithToken(IntPtr token, uint logonFlags, string applicationName, System.Text.StringBuilder commandLine,
            uint creationFlags, IntPtr environment, string currentDirectory, ref StartupInfo startupInfo, out ProcessInformation processInformation);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CreatePipe(out IntPtr readPipe, out IntPtr writePipe, ref SecurityAttributes attributes, uint size);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetHandleInformation(IntPtr handle, uint mask, uint flags);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        internal static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        internal static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        internal static extern bool CloseHandle(IntPtr handle);

        // Starts applicationName (a full path) with the arguments, hidden, as the unelevated shell user of this session. Returns the
        // process; throws InvalidOperationException when the shell token is missing, belongs to another user or session, is elevated,
        // or when Windows refuses the start.
        public static SelfXUserProcess StartAsShellUser(string applicationName, string arguments, string workingDirectory, bool captureOutput)
        {
            return StartAsShellUser(applicationName, arguments, workingDirectory, captureOutput, SwHide);
        }

        // The address is opened by Explorer with the token of the desktop shell, so the program that the user registered for it never gets the
        // rights of an elevated window. Only the schemes that SelfX uses and only plain characters (no quotation mark, space or control
        // character, so the address stays one argument). Throws InvalidOperationException like StartAsShellUser.
        public static void OpenUriAsShellUser(string uri)
        {
            if (string.IsNullOrEmpty(uri)) throw new InvalidOperationException("The address is empty.");
            foreach (char c in uri)
                if (c <= ' ' || c == '"' || c > '~') throw new InvalidOperationException("The address has characters that are not allowed.");
            int colon = uri.IndexOf(':');
            if (colon <= 0 || Array.IndexOf(UriSchemes, uri.Substring(0, colon).ToLowerInvariant()) < 0) throw new InvalidOperationException("The kind of address is not allowed.");
            string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
            using (StartAsShellUser(System.IO.Path.Combine(windows, "explorer.exe"), "\"" + uri + "\"", windows, false, SwShowNormal)) { }
        }

        // True when the desktop shell of this session has the same user, session and elevation as this process (a process that got its rights
        // from the sign-in, also with UAC off). False without a shell; a token that cannot be read throws.
        public static bool IsShellToken()
        {
            IntPtr shellProcess = IntPtr.Zero, shellToken = IntPtr.Zero, ownToken = IntPtr.Zero;
            try
            {
                IntPtr shell = GetShellWindow();
                if (shell == IntPtr.Zero) return false;
                uint shellId;
                GetWindowThreadProcessId(shell, out shellId);
                if (shellId == 0) return false;
                shellProcess = OpenProcess(ProcessQueryLimitedInformation, false, shellId);
                if (shellProcess == IntPtr.Zero) return false;
                if (!OpenProcessToken(shellProcess, TokenQuery, out shellToken)) return false;
                if (!OpenProcessToken(GetCurrentProcess(), TokenQuery, out ownToken)) return false;
                return SameUser(shellToken, ownToken) && ReadUInt(shellToken, TokenSessionIdClass) == ReadUInt(ownToken, TokenSessionIdClass)
                    && ReadUInt(shellToken, TokenElevationClass) == ReadUInt(ownToken, TokenElevationClass);
            }
            finally
            {
                if (ownToken != IntPtr.Zero) CloseHandle(ownToken);
                if (shellToken != IntPtr.Zero) CloseHandle(shellToken);
                if (shellProcess != IntPtr.Zero) CloseHandle(shellProcess);
            }
        }

        private static SelfXUserProcess StartAsShellUser(string applicationName, string arguments, string workingDirectory, bool captureOutput, ushort showWindow)
        {
            if (string.IsNullOrEmpty(applicationName) || applicationName.Length > MaxPathLength || !System.IO.Path.IsPathRooted(applicationName))
                throw new InvalidOperationException("The program path is not a full path.");
            if (string.IsNullOrEmpty(workingDirectory) || workingDirectory.Length > MaxPathLength || !System.IO.Path.IsPathRooted(workingDirectory))
                throw new InvalidOperationException("The working folder is not a full path.");
            string line = "\"" + applicationName + "\"" + (string.IsNullOrEmpty(arguments) ? "" : " " + arguments);
            if (line.Length >= MaxCommandLineLength || applicationName.IndexOf('"') >= 0) throw new InvalidOperationException("The command line is too long or invalid.");

            IntPtr shellProcess = IntPtr.Zero, shellToken = IntPtr.Zero, ownToken = IntPtr.Zero, primary = IntPtr.Zero;
            IntPtr readPipe = IntPtr.Zero, writePipe = IntPtr.Zero;
            try
            {
                IntPtr shell = GetShellWindow();
                if (shell == IntPtr.Zero) throw new InvalidOperationException("No desktop shell runs in this session.");
                uint shellId;
                GetWindowThreadProcessId(shell, out shellId);
                if (shellId == 0) throw new InvalidOperationException("The process of the desktop shell could not be found.");
                shellProcess = OpenProcess(ProcessQueryLimitedInformation, false, shellId);
                if (shellProcess == IntPtr.Zero) throw new InvalidOperationException("The process of the desktop shell could not be opened.");
                if (!OpenProcessToken(shellProcess, TokenQuery | TokenDuplicate, out shellToken)) throw new InvalidOperationException("The token of the desktop shell could not be opened.");
                if (!OpenProcessToken(GetCurrentProcess(), TokenQuery, out ownToken)) throw new InvalidOperationException("The token of this process could not be opened.");

                if (!SameUser(shellToken, ownToken)) throw new InvalidOperationException("The desktop shell runs as another user.");
                if (ReadUInt(shellToken, TokenSessionIdClass) != ReadUInt(ownToken, TokenSessionIdClass)) throw new InvalidOperationException("The desktop shell runs in another session.");
                if (ReadUInt(shellToken, TokenElevationClass) != 0) throw new InvalidOperationException("The desktop shell runs elevated.");

                if (!DuplicateTokenEx(shellToken, TokenQuery | TokenDuplicate | TokenAssignPrimary | TokenAdjustDefault | TokenAdjustSessionId,
                    IntPtr.Zero, SecurityImpersonation, TokenPrimary, out primary)) throw new InvalidOperationException("The token of the desktop shell could not be copied.");

                StartupInfo startup = new StartupInfo();
                startup.cb = Marshal.SizeOf(typeof(StartupInfo));
                startup.dwFlags = StartfUseShowWindow;
                startup.wShowWindow = showWindow;
                if (captureOutput)
                {
                    SecurityAttributes inherit = new SecurityAttributes();
                    inherit.nLength = Marshal.SizeOf(typeof(SecurityAttributes));
                    inherit.bInheritHandle = 1;
                    if (!CreatePipe(out readPipe, out writePipe, ref inherit, OutputPipeSize)) throw new InvalidOperationException("The output pipe could not be created.");
                    // Only the write end goes to the new process.
                    if (!SetHandleInformation(readPipe, HandleFlagInherit, 0)) throw new InvalidOperationException("The output pipe could not be prepared.");
                    startup.dwFlags |= StartfUseStdHandles;
                    startup.hStdOutput = writePipe;
                }

                ProcessInformation info;
                System.Text.StringBuilder commandLine = new System.Text.StringBuilder(line, MaxCommandLineLength);
                if (!CreateProcessWithToken(primary, 0, applicationName, commandLine, CreateNoWindow, IntPtr.Zero, workingDirectory, ref startup, out info))
                    throw new InvalidOperationException("Windows did not start the process (error " + Marshal.GetLastWin32Error().ToString(System.Globalization.CultureInfo.InvariantCulture) + ").");
                CloseHandle(info.hThread);

                System.IO.StreamReader reader = null;
                if (captureOutput)
                {
                    CloseHandle(writePipe);
                    writePipe = IntPtr.Zero;
                    Microsoft.Win32.SafeHandles.SafeFileHandle safeRead = new Microsoft.Win32.SafeHandles.SafeFileHandle(readPipe, true);
                    readPipe = IntPtr.Zero;
                    reader = new System.IO.StreamReader(new System.IO.FileStream(safeRead, System.IO.FileAccess.Read, 4096, false), new System.Text.UTF8Encoding(false));
                }
                return new SelfXUserProcess(info.hProcess, unchecked((int)info.dwProcessId), reader);
            }
            finally
            {
                if (readPipe != IntPtr.Zero) CloseHandle(readPipe);
                if (writePipe != IntPtr.Zero) CloseHandle(writePipe);
                if (primary != IntPtr.Zero) CloseHandle(primary);
                if (ownToken != IntPtr.Zero) CloseHandle(ownToken);
                if (shellToken != IntPtr.Zero) CloseHandle(shellToken);
                if (shellProcess != IntPtr.Zero) CloseHandle(shellProcess);
            }
        }

        // TokenSessionId and TokenElevation are one DWORD each. A failed read throws, so a token that cannot be read never counts as
        // "not elevated" or "same session".
        private static uint ReadUInt(IntPtr token, int infoClass)
        {
            IntPtr buffer = Marshal.AllocHGlobal(4);
            try
            {
                uint returned;
                if (!GetTokenInformation(token, infoClass, buffer, 4, out returned) || returned != 4) throw new InvalidOperationException("A token could not be read.");
                return unchecked((uint)Marshal.ReadInt32(buffer));
            }
            finally { Marshal.FreeHGlobal(buffer); }
        }

        // TOKEN_USER starts with SID_AND_ATTRIBUTES, whose first field is the pointer to the SID.
        private static bool SameUser(IntPtr first, IntPtr second)
        {
            IntPtr a = ReadTokenUser(first), b = IntPtr.Zero;
            try
            {
                b = ReadTokenUser(second);
                return EqualSid(Marshal.ReadIntPtr(a), Marshal.ReadIntPtr(b));
            }
            finally
            {
                Marshal.FreeHGlobal(a);
                if (b != IntPtr.Zero) Marshal.FreeHGlobal(b);
            }
        }

        private static IntPtr ReadTokenUser(IntPtr token)
        {
            uint needed;
            GetTokenInformation(token, TokenUserClass, IntPtr.Zero, 0, out needed);
            if (needed == 0 || needed > 4096) throw new InvalidOperationException("A token could not be read.");
            IntPtr buffer = Marshal.AllocHGlobal((int)needed);
            uint returned;
            if (!GetTokenInformation(token, TokenUserClass, buffer, needed, out returned))
            {
                Marshal.FreeHGlobal(buffer);
                throw new InvalidOperationException("A token could not be read.");
            }
            return buffer;
        }
    }
}
