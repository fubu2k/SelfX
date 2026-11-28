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

    The library takes no path, starts no process, reads no file and no registry value, writes nothing to disk and needs no
    administrator rights. It only acts on the calling process, on a window of that process, on an icon handle of that process and
    on a pipe handle that the caller already opened. Every input is checked; an invalid one is refused (false or -1), the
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
    }
}
