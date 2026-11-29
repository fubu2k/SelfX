/*
.SYNOPSIS
    SelfXSearch.dll - reads the state of the Windows Search catalog and rebuilds it on request (PowerShell 7, SYSTEM context).
.DESCRIPTION
    The row "Windows search" of the device status (HealthStatus.ps1, run as SYSTEM by the service) needs the state of the catalog
    "SystemIndex" of the Windows Search service: status, reason of a pause, number of indexed items and the queues. Its repair
    (Scripts_to_run\SelfX_Search_ResetIndex.ps1, run as SYSTEM by the service after the user confirmed it) rebuilds that catalog.
    The Search API offers both only through COM interfaces on IUnknown (searchapi.h), which PowerShell cannot call late-bound and
    which SelfX must not compile on the device (no Add-Type). This library does these two things and nothing else.

    GetCatalogState     CSearchManager -> ISearchManager::GetCatalog("SystemIndex") -> ISearchCatalogManager::GetCatalogStatus,
                        NumberOfItems and NumberOfItemsToIndex. Returns a SearchCatalogState with the HRESULT of the first call that
                        failed (0 = S_OK). Never throws. The calls go to the Search service in another process and have no timeout
                        of their own; they run on a worker thread, and after ReadTimeoutMs (15 s) the result is ERROR_TIMEOUT, so a
                        hung indexer cannot hold up the other rows of the health collection. While a timed-out read is still
                        running, the next call returns ERROR_TIMEOUT at once and starts no second thread.
    ResetCatalog        CSearchManager -> ISearchManager::GetCatalog("SystemIndex") -> ISearchCatalogManager::Reset: the Search
                        service rebuilds the databases of the catalog and indexes everything again (the same as "Rebuild" in the
                        indexing options). Needs administrator rights (Microsoft Learn, "Interfaces for managing the index"); SelfX
                        calls it as SYSTEM only. Returns the HRESULT (0 = S_OK). Never throws. Runs on a worker thread like the
                        read; after ResetTimeoutMs (60 s) the result is ERROR_TIMEOUT. While a timed-out reset or read is still
                        running, the call returns ERROR_TIMEOUT at once and starts no second thread. The library never calls
                        Reset by itself and never twice for one call.
    VerifySlotLayout    Checks the declared COM interfaces against the vtable order of searchapi.h (see below). Returns the
                        differences; an empty array = in order.
    CheckInterfaceSlots The check itself, for one interface and a list of names; public so that a test can show that a shifted
                        order is detected.

    Why the slot check matters: in the vtable of ISearchCatalogManager the slot of GetCatalogStatus (6) is directly in front of
    the slot of Reset (7), which rebuilds the whole index. A declaration that is shifted by one slot would turn a "read" into a
    rebuild (or a rebuild into a call of another method). Therefore (1) every method that is not used is declared as a placeholder
    "SlotNN_..._NotUsed" and is never called (Reset is the only method in slots 7 to 14 that is called, and only by ResetCatalog),
    (2) the order of all declared methods is compared with the table below through the metadata tokens, and GetCatalogState and
    ResetCatalog make no COM call when it differs, and (3) tools\Build-SelfXBinaries.ps1 and the tests run the same check on the
    built file.

    Slots (after IUnknown, which has slots 0 to 2), from searchapi.h and confirmed on a device:
      ISearchManager         3 GetIndexerVersionStr, 4 GetIndexerVersion, 5 GetParameter, 6 SetParameter, 7 get_ProxyName,
                             8 get_BypassList, 9 SetProxy, 10 GetCatalog
      ISearchCatalogManager  3 get_Name, 4 GetParameter, 5 SetParameter, 6 GetCatalogStatus, 7 Reset, 8 Reindex,
                             9 ReindexMatchingURLs, 10 ReindexSearchRoot, 11 put_ConnectTimeout, 12 get_ConnectTimeout,
                             13 put_DataTimeout, 14 get_DataTimeout, 15 NumberOfItems, 16 NumberOfItemsToIndex
    Values: CatalogStatus 0 IDLE, 1 PAUSED, 2 RECOVERING, 3 FULL_CRAWL, 4 INCREMENTAL_CRAWL, 5 PROCESSING_NOTIFICATIONS,
    6 SHUTTING_DOWN; CatalogPausedReason 0 NONE to 10 UPGRADING. Both are passed on as numbers; the caller decides what an unknown
    value means.

    The library takes no path, no catalog name and no other value from the caller (the catalog name is a constant), starts no
    process, reads and writes no file and no registry value and changes nothing in any service. Only ResetCatalog changes the
    index. The COM objects are released after every call. The Search service is not started by this library (the COM activation of CSearchManager may start it, as any
    program that uses the Search API); SelfX reads the state only when the service WSearch exists and is not disabled
    (HealthStatus.ps1). The library is listed with its SHA256 in Bin\SelfX.Binaries.json and SelfX.Code.json and installed by
    Install.ps1 into the folder Search of the install folder (writable only by administrators); Sources\SelfXSearch.ps1 checks the
    hash before it loads the library. Nothing is compiled on the device.

    Name    : SelfXSearch.cs
    Package : SelfX Service
    Context : Loaded by PowerShell 7 as SYSTEM (health collection and the repair SelfX_Search_ResetIndex.ps1, both started by
              the service)

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (row "Windows search": state of the catalog, read only).
    3.1.0    2026-11-29  fubu2k               COM read on a worker thread with a timeout of 15 s (ERROR_TIMEOUT); no second
                                              thread while a timed-out read is still running.
    3.1.0    2026-11-29  fubu2k               ResetCatalog (ISearchCatalogManager::Reset of "SystemIndex") for the repair of the row
                                              "Windows search": worker thread, timeout 60 s (ERROR_TIMEOUT), no second thread while a
                                              timed-out call still runs; slot 7 is declared as Reset instead of a placeholder.
*/
using System;
using System.Collections.Generic;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Threading;

namespace SelfX
{
    /// <summary>State of the Windows Search catalog. Hresult is 0 when every call succeeded; otherwise the other fields are -1.</summary>
    public sealed class SearchCatalogState
    {
        /// <summary>HRESULT of the first failed call (0 = S_OK).</summary>
        public int Hresult;
        /// <summary>CatalogStatus (0 IDLE ... 6 SHUTTING_DOWN) or -1.</summary>
        public int Status = -1;
        /// <summary>CatalogPausedReason (0 NONE ... 10 UPGRADING) or -1.</summary>
        public int PausedReason = -1;
        /// <summary>Number of items in the catalog or -1.</summary>
        public int ItemCount = -1;
        /// <summary>Items for the next incremental index or -1.</summary>
        public int IncrementalCount = -1;
        /// <summary>Items in the notification queue or -1.</summary>
        public int NotificationQueue = -1;
        /// <summary>Items in the high-priority queue or -1.</summary>
        public int HighPriorityQueue = -1;
    }

    // Windows only: every call goes to the COM server of the Windows Search service.
    [SupportedOSPlatform("windows")]
    public static class SelfXSearch
    {
        // The only catalog this library asks for (a constant, never a value of the caller).
        private const string CatalogName = "SystemIndex";
        // E_FAIL; also used when the slot check fails (no COM call is made then).
        private const int EFail = unchecked((int)0x80004005);
        // HRESULT_FROM_WIN32(ERROR_TIMEOUT): the Search service did not answer within ReadTimeoutMs.
        private const int ETimeout = unchecked((int)0x800705B4);
        // Longest wait for one read. The health collection as a whole has 240 s; one row must not use them up.
        private const int ReadTimeoutMs = 15000;
        // 1 while a read thread runs (also after its timeout). A hung call cannot be cancelled; it must not be joined by more.
        private static int readRunning;
        // Longest wait for the reset. On a device the call returned within seconds (the rebuild itself runs afterwards in the
        // Search service); 60 s leaves room for a busy indexer and keeps the whole repair (read 15 s, reset 60 s, stop and start
        // of WSearch 60 s each) inside the 240 s that Health_Config.xml gives the script.
        private const int ResetTimeoutMs = 60000;
        // 1 while a reset thread runs (also after its timeout): no second reset while one may still be waiting in the service.
        private static int resetRunning;
        // CSearchManager (searchapi.h; also in the registry of Windows).
        private static readonly Guid ClsidSearchManager = new Guid("7D096C5F-AC08-4F1F-BEB7-5C22C517CE39");

        // Interface declarations. Exactly the order of the vtable; [PreserveSig] everywhere. A method that is not used is a
        // placeholder without parameters and is never called.
        [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF69"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface ISearchManager
        {
            [PreserveSig] int Slot03_GetIndexerVersionStr_NotUsed();
            [PreserveSig] int Slot04_GetIndexerVersion_NotUsed();
            [PreserveSig] int Slot05_GetParameter_NotUsed();
            [PreserveSig] int Slot06_SetParameter_NotUsed();
            [PreserveSig] int Slot07_GetProxyName_NotUsed();
            [PreserveSig] int Slot08_GetBypassList_NotUsed();
            [PreserveSig] int Slot09_SetProxy_NotUsed();
            [PreserveSig] int GetCatalog([MarshalAs(UnmanagedType.LPWStr)] string catalogName, [MarshalAs(UnmanagedType.Interface)] out ISearchCatalogManager catalog);
        }

        [ComImport, Guid("AB310581-AC80-11D1-8DF3-00C04FB6EF50"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface ISearchCatalogManager
        {
            [PreserveSig] int Slot03_GetName_NotUsed();
            [PreserveSig] int Slot04_GetParameter_NotUsed();
            [PreserveSig] int Slot05_SetParameter_NotUsed();
            [PreserveSig] int GetCatalogStatus(out int status, out int pausedReason);
            // Slot 7 rebuilds the whole index. Called only by ResetCatalog (HRESULT Reset(void), searchapi.h).
            [PreserveSig] int Reset();
            [PreserveSig] int Slot08_Reindex_NotUsed();
            [PreserveSig] int Slot09_ReindexMatchingUrls_NotUsed();
            [PreserveSig] int Slot10_ReindexSearchRoot_NotUsed();
            [PreserveSig] int Slot11_PutConnectTimeout_NotUsed();
            [PreserveSig] int Slot12_GetConnectTimeout_NotUsed();
            [PreserveSig] int Slot13_PutDataTimeout_NotUsed();
            [PreserveSig] int Slot14_GetDataTimeout_NotUsed();
            [PreserveSig] int NumberOfItems(out int count);
            [PreserveSig] int NumberOfItemsToIndex(out int incrementalCount, out int notificationQueue, out int highPriorityQueue);
        }

        // The expected order of the declared methods, written out again from the table in the header (first slot 3). The check
        // compares the declarations with these lists, so a reordered, inserted or removed declaration is found.
        private static readonly string[] SearchManagerSlots = new string[]
        {
            "Slot03_GetIndexerVersionStr_NotUsed", "Slot04_GetIndexerVersion_NotUsed", "Slot05_GetParameter_NotUsed",
            "Slot06_SetParameter_NotUsed", "Slot07_GetProxyName_NotUsed", "Slot08_GetBypassList_NotUsed",
            "Slot09_SetProxy_NotUsed", "GetCatalog"
        };

        private static readonly string[] SearchCatalogManagerSlots = new string[]
        {
            "Slot03_GetName_NotUsed", "Slot04_GetParameter_NotUsed", "Slot05_SetParameter_NotUsed", "GetCatalogStatus",
            "Reset", "Slot08_Reindex_NotUsed", "Slot09_ReindexMatchingUrls_NotUsed", "Slot10_ReindexSearchRoot_NotUsed",
            "Slot11_PutConnectTimeout_NotUsed", "Slot12_GetConnectTimeout_NotUsed", "Slot13_PutDataTimeout_NotUsed",
            "Slot14_GetDataTimeout_NotUsed", "NumberOfItems", "NumberOfItemsToIndex"
        };

        // The slot numbers the code relies on (checked a second time, independent of the lists above).
        private const int SlotGetCatalog = 10;
        private const int SlotGetCatalogStatus = 6;
        private const int SlotReset = 7;
        private const int SlotNumberOfItems = 15;
        private const int SlotNumberOfItemsToIndex = 16;

        // 0 = not checked yet, 1 = in order, 2 = differs. Set once per process; a change of the declarations needs a new build.
        private static int slotState;

        /// <summary>Compares the declared methods of an interface with the expected names. The methods are taken in the order of
        /// their metadata tokens (the order of the declaration); the first method has the slot firstSlot. Returns one text per
        /// difference; an empty array means the order is as expected. Reads reflection data only.</summary>
        public static string[] CheckInterfaceSlots(Type type, int firstSlot, string[] expectedNames)
        {
            List<string> problems = new List<string>();
            if (type == null || expectedNames == null) { problems.Add("No interface or no list of names was given."); return problems.ToArray(); }
            MethodInfo[] methods = type.GetMethods(BindingFlags.Public | BindingFlags.Instance | BindingFlags.DeclaredOnly);
            Array.Sort(methods, delegate (MethodInfo a, MethodInfo b) { return a.MetadataToken.CompareTo(b.MetadataToken); });
            if (methods.Length != expectedNames.Length)
            {
                problems.Add(type.Name + ": " + methods.Length + " methods declared, " + expectedNames.Length + " expected.");
            }
            int count = Math.Min(methods.Length, expectedNames.Length);
            for (int i = 0; i < count; i++)
            {
                if (!string.Equals(methods[i].Name, expectedNames[i], StringComparison.Ordinal))
                {
                    problems.Add(type.Name + ": slot " + (firstSlot + i) + " is " + methods[i].Name + ", expected " + expectedNames[i] + ".");
                }
            }
            return problems.ToArray();
        }

        /// <summary>Checks both declared interfaces against the vtable order of searchapi.h and the slots the code relies on.
        /// An empty array means everything is in order.</summary>
        public static string[] VerifySlotLayout()
        {
            List<string> problems = new List<string>();
            problems.AddRange(CheckInterfaceSlots(typeof(ISearchManager), 3, SearchManagerSlots));
            problems.AddRange(CheckInterfaceSlots(typeof(ISearchCatalogManager), 3, SearchCatalogManagerSlots));
            // The slots the code relies on, once more by name (a table that is edited together with the declarations must not
            // be able to move them).
            CheckSlot(problems, SearchManagerSlots, 3, "GetCatalog", SlotGetCatalog);
            CheckSlot(problems, SearchCatalogManagerSlots, 3, "GetCatalogStatus", SlotGetCatalogStatus);
            CheckSlot(problems, SearchCatalogManagerSlots, 3, "Reset", SlotReset);
            CheckSlot(problems, SearchCatalogManagerSlots, 3, "NumberOfItems", SlotNumberOfItems);
            CheckSlot(problems, SearchCatalogManagerSlots, 3, "NumberOfItemsToIndex", SlotNumberOfItemsToIndex);
            return problems.ToArray();
        }

        private static void CheckSlot(List<string> problems, string[] names, int firstSlot, string name, int expectedSlot)
        {
            int index = Array.IndexOf(names, name);
            if (index < 0 || firstSlot + index != expectedSlot)
            {
                problems.Add(name + " is not at slot " + expectedSlot + ".");
            }
        }

        private static bool SlotsAreInOrder()
        {
            if (slotState == 0) { slotState = VerifySlotLayout().Length == 0 ? 1 : 2; }
            return slotState == 1;
        }

        /// <summary>Reads the state of the catalog "SystemIndex". Never throws: a failure is the HRESULT in the result and the
        /// other fields stay -1. Makes no COM call when the slot check fails (Hresult = E_FAIL). Waits at most ReadTimeoutMs
        /// (Hresult = ERROR_TIMEOUT after that).</summary>
        public static SearchCatalogState GetCatalogState()
        {
            SearchCatalogState timedOut = new SearchCatalogState();
            timedOut.Hresult = ETimeout;
            if (!SlotsAreInOrder()) { timedOut.Hresult = EFail; return timedOut; }
            // A read that timed out earlier may still hang in the Search service: do not start another one.
            if (Interlocked.CompareExchange(ref readRunning, 1, 0) != 0) { return timedOut; }
            SearchCatalogState result = null;
            Thread worker;
            try
            {
                worker = new Thread(delegate ()
                {
                    try { result = ReadCatalogState(); }
                    finally { Interlocked.Exchange(ref readRunning, 0); }
                });
                // Background thread: a hung call does not keep the process alive. MTA: the COM objects are created, used and
                // released on this thread only; the Search service is an out-of-process server.
                worker.IsBackground = true;
                worker.SetApartmentState(ApartmentState.MTA);
                worker.Start();
            }
            catch (Exception)
            {
                Interlocked.Exchange(ref readRunning, 0);
                timedOut.Hresult = EFail;
                return timedOut;
            }
            if (!worker.Join(ReadTimeoutMs)) { return timedOut; }
            return result ?? timedOut;
        }

        /// <summary>Rebuilds the catalog "SystemIndex" (ISearchCatalogManager::Reset). Returns the HRESULT (0 = S_OK). Never throws.
        /// Makes no COM call when the slot check fails (E_FAIL) or while a read or reset that timed out may still run
        /// (ERROR_TIMEOUT). Waits at most ResetTimeoutMs (ERROR_TIMEOUT after that; the reset may still finish in the service).
        /// The caller (SelfX_Search_ResetIndex.ps1) checks every requirement of the repair before it calls this method.</summary>
        public static int ResetCatalog()
        {
            if (!SlotsAreInOrder()) { return EFail; }
            // A hung read means the Search service does not answer: a reset would hang as well.
            if (Volatile.Read(ref readRunning) != 0) { return ETimeout; }
            // A reset that timed out earlier may still wait in the Search service: do not start another one.
            if (Interlocked.CompareExchange(ref resetRunning, 1, 0) != 0) { return ETimeout; }
            int hresult = ETimeout;
            bool done = false;
            Thread worker;
            try
            {
                worker = new Thread(delegate ()
                {
                    try { hresult = ResetOnWorker(); Volatile.Write(ref done, true); }
                    finally { Interlocked.Exchange(ref resetRunning, 0); }
                });
                // Same thread model as the read: background thread, MTA, the COM objects live on this thread only.
                worker.IsBackground = true;
                worker.SetApartmentState(ApartmentState.MTA);
                worker.Start();
            }
            catch (Exception)
            {
                Interlocked.Exchange(ref resetRunning, 0);
                return EFail;
            }
            if (!worker.Join(ResetTimeoutMs)) { return ETimeout; }
            return Volatile.Read(ref done) ? hresult : EFail;
        }

        // CSearchManager -> GetCatalog("SystemIndex"). The only place that asks for a catalog. Returns the HRESULT; on success the
        // caller releases managerObject and catalog.
        private static int OpenCatalog(out object managerObject, out ISearchCatalogManager catalog)
        {
            managerObject = null;
            catalog = null;
            Type type = Type.GetTypeFromCLSID(ClsidSearchManager, false);
            if (type == null) { return EFail; }
            managerObject = Activator.CreateInstance(type);
            ISearchManager manager = managerObject as ISearchManager;
            if (manager == null) { return EFail; }
            int hr = manager.GetCatalog(CatalogName, out catalog);
            if (hr != 0 || catalog == null) { return hr != 0 ? hr : EFail; }
            return 0;
        }

        // Releases what OpenCatalog created (never throws).
        private static void Release(object managerObject, ISearchCatalogManager catalog)
        {
            try { if (catalog != null) Marshal.ReleaseComObject(catalog); } catch (Exception) { }
            try { if (managerObject != null && Marshal.IsComObject(managerObject)) Marshal.ReleaseComObject(managerObject); } catch (Exception) { }
        }

        // The reset itself (runs on the worker thread of ResetCatalog). One call of Reset, no retry.
        private static int ResetOnWorker()
        {
            object managerObject = null;
            ISearchCatalogManager catalog = null;
            try
            {
                int hr = OpenCatalog(out managerObject, out catalog);
                if (hr != 0) { return hr; }
                return catalog.Reset();
            }
            catch (COMException ex) { return ex.HResult != 0 ? ex.HResult : EFail; }
            catch (UnauthorizedAccessException) { return unchecked((int)0x80070005); }
            catch (Exception) { return EFail; }
            finally { Release(managerObject, catalog); }
        }

        // The read itself (runs on the worker thread of GetCatalogState).
        private static SearchCatalogState ReadCatalogState()
        {
            SearchCatalogState state = new SearchCatalogState();
            object managerObject = null;
            ISearchCatalogManager catalog = null;
            try
            {
                int hr = OpenCatalog(out managerObject, out catalog);
                if (hr != 0) { state.Hresult = hr; return state; }
                int status, reason;
                hr = catalog.GetCatalogStatus(out status, out reason);
                if (hr != 0) { state.Hresult = hr; return state; }
                int items;
                hr = catalog.NumberOfItems(out items);
                if (hr != 0) { state.Hresult = hr; return state; }
                int incremental, notifications, highPriority;
                hr = catalog.NumberOfItemsToIndex(out incremental, out notifications, out highPriority);
                if (hr != 0) { state.Hresult = hr; return state; }
                state.Status = status;
                state.PausedReason = reason;
                state.ItemCount = items;
                state.IncrementalCount = incremental;
                state.NotificationQueue = notifications;
                state.HighPriorityQueue = highPriority;
                state.Hresult = 0;
                return state;
            }
            catch (COMException ex) { state.Hresult = ex.HResult != 0 ? ex.HResult : EFail; return Cleared(state); }
            catch (InvalidCastException) { state.Hresult = EFail; return Cleared(state); }
            catch (UnauthorizedAccessException) { state.Hresult = unchecked((int)0x80070005); return Cleared(state); }
            catch (Exception) { state.Hresult = EFail; return Cleared(state); }
            finally { Release(managerObject, catalog); }
        }

        // After a failure no half-read value stays in the result.
        private static SearchCatalogState Cleared(SearchCatalogState state)
        {
            state.Status = -1; state.PausedReason = -1; state.ItemCount = -1;
            state.IncrementalCount = -1; state.NotificationQueue = -1; state.HighPriorityQueue = -1;
            return state;
        }
    }
}
