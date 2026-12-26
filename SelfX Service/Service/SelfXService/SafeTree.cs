/*
Summary:
    Part of the service SelfXService.exe: Delete folder trees as SYSTEM without following links (installer helper /removetree:, /cleandata:
    and /securedata:), and delete old entries (/cleanold:) and waiting print jobs (/cleanspool) in fixed folders.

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
    /// Delete folder trees as SYSTEM without following junctions or symbolic links and without a time window
    /// between check and delete (installer helper: /removetree: and /cleandata: of SelfXService.exe).
    /// Every entry is opened once with FILE_FLAG_OPEN_REPARSE_POINT (a link is opened itself, never its target), is
    /// judged on that handle (link, folder, owner) and is deleted through the same handle. A folder is held open
    /// (no share-delete) while its content is processed, so it cannot be renamed or replaced meanwhile.
    /// /securedata: (Install.ps1, ProgramData\SelfXService) judges, locks and cleans the data folder on one such handle (SecureData).
    /// </summary>
    public static class SafeTree
    {
        const uint DELETE = 0x00010000;
        const uint READ_CONTROL = 0x00020000;
        const uint FILE_READ_ATTRIBUTES = 0x00000080;
        const uint SHARE_READ_WRITE = 0x00000003;
        const uint OPEN_EXISTING = 3;
        const uint FILE_FLAG_BACKUP_SEMANTICS = 0x02000000;
        const uint FILE_FLAG_OPEN_REPARSE_POINT = 0x00200000;
        const uint FILE_ATTRIBUTE_READONLY = 0x1;
        const uint FILE_ATTRIBUTE_DIRECTORY = 0x10;
        const uint FILE_ATTRIBUTE_REPARSE_POINT = 0x400;
        const int FileBasicInfo = 0;
        const int FileStandardInfo = 1;
        const int FileAttributeTagInfo = 9;
        const int FileDispositionInfoEx = 21;
        // /cleanold: limits. The age is checked on the handle (newest of creation, write and change time); the depth limit
        // only protects the stack against a deeply nested folder that a user created in Windows\Temp.
        const int CleanOldMinDays = 1;
        const int CleanOldMaxDays = 365;
        const int CleanOldMaxDepth = 64;
        // Time after which the rest of the folder is kept for the next run. It is checked between two entries; it does not end a call that
        // waits (see FILE_COMPLETE_IF_OPLOCKED).
        const int CleanOldMaxSeconds = 240;
        // /cleanspool: the service that must be stopped, the two kinds of files of a waiting print job (data and description) and the
        // time after which the rest is left alone, so that the script can always start the service again within its own time limit.
        const string SpoolerServiceName = "Spooler";
        const string SpoolDataExtension = ".SPL";
        const string SpoolShadowExtension = ".SHD";
        // It is checked between two files; it does not end a call that waits (see FILE_COMPLETE_IF_OPLOCKED).
        const int CleanSpoolMaxSeconds = 60;
        const uint DISPOSITION_DELETE_POSIX_IGNORE_READONLY = 0x13;
        const int ERROR_FILE_NOT_FOUND = 2;
        const int ERROR_PATH_NOT_FOUND = 3;
        const int ERROR_ACCESS_DENIED = 5;
        const int ERROR_SHARING_VIOLATION = 32;
        const int ERROR_DIR_NOT_EMPTY = 145;
        // Reported for an entry whose handle names another path than expected (a parent folder became a link after it was opened).
        const int ERROR_CANT_RESOLVE_FILENAME = 1921;
        // Entries below the root are listed through the handle of their folder and opened relative to that handle (NtCreateFile with
        // RootDirectory), never by a path string: a folder that becomes a link after it was opened then yields nothing outside.
        const uint FILE_LIST_DIRECTORY = 0x00000001;
        const uint SYNCHRONIZE = 0x00100000;
        const uint FILE_OPEN = 1;
        const uint FILE_DIRECTORY_FILE = 0x00000001;
        const uint FILE_SYNCHRONOUS_IO_NONALERT = 0x00000020;
        const uint FILE_OPEN_FOR_BACKUP_INTENT = 0x00004000;
        const uint FILE_OPEN_REPARSE_POINT_OPTION = 0x00200000;
        // /cleanspool, /cleanold: and the report housekeeping: the open of an entry that breaks an oplock of another handle returns at once instead of waiting for its holder.
        // The status is a success code with a valid handle; that handle is not used. This does not cover every oplock: with a
        // read-handle oplock the open succeeds and the deletion waits. /cleanold: opens a file that it deletes without sharing (a holder
        // that may read it is then a sharing violation) and cancels a deletion that still waits (DeleteByHandleLimited). Everywhere else the
        // caller is the limit: SelfX_Printer_ClearQueue.ps1 ends the helper after 75 seconds, SelfX_Device_FreeSpace.ps1 after 300, and
        // the report housekeeping of the service (CleanReportFolder, F27) leaves a folder after ReportFolderTimeLimitSeconds.
        const uint FILE_COMPLETE_IF_OPLOCKED = 0x00000100;
        const int STATUS_OPLOCK_BREAK_IN_PROGRESS = 0x00000108;
        // /cleanold: a deletion that waits longer than this (an oplock that its holder never lets go) is cancelled; the entry is kept.
        const int DeleteWaitLimitMs = 2000;
        const uint THREAD_TERMINATE = 0x0001;
        // /cleanold: the folder itself is held by another program without share-read (any user can do that in Windows\Temp): tried again.
        const int CleanOldRootAttempts = 10;
        const int CleanOldRootRetryMs = 1000;
        const uint SHARE_NONE = 0;
        const uint SHARE_READ = 0x00000001;
        const uint SHARE_ALL = 0x00000007;
        const uint FILE_NON_DIRECTORY_FILE = 0x00000040;
        const uint FILE_GENERIC_READ = 0x00120089;
        const uint OBJ_CASE_INSENSITIVE = 0x00000040;
        // Longest path of Windows (UTF-16 units), the upper limit of the buffer in PathMatches.
        const int MaxPathLength = 32768;
        // HoldTree: PowerShell 7 has about 1,200 files and folders; the limit only bounds the number of handles.
        const int MaxHeldEntries = 20000;
        const uint LOCKFILE_FAIL_IMMEDIATELY = 0x00000001;
        const int FileFullDirectoryInfo = 14;
        const int FileFullDirectoryRestartInfo = 15;
        const int ERROR_INVALID_DATA = 13;
        const int ERROR_NO_MORE_FILES = 18;
        const int ERROR_INVALID_NAME = 123;
        // Reported for an entry whose type changed between listing and opening (a file became a folder): it is not entered.
        const int ERROR_DIRECTORY = 267;
        // One component of a local path (NTFS: 255 UTF-16 units). A longer or empty name, or one with a separator, is refused.
        const int MaxNameLength = 255;
        // Buffer for one call of GetFileInformationByHandleEx(FileFullDirectoryInfo); the listing repeats until ERROR_NO_MORE_FILES.
        const int ListBufferSize = 65536;
        // Offsets in FILE_FULL_DIR_INFO (winbase.h): NextEntryOffset 0, FileAttributes 56, FileNameLength 60, FileName 68.
        const int DirInfoAttributes = 56;
        const int DirInfoNameLength = 60;
        const int DirInfoName = 68;
        // /securedata: (F1). The root is opened with the rights to read and set its owner and rules (and to delete it, when no other
        // handle denies that) on the same handle that decides.
        const uint WRITE_DAC = 0x00040000;
        const uint WRITE_OWNER = 0x00080000;
        const int ERROR_ALREADY_EXISTS = 183;
        const int SE_FILE_OBJECT = 1;
        const uint OWNER_SECURITY_INFORMATION = 0x00000001;
        const uint DACL_SECURITY_INFORMATION = 0x00000004;
        const uint PROTECTED_DACL_SECURITY_INFORMATION = 0x80000000;
        // Full control (icacls F): the rights of SYSTEM and Administrators on the data folder.
        const int FILE_ALL_ACCESS = 0x001F01FF;
        // Rights that let an account add, change, delete or take over entries of a folder: FILE_ADD_FILE, FILE_ADD_SUBDIRECTORY,
        // FILE_WRITE_EA, FILE_DELETE_CHILD, FILE_WRITE_ATTRIBUTES, DELETE, WRITE_DAC, WRITE_OWNER, MAXIMUM_ALLOWED, GENERIC_ALL, GENERIC_WRITE.
        const int DataChangeRights = 0x00000002 | 0x00000004 | 0x00000010 | 0x00000040 | 0x00000100 | 0x00010000 | 0x00040000 | 0x00080000 |
            0x02000000 | 0x10000000 | 0x40000000;
        // Rounds of open, judge, replace and create. A folder that another account creates again after every delete stops the run.
        const int SecureDataAttempts = 5;
        // F24: /removetree:, /cleandata: and /securedata: run under the install lock of Install.ps1 and Uninstall.ps1. A user who may read an
        // entry (an own report in Reports\<SID>) can hold an oplock on it and never let it go; an open or a delete of that entry then waits
        // without end and so would every later installation. After this time the helper ends itself with SafeDeleteTimeoutExitCode and
        // the line SELFX-SAFEDELETE-TIMEOUT; Install.ps1 ends with 1618 (try again later). A holder that lets go in time changes nothing.
        const int SafeDeleteTimeLimitSeconds = 300;
        public const int SafeDeleteTimeoutExitCode = 4;

        [StructLayout(LayoutKind.Sequential)]
        struct FILE_ATTRIBUTE_TAG_INFO { public uint FileAttributes; public uint ReparseTag; }

        [StructLayout(LayoutKind.Sequential)]
        struct FILE_DISPOSITION_INFO_EX { public uint Flags; }

        // FILE_BASIC_INFO (winbase.h): times as FILETIME (UTC, 100-ns intervals since 1601).
        [StructLayout(LayoutKind.Sequential)]
        struct FILE_BASIC_INFO { public long CreationTime; public long LastAccessTime; public long LastWriteTime; public long ChangeTime; public uint FileAttributes; }

        // FILE_STANDARD_INFO (winbase.h).
        [StructLayout(LayoutKind.Sequential)]
        struct FILE_STANDARD_INFO { public long AllocationSize; public long EndOfFile; public uint NumberOfLinks; public byte DeletePending; public byte Directory; }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_ATTRIBUTE_TAG_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_BASIC_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, out FILE_STANDARD_INFO info, uint size);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool SetFileInformationByHandle(SafeFileHandle handle, int infoClass, ref FILE_DISPOSITION_INFO_EX info, uint size);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern uint GetFinalPathNameByHandleW(SafeFileHandle handle, StringBuilder path, uint size, uint flags);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool GetFileInformationByHandleEx(SafeFileHandle handle, int infoClass, IntPtr buffer, uint size);

        // UNICODE_STRING, OBJECT_ATTRIBUTES and IO_STATUS_BLOCK of NtCreateFile (winternl.h); Length and MaximumLength in bytes.
        [StructLayout(LayoutKind.Sequential)]
        struct UNICODE_STRING { public ushort Length; public ushort MaximumLength; public IntPtr Buffer; }

        [StructLayout(LayoutKind.Sequential)]
        struct OBJECT_ATTRIBUTES { public int Length; public IntPtr RootDirectory; public IntPtr ObjectName; public uint Attributes; public IntPtr SecurityDescriptor; public IntPtr SecurityQualityOfService; }

        [StructLayout(LayoutKind.Sequential)]
        struct IO_STATUS_BLOCK { public IntPtr Status; public UIntPtr Information; }

        [DllImport("ntdll.dll", ExactSpelling = true)]
        static extern int NtCreateFile(out IntPtr handle, uint access, ref OBJECT_ATTRIBUTES attributes, out IO_STATUS_BLOCK status, IntPtr allocationSize,
            uint fileAttributes, uint share, uint disposition, uint options, IntPtr eaBuffer, uint eaLength);

        [DllImport("ntdll.dll", ExactSpelling = true)]
        static extern int RtlNtStatusToDosError(int status);

        [DllImport("advapi32.dll")]
        static extern uint GetSecurityInfo(SafeFileHandle handle, int objectType, uint info, out IntPtr owner, out IntPtr group, out IntPtr dacl, out IntPtr sacl, out IntPtr descriptor);

        [DllImport("kernel32.dll")]
        static extern IntPtr LocalFree(IntPtr memory);

        [DllImport("advapi32.dll")]
        static extern uint GetSecurityDescriptorLength(IntPtr descriptor);

        [DllImport("kernel32.dll")]
        static extern uint GetCurrentThreadId();

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool LockFileEx(SafeFileHandle file, uint flags, uint reserved, uint lengthLow, uint lengthHigh, ref NativeOverlapped overlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern IntPtr OpenThread(uint access, bool inherit, uint threadId);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CancelSynchronousIo(IntPtr thread);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CloseHandle(IntPtr handle);

        [StructLayout(LayoutKind.Sequential)]
        struct SECURITY_ATTRIBUTES { public int Length; public IntPtr SecurityDescriptor; public int InheritHandle; }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateDirectoryW(string name, ref SECURITY_ATTRIBUTES security);

        [DllImport("advapi32.dll")]
        static extern uint SetSecurityInfo(SafeFileHandle handle, int objectType, uint info, byte[] owner, IntPtr group, byte[] dacl, IntPtr sacl);

        sealed class Result
        {
            public int Failed;
            public int KeptInUse;
            public readonly List<string> Messages = new List<string>();
            public void Fail(string path, int error)
            {
                Failed++;
                if (Messages.Count < 20) Messages.Add("SELFX-SAFEDELETE-ERROR: " + path + " (Windows error " + error + ")");
            }
            // F17: an entry of another owner that is in use (no share-delete) in a folder that a user may change anyway: kept, no failure.
            public void KeepInUse(string path)
            {
                KeptInUse++;
                if (Messages.Count < 20) Messages.Add("SELFX-SAFEDELETE-INUSE: " + path + " (in use in a folder that a user can change; kept)");
            }
        }

        static string Extended(string fullPath)
        {
            return fullPath.StartsWith(@"\\?\", StringComparison.Ordinal) ? fullPath : @"\\?\" + fullPath;
        }

        static SafeFileHandle Open(string path, uint access)
        {
            return CreateFileW(Extended(path), access, SHARE_READ_WRITE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT, IntPtr.Zero);
        }

        static bool GetAttributes(SafeFileHandle handle, out uint attributes)
        {
            FILE_ATTRIBUTE_TAG_INFO info;
            attributes = 0;
            if (!GetFileInformationByHandleEx(handle, FileAttributeTagInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_ATTRIBUTE_TAG_INFO)))) return false;
            attributes = info.FileAttributes;
            return true;
        }

        static string GetOwnerSid(SafeFileHandle handle)
        {
            IntPtr owner, group, dacl, sacl, descriptor;
            if (GetSecurityInfo(handle, 1, 1, out owner, out group, out dacl, out sacl, out descriptor) != 0) return null;
            try { return new SecurityIdentifier(owner).Value; }
            finally { if (descriptor != IntPtr.Zero) LocalFree(descriptor); }
        }

        // The handle must name exactly the expected path: a link in a parent folder would show a different final path.
        static bool PathMatches(SafeFileHandle handle, string fullPath)
        {
            // A buffer that is too small: Windows returns the length it needs. A tree deeper than the first buffer is then still judged
            // (and deleted) instead of being refused as redirected.
            StringBuilder builder = new StringBuilder(1024);
            uint length = GetFinalPathNameByHandleW(handle, builder, (uint)builder.Capacity, 0);
            if (length >= builder.Capacity && length <= MaxPathLength)
            {
                builder = new StringBuilder((int)length + 1);
                length = GetFinalPathNameByHandleW(handle, builder, (uint)builder.Capacity, 0);
            }
            if (length == 0 || length >= builder.Capacity) return false;
            return string.Equals(builder.ToString().TrimEnd('\\'), Extended(fullPath).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase);
        }

        sealed class Entry
        {
            public string Name;
            public uint Attributes;
        }

        // A plain name of one directory entry: not empty, at most MaxNameLength, no separator, no colon and no control character.
        static bool IsPlainName(string name)
        {
            if (string.IsNullOrEmpty(name) || name.Length > MaxNameLength) return false;
            foreach (char c in name) { if (c == '\\' || c == '/' || c == ':' || c < ' ') return false; }
            return name != "." && name != "..";
        }

        // Lists the entries of the folder behind the handle (opened with FILE_LIST_DIRECTORY): what the folder object holds, not what
        // a path names now. "." and ".." are skipped; a malformed record or name stops the listing (fail closed).
        static bool ListChildren(SafeFileHandle folder, List<Entry> entries, out int error)
        {
            error = 0;
            IntPtr buffer = Marshal.AllocHGlobal(ListBufferSize);
            try
            {
                int infoClass = FileFullDirectoryRestartInfo;
                while (true)
                {
                    if (!GetFileInformationByHandleEx(folder, infoClass, buffer, (uint)ListBufferSize))
                    {
                        error = Marshal.GetLastWin32Error();
                        if (error == ERROR_NO_MORE_FILES) { error = 0; return true; }
                        return false;
                    }
                    infoClass = FileFullDirectoryInfo;
                    int offset = 0;
                    while (true)
                    {
                        if (offset + DirInfoName > ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        IntPtr record = IntPtr.Add(buffer, offset);
                        int next = Marshal.ReadInt32(record, 0);
                        uint attributes = unchecked((uint)Marshal.ReadInt32(record, DirInfoAttributes));
                        int nameBytes = Marshal.ReadInt32(record, DirInfoNameLength);
                        if (nameBytes <= 0 || nameBytes % 2 != 0 || offset + DirInfoName + nameBytes > ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        string name = Marshal.PtrToStringUni(IntPtr.Add(record, DirInfoName), nameBytes / 2);
                        if (name != "." && name != "..")
                        {
                            if (!IsPlainName(name)) { error = ERROR_INVALID_NAME; return false; }
                            entries.Add(new Entry { Name = name, Attributes = attributes });
                        }
                        if (next == 0) break;
                        if (next < DirInfoName || next % 8 != 0 || offset + next >= ListBufferSize) { error = ERROR_INVALID_DATA; return false; }
                        offset += next;
                    }
                }
            }
            finally { Marshal.FreeHGlobal(buffer); }
        }

        // Opens one entry relative to the open handle of its folder (NtCreateFile with RootDirectory), without following a link in the
        // entry itself (FILE_OPEN_REPARSE_POINT) and for backup intent like CreateFile with FILE_FLAG_BACKUP_SEMANTICS. Synchronous
        // handle, so a folder can be listed through it. error is a Windows error code.
        static SafeFileHandle OpenRelative(SafeFileHandle folder, string name, uint access, uint options, out int error, uint share = SHARE_READ_WRITE)
        {
            error = 0;
            IntPtr nameBuffer = Marshal.StringToHGlobalUni(name);
            bool added = false;
            try
            {
                folder.DangerousAddRef(ref added);
                UNICODE_STRING objectName = new UNICODE_STRING { Length = (ushort)(name.Length * 2), MaximumLength = (ushort)(name.Length * 2 + 2), Buffer = nameBuffer };
                IntPtr namePointer = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(UNICODE_STRING)));
                try
                {
                    Marshal.StructureToPtr(objectName, namePointer, false);
                    // No OBJ_CASE_INSENSITIVE: the exact name from the listing is opened, also in a case-sensitive folder.
                    OBJECT_ATTRIBUTES attributes = new OBJECT_ATTRIBUTES { Length = Marshal.SizeOf(typeof(OBJECT_ATTRIBUTES)), RootDirectory = folder.DangerousGetHandle(), ObjectName = namePointer };
                    IntPtr raw;
                    IO_STATUS_BLOCK status;
                    int result = NtCreateFile(out raw, access | SYNCHRONIZE, ref attributes, out status, IntPtr.Zero, 0, share, FILE_OPEN,
                        options | FILE_SYNCHRONOUS_IO_NONALERT | FILE_OPEN_FOR_BACKUP_INTENT | FILE_OPEN_REPARSE_POINT_OPTION, IntPtr.Zero, 0);
                    if (result < 0) { error = RtlNtStatusToDosError(result); return new SafeFileHandle(IntPtr.Zero, false); }
                    SafeFileHandle opened = new SafeFileHandle(raw, true);
                    if (result != STATUS_OPLOCK_BREAK_IN_PROGRESS) return opened;
                    // Every further call on this handle could wait for the holder of the oplock: the entry counts as in use.
                    opened.Dispose();
                    error = ERROR_SHARING_VIOLATION;
                    return new SafeFileHandle(IntPtr.Zero, false);
                }
                finally { Marshal.FreeHGlobal(namePointer); }
            }
            finally
            {
                if (added) folder.DangerousRelease();
                Marshal.FreeHGlobal(nameBuffer);
            }
        }

        // Opens a listed entry relative to its folder. A real folder of the listing is opened as a folder and with FILE_LIST_DIRECTORY
        // (listable); anything else without, so a file in use keeps the sharing rules of before. The handle is kept only when it names
        // exactly parent path + name (defense in depth: the relative open already ignores what the parent path names now).
        static SafeFileHandle OpenChild(SafeFileHandle folder, string folderPath, Entry entry, uint access, out string path, out bool listable, out bool redirected, out int error, uint extraOptions = 0, uint share = SHARE_READ_WRITE)
        {
            path = folderPath + "\\" + entry.Name;
            redirected = false;
            listable = (entry.Attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (entry.Attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
            SafeFileHandle handle = OpenRelative(folder, entry.Name, access | (listable ? FILE_LIST_DIRECTORY : 0), (listable ? FILE_DIRECTORY_FILE : 0) | extraOptions, out error, share);
            if (handle.IsInvalid || PathMatches(handle, path)) return handle;
            redirected = true;
            handle.Dispose();
            return new SafeFileHandle(IntPtr.Zero, false);
        }

        static bool DeleteByHandle(SafeFileHandle handle, out int error)
        {
            FILE_DISPOSITION_INFO_EX info = new FILE_DISPOSITION_INFO_EX();
            info.Flags = DISPOSITION_DELETE_POSIX_IGNORE_READONLY;
            error = 0;
            if (SetFileInformationByHandle(handle, FileDispositionInfoEx, ref info, (uint)Marshal.SizeOf(typeof(FILE_DISPOSITION_INFO_EX)))) return true;
            error = Marshal.GetLastWin32Error();
            return false;
        }

        // DeleteByHandle with a time limit: a read-handle oplock of another handle makes the call wait until its holder lets go. After
        // DeleteWaitLimitMs the waiting call of this thread is cancelled (CancelSynchronousIo) and fails; the entry then counts as in use.
        // The timer repeats, because a cancel that comes just before the wait has no effect.
        static bool DeleteByHandleLimited(SafeFileHandle handle, out int error)
        {
            IntPtr thread = OpenThread(THREAD_TERMINATE, false, GetCurrentThreadId());
            if (thread == IntPtr.Zero) { error = Marshal.GetLastWin32Error(); return false; }
            object gate = new object();
            bool done = false;
            try
            {
                using (Timer limit = new Timer(_ => { lock (gate) { if (!done) CancelSynchronousIo(thread); } }, null, DeleteWaitLimitMs, DeleteWaitLimitMs))
                {
                    try { return DeleteByHandle(handle, out error); }
                    finally { lock (gate) { done = true; } }
                }
            }
            finally { CloseHandle(thread); }
        }

        // Opens one absolute local path without ever waiting for the holder of an oplock (FILE_COMPLETE_IF_OPLOCKED). broken: the open
        // broke an oplock that its holder has not let go; a read or a delete through the handle could then wait, reading its owner and
        // rules does not. Follows a link like a normal open (the callers look for links themselves). Throws like FileStream. Without
        // SYNCHRONIZE in access the handle is good for owner and rules only: the owner may read them also where a rule denies the rest.
        static SafeFileHandle OpenPathNoWait(string path, uint access, uint share, uint options, out bool broken)
        {
            string full = Path.GetFullPath(path);
            string name = full.StartsWith(@"\\?\", StringComparison.Ordinal) ? @"\??\" + full.Substring(4) : full.StartsWith(@"\\", StringComparison.Ordinal) ? @"\??\UNC\" + full.Substring(2) : @"\??\" + full;
            if (name.Length >= MaxPathLength - 1) throw new PathTooLongException();
            broken = false;
            IntPtr nameBuffer = Marshal.StringToHGlobalUni(name);
            IntPtr namePointer = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(UNICODE_STRING)));
            try
            {
                Marshal.StructureToPtr(new UNICODE_STRING { Length = (ushort)(name.Length * 2), MaximumLength = (ushort)(name.Length * 2 + 2), Buffer = nameBuffer }, namePointer, false);
                OBJECT_ATTRIBUTES attributes = new OBJECT_ATTRIBUTES { Length = Marshal.SizeOf(typeof(OBJECT_ATTRIBUTES)), ObjectName = namePointer, Attributes = OBJ_CASE_INSENSITIVE };
                IntPtr raw;
                IO_STATUS_BLOCK status;
                int result = NtCreateFile(out raw, access, ref attributes, out status, IntPtr.Zero, 0, share, FILE_OPEN,
                    options | ((access & SYNCHRONIZE) != 0 ? FILE_SYNCHRONOUS_IO_NONALERT : 0) | FILE_COMPLETE_IF_OPLOCKED, IntPtr.Zero, 0);
                if (result >= 0) { broken = result == STATUS_OPLOCK_BREAK_IN_PROGRESS; return new SafeFileHandle(raw, true); }
                int error = RtlNtStatusToDosError(result);
                string text = "The file or folder cannot be opened (Windows error " + error + ").";
                if (error == ERROR_FILE_NOT_FOUND) throw new FileNotFoundException(text);
                if (error == ERROR_PATH_NOT_FOUND) throw new DirectoryNotFoundException(text);
                if (error == ERROR_ACCESS_DENIED) throw new UnauthorizedAccessException(text);
                throw new IOException(text, unchecked((int)0x80070000) | error);
            }
            finally { Marshal.FreeHGlobal(namePointer); Marshal.FreeHGlobal(nameBuffer); }
        }

        /// <summary>
        /// Opens a file that users may read (pwsh.exe) for reading, others may read it too but not change or delete it. Never waits for a
        /// user who holds the file with an oplock: the file then counts as in use (IOException), like one that is held without sharing.
        /// </summary>
        internal static FileStream OpenReadNoWait(string path)
        {
            bool broken;
            SafeFileHandle handle = OpenPathNoWait(path, FILE_GENERIC_READ, SHARE_READ, FILE_NON_DIRECTORY_FILE, out broken);
            if (!broken) return new FileStream(handle, FileAccess.Read);
            handle.Dispose();
            throw new IOException("The file is in use by another program.", unchecked((int)0x80070000) | ERROR_SHARING_VIOLATION);
        }

        /// <summary>What HoldTree did in one pass.</summary>
        internal sealed class HoldResult
        {
            public int Waiting;
            public int Failed;
            public string FirstProblem = "";
            public void Fail(string path, string reason) { if (Failed++ == 0) FirstProblem = "'" + path + "': " + reason; }
        }

        /// <summary>
        /// Opens every file and folder below root (and root itself) for reading and keeps the handles in held (key: the path). Windows
        /// refuses an open without read sharing while such a handle exists, so afterwards no user who may read the files can lock them.
        /// A file is held like by OpenReadNoWait (others may read, not change or delete) and with a shared lock on all its bytes: a read
        /// handle is enough to lock bytes exclusively (LockFileEx), and nobody else could read them then. A shared lock refuses that and
        /// lets everybody read. A folder is shared for reading and writing.
        /// Links are neither followed nor held. Never waits: an entry that somebody holds without sharing or with an oplock counts as
        /// failed and is tried again in the next pass. known (null = hold everything at once): only entries of the last pass are held,
        /// the others wait, so the files of an installation that is just running are left alone. seen takes the entries of this pass.
        /// </summary>
        internal static HoldResult HoldTree(string root, Dictionary<string, SafeFileHandle> held, HashSet<string> known, HashSet<string> seen)
        {
            HoldResult result = new HoldResult();
            Stack<string> folders = new Stack<string>();
            folders.Push(Path.GetFullPath(root).TrimEnd('\\'));
            while (folders.Count > 0)
            {
                string path = folders.Pop();
                bool temporary = false;
                SafeFileHandle folder;
                if (!held.TryGetValue(path, out folder))
                {
                    folder = OpenHold(path, true, result);
                    if (folder == null) { seen.Add(path); continue; }
                    temporary = !KeepHold(path, folder, held, known, seen, result);
                }
                try
                {
                    List<Entry> entries = new List<Entry>();
                    int error;
                    if (!ListChildren(folder, entries, out error)) { result.Fail(path, "Windows error " + error); continue; }
                    foreach (Entry entry in entries)
                    {
                        if ((entry.Attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0) continue;
                        string child = path + "\\" + entry.Name;
                        if ((entry.Attributes & FILE_ATTRIBUTE_DIRECTORY) != 0) { folders.Push(child); continue; }
                        if (held.ContainsKey(child)) continue;
                        if (known != null && !known.Contains(child)) { seen.Add(child); result.Waiting++; continue; }
                        if (held.Count >= MaxHeldEntries) { result.Fail(child, "more than " + MaxHeldEntries + " entries"); return result; }
                        seen.Add(child);
                        SafeFileHandle file = OpenHold(child, false, result);
                        if (file != null) held.Add(child, file);
                    }
                }
                finally { if (temporary) folder.Dispose(); }
            }
            return result;
        }

        // Keeps the handle of a folder when the folder was there in the last pass (or everything is held at once).
        static bool KeepHold(string path, SafeFileHandle handle, Dictionary<string, SafeFileHandle> held, HashSet<string> known, HashSet<string> seen, HoldResult result)
        {
            seen.Add(path);
            if (known != null && !known.Contains(path)) { result.Waiting++; return false; }
            if (held.Count >= MaxHeldEntries) { result.Fail(path, "more than " + MaxHeldEntries + " entries"); return false; }
            held.Add(path, handle);
            return true;
        }

        // One entry for HoldTree, or null with the reason in result. The entry itself is opened, never the target of a link.
        static SafeFileHandle OpenHold(string path, bool isFolder, HoldResult result)
        {
            SafeFileHandle handle;
            bool broken;
            try
            {
                handle = isFolder
                    ? OpenPathNoWait(path, FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES | SYNCHRONIZE, SHARE_READ_WRITE, FILE_DIRECTORY_FILE | FILE_OPEN_REPARSE_POINT_OPTION, out broken)
                    : OpenPathNoWait(path, FILE_GENERIC_READ, SHARE_READ, FILE_NON_DIRECTORY_FILE | FILE_OPEN_REPARSE_POINT_OPTION, out broken);
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException) { result.Fail(path, ex.Message); return null; }
            uint attributes;
            string problem = broken ? "The file or folder is in use by another program."
                : !GetAttributes(handle, out attributes) ? "The attributes cannot be read."
                : (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0 ? "It is a link."
                : !isFolder && !LockShared(handle) ? "Another program has locked a part of the file." : null;
            if (problem == null) return handle;
            handle.Dispose();
            result.Fail(path, problem);
            return null;
        }

        // A shared lock on every possible byte of the file, without waiting; it ends with the handle.
        static bool LockShared(SafeFileHandle handle)
        {
            NativeOverlapped start = new NativeOverlapped();
            return LockFileEx(handle, LOCKFILE_FAIL_IMMEDIATELY, 0, uint.MaxValue, uint.MaxValue, ref start);
        }

        /// <summary>
        /// Owner and rules of a file or folder that users may open, like GetAccessControl, but without waiting for a user who holds it with
        /// an oplock. Throws when they cannot be read and when there are no rules at all (everyone may change it): the callers fail closed.
        /// </summary>
        internal static FileSystemSecurity ReadSecurityNoWait(FileSystemInfo entry)
        {
            bool isFolder = entry is DirectoryInfo;
            bool broken;
            using (SafeFileHandle handle = OpenPathNoWait(entry.FullName, READ_CONTROL, SHARE_ALL, isFolder ? FILE_DIRECTORY_FILE : FILE_NON_DIRECTORY_FILE, out broken))
            {
                IntPtr owner, group, dacl, sacl, descriptor;
                uint error = GetSecurityInfo(handle, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION, out owner, out group, out dacl, out sacl, out descriptor);
                if (error != 0) throw new IOException("Owner and rules cannot be read (Windows error " + error + ").");
                try
                {
                    if (owner == IntPtr.Zero || dacl == IntPtr.Zero) throw new InvalidOperationException("The entry has no owner or no rules.");
                    byte[] bytes = new byte[GetSecurityDescriptorLength(descriptor)];
                    Marshal.Copy(descriptor, bytes, 0, bytes.Length);
                    FileSystemSecurity security = isFolder ? (FileSystemSecurity)new DirectorySecurity() : new FileSecurity();
                    security.SetSecurityDescriptorBinaryForm(bytes, AccessControlSections.Owner | AccessControlSections.Access);
                    return security;
                }
                finally { LocalFree(descriptor); }
            }
        }

        // Deletes the object behind the open handle: a link or file directly, a folder after its content. list is a handle of the same
        // object with FILE_LIST_DIRECTORY, or null when the entry was not listed as a folder.
        // F17: keepInUse (only below a folder that a user may change anyway): an entry that another handle holds without share-delete is
        // kept and named instead of an error, and so is the folder that still holds it.
        static void RemoveOpen(SafeFileHandle handle, SafeFileHandle list, string path, Result result, bool keepInUse = false)
        {
            int keptBefore = result.KeptInUse;
            uint attributes;
            int error;
            if (!GetAttributes(handle, out attributes)) { result.Fail(path, Marshal.GetLastWin32Error()); return; }
            bool isFolder = (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
            // A file of the listing that is a folder now is not entered (its type changed meanwhile).
            if (isFolder && list == null) { result.Fail(path, ERROR_DIRECTORY); return; }
            for (int attempt = 0; attempt < 5; attempt++)
            {
                if (isFolder)
                {
                    List<Entry> children = new List<Entry>();
                    int listError;
                    if (!ListChildren(list, children, out listError)) { result.Fail(path, listError); return; }
                    foreach (Entry child in children) RemoveEntry(list, path, child, result, keepInUse);
                }
                if (DeleteByHandle(handle, out error)) return;
                if (keepInUse && isFolder && error == ERROR_DIR_NOT_EMPTY && result.KeptInUse > keptBefore) { result.KeepInUse(path); return; }
                // Someone added entries meanwhile: go through the folder again (bounded).
                if (!(isFolder && error == ERROR_DIR_NOT_EMPTY && result.Failed == 0)) { result.Fail(path, error); return; }
            }
            result.Fail(path, ERROR_DIR_NOT_EMPTY);
        }

        static void RemoveEntry(SafeFileHandle folder, string folderPath, Entry entry, Result result, bool keepInUse = false)
        {
            string path;
            bool listable, redirected;
            int error;
            using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out path, out listable, out redirected, out error))
            {
                if (redirected) { result.Fail(path, ERROR_CANT_RESOLVE_FILENAME); return; }
                if (handle.IsInvalid)
                {
                    if (error == ERROR_SHARING_VIOLATION && keepInUse) { result.KeepInUse(path); return; }
                    if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Fail(path, error);
                    return;
                }
                RemoveOpen(handle, listable ? handle : null, path, result, keepInUse);
            }
        }

        // F17: true only when owner and rules of the folder could be read and an account that is not trusted owns it or may change it (for
        // example Reports\<SID>, which its user may change). Such a user can put any entry there again right after a clean-up, so an
        // entry of theirs that is in use there is kept instead of stopping the whole run. Rules that cannot be read count as false (strict).
        static bool OthersCanChange(SafeFileHandle folder, HashSet<string> trusted)
        {
            // The owner of a folder can always change its rules, so an owner that is not trusted counts as well.
            string problem = DataFolderProblem(folder, trusted);
            return problem != null && (problem.StartsWith("can be changed by ", StringComparison.Ordinal) || problem == "is owned by an account that is not trusted");
        }

        // F17, F25: true when the folder (held by another handle without share-read, so it cannot be listed) is a real folder of a trusted
        // owner whose rules let an account that is not trusted open it (an area of a user, as Reports\<SID>, also when that user may only
        // read it); judged on a handle without FILE_LIST_DIRECTORY that does not follow a link. Such a folder is kept and named instead
        // of stopping every installation and update.
        static bool BusyFolderOthersCanOpen(SafeFileHandle folder, string path, Entry entry, HashSet<string> trusted)
        {
            int error;
            using (SafeFileHandle handle = OpenRelative(folder, entry.Name, READ_CONTROL | FILE_READ_ATTRIBUTES, FILE_DIRECTORY_FILE, out error))
            {
                uint attributes;
                if (handle.IsInvalid || !PathMatches(handle, path) || !GetAttributes(handle, out attributes)) return false;
                if ((attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0 || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0) return false;
                string owner = GetOwnerSid(handle);
                return owner != null && trusted.Contains(owner) && OthersCanOpen(handle, trusted);
            }
        }

        // Judges an entry on the handle it is opened with: a link, an owner that cannot be read or an owner that is not trusted means it
        // is removed. Returns false when the attributes cannot be read (error in result).
        static bool MustRemove(SafeFileHandle handle, string path, HashSet<string> trusted, Result result, out bool remove)
        {
            remove = false;
            uint attributes;
            if (!GetAttributes(handle, out attributes)) { result.Fail(path, Marshal.GetLastWin32Error()); return false; }
            string owner = GetOwnerSid(handle);
            remove = (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0 || owner == null || !trusted.Contains(owner);
            return true;
        }

        // F17: an entry that the first look judged for removal is opened again with DELETE and judged again on THAT handle, which then
        // deletes it (a trusted entry that took its place meanwhile is kept). When another handle holds it without share-delete
        // (ERROR_SHARING_VIOLATION) in a folder that a user may change anyway, it is kept and named; anywhere else that is an error.
        static void RemoveJudged(SafeFileHandle folder, string folderPath, Entry entry, HashSet<string> trusted, bool othersCanChange, Result result)
        {
            string child;
            bool listable, redirected;
            int error;
            using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | READ_CONTROL | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error))
            {
                if (redirected) { result.Fail(child, ERROR_CANT_RESOLVE_FILENAME); return; }
                if (handle.IsInvalid)
                {
                    if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) return;
                    if (error == ERROR_SHARING_VIOLATION && othersCanChange) { result.KeepInUse(child); return; }
                    result.Fail(child, error);
                    return;
                }
                bool remove;
                if (!MustRemove(handle, child, trusted, result, out remove) || !remove) return;
                RemoveOpen(handle, listable ? handle : null, child, result, othersCanChange);
            }
        }

        // Folders and files that belong to a trusted owner are kept; links and entries of other owners are deleted. folder is a handle
        // of folderPath with FILE_LIST_DIRECTORY and READ_CONTROL.
        // F17: every entry is first opened without DELETE, so an entry of a trusted owner that a user holds open without share-delete (a
        // report of their own in Reports\<SID>, opened in a program) no longer stops the clean-up and so every installation and update.
        // DELETE is asked for only for an entry that is removed (RemoveJudged).
        static void CleanFolder(SafeFileHandle folder, string folderPath, HashSet<string> trusted, string skipFolder, Result result)
        {
            List<Entry> children = new List<Entry>();
            int listError;
            if (!ListChildren(folder, children, out listError)) { result.Fail(folderPath, listError); return; }
            bool? othersCanChange = null;
            foreach (Entry entry in children)
            {
                string child;
                bool listable, redirected;
                int error;
                using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, READ_CONTROL | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error))
                {
                    if (redirected) { result.Fail(child, ERROR_CANT_RESOLVE_FILENAME); continue; }
                    if (handle.IsInvalid)
                    {
                        if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) continue;
                        // F17: a folder that another handle holds without share-read cannot be listed. It is kept and named when a user
                        // may change it or the folder around it anyway; anywhere else that is an error.
                        if (error == ERROR_SHARING_VIOLATION && listable)
                        {
                            if (othersCanChange == null) othersCanChange = OthersCanChange(folder, trusted);
                            if (othersCanChange.Value || BusyFolderOthersCanOpen(folder, child, entry, trusted)) { result.KeepInUse(child); continue; }
                        }
                        result.Fail(child, error);
                        continue;
                    }
                    bool remove;
                    if (!MustRemove(handle, child, trusted, result, out remove)) continue;
                    uint attributes;
                    if (!GetAttributes(handle, out attributes)) { result.Fail(child, Marshal.GetLastWin32Error()); continue; }
                    if (remove)
                    {
                        if (othersCanChange == null) othersCanChange = OthersCanChange(folder, trusted);
                        handle.Dispose();
                        RemoveJudged(folder, folderPath, entry, trusted, othersCanChange.Value, result);
                        continue;
                    }
                    if ((attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && !string.Equals(child.TrimEnd('\\'), skipFolder, StringComparison.OrdinalIgnoreCase))
                    {
                        if (!listable) { result.Fail(child, ERROR_DIRECTORY); continue; }
                        CleanFolder(handle, child, trusted, skipFolder, result);
                    }
                }
            }
        }

        sealed class OldResult
        {
            public int Removed;
            public int Kept;
            public long Bytes;
            public readonly Stopwatch Watch = Stopwatch.StartNew();
        }

        // Newest of creation, write and change time (UTC): a file copied or renamed into the folder counts as new.
        static bool GetNewestTime(SafeFileHandle handle, out DateTime newest, out uint attributes)
        {
            FILE_BASIC_INFO info;
            newest = DateTime.MaxValue;
            attributes = 0;
            if (!GetFileInformationByHandleEx(handle, FileBasicInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_BASIC_INFO)))) return false;
            long ticks = Math.Max(info.CreationTime, Math.Max(info.LastWriteTime, info.ChangeTime));
            if (ticks < 0) return false;
            newest = DateTime.FromFileTimeUtc(ticks);
            attributes = info.FileAttributes;
            return true;
        }

        // Size of a file with one name only; a hard link frees nothing when it is deleted.
        static long FreedBytes(SafeFileHandle handle)
        {
            FILE_STANDARD_INFO info;
            if (!GetFileInformationByHandleEx(handle, FileStandardInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_STANDARD_INFO)))) return 0;
            return info.NumberOfLinks == 1 && info.EndOfFile > 0 ? info.EndOfFile : 0;
        }

        // Deletes every entry below the (open) folder whose newest time is before the cutoff. A link is deleted itself and never
        // followed; a real folder is held open while its content is processed and is deleted afterwards when it is old and empty.
        // An entry that is in use or denied is kept and counted: that is normal in Windows\Temp and not an error. An
        // entry held with an oplock counts as in use, and after CleanOldMaxSeconds every further entry is kept: users can write to
        // Windows\Temp and must not keep the only place for SYSTEM actions busy. folder is a handle of folderPath with FILE_LIST_DIRECTORY.
        static void CleanOld(SafeFileHandle folder, string folderPath, DateTime cutoff, int depth, OldResult result)
        {
            if (depth > CleanOldMaxDepth) { result.Kept++; return; }
            List<Entry> children = new List<Entry>();
            int listError;
            if (!ListChildren(folder, children, out listError)) { result.Kept++; return; }
            foreach (Entry entry in children)
            {
                if (result.Watch.Elapsed.TotalSeconds >= CleanOldMaxSeconds) { result.Kept++; continue; }
                string child;
                bool listable, redirected;
                int error;
                using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error, FILE_COMPLETE_IF_OPLOCKED))
                {
                    if (redirected) { result.Kept++; continue; }
                    if (handle.IsInvalid)
                    {
                        if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Kept++;
                        continue;
                    }
                    DateTime newest;
                    uint attributes;
                    if (!GetNewestTime(handle, out newest, out attributes)) { result.Kept++; continue; }
                    bool isLink = (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                    bool isFolder = !isLink && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
                    bool old = newest < cutoff;
                    if (!isFolder && !old) continue;
                    if (isFolder)
                    {
                        if (!listable) { result.Kept++; continue; }
                        CleanOld(handle, child, cutoff, depth + 1, result);
                        if (!old) continue;
                        // Fails with ERROR_DIR_NOT_EMPTY when a newer entry is left: the folder then stays.
                        int folderError;
                        if (DeleteByHandleLimited(handle, out folderError)) result.Removed++;
                        else result.Kept++;
                        continue;
                    }
                }
                // The first handle is closed (its access would conflict with an open without sharing).
                RemoveOldFile(folder, folderPath, entry, cutoff, result);
            }
        }

        // An old file or link of CleanOld: opened again without any sharing, so a file that another program holds in any way counts as in
        // use and no oplock of a holder can make the deletion wait. Judged again on this handle, which then deletes it.
        static void RemoveOldFile(SafeFileHandle folder, string folderPath, Entry entry, DateTime cutoff, OldResult result)
        {
            string child;
            bool listable, redirected;
            int error;
            using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error, FILE_COMPLETE_IF_OPLOCKED, SHARE_NONE))
            {
                if (redirected) { result.Kept++; return; }
                if (handle.IsInvalid)
                {
                    if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Kept++;
                    return;
                }
                DateTime newest;
                uint attributes;
                if (!GetNewestTime(handle, out newest, out attributes)) { result.Kept++; return; }
                bool isLink = (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                if (newest >= cutoff || (!isLink && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0)) { result.Kept++; return; }
                long size = isLink ? 0 : FreedBytes(handle);
                if (DeleteByHandleLimited(handle, out error)) { result.Removed++; result.Bytes += size; }
                else result.Kept++;
            }
        }

        /// <summary>
        /// R1: cleans the folder of the run files (Logs\Runs) in the service process: every file whose newest time is before cutoff is
        /// deleted, then the oldest files until at most keep files are left. A link (to a file or a folder) is deleted itself and never
        /// followed; a real folder in it is left alone (the service creates none). Every entry is opened once relative to the handle of
        /// the root (OpenChild) and deleted through that handle; all handles of one cleaning stay open until the end, so no entry can be
        /// replaced between the decision and the delete. The root must be a real folder at its path (no link in the path). Returns the
        /// number of deleted entries, -1 when the root is not usable; a missing root is 0.
        /// </summary>
        internal static int CleanRunFiles(string root, DateTime cutoff, int keep)
        {
            int removed = 0;
            List<KeyValuePair<DateTime, SafeFileHandle>> files = new List<KeyValuePair<DateTime, SafeFileHandle>>();
            try
            {
                using (SafeFileHandle folder = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                {
                    uint attributes;
                    if (folder.IsInvalid)
                    {
                        int error = Marshal.GetLastWin32Error();
                        return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? 0 : -1;
                    }
                    if (!PathMatches(folder, root)) return -1;
                    if (!GetAttributes(folder, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0) return -1;
                    List<Entry> children = new List<Entry>();
                    int listError;
                    if (!ListChildren(folder, children, out listError)) return -1;
                    foreach (Entry entry in children)
                    {
                        string child;
                        bool listable, redirected;
                        int error;
                        SafeFileHandle handle = OpenChild(folder, root, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error);
                        if (redirected || handle.IsInvalid) { handle.Dispose(); continue; }
                        DateTime newest;
                        uint childAttributes;
                        if (!GetNewestTime(handle, out newest, out childAttributes)) { handle.Dispose(); continue; }
                        bool isLink = (childAttributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0;
                        if (isLink)
                        {
                            int linkError;
                            if (DeleteByHandle(handle, out linkError)) removed++;
                            handle.Dispose();
                            continue;
                        }
                        if ((childAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) { handle.Dispose(); continue; }
                        files.Add(new KeyValuePair<DateTime, SafeFileHandle>(newest, handle));
                    }
                    // Oldest first: the old ones go, then the oldest until keep files are left.
                    files.Sort((a, b) => a.Key.CompareTo(b.Key));
                    int left = files.Count;
                    foreach (KeyValuePair<DateTime, SafeFileHandle> file in files)
                    {
                        if (file.Key >= cutoff && left <= keep) break;
                        int deleteError;
                        if (DeleteByHandle(file.Value, out deleteError)) { removed++; left--; }
                    }
                }
            }
            catch (Exception)
            {
                return -1;
            }
            finally
            {
                foreach (KeyValuePair<DateTime, SafeFileHandle> file in files) file.Value.Dispose();
            }
            return removed;
        }

        // F27: a report of "Send device logs" in Reports\<SID>, by its name: DeviceLogs-*.txt or DeviceLogs-*.zip.
        static bool IsReportFileName(string name)
        {
            return name.StartsWith("DeviceLogs-", StringComparison.Ordinal) &&
                (name.EndsWith(".txt", StringComparison.OrdinalIgnoreCase) || name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase));
        }

        // F27: the folder Reports of the report housekeeping: a real folder exactly at its path (no link in it or above it) whose owner is
        // trusted, opened with FILE_LIST_DIRECTORY and held without share-delete. null when it is missing or not such a folder.
        static SafeFileHandle OpenReportRoot(string root, HashSet<string> trusted)
        {
            SafeFileHandle handle = Open(root, READ_CONTROL | FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY);
            uint attributes;
            string owner;
            if (!handle.IsInvalid && PathMatches(handle, root) && GetAttributes(handle, out attributes) && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 &&
                (attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0 && (owner = GetOwnerSid(handle)) != null && trusted.Contains(owner)) return handle;
            handle.Dispose();
            return null;
        }

        /// <summary>
        /// F27: the names of the real folders (no link) directly in the folder Reports (root), from one listing through a handle of it
        /// (OpenReportRoot). null with error 0 when the folder is missing or is not a real folder of a trusted owner at its path; null with
        /// the Windows error when it cannot be listed.
        /// </summary>
        internal static List<string> ListReportFolders(string root, HashSet<string> trusted, out int error)
        {
            error = 0;
            using (SafeFileHandle handle = OpenReportRoot(root, trusted))
            {
                if (handle == null) return null;
                List<Entry> children = new List<Entry>();
                if (!ListChildren(handle, children, out error)) return null;
                List<string> names = new List<string>();
                foreach (Entry entry in children)
                {
                    if ((entry.Attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (entry.Attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0) names.Add(entry.Name);
                }
                return names;
            }
        }

        /// <summary>
        /// F27: the report housekeeping of one folder Reports\&lt;name&gt; (a SID, checked by the caller) in the service process. The folder is
        /// opened relative to a handle of Reports of its own (OpenReportRoot, closed right after) and used only when that handle is a real
        /// folder of a trusted owner. Every file named like a report (DeviceLogs-*.txt or .zip) whose last write time is before cutoff is
        /// opened relative to the folder, judged again on that handle and deleted through it; then the folder itself, through its handle,
        /// when it is empty. Links, folders and read-only files stay (DeleteFile did not delete a read-only report before either), and so
        /// does an entry in use: a sharing violation, or an oplock of another handle that the open would have to break
        /// (FILE_COMPLETE_IF_OPLOCKED). A user can still make an open or a delete in the own folder wait for good (a read-handle oplock
        /// that is never acknowledged): the caller runs this on a thread of its own with a time limit. Returns the number of deleted files.
        /// </summary>
        internal static int CleanReportFolder(string root, string name, DateTime cutoff, HashSet<string> trusted)
        {
            Entry entry = new Entry { Name = name, Attributes = FILE_ATTRIBUTE_DIRECTORY };
            string path;
            bool listable, redirected;
            int error;
            // DELETE only to remove the folder when it is empty. A folder that another handle holds without share-delete (a console window
            // in it) is opened again without it: its old reports still go and the folder stays, as before.
            bool canDelete = true;
            SafeFileHandle opened;
            using (SafeFileHandle rootHandle = OpenReportRoot(root, trusted))
            {
                if (rootHandle == null) return 0;
                opened = OpenChild(rootHandle, root, entry, DELETE | READ_CONTROL | FILE_READ_ATTRIBUTES, out path, out listable, out redirected, out error, FILE_COMPLETE_IF_OPLOCKED);
                if (opened.IsInvalid && !redirected && error == ERROR_SHARING_VIOLATION)
                {
                    opened.Dispose();
                    canDelete = false;
                    opened = OpenChild(rootHandle, root, entry, READ_CONTROL | FILE_READ_ATTRIBUTES, out path, out listable, out redirected, out error, FILE_COMPLETE_IF_OPLOCKED);
                }
            }
            int removed = 0;
            using (SafeFileHandle folder = opened)
            {
                uint attributes;
                string owner;
                if (folder.IsInvalid || !GetAttributes(folder, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0 ||
                    (owner = GetOwnerSid(folder)) == null || !trusted.Contains(owner)) return 0;
                List<Entry> children = new List<Entry>();
                int listError;
                if (!ListChildren(folder, children, out listError)) return 0;
                long cutoffTime = cutoff.ToFileTimeUtc();
                foreach (Entry child in children)
                {
                    if (!IsReportFileName(child.Name) || (child.Attributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) != 0) continue;
                    string childPath;
                    bool childListable, childRedirected;
                    int childError;
                    using (SafeFileHandle file = OpenChild(folder, path, child, DELETE | FILE_READ_ATTRIBUTES, out childPath, out childListable, out childRedirected, out childError, FILE_COMPLETE_IF_OPLOCKED))
                    {
                        // Judged again on the handle that deletes: the entry may have been replaced after the listing.
                        FILE_BASIC_INFO info;
                        if (file.IsInvalid || !GetFileInformationByHandleEx(file, FileBasicInfo, out info, (uint)Marshal.SizeOf(typeof(FILE_BASIC_INFO)))) continue;
                        if ((info.FileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_READONLY)) != 0) continue;
                        if (info.LastWriteTime < 0 || info.LastWriteTime >= cutoffTime) continue;
                        int deleteError;
                        if (DeleteByHandle(file, out deleteError)) removed++;
                    }
                }
                // Fails with ERROR_DIR_NOT_EMPTY while the folder still has an entry: it then stays.
                int folderError;
                if (canDelete && (attributes & FILE_ATTRIBUTE_READONLY) == 0) DeleteByHandle(folder, out folderError);
            }
            return removed;
        }

        /// <summary>The fixed folders of /cleanold:, resolved through known folders of Windows (never from an argument, an
        /// environment variable or the registry). Content\Incoming, Content\Staging and IMECache: Microsoft Learn, "Understanding
        /// the flow behind deployment, delivery, and processing of a Win32 application through Intune". null for an unknown key.</summary>
        internal static string CleanOldRoot(string key)
        {
            string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
            string ime = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), "Microsoft Intune Management Extension", "Content");
            switch (key)
            {
                case "WindowsTemp": return string.IsNullOrEmpty(windows) ? null : Path.Combine(windows, "Temp");
                case "ImeIncoming": return Path.Combine(ime, "Incoming");
                case "ImeStaging": return Path.Combine(ime, "Staging");
                case "ImeCache": return string.IsNullOrEmpty(windows) ? null : Path.Combine(windows, "IMECache");
                default: return null;
            }
        }

        /// <summary>/cleanold:&lt;key&gt; /minage:&lt;days&gt;: deletes entries older than the given number of days below one fixed
        /// folder (CleanOldRoot). /cleanoldpath:&lt;absolute path&gt; does the same below any local folder for the tests and is
        /// refused when the process runs as SYSTEM, so the service account only ever cleans the fixed folders. A missing folder
        /// is not an error. Prints SELFX-CLEANOLD-OK removed=&lt;n&gt; kept=&lt;n&gt; bytes=&lt;n&gt;. Exit 0 = done (entries in use and
        /// entries for which no time was left are kept), 1 = the folder is a link, lies behind a link or is not a folder, 2 = invalid arguments.</summary>
        public static int RunCleanOld(string key, string testPath, string minAge)
        {
            int days;
            if (string.IsNullOrEmpty(minAge) || !Regex.IsMatch(minAge, @"^[0-9]{1,3}\z") || !int.TryParse(minAge, NumberStyles.None, CultureInfo.InvariantCulture, out days) ||
                days < CleanOldMinDays || days > CleanOldMaxDays)
            {
                Console.WriteLine("SELFX-CLEANOLD-ERROR: /minage: must be a number of days from " + CleanOldMinDays + " to " + CleanOldMaxDays + ".");
                return 2;
            }
            string root;
            if (testPath != null)
            {
                if (key != null) { Console.WriteLine("SELFX-CLEANOLD-ERROR: use either /cleanold: or /cleanoldpath:."); return 2; }
                using (WindowsIdentity identity = WindowsIdentity.GetCurrent())
                {
                    if (identity.IsSystem) { Console.WriteLine("SELFX-CLEANOLD-ERROR: /cleanoldpath: is refused for SYSTEM."); return 2; }
                }
                root = FullPathOrNull(testPath);
            }
            else root = key == null ? null : CleanOldRoot(key);
            if (root == null) { Console.WriteLine("SELFX-CLEANOLD-ERROR: unknown folder."); return 2; }
            root = Path.GetFullPath(root).TrimEnd('\\');

            OldResult result = new OldResult();
            try
            {
                // Any user can hold Windows\Temp for a moment without share-read: tried again for some seconds, then named in the output.
                SafeFileHandle opened = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY);
                int error = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                for (int attempt = 1; error == ERROR_SHARING_VIOLATION && attempt < CleanOldRootAttempts; attempt++)
                {
                    opened.Dispose();
                    Thread.Sleep(CleanOldRootRetryMs);
                    opened = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY);
                    error = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                }
                using (SafeFileHandle handle = opened)
                {
                    uint attributes;
                    if (handle.IsInvalid)
                    {
                        if (error == ERROR_SHARING_VIOLATION) { Console.WriteLine("SELFX-CLEANOLD-ERROR: another program holds the folder open and does not share it; nothing was deleted."); return 1; }
                        if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) { Console.WriteLine("SELFX-CLEANOLD-OK removed=0 kept=0 bytes=0"); return 0; }
                        Console.WriteLine("SELFX-CLEANOLD-ERROR: the folder cannot be opened (Windows error " + error + ").");
                        return 1;
                    }
                    if (!PathMatches(handle, root)) { Console.WriteLine("SELFX-CLEANOLD-ERROR: a link lies in the path of the folder."); return 1; }
                    if (!GetAttributes(handle, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0)
                    {
                        Console.WriteLine("SELFX-CLEANOLD-ERROR: the folder is not a real folder.");
                        return 1;
                    }
                    // The root stays open (no share-delete) until the end, so it cannot be renamed or replaced by a link meanwhile.
                    CleanOld(handle, root, DateTime.UtcNow.AddDays(-days), 0, result);
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine("SELFX-CLEANOLD-ERROR: " + ex.GetType().Name);
                return 1;
            }
            Console.WriteLine(string.Format(CultureInfo.InvariantCulture, "SELFX-CLEANOLD-OK removed={0} kept={1} bytes={2}", result.Removed, result.Kept, result.Bytes));
            return 0;
        }

        sealed class SpoolResult
        {
            public int Removed;
            public int Failed;
            public int Skipped;
        }

        // A file of a waiting print job by its name: *.SPL or *.SHD.
        static bool IsSpoolFileName(string name)
        {
            return name.EndsWith(SpoolDataExtension, StringComparison.OrdinalIgnoreCase) || name.EndsWith(SpoolShadowExtension, StringComparison.OrdinalIgnoreCase);
        }

        // Deletes the files *.SPL and *.SHD directly in the (open) folder. Folders, links and every other file are left alone and only
        // counted: the spool folder is treated as if users could create entries in it. No file is opened for reading. The folder is listed once, so a user who
        // keeps adding files cannot keep the helper busy. folder is a handle of folderPath with FILE_LIST_DIRECTORY.
        static bool CleanSpool(SafeFileHandle folder, string folderPath, SpoolResult result, out int listError)
        {
            Stopwatch watch = Stopwatch.StartNew();
            List<Entry> children = new List<Entry>();
            if (!ListChildren(folder, children, out listError)) return false;
            foreach (Entry entry in children)
            {
                if (!IsSpoolFileName(entry.Name) || (entry.Attributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) != 0) { result.Skipped++; continue; }
                if (watch.Elapsed.TotalSeconds >= CleanSpoolMaxSeconds) { result.Failed++; continue; }
                string child;
                bool listable, redirected;
                int error;
                using (SafeFileHandle handle = OpenChild(folder, folderPath, entry, DELETE | FILE_READ_ATTRIBUTES, out child, out listable, out redirected, out error, FILE_COMPLETE_IF_OPLOCKED))
                {
                    if (redirected) { result.Failed++; continue; }
                    if (handle.IsInvalid)
                    {
                        if (error != ERROR_FILE_NOT_FOUND && error != ERROR_PATH_NOT_FOUND) result.Failed++;
                        continue;
                    }
                    // Judged again on the handle that deletes: the entry may have been replaced after the listing.
                    uint attributes;
                    if (!GetAttributes(handle, out attributes)) { result.Failed++; continue; }
                    if ((attributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) != 0) { result.Skipped++; continue; }
                    int deleteError;
                    if (DeleteByHandle(handle, out deleteError)) result.Removed++;
                    else result.Failed++;
                }
            }
            return true;
        }

        /// <summary>/cleanspool (SelfX_Printer_ClearQueue.ps1): deletes the files of the waiting print jobs (*.SPL, *.SHD) directly in
        /// System32\spool\PRINTERS, never in another folder and only while the service Spooler is stopped. The folder comes from Windows
        /// (never from an argument, an environment variable or the registry). /cleanspoolpath:&lt;absolute path&gt; does the same in any
        /// local folder for the tests, without a look at the service, and is refused when the process runs as SYSTEM. A missing folder
        /// is not an error. The output has only numbers, never a file name. Prints SELFX-CLEANSPOOL-OK removed=&lt;n&gt; failed=&lt;n&gt;
        /// skipped=&lt;n&gt; (failed: in use or denied; skipped: folders, links and other files). Exit 0 = done (look at failed), 1 = the
        /// folder is a link, lies behind a link, is not a folder or cannot be read: nothing was deleted, 2 = invalid arguments,
        /// 3 = the service is not stopped: nothing was deleted.</summary>
        public static int RunCleanSpool(string[] args)
        {
            const string testPrefix = "/cleanspoolpath:";
            if (args.Length != 1) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: exactly one argument is allowed."); return 2; }
            string root;
            if (args[0].StartsWith(testPrefix, StringComparison.OrdinalIgnoreCase))
            {
                using (WindowsIdentity identity = WindowsIdentity.GetCurrent())
                {
                    if (identity.IsSystem) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: /cleanspoolpath: is refused for SYSTEM."); return 2; }
                }
                root = FullPathOrNull(args[0].Substring(testPrefix.Length));
                if (root == null) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: invalid folder."); return 2; }
            }
            else if (args[0].Equals("/cleanspool", StringComparison.OrdinalIgnoreCase))
            {
                string system = Environment.SystemDirectory;
                if (string.IsNullOrEmpty(system)) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the system folder is unknown."); return 1; }
                root = Path.Combine(system, "spool", "PRINTERS");
                try
                {
                    using (ServiceController spooler = new ServiceController(SpoolerServiceName))
                    {
                        if (spooler.Status != ServiceControllerStatus.Stopped) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the print service is not stopped."); return 3; }
                    }
                }
                catch (Exception ex)
                {
                    // State unknown: nothing is deleted.
                    Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the state of the print service cannot be read (" + ex.GetType().Name + ").");
                    return 3;
                }
            }
            else { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: unknown argument."); return 2; }

            SpoolResult result = new SpoolResult();
            try
            {
                using (SafeFileHandle handle = Open(root, FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                {
                    uint attributes;
                    if (handle.IsInvalid)
                    {
                        int error = Marshal.GetLastWin32Error();
                        if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) { Console.WriteLine("SELFX-CLEANSPOOL-OK removed=0 failed=0 skipped=0"); return 0; }
                        Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the folder cannot be opened (Windows error " + error + ").");
                        return 1;
                    }
                    if (!PathMatches(handle, root)) { Console.WriteLine("SELFX-CLEANSPOOL-ERROR: a link lies in the path of the folder."); return 1; }
                    if (!GetAttributes(handle, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0)
                    {
                        Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the folder is not a real folder.");
                        return 1;
                    }
                    // The folder stays open (no share-delete) until the end, so it cannot be renamed or replaced meanwhile.
                    int listError;
                    if (!CleanSpool(handle, root, result, out listError))
                    {
                        Console.WriteLine("SELFX-CLEANSPOOL-ERROR: the folder cannot be listed (Windows error " + listError + ").");
                        return 1;
                    }
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine("SELFX-CLEANSPOOL-ERROR: " + ex.GetType().Name);
                return 1;
            }
            Console.WriteLine(string.Format(CultureInfo.InvariantCulture, "SELFX-CLEANSPOOL-OK removed={0} failed={1} skipped={2}", result.Removed, result.Failed, result.Skipped));
            return 0;
        }

        static string FullPathOrNull(string path)
        {
            if (string.IsNullOrWhiteSpace(path) || path.StartsWith(@"\\", StringComparison.Ordinal) || !Path.IsPathRooted(path)) return null;
            string full = Path.GetFullPath(path).TrimEnd('\\');
            return full.Length > 3 ? full : null;
        }

        // F1: the final owner and rules of the data folder, the same as the icacls calls of Install.ps1 before (/setowner *S-1-5-32-544,
        // /inheritance:r /grant:r *S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F): owner Administrators, rules not inherited, SYSTEM and
        // Administrators full control on the folder, its folders and files. By SID. As SID, ACL and whole security descriptor.
        static void DataFolderSecurity(out byte[] owner, out byte[] dacl, out byte[] descriptor)
        {
            SecurityIdentifier administrators = new SecurityIdentifier("S-1-5-32-544");
            RawAcl acl = new RawAcl(GenericAcl.AclRevision, 2);
            acl.InsertAce(0, new CommonAce(AceFlags.ObjectInherit | AceFlags.ContainerInherit, AceQualifier.AccessAllowed, FILE_ALL_ACCESS, new SecurityIdentifier("S-1-5-18"), false, null));
            acl.InsertAce(1, new CommonAce(AceFlags.ObjectInherit | AceFlags.ContainerInherit, AceQualifier.AccessAllowed, FILE_ALL_ACCESS, administrators, false, null));
            owner = new byte[administrators.BinaryLength];
            administrators.GetBinaryForm(owner, 0);
            dacl = new byte[acl.BinaryLength];
            acl.GetBinaryForm(dacl, 0);
            RawSecurityDescriptor security = new RawSecurityDescriptor(ControlFlags.DiscretionaryAclPresent | ControlFlags.DiscretionaryAclProtected, administrators, null, null, acl);
            descriptor = new byte[security.BinaryLength];
            security.GetBinaryForm(descriptor, 0);
        }

        // Creates the folder with its final security descriptor in one call (CreateDirectory with SECURITY_ATTRIBUTES): there is no
        // moment in which it inherits the rules of ProgramData (users may create entries there). Returns 0 or the Windows error.
        static int CreateProtectedFolder(string full, byte[] descriptor)
        {
            GCHandle pinned = GCHandle.Alloc(descriptor, GCHandleType.Pinned);
            try
            {
                SECURITY_ATTRIBUTES security = new SECURITY_ATTRIBUTES { Length = Marshal.SizeOf(typeof(SECURITY_ATTRIBUTES)), SecurityDescriptor = pinned.AddrOfPinnedObject(), InheritHandle = 0 };
                return CreateDirectoryW(Extended(full), ref security) ? 0 : Marshal.GetLastWin32Error();
            }
            finally { pinned.Free(); }
        }

        // F12: creates the folder with the owner and rules of the data folder when it is missing; an existing folder stays as it is (the
        // caller checks it). The folder above it must exist.
        internal static void EnsureProtectedFolder(string path)
        {
            string full = Path.GetFullPath(path).TrimEnd('\\');
            if (Directory.Exists(full)) return;
            byte[] owner, dacl, descriptor;
            DataFolderSecurity(out owner, out dacl, out descriptor);
            int error = CreateProtectedFolder(full, descriptor);
            if (error != 0 && !Directory.Exists(full)) throw new IOException("The folder could not be created (Windows error " + error + ").");
        }

        // F1: null when the folder behind the handle belongs to a trusted owner and its rules give no other SID a right to change it
        // (add, write, delete, change rules or owner). Every allow rule counts, also one that only applies to the entries below the folder:
        // it would let that account change them. Owner and rules come from one read of the handle, never from the path.
        static string DataFolderProblem(SafeFileHandle handle, HashSet<string> trusted) { return DaclProblem(handle, trusted, DataChangeRights); }

        // F25: true when owner and rules could be read and an account that is not trusted owns the folder or holds any allow rule on it
        // (also only to read it, as the user of Reports\<SID>). Only an account that may open a folder can hold it open; a folder held
        // without sharing that only trusted accounts may open stays an error. Rules that cannot be read count as false (strict).
        static bool OthersCanOpen(SafeFileHandle folder, HashSet<string> trusted)
        {
            string problem = DaclProblem(folder, trusted, -1);
            return problem != null && (problem.StartsWith("can be changed by ", StringComparison.Ordinal) || problem == "is owned by an account that is not trusted");
        }

        // The reason why a folder is not protected, or null: owner not trusted, no rules, a rule of an unknown kind, or an allow rule of
        // an account that is not trusted with one of the rights in mask.
        static string DaclProblem(SafeFileHandle handle, HashSet<string> trusted, int mask)
        {
            IntPtr owner, group, dacl, sacl, descriptor;
            if (GetSecurityInfo(handle, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION, out owner, out group, out dacl, out sacl, out descriptor) != 0)
                return "has an owner and rules that cannot be read";
            try
            {
                if (owner == IntPtr.Zero || !trusted.Contains(new SecurityIdentifier(owner).Value)) return "is owned by an account that is not trusted";
                if (dacl == IntPtr.Zero) return "has no rules (everyone may change it)";
                // ACL header: revision (1 byte), padding (1 byte), size of the whole ACL in bytes (2 bytes).
                byte[] bytes = new byte[(ushort)Marshal.ReadInt16(dacl, 2)];
                Marshal.Copy(dacl, bytes, 0, bytes.Length);
                foreach (GenericAce ace in new RawAcl(bytes, 0))
                {
                    QualifiedAce rule = ace as QualifiedAce;
                    if (rule == null) return "has a rule of an unknown kind";
                    if (rule.AceQualifier != AceQualifier.AccessAllowed || (rule.AccessMask & mask) == 0) continue;
                    if (!trusted.Contains(rule.SecurityIdentifier.Value)) return "can be changed by " + rule.SecurityIdentifier.Value;
                }
                return null;
            }
            finally { if (descriptor != IntPtr.Zero) LocalFree(descriptor); }
        }

        /// <summary>
        /// F1, /securedata: (Install.ps1, ProgramData\SelfXService): the data folder gets its final owner and rules before anything below it is
        /// cleaned. Every decision is taken on ONE handle that does not follow a link (FILE_FLAG_OPEN_REPARSE_POINT) and is held without
        /// share-delete, so the folder cannot be renamed or replaced between the check, the lock and the clean-up; the path is never looked
        /// at a second time:
        ///   - kept: a real folder whose owner is trusted and whose rules let only trusted SIDs change it (for the folder itself SYSTEM and
        ///     Administrators always count as trusted: they hold it in the end anyway). Owner and rules are set on that handle first, then
        ///     links and entries of other owners below it are deleted (CleanFolder, through the same handle, with the list of the caller).
        ///   - replaced: a link, a file, a folder of another owner or a folder that another account may change. Such an account can hold a
        ///     handle on it that new rules do not take back, so it is deleted through the same handle (a link itself, never its target) and
        ///     created again. When another handle denies the delete (no share-delete), it cannot be replaced: error, nothing changed.
        ///   - missing: created in one call with its final owner and rules (CreateProtectedFolder), then opened and judged like above.
        /// Returns null when the folder is ready, otherwise the reason.
        /// </summary>
        static string SecureData(string full, HashSet<string> trusted, string skip, Result result)
        {
            byte[] owner, dacl, descriptor;
            DataFolderSecurity(out owner, out dacl, out descriptor);
            // The folder itself may also belong to and be changed by the SIDs of its final rules (SYSTEM, Administrators); the list of
            // the caller decides about the entries below it.
            HashSet<string> rootTrusted = new HashSet<string>(trusted, StringComparer.OrdinalIgnoreCase) { "S-1-5-18", "S-1-5-32-544" };
            const uint keepAccess = READ_CONTROL | WRITE_DAC | WRITE_OWNER | FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY;
            for (int attempt = 0; attempt < SecureDataAttempts; attempt++)
            {
                bool canReplace = true, readable = true;
                SafeFileHandle opened = Open(full, DELETE | keepAccess);
                int error = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                if (error == ERROR_SHARING_VIOLATION)
                {
                    // Another handle without share-delete (also a console window in the folder): the folder can be kept, not replaced.
                    opened.Dispose();
                    canReplace = false;
                    opened = Open(full, keepAccess);
                    error = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                }
                else if (error == ERROR_ACCESS_DENIED)
                {
                    // Rules that deny SYSTEM to read or change it (only another owner sets such rules): it is replaced. DELETE and
                    // FILE_READ_ATTRIBUTES come from the rights on the folder above (FILE_DELETE_CHILD, FILE_LIST_DIRECTORY).
                    opened.Dispose();
                    readable = false;
                    opened = Open(full, DELETE | FILE_READ_ATTRIBUTES);
                    error = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                }
                using (SafeFileHandle handle = opened)
                {
                    if (handle.IsInvalid)
                    {
                        if (error != ERROR_FILE_NOT_FOUND) return full + " cannot be opened (Windows error " + error + ")";
                        int createError = CreateProtectedFolder(full, descriptor);
                        if (createError != 0 && createError != ERROR_ALREADY_EXISTS) return full + " cannot be created (Windows error " + createError + ")";
                        // Created, or created by another account meanwhile: opened and judged in the next round.
                        continue;
                    }
                    if (!PathMatches(handle, full)) return "a link lies in the path of " + full;
                    uint attributes;
                    if (!GetAttributes(handle, out attributes)) return full + " cannot be read (Windows error " + Marshal.GetLastWin32Error() + ")";
                    bool isFolder = (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0 && (attributes & FILE_ATTRIBUTE_REPARSE_POINT) == 0;
                    string problem = !isFolder ? "is a link or a file" : !readable ? "cannot be read by this account" : DataFolderProblem(handle, rootTrusted);
                    if (problem == null)
                    {
                        uint setError = SetSecurityInfo(handle, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION | PROTECTED_DACL_SECURITY_INFORMATION, owner, IntPtr.Zero, dacl, IntPtr.Zero);
                        if (setError != 0) return "owner and rules of " + full + " cannot be set (Windows error " + setError + ")";
                        CleanFolder(handle, full, trusted, skip, result);
                        return null;
                    }
                    if (!canReplace) return full + " " + problem + " and is in use: it cannot be replaced";
                    RemoveOpen(handle, isFolder && readable ? handle : null, full, result);
                    if (result.Failed > 0) return full + " " + problem + " and cannot be removed completely";
                }
            }
            return full + " could not be prepared: another account created it again after every delete";
        }

        /// <summary>mode "removetree": delete the path itself and everything below it; mode "cleandata": delete links and
        /// foreign-owned entries below the path (the path itself is kept); mode "securedata": the same below a data folder that is first
        /// made a real folder with its final owner and rules (SecureData). Returns 0 only when everything worked.</summary>
        public static int Run(string mode, string path, string trustedSids, string skipRelative)
        {
            string full = FullPathOrNull(path);
            if (full == null) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: the path must be an absolute local path."); return 2; }
            Result result = new Result();
            // F24: the watchdog ends the process even while the main thread waits in an open or a delete (Environment.Exit does not wait
            // for that thread). Nothing is half done in a way that a user could use: every step works on a handle, and the next run starts
            // again from the beginning.
            using Timer watchdog = new Timer(_ =>
            {
                try { Console.WriteLine("SELFX-SAFEDELETE-TIMEOUT"); Console.Out.Flush(); }
                finally { Environment.Exit(SafeDeleteTimeoutExitCode); }
            }, null, SafeDeleteTimeLimitSeconds * 1000, Timeout.Infinite);
            try
            {
                if (mode == "removetree")
                {
                    // The root is opened with FILE_LIST_DIRECTORY, so a folder can be listed through this handle. A file that denies
                    // reading (sharing or rights) is opened again without it, as before: it is then deleted itself, a folder is not entered.
                    bool listable = true;
                    SafeFileHandle opened = Open(full, DELETE | FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY);
                    int firstError = opened.IsInvalid ? Marshal.GetLastWin32Error() : 0;
                    if (firstError == ERROR_SHARING_VIOLATION || firstError == ERROR_ACCESS_DENIED)
                    {
                        opened.Dispose();
                        listable = false;
                        opened = Open(full, DELETE | FILE_READ_ATTRIBUTES);
                    }
                    using (SafeFileHandle handle = opened)
                    {
                        if (handle.IsInvalid)
                        {
                            int error = listable ? firstError : Marshal.GetLastWin32Error();
                            if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) { Console.WriteLine("SELFX-SAFEDELETE-OK"); return 0; }
                            result.Fail(full, error);
                        }
                        else if (!PathMatches(handle, full)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: a link lies in the path of " + full); return 1; }
                        else RemoveOpen(handle, listable ? handle : null, full, result);
                    }
                }
                else
                {
                    HashSet<string> trusted = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                    foreach (string sid in (trustedSids ?? "").Split(new char[] { ';' }, StringSplitOptions.RemoveEmptyEntries))
                    {
                        if (!Regex.IsMatch(sid, @"^S-1-[0-9]+(-[0-9]+)+\z")) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: invalid SID in /trusted:."); return 2; }
                        trusted.Add(sid);
                    }
                    string skip = null;
                    if (!string.IsNullOrEmpty(skipRelative))
                    {
                        if (skipRelative.Contains("..") || Path.IsPathRooted(skipRelative)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: invalid /skip:."); return 2; }
                        skip = Path.GetFullPath(Path.Combine(full, skipRelative)).TrimEnd('\\');
                    }
                    if (mode == "securedata")
                    {
                        // Without a trusted owner every data folder would be replaced (deleted) at every installation.
                        if (trusted.Count == 0) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: /securedata: needs /trusted:."); return 2; }
                        string problem = SecureData(full, trusted, skip, result);
                        if (problem != null)
                        {
                            foreach (string message in result.Messages) Console.WriteLine(message);
                            Console.WriteLine("SELFX-SAFEDELETE-ERROR: " + problem);
                            return 1;
                        }
                    }
                    else using (SafeFileHandle handle = Open(full, READ_CONTROL | FILE_READ_ATTRIBUTES | FILE_LIST_DIRECTORY))
                    {
                        uint attributes;
                        if (handle.IsInvalid) { result.Fail(full, Marshal.GetLastWin32Error()); }
                        else if (!PathMatches(handle, full)) { Console.WriteLine("SELFX-SAFEDELETE-ERROR: a link lies in the path of " + full); return 1; }
                        else if (!GetAttributes(handle, out attributes) || (attributes & FILE_ATTRIBUTE_DIRECTORY) == 0 || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0)
                        {
                            Console.WriteLine("SELFX-SAFEDELETE-ERROR: " + full + " is not a real folder.");
                            return 1;
                        }
                        else CleanFolder(handle, full, trusted, skip, result);
                    }
                }
            }
            catch (Exception ex)
            {
                Console.WriteLine("SELFX-SAFEDELETE-ERROR: " + ex.GetType().Name);
                return 1;
            }
            foreach (string message in result.Messages) Console.WriteLine(message);
            if (result.Failed > 0) { Console.WriteLine("SELFX-SAFEDELETE-FAILED: " + result.Failed); return 1; }
            Console.WriteLine("SELFX-SAFEDELETE-OK");
            return 0;
        }
    }
}
