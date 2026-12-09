/*
Summary:
    Part of the service SelfXService.exe: Rules: access to the device status, terminal server mode, the catalogue entry of a System action, repairs with When="NotOK", other signed-in users, values of Tool_Config.xml.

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
        /// <summary>Who gets the device status (HEALTH, STATUS) and whether the background checks run.</summary>
        enum HealthAccess { Everyone, AdminOnly, Off }

        /// <summary>
        /// Access to the device status from the mode and TerminalServer_Health of Tool_Config.xml (null = the file cannot be read).
        /// Client: everyone. TerminalServer: AdminOnly only for exactly that value (case is ignored), otherwise Off (default, empty,
        /// any other value, unreadable file): on a terminal server the status describes the server, and every user would see its
        /// security state.
        /// </summary>
        static HealthAccess GetHealthAccess(bool terminalServer, string terminalServerHealth)
        {
            if (!terminalServer) return HealthAccess.Everyone;
            if (terminalServerHealth != null && string.Equals(terminalServerHealth.Trim(), "AdminOnly", StringComparison.OrdinalIgnoreCase)) return HealthAccess.AdminOnly;
            return HealthAccess.Off;
        }

        /// <summary>TerminalServer_Health: empty (element missing), Off or AdminOnly; case is ignored.</summary>
        static bool IsValidTerminalServerHealth(string value)
        {
            string text = (value ?? "").Trim();
            return text.Length == 0 || string.Equals(text, "Off", StringComparison.OrdinalIgnoreCase) || string.Equals(text, "AdminOnly", StringComparison.OrdinalIgnoreCase);
        }

        HealthAccess ReadHealthAccess()
        {
            return GetHealthAccess(IsTerminalServer(), ReadToolConfigValue("TerminalServer_Health"));
        }

        /// <summary>R7-R: ReadHealthAccess from a read of Tool_Config.xml of its own (WriteInventory, after the file check of a HEALTH run).</summary>
        HealthAccess ReadHealthAccessFromFile()
        {
            return GetHealthAccess(IsTerminalServer(), ReadToolConfigValueFromFile("TerminalServer_Health"));
        }

        /// <summary>True when the caller gets HEALTH and STATUS; AdminOnly needs an elevated administrator (the same check as for RUN).</summary>
        bool IsHealthAllowed(bool callerIsAdmin)
        {
            HealthAccess access = ReadHealthAccess();
            return access == HealthAccess.Everyone || (access == HealthAccess.AdminOnly && callerIsAdmin);
        }

        /// <summary>
        /// True when the product type and suite mask describe a terminal server or session host for several users: every product type
        /// other than workstation (Windows Server reports 3, a domain controller 2, Windows Enterprise multi-session 3 as well), and a
        /// workstation in application server mode (VER_SUITE_TERMINAL without VER_SUITE_SINGLEUSERTS).
        /// </summary>
        static bool IsSessionHostProduct(byte productType, ushort suiteMask)
        {
            if (productType != VerNtWorkstation) return true;
            return (suiteMask & VerSuiteTerminal) != 0 && (suiteMask & VerSuiteSingleUserTs) == 0;
        }

        /// <summary>Session host check of the running Windows; null when the version data cannot be read.</summary>
        static bool? IsSessionHost()
        {
            try
            {
                OsVersionInfoEx info = new OsVersionInfoEx();
                info.OSVersionInfoSize = Marshal.SizeOf(typeof(OsVersionInfoEx));
                if (RtlGetVersion(ref info) != 0) return null;
                return IsSessionHostProduct(info.ProductType, info.SuiteMask);
            }
            catch { return null; }
        }

        // Tests only (Test-ServicePipe.ps1 sets it through reflection on a test instance): the mode without asking Windows. No request,
        // file, registry value or environment variable reaches this field; in the service it is always null.
        bool? terminalServerForTest;

        /// <summary>
        /// The mode of SelfX, from Windows and never from a setting: Client on Windows 11 (product type workstation), TerminalServer on
        /// Windows Server and every other session host. Version data that cannot be read count as TerminalServer (fail closed).
        /// </summary>
        bool IsTerminalServer()
        {
            if (terminalServerForTest.HasValue) return terminalServerForTest.Value;
            bool? host = IsSessionHost();
            return !host.HasValue || host.Value;
        }

        /// <summary>
        /// Logs the mode at the start (it comes from Windows) and TerminalServer_Health. An Environment_Mode that is still in
        /// Tool_Config.xml (configuration of an earlier build) is ignored and named in the log.
        /// </summary>
        void LogEnvironmentMode()
        {
            try
            {
                bool? host = IsSessionHost();
                if (host == null) Log("Mode: the product type of Windows cannot be read; requests are handled as on a terminal server (TerminalServer).");
                else Log("Mode: " + (host.Value ? "TerminalServer (Windows Server or another session host)" : "Client (Windows 11)") + ", from the product type of Windows.");
                if (IsTerminalServer())
                {
                    string health = ReadToolConfigValue("TerminalServer_Health");
                    if (health != null && !IsValidTerminalServerHealth(health)) Log("TerminalServer_Health in Tool_Config.xml is not Off or AdminOnly; Off is used.");
                    Log("TerminalServer_Health: " + (ReadHealthAccess() == HealthAccess.AdminOnly ? "AdminOnly" : "Off") + ".");
                }
                string old = ReadToolConfigValue("Environment_Mode");
                if (!string.IsNullOrEmpty(old)) Log("Environment_Mode in Tool_Config.xml is not used any more and is ignored: the mode comes from Windows.");
            }
            catch (Exception e) { Log("Mode check failed: " + e.Message); }
        }

        /// <summary>
        /// Check the installed System-action whitelist and resolve a bounded execution timeout.
        /// </summary>
        bool TryGetSystemAction(string scriptName, out int timeoutSeconds, out bool blockOtherSessions, out bool hideOnTerminalServer)
        {
            timeoutSeconds = DefaultTimeoutSeconds;
            blockOtherSessions = false;
            // Not classified = Hide (fail closed): only an explicit TerminalServer Show keeps an action in the mode TerminalServer.
            hideOnTerminalServer = true;
            // Catalog loading must not resolve external entities or fetch network resources (LoadSettingsDocument: no DTD, no resolver).
            // R7 (Q2): read once per request; an error of the read is thrown as before.
            XmlDocument catalog = LoadSettingsDocument(catalogPath, false);

            // scriptName is validated by ScriptNamePattern, so it contains no quotes.
            // One script, one context: a script that any catalog entry lists with another context than System (User) never runs as
            // SYSTEM, neither through a System entry nor as a remediation (fail closed; Test-Catalog.ps1 refuses such a catalog).
            if (catalog.SelectSingleNode("//Action[normalize-space(Script)='" + scriptName + "' and normalize-space(Context)!='System']") != null) return false;
            XmlNode action = catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "']");

            // All remediations of the script in Health_Config.xml. A script can be named by several remediations (Defender and
            // Compliance) and also by a catalog action: the strictest setting of all entries applies, as for several catalog entries.
            XmlNodeList remediations = null;
            // A missing Health_Config.xml has no remediations; a file that exists but cannot be read throws as before.
            XmlDocument health = LoadSettingsDocument(GetConfigFilePath("Health_Config.xml"), true);
            if (health != null)
            {
                remediations = health.SelectNodes("/HealthConfig/Remediations/Remediation[@Script='" + scriptName + "']");
            }
            int remediationCount = remediations == null ? 0 : remediations.Count;
            if (action == null && remediationCount == 0) return false;
            // F22: a remediation of a check that is switched off (policy Health_<Id> = 0 or Enabled="false" in Health_Config.xml) does not
            // count: the window shows no row and no repair for it, so no caller can start its script through it.
            PolicySnapshot policy = remediationCount > 0 ? ReadCurrentPolicy() : null;
            int activeRemediations = 0;

            bool remediationBlock = false;
            bool remediationHide = false;
            int remediationTimeoutSeconds = 0;
            for (int i = 0; i < remediationCount; i++)
            {
                XmlElement remediation = remediations[i] as XmlElement;
                if (remediation != null && IsHealthCheckSwitchedOff(remediation.GetAttribute("Id").Trim(), health, policy)) continue;
                activeRemediations++;
                if (remediation == null) { remediationHide = true; remediationBlock = true; continue; }
                if (remediation.GetAttribute("OtherSessions").Trim() == "Block") remediationBlock = true;
                if (!remediation.HasAttribute("TerminalServer") || remediation.GetAttribute("TerminalServer").Trim() != "Show") remediationHide = true;
                // Optional TimeoutSeconds attribute (long repairs such as installing updates), bounded like catalog actions; the first
                // valid value counts (Test-Catalog.ps1 checks the range).
                int remediationConfigured;
                if (remediationTimeoutSeconds == 0 && int.TryParse(remediation.GetAttribute("TimeoutSeconds").Trim(), out remediationConfigured) && remediationConfigured > 0)
                {
                    remediationTimeoutSeconds = Math.Min(remediationConfigured, MaxTimeoutSeconds);
                }
            }

            if (action == null && activeRemediations == 0) return false;
            if (action == null)
            {
                blockOtherSessions = remediationBlock;
                hideOnTerminalServer = remediationHide;
                if (remediationTimeoutSeconds > 0) timeoutSeconds = remediationTimeoutSeconds;
                return true;
            }

            // A script can have several catalog entries: Block applies when any System entry of the script (or any remediation of it)
            // says Block.
            blockOtherSessions = remediationBlock || catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "' and normalize-space(OtherSessions)='Block']") != null;
            // Hide when any System entry of the script is not classified Show by exactly one element (one script, one classification;
            // Test-Catalog.ps1 checks it). A second TerminalServer element must not turn a Hide into the Show of the first one.
            hideOnTerminalServer = remediationHide || catalog.SelectSingleNode(
                "//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "' and not(count(TerminalServer)=1 and normalize-space(TerminalServer)='Show')]") != null;

            XmlNode timeoutNode = action.SelectSingleNode("TimeoutSeconds");
            int configured;
            if (timeoutNode != null && int.TryParse(timeoutNode.InnerText.Trim(), out configured) && configured > 0)
            {
                timeoutSeconds = Math.Min(configured, MaxTimeoutSeconds);
            }
            return true;
        }

        /// <summary>
        /// False only for a script that no System action of the catalog lists and whose remediations in Health_Config.xml all say
        /// When="NotOK", while the status cache (written by the service, at most RemediationCacheMaxAgeMinutes old) does not list one
        /// of their rows (Id, and Name when the remediation names one) as not OK with its own time (CheckedAt) of at most
        /// RemediationCacheMaxAgeMinutes ago. A missing, old or unreadable cache or row time counts as "not needed" (fail closed): the
        /// window runs a check before it offers the repair, and that check writes the cache.
        /// </summary>
        bool IsRemediationNeeded(string scriptName)
        {
            try
            {
                // R7 (Q2): the catalog and Health_Config.xml as this request read them before (TryGetSystemAction), no second read.
                XmlDocument catalog = LoadSettingsDocument(catalogPath, false);
                // scriptName is validated by ScriptNamePattern, so it contains no quotes.
                if (catalog.SelectSingleNode("//Action[normalize-space(Context)='System' and normalize-space(Script)='" + scriptName + "']") != null) return true;
                XmlDocument health = LoadSettingsDocument(GetConfigFilePath("Health_Config.xml"), true);
                if (health == null) return false;
                XmlNodeList remediations = health.SelectNodes("/HealthConfig/Remediations/Remediation[@Script='" + scriptName + "']");
                if (remediations.Count == 0) return false;
                // F22: remediations of a check that is switched off do not count (as in TryGetSystemAction).
                PolicySnapshot policy = ReadCurrentPolicy();
                List<string> ids = new List<string>();
                List<string> names = new List<string>();
                foreach (XmlNode node in remediations)
                {
                    XmlElement remediation = node as XmlElement;
                    if (remediation == null) return false;
                    if (IsHealthCheckSwitchedOff(remediation.GetAttribute("Id").Trim(), health, policy)) continue;
                    if (remediation.GetAttribute("When").Trim() != "NotOK") return true;
                    ids.Add(remediation.GetAttribute("Id").Trim());
                    names.Add(remediation.HasAttribute("Name") ? remediation.GetAttribute("Name") : null);
                }
                if (ids.Count == 0) return false;
                string cached = ReadFreshHealthCache(TimeSpan.FromMinutes(RemediationCacheMaxAgeMinutes));
                // F14: the write time of the file is not the age of a row. A single check of any row (every user can ask for one)
                // rewrites the whole file and keeps every other row as it was, so the age of the row that shows the problem decides.
                return cached != null && AnyHealthRowNotOk(cached, ids.ToArray(), names.ToArray(), DateTime.UtcNow, TimeSpan.FromMinutes(RemediationCacheMaxAgeMinutes));
            }
            catch (Exception e)
            {
                Log("Repair condition not readable (" + e.GetType().Name + "); the repair is refused for normal users.");
                return false;
            }
        }

        /// <summary>
        /// True when the health JSON (array of rows with Id, Name, Status, CheckedAt) has a row whose Id is one of ids (and whose Name is
        /// the name at the same position, when that is not null), whose Status is not OK and whose own time is at most maxAge before
        /// nowUtc (IsHealthRowFresh); for the row Applications only Error or Pending counts (ApplicationsRowId). Invalid JSON = false
        /// (tested by Test-ServicePipe.ps1).
        /// </summary>
        static bool AnyHealthRowNotOk(string json, string[] ids, string[] names, DateTime nowUtc, TimeSpan maxAge)
        {
            if (string.IsNullOrEmpty(json) || ids == null || names == null || ids.Length != names.Length) return false;
            try
            {
                using (JsonDocument document = JsonDocument.Parse(json, new JsonDocumentOptions { MaxDepth = 8 }))
                {
                    if (document.RootElement.ValueKind != JsonValueKind.Array) return false;
                    foreach (JsonElement row in document.RootElement.EnumerateArray())
                    {
                        if (row.ValueKind != JsonValueKind.Object) continue;
                        string status = JsonText(row, "Status");
                        if (status.Length == 0 || status == "OK") continue;
                        string id = JsonText(row, "Id");
                        // The app retry fits only a failed or stalled app (Error) or a warning (Pending): Unknown means no IME cache
                        // yet or installations still running, and a restart of the IME would only interrupt them. The window
                        // (HealthStatus.ps1) offers the button under the same rule, so a request through the pipe gets no more.
                        if (string.Equals(id, ApplicationsRowId, StringComparison.Ordinal) && status != "Error" && status != "Pending") continue;
                        string name = JsonText(row, "Name");
                        for (int i = 0; i < ids.Length; i++)
                        {
                            if (!string.Equals(ids[i], id, StringComparison.Ordinal)) continue;
                            if (names[i] != null && !string.Equals(names[i], name, StringComparison.Ordinal)) continue;
                            // F14: an old row does not count, also when a later single check of another row gave the file a new time.
                            if (IsHealthRowFresh(row, nowUtc, maxAge)) return true;
                            break;
                        }
                    }
                }
            }
            catch (JsonException) { return false; }
            return false;
        }

        /// <summary>
        /// F14: true when the row carries its own time CheckedAt as a UTC time (HealthStatus.ps1 writes it as SYSTEM for every row; a
        /// single check gives only its own rows a new time and keeps the time of every other row) that lies at most maxAge before nowUtc
        /// and not after it. A missing, empty or unreadable time, a time that is not UTC and a time in the future count as old (fail closed).
        /// </summary>
        static bool IsHealthRowFresh(JsonElement row, DateTime nowUtc, TimeSpan maxAge)
        {
            string text = JsonText(row, "CheckedAt");
            DateTime checkedAt;
            if (text.Length == 0 || !DateTime.TryParse(text, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out checkedAt)) return false;
            if (checkedAt.Kind != DateTimeKind.Utc) return false;
            TimeSpan age = nowUtc - checkedAt;
            return age >= TimeSpan.Zero && age <= maxAge;
        }

        /// <summary>
        /// The text of the status cache when it was written at most maxAge ago (and not in the future), null otherwise: the data folder
        /// must pass its safety check again just before the read (T7), and the size limit of STATUS applies.
        /// </summary>
        string ReadFreshHealthCache(TimeSpan maxAge)
        {
            if (!DataFolderStillSafe()) return null;
            for (int attempt = 0; attempt < 3; attempt++)
            {
                try
                {
                    if (!File.Exists(cacheFile)) return null;
                    TimeSpan age = DateTime.UtcNow - File.GetLastWriteTimeUtc(cacheFile);
                    if (age < TimeSpan.Zero || age > maxAge) return null;
                    byte[] bytes = File.ReadAllBytes(cacheFile);
                    if (bytes.Length == 0 || bytes.Length > MaxCacheLength) return null;
                    return new UTF8Encoding(false, true).GetString(bytes);
                }
                catch (IOException) { Thread.Sleep(100); }
                catch (ArgumentException) { return null; }
            }
            return null;
        }

        /// <summary>
        /// DOMAIN\user of a session, or null when it cannot be read or the session has no user.
        /// </summary>
        static string GetSessionAccount(int sessionId)
        {
            string user = QuerySessionString(sessionId, WtsUserName);
            string domain = QuerySessionString(sessionId, WtsDomainName);
            if (string.IsNullOrEmpty(user)) return null;
            return (domain ?? "") + "\\" + user;
        }

        static string QuerySessionString(int sessionId, int infoClass)
        {
            IntPtr buffer = IntPtr.Zero;
            int bytes;
            if (!WTSQuerySessionInformationW(IntPtr.Zero, sessionId, infoClass, out buffer, out bytes)) return null;
            try { return Marshal.PtrToStringUni(buffer); }
            finally { WTSFreeMemory(buffer); }
        }

        /// <summary>
        /// Number of signed-in sessions of other users, active or disconnected (not the caller's session, not session 0, not
        /// another session of the caller's own account). The accounts are compared by DOMAIN\user as Windows reports it for the sessions, so no
        /// account lookup and no privilege beyond the service's normal rights is needed (works for local, domain and
        /// Entra ID accounts alike). Returns -1 when the sessions cannot be determined, so that the caller fails closed.
        /// </summary>
        static int CountOtherUserSessions(string callerSid, long callerSession)
        {
            if (callerSid == null || callerSession < 0 || callerSession > int.MaxValue) return -1;
            string callerAccount = GetSessionAccount((int)callerSession);
            if (callerAccount == null) return -1;
            IntPtr info = IntPtr.Zero;
            int count;
            if (!WTSEnumerateSessions(IntPtr.Zero, 0, 1, out info, out count)) return -1;
            try
            {
                List<int> states = new List<int>();
                List<string> accounts = new List<string>();
                int size = Marshal.SizeOf(typeof(WtsSessionInfo));
                for (int i = 0; i < count; i++)
                {
                    WtsSessionInfo session = (WtsSessionInfo)Marshal.PtrToStructure(new IntPtr(info.ToInt64() + (long)i * size), typeof(WtsSessionInfo));
                    if (session.SessionId == 0 || session.SessionId == callerSession) continue;
                    if (session.State != WtsActive && session.State != WtsDisconnected) continue;
                    states.Add(session.State);
                    accounts.Add(GetSessionAccount(session.SessionId));
                }
                return CountOtherAccounts(states.ToArray(), accounts.ToArray(), callerAccount);
            }
            catch { return -1; }
            finally { WTSFreeMemory(info); }
        }

        /// <summary>
        /// The counting rule of CountOtherUserSessions, without Windows calls (tested by Test-ServicePipe.ps1): the sessions other
        /// than the caller's and session 0, with their state and DOMAIN\user (null or empty = not readable or no user). An active session
        /// without a readable account fails closed (-1); a disconnected session without a user (the sign-in screen of a closed
        /// remote desktop connection) holds no user's work and is skipped. Other states (listener, idle) are not counted.
        /// </summary>
        static int CountOtherAccounts(int[] states, string[] accounts, string callerAccount)
        {
            if (states == null || accounts == null || states.Length != accounts.Length || string.IsNullOrEmpty(callerAccount)) return -1;
            int others = 0;
            for (int i = 0; i < states.Length; i++)
            {
                if (states[i] != WtsActive && states[i] != WtsDisconnected) continue;
                if (string.IsNullOrEmpty(accounts[i]))
                {
                    if (states[i] == WtsActive) return -1;
                    continue;
                }
                if (!string.Equals(accounts[i], callerAccount, StringComparison.OrdinalIgnoreCase)) others++;
            }
            return others;
        }

        /// <summary>
        /// A value of Tool_Config.xml (the policy first). R7 (Q2): during a request from the copy of the request. Readers inside a request
        /// and where they stand to the file check of a start: IsHealthAllowed (STATUS, HEALTH) decides before the check, as before;
        /// EventCallerSid (RUN, APPRETRY) is the first reader of the file in its request and runs after the check. Readers after the check
        /// whose request may have read the file before it use ReadToolConfigValueFromFile: ReportFileProblems and WriteInventory.
        /// </summary>
        string ReadToolConfigValue(string name)
        {
            return ReadToolConfigSetting(name, false);
        }

        /// <summary>
        /// R7-R: a value of Tool_Config.xml (the policy first) from a read of its own, never from the copy of a request, also inside a
        /// request. For readers after the file check of a start: the copy may come from a read before that check (HEALTH reads
        /// TerminalServer_Health first), and these readers must see the file as it is after the check, as they did before R7.
        /// The result is not kept.
        /// </summary>
        string ReadToolConfigValueFromFile(string name)
        {
            return ReadToolConfigSetting(name, true);
        }

        string ReadToolConfigSetting(string name, bool ownRead)
        {
            // R4: the two settings of Tool_Config.xml that the policy may set for the service come before the file: EventLog_CallerSid
            // and TerminalServer_Health (only Off, a policy can only restrict there).
            PolicySnapshot policy = ReadCurrentPolicy();
            if (name == EventCallerSidSetting && policy.EventLogCallerSid >= 0) return policy.EventLogCallerSid == 1 ? "True" : "False";
            if (name == "TerminalServer_Health" && policy.TerminalServerHealthOff) return "Off";
            try
            {
                string path = GetConfigFilePath("Tool_Config.xml");
                XmlDocument document;
                if (ownRead)
                {
                    SettingsRead read = ReadSettingsFile(path);
                    if (read.Error != null) return null;
                    document = read.Document;
                }
                // R7 (Q2): Tool_Config.xml is read once per request, also when several values of it are needed.
                else document = LoadSettingsDocument(path, false);
                XmlNode node = document.SelectSingleNode("/GUI_Config/" + name);
                return node == null ? "" : node.InnerText.Trim();
            }
            // null = the file cannot be read; each caller decides how to fail closed.
            catch { return null; }
        }

        // R7 (Q2): the settings files that the current request has read, by full path. ProcessRequest sets it for its thread and removes
        // it when the request ends; it is null outside a request (background check, housekeeping, reports), and then every reader reads
        // the file itself. Nothing is kept from one request to the next, so a new configuration counts at the next request.
        // [ThreadStatic] like lastRefusalCode: one request runs on one thread from start to end. When the handling of a request becomes
        // async (R1-A5), a thread no longer stands for a request; this state must then become a parameter or a return value.
        [ThreadStatic] static Dictionary<string, SettingsRead> requestSettings;
        // Reads of a settings file by file name (Test-ServicePipe.ps1 only; never read by the service).
        readonly Dictionary<string, int> settingsReadsForTest = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);

        /// <summary>One read of a settings file: whether it existed, and the document or the exception of the read.</summary>
        sealed class SettingsRead
        {
            public bool Exists;
            public XmlDocument Document;
            public System.Runtime.ExceptionServices.ExceptionDispatchInfo Error;
        }

        /// <summary>
        /// R7 (Q2): Issues_List.xml, Health_Config.xml or Tool_Config.xml, read without DTD and without a resolver. During a request the
        /// file is read once: the first result (the document, or the exception of the read) is given to every later reader of the same
        /// request, so all checks of one request see one state of the file, and each reader decides as before. missingAsNull: a missing
        /// file gives null (the readers that asked File.Exists first); otherwise a missing or unreadable file throws the exception of the
        /// read, as XmlReader.Create and Load did. The document is only read (SelectNodes), never changed.
        /// </summary>
        XmlDocument LoadSettingsDocument(string path, bool missingAsNull)
        {
            Dictionary<string, SettingsRead> scope = requestSettings;
            SettingsRead read;
            if (scope == null || !scope.TryGetValue(path, out read))
            {
                read = ReadSettingsFile(path);
                if (scope != null) scope[path] = read;
            }
            if (missingAsNull && !read.Exists) return null;
            if (read.Error != null) read.Error.Throw();
            return read.Document;
        }

        SettingsRead ReadSettingsFile(string path)
        {
            lock (settingsReadsForTest)
            {
                string name = Path.GetFileName(path);
                int count;
                settingsReadsForTest.TryGetValue(name, out count);
                settingsReadsForTest[name] = count + 1;
            }
            SettingsRead read = new SettingsRead();
            read.Exists = File.Exists(path);
            try
            {
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(path, settings)) { document.Load(reader); }
                read.Document = document;
            }
            catch (Exception ex)
            {
                read.Error = System.Runtime.ExceptionServices.ExceptionDispatchInfo.Capture(ex);
            }
            return read;
        }
    }
}
