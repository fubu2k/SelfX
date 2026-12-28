/*
Summary:
    Part of the service SelfXService.exe: Policies (R4): HKLM\SOFTWARE\Policies\SelfX, blocked actions, the debug mode of the policy.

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
        // --- R4: policies of SelfX (docs\Policies.md). A group policy or Intune writes HKLM\SOFTWARE\Policies\SelfX; the service only reads it. ---
        // The key counts only when it is protected like the trust anchor (IsKeyProtected: the owner and every identity that may change it are
        // SYSTEM or Administrators), and so does its sub key BlockedActions; otherwise no policy applies at all and event 4019 is written once.
        // The service reads only the values below; the window and the status icon read the others (Sources\SelfXPolicy.ps1 holds the one
        // list of all values; Test-Policy.ps1 compares the names and the checks). A policy never adds a script, a path or a catalogue entry:
        // it blocks actions (BlockedActions: RUN and APPRETRY refused for every caller, R35; F20: an Id of a reading before stays blocked
        // while the list is not settled, R41), sets the log retention, the SID in the events,
        // the inventory, the debug mode (same 72-hour limit) and TerminalServer_Health only to Off. A value that is not valid is not used
        // (the file applies) and is logged once without its content.
        const string PolicyKeyPath = @"SOFTWARE\Policies\SelfX";
        const string PolicyBlockedKeyName = "BlockedActions";
        const int MaxPolicyBlockedActions = 200;
        // The text values the service reads are short by their form: TerminalServer_Health (Off) and DebugUntilUtc (20 characters). A longer
        // value is not one of them, so it is refused before any parsing.
        const int MaxPolicyServiceTextLength = 100;
        // The record of the first time of DebugUntilUtc is "value\ntime" (two times of 20 characters); a larger file is not a record.
        const int MaxPolicyDebugRecordBytes = 200;
        // Event of the log SelfX: the policy key or BlockedActions is not protected (one field; a security event like 4018).
        const int EventPolicyUnsafe = 4019;
        static readonly Regex PolicyActionIdPattern = new Regex(@"^[A-Za-z0-9_-]{1,64}\z", RegexOptions.CultureInvariant);
        // The values that the service reads (Service = $true in Sources\SelfXPolicy.ps1; Test-Policy.ps1 compares both lists).
        internal static readonly string[] PolicyServiceValueNames = { "Log_Retention_Days", "EventLog_CallerSid", "TerminalServer_Health", "Health_Inventory", "DebugUntilUtc", "Health_IME", "Health_BitLocker", "Health_Defender" };
        // F22: the checks that an administrator can switch off (policy Health_<Id> = 0 or <Id Enabled="false" /> in Health_Config.xml). A
        // remediation with such an Id is not offered by the window while its check is off, so the service does not start it either.
        internal static readonly string[] HealthSwitchIds = { "IME", "Defender", "BitLocker" };
        // The checks that only the file can switch off (<Id Enabled="false" /> in Health_Config.xml; there is no policy value for them).
        internal static readonly string[] HealthFileSwitchIds = { "SecureBoot" };
        // F22: value of HealthSwitches for a policy value that is set but not a REG_DWORD 0 or 1 (the check counts as off, fail closed).
        const int PolicySwitchInvalid = -2;
        // The first time the service saw DebugUntilUtc of the policy (Cache, SYSTEM and administrators only, text "<value>\n<time>"). A group
        // policy or Intune writes the key again and again, so the last change of the key cannot bound the debug mode as it does for the
        // diagnostics key. Without this record the debug mode of the policy stays off (fail closed).
        const string PolicyDebugStateFileName = "Policy.debug.txt";
        // Tests only (Test-ServicePipe.ps1 sets them through reflection on a test instance): a key below HKCU with the current user as a
        // further writer, and the record of the first time. No request, file or environment variable reaches these fields; null in the service.
        string policyKeyForTest;
        string[] policyWritersForTest;
        string policyDebugStateFileForTest;
        readonly object policyReportLock = new object();
        bool policyUnsafeReported;
        // R4-R7: 4019 was written for the current unprotected state (false again when the event log or its rate limit left it out).
        bool policyUnsafeEventWritten;
        string policyProblemsLogged;
        // R4-R6: the Ids of BlockedActions that no entry of the installed catalog carries, as last logged (null = none).
        string policyUnknownIdsLogged;
        // At most this many unknown Ids are named in one log line ("and <n> more").
        const int MaxPolicyUnknownIdsLogged = 10;
        // R4-R2: the report runs every 15 s; the catalog is read again only when the list or the file changed. The last result belongs to
        // the key (joined list, time of the last write and length of the file); IsBlockedByPolicy never uses it.
        readonly object policyCatalogLock = new object();
        string policyCatalogKey;
        string policyCatalogUnknown;
        // Number of catalog reads of the report (Test-ServicePipe.ps1 only; never read by the service).
        int policyCatalogReadsForTest;
        // F20: group policy applies BlockedActions by deleting every value of the list (**DelVals: the list of SelfX.admx is not additive)
        // and writing the values again. It does so after a change of the policy and, with gpupdate /force, which every user can run, also
        // without one ("Reapplies all policy settings", Microsoft Learn, gpupdate). A reading in between finds the list empty or partly
        // written, the sub key or the key missing, or it fails; before F20 that lifted the block for that moment. So a protected reading
        // is the final state of the list (Settled) only when nothing has changed it for PolicyListSettleSeconds:
        // - BlockedActions is there: its last write time (RegQueryInfoKeyW: "the last time that the key or any of its value entries is
        //   modified", Microsoft Learn), read after its values, is at least the window before the reading.
        // - No sub key BlockedActions, or no policy key: deleting a sub key does not change the last write time of the key above it
        //   (Test-ServicePipe.ps1 shows that), so the time of the registry cannot tell a key that group policy deleted a moment ago. Such a
        //   state is settled only when the readings of the service found it without a break for the window (PolicyTicks, a clock that only
        //   goes forward; the service reads the policy at least every 15 s and with every request); a reading that finds anything else
        //   starts it again. Without the sub key the policy key must also be written at least the window before.
        // A settled reading replaces the Ids that the service keeps; any other reading (written within the window, a last write time in the
        // future, a time that cannot be read, a missing key found for less than the window, a reading that failed) only adds its Ids, and
        // every kept Id still blocks its script (R41). An Id is so held at most while writes go on (gpupdate /force in a loop) plus the
        // window, or while the key cannot be read.
        // Window: the delete and the values of the list (at most MaxPolicyBlockedActions) are written in the same pass of the registry
        // part of group policy, so the list is complete again within that pass, which takes seconds at most even with every policy of a
        // slow device; 60 s is many times that, and it is also the longest time an Id that an administrator removed stays blocked after
        // the device last wrote the list. The time of the registry is the clock of the device (FILETIME, UTC): a last
        // write time in the future (the clock was set back) counts as not settled, so a change of the clock never lifts a block early.
        // Only Ids of a protected reading are kept: no request, user or file adds one, so the hold never blocks anything that the policy
        // did not list, and one user cannot block an action for others with it. An unprotected key blocks nothing (no policy applies).
        const int PolicyListSettleSeconds = 60;
        static readonly TimeSpan PolicyListSettle = TimeSpan.FromSeconds(PolicyListSettleSeconds);
        // Guards policyBlockedSeen and the missing state below.
        readonly object policyBlockedSeenLock = new object();
        // The Ids (without case, ordinal) of the last settled reading and of every reading after it that was not settled.
        readonly HashSet<string> policyBlockedSeen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        // The missing state (NoSubKey or NoKey) that the readings found without a break, and the PolicyTicks() of the first of them (null:
        // the last reading found no missing state).
        PolicyListState policyListMissingState;
        long? policyListMissingSinceTicks;
        // Tests only (Test-ServicePipe.ps1 sets them through reflection on a test instance): replace DateTime.UtcNow and
        // Environment.TickCount64 for Settled; null in the service.
        DateTime? policyClockForTest;
        long? policyTicksForTest;

        /// <summary>F20: where a reading found BlockedActions (ReadPolicy). Failed, the default, also for a reading that failed.</summary>
        enum PolicyListState { Failed, Present, NoSubKey, NoKey }

        /// <summary>The values of the policy that the service uses (ReadPolicy).</summary>
        sealed class PolicySnapshot
        {
            // The key or BlockedActions is not protected: no value applies.
            public bool Unsafe;
            public string Problem;
            // 0 = not set; otherwise 1-3650.
            public int LogRetentionDays;
            // -1 = not set, 0 = False, 1 = True.
            public int EventLogCallerSid = -1;
            public int Inventory = -1;
            public bool TerminalServerHealthOff;
            // null = not set; otherwise a time in the form yyyy-MM-ddTHH:mm:ssZ.
            public string DebugUntil;
            public List<string> Blocked = new List<string>();
            // F22: Health_IME, Health_Defender, Health_BitLocker by the Id of the check: 0 = off, 1 = on, PolicySwitchInvalid = set but not
            // valid; a missing value is not in the list (the file applies).
            public Dictionary<string, int> HealthSwitches = new Dictionary<string, int>(StringComparer.Ordinal);
            // F22: the key exists but could not be read; a switch of a check then counts as off (fail closed).
            public bool ReadFailed;
            // Values that are not used (name and reason, never the value).
            public List<string> Problems = new List<string>();
            // F20: where the reading found BlockedActions, and the last write time (UTC) of BlockedActions (Present, read after its values)
            // or of the policy key (NoSubKey); null when it cannot be read.
            public PolicyListState ListState;
            public DateTime? ListWrittenUtc;
            // F20: set by ReadCurrentPolicy (UpdatePolicyHold): the list of this protected reading is the final state.
            public bool Settled;
        }

        /// <summary>
        /// Reads the policy (64-bit view of the registry). No key: an empty snapshot. A key or a sub key BlockedActions that is not
        /// protected (IsKeyProtected): Unsafe, no value. A value of the wrong type, outside its range or not in the fixed form is not used
        /// (Problems); anything that cannot be read leaves the snapshot empty (fail closed: then the file applies, a policy can only restrict
        /// or set values of the list). hive, subKey and writerSids are parameters for the tests only; the service passes HKLM,
        /// PolicyKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static PolicySnapshot ReadPolicy(RegistryHive hive, string subKey, string[] writerSids)
        {
            PolicySnapshot policy = new PolicySnapshot();
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null)
                    {
                        policy.ListState = PolicyListState.NoKey;
                        return policy;
                    }
                    string problem;
                    if (!IsKeyProtected(key, writerSids, out problem)) return new PolicySnapshot { Unsafe = true, Problem = problem };
                    using (RegistryKey blocked = key.OpenSubKey(PolicyBlockedKeyName, false))
                    {
                        if (blocked != null)
                        {
                            if (!IsKeyProtected(blocked, writerSids, out problem)) return new PolicySnapshot { Unsafe = true, Problem = PolicyBlockedKeyName + ": " + problem };
                            foreach (string name in blocked.GetValueNames())
                            {
                                if (blocked.GetValueKind(name) != RegistryValueKind.String) { policy.Problems.Add(PolicyBlockedKeyName + ": an entry is not a text (REG_SZ)"); continue; }
                                string id = ((blocked.GetValue(name, "", RegistryValueOptions.DoNotExpandEnvironmentNames) as string) ?? "").Trim();
                                if (!PolicyActionIdPattern.IsMatch(id)) { policy.Problems.Add(PolicyBlockedKeyName + ": an entry is not an action Id"); continue; }
                                if (policy.Blocked.Count >= MaxPolicyBlockedActions) { policy.Problems.Add(PolicyBlockedKeyName + ": more than " + MaxPolicyBlockedActions + " entries, the rest is not used"); break; }
                                // Ids without case (ordinal), as the window: D_X and d_x are one entry (the first written form stays).
                                if (!policy.Blocked.Exists(b => string.Equals(b, id, StringComparison.OrdinalIgnoreCase))) policy.Blocked.Add(id);
                            }
                            // F20: after the values, so a change that started before or while they were read is seen as recent.
                            policy.ListState = PolicyListState.Present;
                            policy.ListWrittenUtc = ReadKeyWriteTime(blocked);
                        }
                        else
                        {
                            policy.ListState = PolicyListState.NoSubKey;
                            policy.ListWrittenUtc = ReadKeyWriteTime(key);
                        }
                    }
                    int number;
                    if (TryReadPolicyNumber(key, "Log_Retention_Days", 1, 3650, policy.Problems, out number)) policy.LogRetentionDays = number;
                    if (TryReadPolicyNumber(key, EventCallerSidSetting, 0, 1, policy.Problems, out number)) policy.EventLogCallerSid = number;
                    if (TryReadPolicyNumber(key, "Health_Inventory", 0, 1, policy.Problems, out number)) policy.Inventory = number;
                    foreach (string id in HealthSwitchIds)
                    {
                        int problemsBefore = policy.Problems.Count;
                        if (TryReadPolicyNumber(key, "Health_" + id, 0, 1, policy.Problems, out number)) policy.HealthSwitches[id] = number;
                        else if (policy.Problems.Count > problemsBefore) policy.HealthSwitches[id] = PolicySwitchInvalid;
                    }
                    string text;
                    if (TryReadPolicyText(key, "TerminalServer_Health", policy.Problems, out text))
                    {
                        if (string.Equals(text, "Off", StringComparison.OrdinalIgnoreCase)) policy.TerminalServerHealthOff = true;
                        else policy.Problems.Add("TerminalServer_Health: only Off is accepted");
                    }
                    if (TryReadPolicyText(key, DebugUntilValueName, policy.Problems, out text))
                    {
                        DateTime until;
                        if (DateTime.TryParseExact(text, DebugUntilFormat, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out until)) policy.DebugUntil = text;
                        else policy.Problems.Add(DebugUntilValueName + ": not a time in the form yyyy-MM-ddTHH:mm:ssZ");
                    }
                }
            }
            catch (Exception ex)
            {
                policy = new PolicySnapshot { ReadFailed = true };
                policy.Problems.Add("the key cannot be read (" + ex.GetType().Name + "), no value is used");
            }
            return policy;
        }

        /// <summary>A REG_DWORD value of the policy in min-max; false (and a problem) for another type or range, false without a problem when it is not set.</summary>
        static bool TryReadPolicyNumber(RegistryKey key, string name, int min, int max, List<string> problems, out int value)
        {
            value = 0;
            object raw = key.GetValue(name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
            if (raw == null) return false;
            if (key.GetValueKind(name) != RegistryValueKind.DWord || !(raw is int)) { problems.Add(name + ": not a number (REG_DWORD)"); return false; }
            int number = (int)raw;
            if (number < min || number > max) { problems.Add(name + ": outside " + min + "-" + max); return false; }
            value = number;
            return true;
        }

        /// <summary>A REG_SZ value of the policy (trimmed, without control characters, at most MaxPolicyServiceTextLength characters); false without a problem when it is not set.</summary>
        static bool TryReadPolicyText(RegistryKey key, string name, List<string> problems, out string value)
        {
            value = null;
            object raw = key.GetValue(name, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
            if (raw == null) return false;
            string text = raw as string;
            if (key.GetValueKind(name) != RegistryValueKind.String || text == null) { problems.Add(name + ": not a text (REG_SZ)"); return false; }
            text = text.Trim();
            if (text.Length == 0 || text.Length > MaxPolicyServiceTextLength) { problems.Add(name + ": empty or too long"); return false; }
            foreach (char c in text) { if (char.IsControl(c)) { problems.Add(name + ": contains control characters"); return false; } }
            value = text;
            return true;
        }

        /// <summary>
        /// F20: the last write time (UTC) of the key (RegQueryInfoKeyW on its handle, opened with KEY_READ, which holds KEY_QUERY_VALUE);
        /// null when it cannot be read. A time beyond DateTime.MaxValue counts as DateTime.MaxValue (in the future: not settled).
        /// </summary>
        static DateTime? ReadKeyWriteTime(RegistryKey key)
        {
            long fileTime;
            if (RegQueryInfoKeyW(key.Handle, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero,
                IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, out fileTime) != 0 || fileTime <= 0)
            {
                return null;
            }
            return fileTime >= DateTime.MaxValue.ToFileTimeUtc() ? DateTime.MaxValue : DateTime.FromFileTimeUtc(fileTime);
        }

        /// <summary>
        /// The policy as the service reads it now (the test key while a test sets one). Reports nothing; see ReportPolicy. F20: sets Settled
        /// and keeps the Ids of BlockedActions (UpdatePolicyHold).
        /// </summary>
        PolicySnapshot ReadCurrentPolicy()
        {
            PolicySnapshot policy = policyKeyForTest == null
                ? ReadPolicy(RegistryHive.LocalMachine, PolicyKeyPath, TrustAnchorWriterSids)
                : ReadPolicy(RegistryHive.CurrentUser, policyKeyForTest, policyWritersForTest ?? TrustAnchorWriterSids);
            // F20: both clocks are read after the key, so a write before the reading is never older than it is.
            DateTime now = policyClockForTest ?? DateTime.UtcNow;
            long ticks = PolicyTicks();
            UpdatePolicyHold(policy, now, ticks);
            return policy;
        }

        /// <summary>F20: milliseconds of a clock that only goes forward (Environment.TickCount64), so a change of the time of the device
        /// cannot shorten the time a missing key must be found. The test value while a test sets one.</summary>
        long PolicyTicks()
        {
            return policyTicksForTest ?? Environment.TickCount64;
        }

        /// <summary>
        /// F20: decides whether the list of a protected reading is the final state (Settled, see PolicyListSettleSeconds) and keeps the Ids:
        /// a settled reading replaces the kept Ids with its list (an Id that the administrator removed is no longer held); a protected
        /// reading that is not settled adds its Ids. An unprotected key keeps the Ids (no policy applies; IsHeldByPolicy blocks nothing)
        /// and, like every reading that finds no missing state, ends the missing state.
        /// </summary>
        void UpdatePolicyHold(PolicySnapshot policy, DateTime nowUtc, long ticks)
        {
            bool missing = !policy.Unsafe && (policy.ListState == PolicyListState.NoSubKey || policy.ListState == PolicyListState.NoKey);
            bool writtenBefore = policy.ListWrittenUtc.HasValue && policy.ListWrittenUtc.Value <= nowUtc - PolicyListSettle;
            lock (policyBlockedSeenLock)
            {
                if (!missing) policyListMissingSinceTicks = null;
                else if (policyListMissingSinceTicks == null || policyListMissingState != policy.ListState)
                {
                    policyListMissingState = policy.ListState;
                    policyListMissingSinceTicks = ticks;
                }
                bool missingLongEnough = missing && ticks - policyListMissingSinceTicks.Value >= PolicyListSettleSeconds * 1000L;
                if (policy.Unsafe) return;
                policy.Settled = policy.ListState == PolicyListState.Present ? writtenBefore
                    : policy.ListState == PolicyListState.NoSubKey ? writtenBefore && missingLongEnough
                    : policy.ListState == PolicyListState.NoKey && missingLongEnough;
                if (policy.Settled) policyBlockedSeen.Clear();
                foreach (string id in policy.Blocked) policyBlockedSeen.Add(id);
            }
        }

        /// <summary>
        /// Reports the state of the policy: an unprotected key once (log line and event 4019, again only after it was protected in between;
        /// R4-R7: a 4019 that was not written, because of the rate limit or the event log, is tried again at the next report, the log line
        /// stays once), the values that are not used once per change (one log line, names and reasons only), and (R4-R6) the Ids of
        /// BlockedActions that no entry of the installed catalog carries, once per change of that set (one log line, at most
        /// MaxPolicyUnknownIdsLogged Ids; the Ids match the Id pattern, so they can be logged). The catalog is read only when the list is not
        /// empty, and again only after the list or the file changed (GetPolicyUnknownIds); a catalog that cannot be read gives no line and
        /// no error and is tried again at the next report. Called by RefreshDebugModeOnce (start, requests, every 15 s).
        /// Takes policyReportLock only for the comparison; log lines and events are written after it is released.
        /// </summary>
        void ReportPolicy(PolicySnapshot policy)
        {
            bool reportUnsafe = false, writeUnsafeEvent = false, protectedAgain = false;
            string problems = null;
            string unknown = (!policy.Unsafe && policy.Blocked.Count > 0) ? GetPolicyUnknownIds(policy) : null;
            bool reportUnknown = false;
            lock (policyReportLock)
            {
                if (policy.Unsafe && !policyUnsafeReported) { policyUnsafeReported = true; reportUnsafe = true; }
                else if (!policy.Unsafe && policyUnsafeReported) { policyUnsafeReported = false; policyUnsafeEventWritten = false; protectedAgain = true; }
                if (policy.Unsafe && !policyUnsafeEventWritten) { policyUnsafeEventWritten = true; writeUnsafeEvent = true; }
                string joined = policy.Problems.Count == 0 ? null : string.Join("; ", policy.Problems);
                if (joined != policyProblemsLogged) { policyProblemsLogged = joined; problems = joined; }
                if (unknown != policyUnknownIdsLogged) { policyUnknownIdsLogged = unknown; reportUnknown = unknown != null; }
            }
            // F8: once per change, so always in the audit log (also when a request noticed the change).
            if (reportUnsafe) LogAudit("The policy key HKLM\\" + PolicyKeyPath + " is not used (" + policy.Problem + "); no policy applies.");
            if (writeUnsafeEvent &&
                !SecurityEvent(EventPolicyUnsafe, EventLogEntryType.Warning, "The SelfX policy key HKLM\\" + PolicyKeyPath + " can be changed by an account other than SYSTEM or Administrators; no policy applies. See the SelfX log."))
            {
                // Not written: the next report tries again (only while the key is still unprotected).
                lock (policyReportLock) { policyUnsafeEventWritten = false; }
            }
            if (protectedAgain) LogAudit("The policy key HKLM\\" + PolicyKeyPath + " is protected again.");
            if (problems != null) LogAudit("Policy: values not used: " + problems + ".");
            if (reportUnknown) LogAudit("Policy: BlockedActions names Ids that no entry of the catalog carries (they block nothing): " + unknown + ".");
        }

        /// <summary>
        /// The Ids of BlockedActions that no entry of the installed catalog carries (compared without case), joined for the log, at most
        /// MaxPolicyUnknownIdsLogged and then "and n more"; null when there is none or the catalog cannot be read.
        /// </summary>
        string GetPolicyUnknownIds(PolicySnapshot policy)
        {
            string key = GetPolicyCatalogKey(policy);
            lock (policyCatalogLock)
            {
                if (key != null && key == policyCatalogKey) return policyCatalogUnknown;
            }
            Interlocked.Increment(ref policyCatalogReadsForTest);
            XmlDocument catalog = LoadCatalogForPolicy();
            if (catalog == null)
            {
                // Not kept: the next report tries again.
                lock (policyCatalogLock) { policyCatalogKey = null; policyCatalogUnknown = null; }
                return null;
            }
            string result = FindPolicyUnknownIds(policy, catalog);
            lock (policyCatalogLock) { policyCatalogKey = key; policyCatalogUnknown = result; }
            return result;
        }

        /// <summary>
        /// Key of the last result of GetPolicyUnknownIds: the joined list and the time of the last write and the length of the catalog, both
        /// from one read of the file attributes (FileInfo). Null when the file cannot be read; then nothing is kept.
        /// </summary>
        string GetPolicyCatalogKey(PolicySnapshot policy)
        {
            try
            {
                FileInfo file = new FileInfo(catalogPath);
                if (!file.Exists) return null;
                return string.Join("\n", policy.Blocked) + "|" + file.LastWriteTimeUtc.Ticks.ToString(CultureInfo.InvariantCulture) + "|" +
                    file.Length.ToString(CultureInfo.InvariantCulture);
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException || ex is System.Security.SecurityException) { return null; }
        }

        /// <summary>The Ids of the list that no Action of the catalog carries (compared without case), joined as for GetPolicyUnknownIds.</summary>
        static string FindPolicyUnknownIds(PolicySnapshot policy, XmlDocument catalog)
        {
            HashSet<string> known = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (XmlNode node in catalog.SelectNodes("//Action"))
            {
                XmlElement action = node as XmlElement;
                if (action != null) known.Add(action.GetAttribute("Id"));
            }
            List<string> unknown = policy.Blocked.FindAll(id => !known.Contains(id));
            if (unknown.Count == 0) return null;
            string shown = string.Join(", ", unknown.GetRange(0, Math.Min(unknown.Count, MaxPolicyUnknownIdsLogged)));
            return unknown.Count > MaxPolicyUnknownIdsLogged ? shown + " and " + (unknown.Count - MaxPolicyUnknownIdsLogged) + " more" : shown;
        }

        /// <summary>The installed catalog (Issues_List.xml) without DTD, or null when it cannot be read (only for the report of unknown Ids).</summary>
        XmlDocument LoadCatalogForPolicy()
        {
            // R7 (Q2): always a read of its own, never the copy of a request: the result is kept for the service (policyCatalogKey) under
            // the key of the file as it is now, so it must come from that file, also when the report runs inside a request.
            try
            {
                SettingsRead read = ReadSettingsFile(catalogPath);
                if (read.Error != null) read.Error.Throw();
                return read.Document;
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException || ex is XmlException || ex is System.Security.SecurityException) { return null; }
        }

        /// <summary>
        /// The installed catalog (Issues_List.xml), read without DTD. R7 (Q2): during a request the catalog that the request already read
        /// (LoadSettingsDocument); an error of the read is thrown as before.
        /// </summary>
        XmlDocument LoadPolicyCatalog()
        {
            return LoadSettingsDocument(catalogPath, false);
        }

        /// <summary>
        /// True when the policy blocks the script: an entry of the installed catalog whose Id is in BlockedActions (compared without case,
        /// ordinal) names it. A script is blocked as a whole (every entry of it); an unprotected policy blocks nothing (no policy applies).
        /// The catalog is read without DTD.
        /// </summary>
        bool IsBlockedByPolicy(string scriptName, PolicySnapshot policy)
        {
            if (policy.Unsafe || policy.Blocked.Count == 0) return false;
            return IsScriptOfBlockedIds(scriptName, policy.Blocked);
        }

        /// <summary>
        /// F20 (R41): true when the reading is protected but not settled (the list was written less than PolicyListSettle ago or in the
        /// future, its time cannot be read, the sub key or the key was found missing for less than the window, or the reading failed) and an
        /// Id that the service keeps from a protected reading blocks the script. IsBlockedByPolicy comes first; an unprotected key blocks
        /// nothing, as for R35 (no policy applies).
        /// </summary>
        bool IsHeldByPolicy(string scriptName, PolicySnapshot policy)
        {
            if (policy.Unsafe || policy.Settled) return false;
            List<string> held;
            lock (policyBlockedSeenLock) { held = new List<string>(policyBlockedSeen); }
            return held.Count > 0 && IsScriptOfBlockedIds(scriptName, held);
        }

        /// <summary>True when an entry of the installed catalog whose Id is in ids (without case, ordinal) names the script.</summary>
        bool IsScriptOfBlockedIds(string scriptName, IEnumerable<string> ids)
        {
            HashSet<string> blocked = new HashSet<string>(ids, StringComparer.OrdinalIgnoreCase);
            XmlDocument catalog = LoadPolicyCatalog();
            foreach (XmlNode node in catalog.SelectNodes("//Action"))
            {
                XmlElement action = node as XmlElement;
                if (action == null || !blocked.Contains(action.GetAttribute("Id"))) continue;
                XmlNode script = action.SelectSingleNode("Script");
                if (script != null && string.Equals(script.InnerText.Trim(), scriptName, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>
        /// F22: true when the check of a remediation Id is switched off, the same rule as the window (Add-SelfXPolicyToConfig, then
        /// Test-SelfXHealthSwitchOn): only IME, Defender, BitLocker and SecureBoot (file only, no policy) can be
        /// switched off. A protected policy decides first: Health_<Id> = 0
        /// is off and 1 is on; a value that is set but not valid, or a key that cannot be read (also while group policy writes it), is off
        /// (fail closed). Without a policy value the file decides: exactly one element &lt;Id Enabled="false" /&gt; is off; a missing element,
        /// a missing or other value and more than one element are on (the window shows the check and offers its repair then). An unprotected
        /// policy is not used (no policy applies, as for BlockedActions).
        /// </summary>
        static bool IsHealthCheckSwitchedOff(string id, XmlDocument health, PolicySnapshot policy)
        {
            bool hasPolicyValue = Array.IndexOf(HealthSwitchIds, id) >= 0;
            if (!hasPolicyValue && Array.IndexOf(HealthFileSwitchIds, id) < 0) return false;
            if (hasPolicyValue && policy != null && !policy.Unsafe)
            {
                if (policy.ReadFailed) return true;
                int value;
                if (policy.HealthSwitches.TryGetValue(id, out value)) return value != 1;
            }
            if (health == null) return false;
            XmlNodeList nodes = health.SelectNodes("/HealthConfig/" + id);
            if (nodes.Count != 1) return false;
            XmlElement element = nodes[0] as XmlElement;
            return element != null && element.HasAttribute("Enabled") && element.GetAttribute("Enabled") == "false";
        }

        /// <summary>
        /// DebugUntilUtc of the policy as a debug setting: on until the earliest of the value and the first time the service saw this value
        /// plus MaxDebugDuration (Capped when the value was cut). Off without a problem: no value or an unprotected key. Off with a problem:
        /// the first time cannot be read or stored, lies in the future (more than MaxDebugChangeAhead), or the time is over.
        /// </summary>
        DebugSetting ReadPolicyDebugSetting(PolicySnapshot policy, DateTime nowUtc)
        {
            DebugSetting setting = new DebugSetting();
            if (policy.Unsafe || policy.DebugUntil == null) return setting;
            DateTime until;
            if (!DateTime.TryParseExact(policy.DebugUntil, DebugUntilFormat, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out until)) return setting;
            DateTime firstSeen;
            string problem = GetPolicyDebugFirstSeen(policy.DebugUntil, nowUtc, out firstSeen);
            if (problem != null) { setting.Problem = problem; return setting; }
            DateTime limit = firstSeen + MaxDebugDuration;
            DateTime effective = until <= limit ? until : limit;
            setting.Capped = until > limit;
            if (effective <= nowUtc) { setting.Problem = "the time is over"; return setting; }
            setting.Active = true;
            setting.UntilUtc = effective;
            return setting;
        }

        /// <summary>
        /// The first time the service saw the value (Cache\Policy.debug.txt). No record, or a record of another value: a new record with "now".
        /// A record that exists but cannot be read (data folder not safe, a link or a folder in its place, an error while it is opened or
        /// read) or that is not in the fixed form (too long, not UTF-8, not "value\ntime") is never replaced: the debug mode of the policy
        /// stays off with a problem until an administrator deletes the file. Returns null and the time, or the problem.
        /// </summary>
        string GetPolicyDebugFirstSeen(string value, DateTime nowUtc, out DateTime firstSeen)
        {
            firstSeen = DateTime.MinValue;
            string path = policyDebugStateFileForTest ?? Path.Combine(Path.GetDirectoryName(cacheFile), PolicyDebugStateFileName);
            string stored;
            PolicyDebugRecord state = ReadPolicyDebugState(path, out stored);
            if (state == PolicyDebugRecord.Unreadable) return "the first time of the value cannot be read";
            if (state == PolicyDebugRecord.Malformed) return "the record of the first time of the value is not in the fixed form";
            if (state == PolicyDebugRecord.Present)
            {
                string[] parts = stored.Split('\n');
                DateTime seen;
                if (parts.Length != 2 || parts[0].Length == 0 || !DateTime.TryParseExact(parts[1], DebugUntilFormat, CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out seen))
                {
                    return "the record of the first time of the value is not in the fixed form";
                }
                if (parts[0] == value)
                {
                    if (seen > nowUtc + MaxDebugChangeAhead) return "the first time of the value is in the future";
                    firstSeen = seen;
                    return null;
                }
            }
            string record = value + "\n" + nowUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture);
            WriteReportedFile(path, new UTF8Encoding(false).GetBytes(record), PolicyDebugStateFileName, "the first time of " + DebugUntilValueName + " of the policy");
            string written;
            if (ReadPolicyDebugState(path, out written) != PolicyDebugRecord.Present || written != record) return "the first time of the value cannot be stored";
            firstSeen = DateTime.ParseExact(nowUtc.ToString(DebugUntilFormat, CultureInfo.InvariantCulture), DebugUntilFormat, CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);
            return null;
        }

        /// <summary>State of Cache\Policy.debug.txt (ReadPolicyDebugState).</summary>
        enum PolicyDebugRecord { Missing, Present, Unreadable, Malformed }

        /// <summary>Reads Cache\Policy.debug.txt once through one handle. Missing: no file or an empty file. Unreadable: the data folder is not safe, a link or a
        /// folder is in its place, or opening or reading fails. Malformed: more than MaxPolicyDebugRecordBytes bytes or not valid UTF-8. Present: the text. No
        /// age limit: the record must outlive a restart of the service.</summary>
        PolicyDebugRecord ReadPolicyDebugState(string path, out string text)
        {
            text = null;
            try
            {
                if (!dataFolderSafe) return PolicyDebugRecord.Unreadable;
                if (IsLinkOrFolder(path)) return PolicyDebugRecord.Unreadable;
                if (!File.Exists(path)) return PolicyDebugRecord.Missing;
                using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    // R4-R2: an empty file carries nothing (for example a write that stopped before its data reached the disk): it counts as
                    // missing, so the value gets a new record "now". Everything else that is not in the fixed form stays Malformed.
                    if (stream.Length == 0) return PolicyDebugRecord.Missing;
                    if (stream.Length > MaxPolicyDebugRecordBytes) return PolicyDebugRecord.Malformed;
                    byte[] bytes = new byte[stream.Length];
                    stream.ReadExactly(bytes, 0, bytes.Length);
                    text = new UTF8Encoding(false, true).GetString(bytes);
                    return PolicyDebugRecord.Present;
                }
            }
            catch (FileNotFoundException) { return PolicyDebugRecord.Missing; }
            catch (DirectoryNotFoundException) { return PolicyDebugRecord.Missing; }
            catch (DecoderFallbackException) { return PolicyDebugRecord.Malformed; }
            catch (IOException) { return PolicyDebugRecord.Unreadable; }
            catch (UnauthorizedAccessException) { return PolicyDebugRecord.Unreadable; }
        }
    }
}
