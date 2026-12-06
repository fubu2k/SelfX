/*
Summary:
    Part of the service SelfXService.exe: Native calls of the service: pipe client, sessions (WTS), version of Windows, power state and CPU times.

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
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CancelIoEx(SafePipeHandle handle, IntPtr overlapped);
        // F7: a client that connects to a listening instance and closes it before ConnectNamedPipe leaves the instance in the
        // closing state; ConnectNamedPipe then fails with ERROR_NO_DATA (232; .NET: IOException with this HResult) until the server
        // calls DisconnectNamedPipe. NamedPipeServerStream.Disconnect refuses an instance that .NET never saw connected
        // (InvalidOperationException), so the listener calls the function itself and then waits on the same instance again.
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool DisconnectNamedPipe(SafePipeHandle pipe);
        const int ErrorNoDataHResult = unchecked((int)0x800700E8);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetNamedPipeClientProcessId(SafePipeHandle pipe, out uint processId);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern IntPtr OpenProcess(uint access, bool inheritHandle, uint processId);
        [DllImport("advapi32.dll", SetLastError = true)]
        static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
        // CloseHandle is declared below (used by the client check of F4).
        const uint ProcessQueryLimitedInformation = 0x1000;
        const uint TokenQuery = 0x0008;

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetNamedPipeClientSessionId(SafePipeHandle pipe, out uint clientSessionId);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CloseHandle(IntPtr handle);

        [StructLayout(LayoutKind.Sequential)]
        struct WtsSessionInfo
        {
            public int SessionId;
            public IntPtr WinStationName;
            public int State;
        }

        [DllImport("wtsapi32.dll", SetLastError = true)]
        static extern bool WTSEnumerateSessions(IntPtr server, int reserved, int version, out IntPtr sessionInfo, out int count);

        [DllImport("wtsapi32.dll")]
        static extern void WTSFreeMemory(IntPtr memory);

        // User and domain of a session by name. Unlike WTSQueryUserToken this needs no SeTcbPrivilege (the service must not depend on one of the strongest
        // privileges of LocalSystem).
        [DllImport("wtsapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern bool WTSQuerySessionInformationW(IntPtr server, int sessionId, int infoClass, out IntPtr buffer, out int bytesReturned);

        const int WtsUserName = 5;
        const int WtsDomainName = 7;

        // WTS_CONNECTSTATE_CLASS (wtsapi32.h). A disconnected session is still signed in (fast user switching on Windows 11, a
        // closed remote desktop window): its programs and open documents keep running.
        const int WtsActive = 0;
        const int WtsDisconnected = 4;

        // Version data of the running Windows: the product type decides the mode (Client or TerminalServer, IsTerminalServer).
        // RtlGetVersion is not subject to the compatibility manifest like GetVersionEx and VerifyVersionInfo (deprecated since
        // Windows 10). Layout: RTL_OSVERSIONINFOEXW (wdm.h) = OSVERSIONINFOEXW (winnt.h).
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct OsVersionInfoEx
        {
            public int OSVersionInfoSize;
            public int MajorVersion;
            public int MinorVersion;
            public int BuildNumber;
            public int PlatformId;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string CSDVersion;
            public ushort ServicePackMajor;
            public ushort ServicePackMinor;
            public ushort SuiteMask;
            public byte ProductType;
            public byte Reserved;
        }

        [DllImport("ntdll.dll")]
        static extern int RtlGetVersion(ref OsVersionInfoEx versionInformation);

        // wProductType and wSuiteMask values of OSVERSIONINFOEXW (winnt.h).
        const byte VerNtWorkstation = 1;
        const ushort VerSuiteTerminal = 0x0010;
        const ushort VerSuiteSingleUserTs = 0x0100;

        [StructLayout(LayoutKind.Sequential)]
        struct SystemPowerStatus
        {
            public byte ACLineStatus;
            public byte BatteryFlag;
            public byte BatteryLifePercent;
            public byte SystemStatusFlag;
            public int BatteryLifeTime;
            public int BatteryFullLifeTime;
        }

        [DllImport("kernel32.dll")]
        static extern bool GetSystemPowerStatus(out SystemPowerStatus status);

        [DllImport("kernel32.dll")]
        static extern bool GetSystemTimes(out long idleTime, out long kernelTime, out long userTime);
    }
}
