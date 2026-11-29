/*
.SYNOPSIS
    SelfX.Assist.exe - the MCP client of the on-premises AI interface (user context, no window).
.DESCRIPTION
    The SelfX window (PowerShell 7, WPF) starts this program for the AI help. It is the only part of SelfX that talks to the
    AI gateway of the own data centre. The window never loads the MCP SDK or a sign-in library into its own process.

    Call (any other argument is refused with exit code 60):
        SelfX.Assist.exe analyze [--parent-window <number>]
        SelfX.Assist.exe outcome [--parent-window <number>]
        SelfX.Assist.exe schema  [--parent-window <number>]
    Input: one UTF-8 JSON object on stdin (at most 16 KB). Output: one JSON value on stdout (at most 32 KB), only with exit code 0.
        analyze   {"arguments": <arguments of selfx_analyze_v1>, "previous": <first answer, only for the second round>}
        outcome   {"arguments": <arguments of selfx_report_outcome_v1>}
        schema    {} (or nothing); the answer is the list of the device blocks the gateway asks for, e.g. ["windows","network"]

    What the program checks itself (nothing of it comes from the window):
      - Windows 11 (product type workstation, not a session host, build 26200 or newer without an upper limit), else exit 10.
      - Assist_Config.xml in the protected configuration folder (App\..\Config), read once, with the same rules as
        Get-SelfXAssistPolicy (Sources\AssistPolicy.ps1). Off = exit 10, a broken rule = exit 11.
      - The data mode of the payload: Identified only when the configuration says Identified; Pseudonymized always.
      - Assist_Include_AppNames = False: app names are removed from the payload, also when the window sent them.
      - The window handle (--parent-window): pattern, IsWindow and the same Windows session as this program.
      - Network: only https to the host of Assist_Url and the hosts of Assist_AllowedHosts, no proxy, no redirect, no default
        credentials, TLS 1.2/1.3 with the normal certificate check of Windows including revocation, optionally the issuing CA against
        Assist_PinnedCaThumbprints; with Assist_RequirePrivateNetwork every resolved and the connected address must be private
        (10/8, 172.16/12, 192.168/16, fc00::/7).
      - Sign-in: Assist_Auth in its order. Kerberos only with the package Kerberos (never Negotiate with a fallback, never NTLM),
        mutual authentication required, impersonation level Identification. EntraId is not part of this build (step 28c-2):
        when the order reaches EntraId the program ends with exit code 11.
      - MCP (Streamable HTTP, protocol revision 2026-07-28): no client capabilities, tools/list once, only the highest known
        version of selfx_analyze_v<N> and selfx_report_outcome_v<N> (today v1), requests of the server are refused.
      - The input schema of the tool decides which device blocks are sent (intersection with the known blocks; never a field is
        added). The answer is checked field by field (concept 6.2 and 6.6); what does not match is dropped.
      - At most Assist_MaxRequestsPerHour analyses per user and hour (counter in the own log folder of the user).
      - One entry per call in the event log SelfX (source SelfXAssist, IDs 4020 and 4021): fixed fields, no contents, no host,
        no names, no token.
      - DLL search: as the very first step the program limits the search for DLLs to its own folder and System32
        (SetDefaultDllDirectories). A library loaded by name (by the program, the .NET runtime or a package) would otherwise also be
        searched in the working folder and in every folder of PATH, folders a user can write. When the call fails the program ends
        with exit code 10 before it does anything else. No startup hooks (StartupHookSupport = false in the project).

    Exit codes: 0 success, 10 unavailable, 11 configuration invalid (or EntraId of step 28c-2), 20 not reachable or timeout,
    21 network rule, 30 sign-in refused, 31 no credential without the user, 32 sign-in cancelled, 40 invalid answer,
    50 throttled, 60 invalid input.

    Name    : SelfXAssist.cs
    Package : SelfX Service
    Context : Signed-in user (started by the window Self_X.ps1 through Invoke-SelfXAssistHelper; never by the service)

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (step 28c): MCP client, configuration check, network rules, Kerberos,
                                              answer check, follow-up questions, throttle, event log; EntraId follows in 28c-2.
    3.1.0    2026-11-29  fubu2k               DLL search limited to the program folder and System32 (SetDefaultDllDirectories) as the first step of
                                              Main, before the program loads any library itself; no startup hooks.
*/
#nullable enable
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Net.Security;
using System.Net.Sockets;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Security.Authentication;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Security.Principal;
using System.Text;
using System.Text.Json;
using System.Text.Encodings.Web;
using System.Text.Json.Nodes;
using System.Text.Unicode;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Xml;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

[assembly: InternalsVisibleTo("SelfX.Assist.Tests")]

namespace SelfX.Assist
{
    /// <summary>Exit codes of the helper (concept 4.3). The window maps them to its texts.</summary>
    internal enum AssistExit
    {
        Success = 0,
        Unavailable = 10,
        ConfigInvalid = 11,
        NotReachable = 20,
        NetworkPolicy = 21,
        AuthFailed = 30,
        NoCredential = 31,
        SignInCancelled = 32,
        InvalidResponse = 40,
        Throttled = 50,
        InputInvalid = 60,
    }

    /// <summary>Ends the run with one exit code. The message goes to no output: it is only a hint for the tests.</summary>
    internal sealed class AssistStopException : Exception
    {
        public AssistStopException(AssistExit code, string reason) : base(reason) { Code = code; }
        public AssistExit Code { get; }
    }

    /// <summary>The gateway refused the sign-in or did not prove its identity (exit 30). Never switches to another way.</summary>
    internal sealed class AssistAuthenticationException : Exception
    {
        public AssistAuthenticationException(string message) : base(message) { }
    }

    /// <summary>For this way of signing in there is no credential without the user (exit 31, or the next way of Assist_Auth).</summary>
    internal sealed class AssistCredentialUnavailableException : Exception
    {
        public AssistCredentialUnavailableException(string message) : base(message) { }
    }

    /// <summary>A network rule was broken: host not allowed, public or mixed address, wrong scheme (exit 21).</summary>
    internal sealed class AssistNetworkPolicyException : Exception
    {
        public AssistNetworkPolicyException(string message) : base(message) { }
    }

    /// <summary>The gateway answered 429 (exit 50).</summary>
    internal sealed class AssistThrottledException : Exception
    {
        public AssistThrottledException() : base("The gateway throttles the requests.") { }
    }

    /// <summary>A response was larger than allowed (exit 40).</summary>
    internal sealed class AssistResponseTooLargeException : Exception
    {
        public AssistResponseTooLargeException() : base("A response of the gateway is larger than allowed.") { }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Configuration: the same rules as Get-SelfXAssistPolicy in Sources\AssistPolicy.ps1 (tested against it by Test-AssistClient.ps1).
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>The checked settings of Assist_Config.xml.</summary>
    internal sealed class AssistSettings
    {
        public string DisplayName = "";
        public string Url = "";
        public string Host = "";
        public string[] AllowedHosts = Array.Empty<string>();
        public bool RequirePrivateNetwork = true;
        public string[] Auth = Array.Empty<string>();
        public string EntraTenantId = "";
        public string EntraClientId = "";
        public string EntraScope = "";
        public bool EntraInteractive;
        public string KerberosTargetName = "";
        public string[] PinnedCaThumbprints = Array.Empty<string>();
        public string DataMode = "Pseudonymized";
        public string[] IdentifiedFields = Array.Empty<string>();
        public bool UserMayPseudonymize = true;
        public string PrivacyNotice = "";
        public bool IncludeAppNames = true;
        public bool ActionSuggestions = true;
        public bool SendOutcome = true;
        public int TimeoutSeconds = 60;
        public int MaxRequestsPerHour = 10;
        public string TerminalServerAssist = "Off";
    }

    /// <summary>Result of the configuration check: Enabled, a reason code without values, warnings and the values.</summary>
    internal sealed class AssistPolicy
    {
        public bool Enabled;
        public string Reason = "";
        public List<string> Warnings = new List<string>();
        public AssistSettings? Values;
    }

    internal static class AssistConfig
    {
        // Same limits and lists as AssistPolicy.ps1.
        internal const int MaxFileBytes = 65536;
        internal const int MaxElementLength = 2000;
        internal const int MaxDisplayNameLength = 40;
        internal const int MaxAllowedHosts = 5;
        internal const int MaxAuthWays = 2;
        internal const int MaxPinnedCas = 10;
        internal const int MaxIdentifiedFields = 20;
        internal const int MinUrlLength = 9;
        internal const int MaxUrlLength = 300;
        internal const int MaxHostNameLength = 253;
        internal const int MaxPrivacyNoticeLength = 500;
        // With Identified the notice must say something (a few words at least).
        internal const int MinPrivacyNoticeLengthIdentified = 20;
        internal const int MinTimeoutSeconds = 10;
        internal const int MaxTimeoutSeconds = 180;
        internal const int MinRequestsPerHour = 1;
        internal const int MaxRequestsPerHour = 60;
        // Length of an unknown element name in a warning.
        internal const int MaxShownNameLength = 40;
        internal const string SchemaVersion = "1";
        internal static readonly string[] KnownElements =
        {
            "Assist_Enabled", "Assist_DisplayName", "Assist_Url", "Assist_AllowedHosts", "Assist_RequirePrivateNetwork",
            "Assist_Auth", "Assist_EntraTenantId", "Assist_EntraClientId", "Assist_EntraScope", "Assist_EntraInteractive", "Assist_KerberosTargetName",
            "Assist_PinnedCaThumbprints", "Assist_DataMode", "Assist_IdentifiedFields", "Assist_UserMayPseudonymize", "Assist_PrivacyNotice",
            "Assist_Include_AppNames", "Assist_ActionSuggestions", "Assist_SendOutcome", "Assist_TimeoutSeconds", "Assist_MaxRequestsPerHour",
            "TerminalServer_Assist",
        };
        internal static readonly string[] IdentifiedFieldNames =
        {
            "ComputerName", "UserPrincipalName", "EntraDeviceId", "IntuneDeviceId", "SerialNumber",
            "NetworkAddresses", "TargetHostnames", "ProxyAddress", "FreeTextUnmasked",
        };
        internal static readonly string[] AuthNames = { "EntraId", "Kerberos" };

        // PowerShell -match is case-insensitive, -cmatch case-sensitive; every pattern below says which of the two it copies.
        static readonly Regex HostPattern = new Regex(@"^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)*\z", RegexOptions.CultureInvariant); // -cmatch
        static readonly Regex GuidPattern = new Regex(@"^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -match
        static readonly Regex TrailingDigits = new Regex(@"(^|\.)[0-9]+\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -match
        static readonly Regex UrlForbidden = new Regex("[\\x00-\\x20\\x7F\\\\<>\"?#]", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -match
        static readonly Regex UrlEncodedDot = new Regex("%2e", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // (?i)
        static readonly Regex UrlDotDot = new Regex(@"(^|/)\.\.(/|$)", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -match
        static readonly Regex ControlChars = new Regex(@"[\x00-\x1F\x7F-\x9F]", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -match
        static readonly Regex Digits = new Regex(@"^[0-9]{1,5}\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -notmatch
        static readonly Regex ScopePattern = new Regex(@"^(api|https)://[A-Za-z0-9.-]{1,253}/[A-Za-z0-9._-]{1,64}\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -notmatch
        static readonly Regex ScopeDefault = new Regex(@"/\.default\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -imatch
        static readonly Regex KerberosPattern = new Regex(@"^HTTP/[A-Za-z0-9.-]{1,253}\z", RegexOptions.CultureInvariant); // -cnotmatch
        static readonly Regex PinPattern = new Regex(@"^[0-9A-Fa-f]{64}\z", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase); // -notmatch

        sealed class RuleException : Exception
        {
            public RuleException(string reason) : base(reason) { }
        }

        static void Stop(string reason) { throw new RuleException(reason); }

        static bool ToBool(string text, string reason)
        {
            string value = (text ?? "").Trim();
            if (string.Equals(value, "True", StringComparison.OrdinalIgnoreCase)) return true;
            if (string.Equals(value, "False", StringComparison.OrdinalIgnoreCase)) return false;
            Stop(reason);
            return false;
        }

        static int ToInt(string text, int min, int max, string reason)
        {
            string value = (text ?? "").Trim();
            if (!Digits.IsMatch(value)) Stop(reason);
            int number = int.Parse(value, NumberStyles.None, CultureInfo.InvariantCulture);
            if (number < min || number > max) Stop(reason);
            return number;
        }

        /// <summary>A plain DNS name: not an IP address, no wildcard, no port, no trailing dot (Test-SelfXAssistHostName).</summary>
        internal static bool IsHostName(string? hostName)
        {
            string text = hostName ?? "";
            if (text.Length < 1 || text.Length > MaxHostNameLength) return false;
            if (IPAddress.TryParse(text, out _)) return false;
            if (TrailingDigits.IsMatch(text)) return false;
            return HostPattern.IsMatch(text.ToLowerInvariant());
        }

        /// <summary>Checks Assist_Url and returns its host in lower case, or null (Get-SelfXAssistUrlHost).</summary>
        internal static string? GetUrlHost(string? url)
        {
            string text = url ?? "";
            if (text.Length < MinUrlLength || text.Length > MaxUrlLength) return null;
            if (UrlForbidden.IsMatch(text)) return null;
            if (UrlEncodedDot.IsMatch(text)) return null;
            if (UrlDotDot.IsMatch(text)) return null;
            if (!Uri.TryCreate(text, UriKind.Absolute, out Uri? uri)) return null;
            if (!string.Equals(uri.Scheme, "https", StringComparison.Ordinal)) return null;
            if (uri.UserInfo.Length > 0 || uri.Query.Length > 0 || uri.Fragment.Length > 0) return null;
            if (uri.Port != 443 && (uri.Port < 1024 || uri.Port > 65535)) return null;
            if (uri.HostNameType != UriHostNameType.Dns) return null;
            string name = uri.Host.ToLowerInvariant();
            if (!IsHostName(name)) return null;
            return name;
        }

        static string[] GetList(string text, int maxCount, string reason)
        {
            string value = (text ?? "").Trim();
            if (value.Length == 0) return Array.Empty<string>();
            string[] items = value.Split(',').Select(item => item.Trim()).ToArray();
            if (items.Length > maxCount) Stop(reason);
            foreach (string item in items) { if (item.Length == 0) Stop(reason); }
            return items;
        }

        static string GetValue(Dictionary<string, string> table, string name, string fallback)
        {
            return table.TryGetValue(name, out string? text) ? text.Trim() : fallback;
        }

        /// <summary>Reads the file once (link refused, at most MaxFileBytes, the size checked after reading) and checks it.</summary>
        internal static AssistPolicy ReadFile(string path)
        {
            byte[] bytes;
            try
            {
                FileInfo info = new FileInfo(path);
                if (!info.Exists) return Off("FileMissing", null);
                if ((info.Attributes & FileAttributes.ReparsePoint) != 0) return Off("FileInvalid", null);
                if (info.Length > MaxFileBytes) return Off("FileTooLarge", null);
                using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read, 4096, FileOptions.SequentialScan))
                {
                    byte[] buffer = new byte[MaxFileBytes + 1];
                    int total = 0;
                    int read;
                    while (total < buffer.Length && (read = stream.Read(buffer, total, buffer.Length - total)) > 0) total += read;
                    // What was read counts, not the size seen before (the file could have grown in between).
                    if (total > MaxFileBytes) return Off("FileTooLarge", null);
                    bytes = buffer.AsSpan(0, total).ToArray();
                }
            }
            catch (FileNotFoundException) { return Off("FileMissing", null); }
            catch (DirectoryNotFoundException) { return Off("FileMissing", null); }
            catch (Exception) { return Off("FileInvalid", null); }
            // Same decoding as [IO.File]::ReadAllText: UTF-8 unless a byte order mark says otherwise.
            string text;
            using (StreamReader reader = new StreamReader(new MemoryStream(bytes), new UTF8Encoding(false), true))
            {
                text = reader.ReadToEnd();
            }
            if (text.Length > MaxFileBytes) return Off("FileTooLarge", null);
            return Check(text);
        }

        static AssistPolicy Off(string reason, List<string>? warnings)
        {
            return new AssistPolicy { Enabled = false, Reason = reason, Warnings = warnings ?? new List<string>(), Values = null };
        }

        /// <summary>The rules of Get-SelfXAssistPolicy -Text, in the same order (the reason of the first broken rule is the same).</summary>
        internal static AssistPolicy Check(string text)
        {
            List<string> warnings = new List<string>();
            try
            {
                if ((text ?? "").Length > MaxFileBytes) return Off("FileTooLarge", warnings);
                XmlDocument document;
                try
                {
                    XmlReaderSettings settings = new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null };
                    document = new XmlDocument { XmlResolver = null };
                    using (XmlReader reader = XmlReader.Create(new StringReader(text ?? ""), settings)) document.Load(reader);
                }
                catch (Exception) { return Off("FileInvalid", warnings); }
                XmlElement? root = document.DocumentElement;
                if (root == null || !string.Equals(root.LocalName, "Assist_Config", StringComparison.Ordinal) || root.NamespaceURI.Length != 0
                    || !string.Equals(root.GetAttribute("SchemaVersion"), SchemaVersion, StringComparison.Ordinal)) return Off("FileInvalid", warnings);

                Dictionary<string, string> table = new Dictionary<string, string>(StringComparer.Ordinal);
                foreach (XmlNode node in root.ChildNodes)
                {
                    if (node.NodeType != XmlNodeType.Element) continue;
                    string name = node.LocalName;
                    if (node.NamespaceURI.Length != 0) Stop("Format");
                    if (!KnownElements.Contains(name, StringComparer.Ordinal))
                    {
                        string shown = Regex.Replace(name, "[^A-Za-z0-9_.-]", "?");
                        if (shown.Length > MaxShownNameLength) shown = shown.Substring(0, MaxShownNameLength);
                        warnings.Add("Assist_Config.xml: the unknown element " + shown + " is ignored.");
                        continue;
                    }
                    if (table.ContainsKey(name)) Stop("Format");
                    foreach (XmlNode child in node.ChildNodes) { if (child.NodeType == XmlNodeType.Element) Stop("Format"); }
                    string inner = node.InnerText;
                    if (inner.Length > MaxElementLength) Stop("Format");
                    table[name] = inner;
                }

                string terminal = GetValue(table, "TerminalServer_Assist", "Off");
                if (!string.Equals(terminal, "Off", StringComparison.OrdinalIgnoreCase)) warnings.Add("Assist_Config.xml: TerminalServer_Assist accepts only Off; Off is used.");

                bool enabled = ToBool(GetValue(table, "Assist_Enabled", "False"), "Enabled");
                if (!enabled) return Off("Disabled", warnings);

                string displayName = GetValue(table, "Assist_DisplayName", "KI-Hilfe (intern)");
                if (displayName.Length < 1 || displayName.Length > MaxDisplayNameLength || ControlChars.IsMatch(displayName)) Stop("DisplayName");

                string urlText = GetValue(table, "Assist_Url", "");
                string? urlHost = GetUrlHost(urlText);
                if (urlHost == null) Stop("Url");

                string[] allowed = GetList(GetValue(table, "Assist_AllowedHosts", ""), MaxAllowedHosts, "AllowedHosts").Select(item => item.ToLowerInvariant()).ToArray();
                if (allowed.Length < 1) Stop("AllowedHosts");
                foreach (string entry in allowed) { if (!IsHostName(entry)) Stop("AllowedHosts"); }
                if (!allowed.Contains(urlHost, StringComparer.Ordinal)) Stop("AllowedHosts");

                bool privateOnly = ToBool(GetValue(table, "Assist_RequirePrivateNetwork", "True"), "RequirePrivateNetwork");
                if (!privateOnly) warnings.Add("Assist_Config.xml: Assist_RequirePrivateNetwork is False: public addresses are allowed. Only for a test.");

                string[] authItems = GetList(GetValue(table, "Assist_Auth", "EntraId,Kerberos"), MaxAuthWays, "Auth");
                if (authItems.Length < 1) Stop("Auth");
                List<string> auth = new List<string>();
                foreach (string item in authItems)
                {
                    string[] canonical = AuthNames.Where(name => string.Equals(name, item, StringComparison.OrdinalIgnoreCase)).ToArray();
                    if (canonical.Length != 1 || auth.Contains(canonical[0])) Stop("Auth");
                    auth.Add(canonical[0]);
                }

                bool entraInteractive = ToBool(GetValue(table, "Assist_EntraInteractive", "True"), "EntraInteractive");
                string tenant = GetValue(table, "Assist_EntraTenantId", "");
                string client = GetValue(table, "Assist_EntraClientId", "");
                string scope = GetValue(table, "Assist_EntraScope", "");
                if (auth.Contains("EntraId"))
                {
                    if (!GuidPattern.IsMatch(tenant)) Stop("EntraTenantId");
                    if (!GuidPattern.IsMatch(client)) Stop("EntraClientId");
                    if (!ScopePattern.IsMatch(scope) || ScopeDefault.IsMatch(scope)) Stop("EntraScope");
                }

                string kerberosName = GetValue(table, "Assist_KerberosTargetName", "");
                if (kerberosName.Length == 0) kerberosName = "HTTP/" + urlHost;
                else
                {
                    if (!KerberosPattern.IsMatch(kerberosName)) Stop("KerberosTargetName");
                    if (!allowed.Contains(kerberosName.Substring(5).ToLowerInvariant(), StringComparer.Ordinal)) Stop("KerberosTargetName");
                }

                string[] pins = GetList(GetValue(table, "Assist_PinnedCaThumbprints", ""), MaxPinnedCas, "PinnedCaThumbprints");
                foreach (string pin in pins) { if (!PinPattern.IsMatch(pin)) Stop("PinnedCaThumbprints"); }

                string dataMode = GetValue(table, "Assist_DataMode", "Pseudonymized");
                if (string.Equals(dataMode, "Pseudonymized", StringComparison.OrdinalIgnoreCase)) dataMode = "Pseudonymized";
                else if (string.Equals(dataMode, "Identified", StringComparison.OrdinalIgnoreCase)) dataMode = "Identified";
                else Stop("DataMode");
                List<string> fields = new List<string>();
                foreach (string item in GetList(GetValue(table, "Assist_IdentifiedFields", "ComputerName,UserPrincipalName,EntraDeviceId,IntuneDeviceId"), MaxIdentifiedFields, "IdentifiedFields"))
                {
                    string[] canonical = IdentifiedFieldNames.Where(name => string.Equals(name, item, StringComparison.OrdinalIgnoreCase)).ToArray();
                    if (canonical.Length != 1) Stop("IdentifiedFields");
                    if (!fields.Contains(canonical[0])) fields.Add(canonical[0]);
                }
                bool mayPseudonymize = ToBool(GetValue(table, "Assist_UserMayPseudonymize", "True"), "UserMayPseudonymize");
                string notice = GetValue(table, "Assist_PrivacyNotice", "");
                if (notice.Length > MaxPrivacyNoticeLength || ControlChars.IsMatch(notice)) Stop("PrivacyNotice");
                if (dataMode == "Identified" && notice.Length < MinPrivacyNoticeLengthIdentified) Stop("PrivacyNotice");

                bool appNames = ToBool(GetValue(table, "Assist_Include_AppNames", "True"), "IncludeAppNames");
                bool suggestions = ToBool(GetValue(table, "Assist_ActionSuggestions", "True"), "ActionSuggestions");
                bool sendOutcome = ToBool(GetValue(table, "Assist_SendOutcome", "True"), "SendOutcome");
                int timeout = ToInt(GetValue(table, "Assist_TimeoutSeconds", "60"), MinTimeoutSeconds, MaxTimeoutSeconds, "TimeoutSeconds");
                int perHour = ToInt(GetValue(table, "Assist_MaxRequestsPerHour", "10"), MinRequestsPerHour, MaxRequestsPerHour, "MaxRequestsPerHour");

                bool entra = auth.Contains("EntraId");
                AssistSettings values = new AssistSettings
                {
                    DisplayName = displayName,
                    Url = urlText,
                    Host = urlHost!,
                    AllowedHosts = allowed,
                    RequirePrivateNetwork = privateOnly,
                    Auth = auth.ToArray(),
                    EntraTenantId = entra ? tenant.ToLowerInvariant() : "",
                    EntraClientId = entra ? client.ToLowerInvariant() : "",
                    EntraScope = entra ? scope : "",
                    EntraInteractive = entraInteractive && entra,
                    KerberosTargetName = kerberosName,
                    PinnedCaThumbprints = pins.Select(pin => pin.ToUpperInvariant()).ToArray(),
                    DataMode = dataMode,
                    IdentifiedFields = fields.ToArray(),
                    UserMayPseudonymize = mayPseudonymize,
                    PrivacyNotice = notice,
                    IncludeAppNames = appNames,
                    ActionSuggestions = suggestions,
                    SendOutcome = sendOutcome,
                    TimeoutSeconds = timeout,
                    MaxRequestsPerHour = perHour,
                    TerminalServerAssist = "Off",
                };
                return new AssistPolicy { Enabled = true, Reason = "", Warnings = warnings, Values = values };
            }
            catch (RuleException ex) { return Off(ex.Message, warnings); }
            catch (Exception) { return Off("FileInvalid", warnings); }
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Windows: version, window handle, sessions.
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>What the helper asks Windows. The tests replace it (no other way: nothing comes from the command line or a file).</summary>
    internal interface IAssistWindows
    {
        /// <summary>Product type, suite mask and build of the running Windows; null when they cannot be read.</summary>
        (byte ProductType, ushort SuiteMask, int Build)? GetVersion();
        bool IsWindow(long handle);
        /// <summary>Session of the process that owns the window, or null.</summary>
        uint? GetWindowSession(long handle);
        uint? GetOwnSession();
    }

    [SupportedOSPlatform("windows")]
    internal sealed class NativeWindows : IAssistWindows
    {
        // Layout: RTL_OSVERSIONINFOEXW (wdm.h) = OSVERSIONINFOEXW (winnt.h). RtlGetVersion is not subject to the compatibility
        // manifest (same call as the service).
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

        [DllImport("ntdll.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern int RtlGetVersion(ref OsVersionInfoEx versionInformation);

        [DllImport("user32.dll", ExactSpelling = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool IsWindow(IntPtr hWnd);

        [DllImport("user32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool ProcessIdToSessionId(uint processId, out uint sessionId);

        public (byte ProductType, ushort SuiteMask, int Build)? GetVersion()
        {
            try
            {
                OsVersionInfoEx info = new OsVersionInfoEx { CSDVersion = "" };
                info.OSVersionInfoSize = Marshal.SizeOf<OsVersionInfoEx>();
                if (RtlGetVersion(ref info) != 0) return null;
                return (info.ProductType, info.SuiteMask, info.BuildNumber);
            }
            catch (Exception) { return null; }
        }

        bool IAssistWindows.IsWindow(long handle) { return handle > 0 && IsWindow(new IntPtr(handle)); }

        public uint? GetWindowSession(long handle)
        {
            if (handle <= 0) return null;
            uint thread = GetWindowThreadProcessId(new IntPtr(handle), out uint processId);
            if (thread == 0 || processId == 0) return null;
            return ProcessIdToSessionId(processId, out uint session) ? session : null;
        }

        public uint? GetOwnSession()
        {
            return ProcessIdToSessionId((uint)Environment.ProcessId, out uint session) ? session : null;
        }
    }

    /// <summary>
    /// Limits the DLL search of this process to the program folder and System32. With the standard search order a library loaded by
    /// name (by this program, the .NET runtime or a package, also later ones such as the WinRT projection for the sign-in) is also
    /// taken from the working folder or from a folder of PATH (folders a user can write). After SetDefaultDllDirectories every load
    /// by name (LoadLibrary, LoadLibraryEx without search flags, DllImport) searches
    /// only these two folders. The setting holds for the life of the process and cannot be undone.
    /// See https://learn.microsoft.com/windows/win32/api/libloaderapi/nf-libloaderapi-setdefaultdlldirectories and
    /// https://learn.microsoft.com/windows/win32/dlls/dynamic-link-library-search-order.
    /// </summary>
    [SupportedOSPlatform("windows")]
    internal static class AssistDllSearch
    {
        // libloaderapi.h
        internal const uint LoadLibrarySearchApplicationDir = 0x00000200;
        internal const uint LoadLibrarySearchSystem32 = 0x00000800;
        internal const uint Directories = LoadLibrarySearchApplicationDir | LoadLibrarySearchSystem32;

        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool SetDefaultDllDirectories(uint directoryFlags);

        /// <summary>True when the search order was set. Without it the program must not go on (fail closed).</summary>
        internal static bool Restrict()
        {
            try { return SetDefaultDllDirectories(Directories); }
            catch (Exception) { return false; }
        }
    }

    internal static class AssistWindowsCheck
    {
        internal const int MinimumBuild = 26200;
        const byte VerNtWorkstation = 1;
        const ushort VerSuiteTerminal = 0x0010;
        const ushort VerSuiteSingleUserTs = 0x0100;
        static readonly Regex HandlePattern = new Regex(@"^[1-9][0-9]{0,19}\z", RegexOptions.CultureInvariant);

        /// <summary>Windows 11: product type workstation, not in application server mode, build 26200 or newer (no upper limit).</summary>
        internal static bool IsWindows11(IAssistWindows windows)
        {
            var version = windows.GetVersion();
            if (version == null) return false;
            if (version.Value.ProductType != VerNtWorkstation) return false;
            if ((version.Value.SuiteMask & VerSuiteTerminal) != 0 && (version.Value.SuiteMask & VerSuiteSingleUserTs) == 0) return false;
            return version.Value.Build >= MinimumBuild;
        }

        /// <summary>The window handle of --parent-window: digits only, an existing window of the own Windows session. Else null.</summary>
        internal static long? CheckParentWindow(string text, IAssistWindows windows)
        {
            if (text == null || !HandlePattern.IsMatch(text)) return null;
            if (!long.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out long handle) || handle <= 0) return null;
            if (!windows.IsWindow(handle)) return null;
            uint? own = windows.GetOwnSession();
            uint? owner = windows.GetWindowSession(handle);
            if (own == null || owner == null || own.Value != owner.Value) return null;
            return handle;
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Command line and input.
    // ------------------------------------------------------------------------------------------------------------------------

    internal sealed class AssistCommand
    {
        public string Verb = "";
        public string? ParentWindowText;
    }

    internal static class AssistCommandLine
    {
        internal static readonly string[] Verbs = { "analyze", "outcome", "schema" };

        /// <summary>Exactly one verb, optionally followed by exactly "--parent-window" and one value. Anything else: null (exit 60).</summary>
        internal static AssistCommand? Parse(string[] args)
        {
            if (args == null || (args.Length != 1 && args.Length != 3)) return null;
            if (!Verbs.Contains(args[0], StringComparer.Ordinal)) return null;
            AssistCommand command = new AssistCommand { Verb = args[0] };
            if (args.Length == 3)
            {
                if (!string.Equals(args[1], "--parent-window", StringComparison.Ordinal)) return null;
                command.ParentWindowText = args[2] ?? "";
            }
            return command;
        }
    }

    /// <summary>Checked input of the window.</summary>
    internal sealed class AssistInput
    {
        public JsonObject Arguments = new JsonObject();
        public string RequestId = "";
        public string DataMode = "";
        public HashSet<string> OfferedActionIds = new HashSet<string>(StringComparer.Ordinal);
        public List<AssistQuestion>? PreviousQuestions;
        public string PreviousAnalysisId = "";
        public bool IsFollowUp;
    }

    internal sealed class AssistQuestion
    {
        public string Id = "";
        public string Text = "";
        public List<(string Id, string Text)> Answers = new List<(string, string)>();
    }

    internal static class AssistPatterns
    {
        internal static readonly Regex Guid = new Regex(@"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\z", RegexOptions.CultureInvariant);
        internal static readonly Regex ActionId = new Regex(@"^[A-Za-z0-9_.-]{1,64}\z", RegexOptions.CultureInvariant);
        internal static readonly Regex QuestionId = new Regex(@"^[a-z0-9_]{1,32}\z", RegexOptions.CultureInvariant);
        internal static readonly Regex Reference = new Regex(@"^[A-Za-z0-9_.-]{1,32}\z", RegexOptions.CultureInvariant);
        internal static readonly Regex WebHost = new Regex(@"^(?=.{1,253}\z)[a-z0-9-]{1,63}(\.[a-z0-9-]{1,63})+\z", RegexOptions.CultureInvariant);
        internal static readonly Regex Generator = new Regex(@"^[\p{L}\p{N} ._:/()-]{1,60}\z", RegexOptions.CultureInvariant);
        // Characters that are dropped from every text of an answer: C0 and C1 controls, line and paragraph separators and the
        // direction marks (same list as the schemas in docs\schemas).
        internal static readonly Regex Unwanted = new Regex(@"[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]", RegexOptions.CultureInvariant);
    }

    internal static class AssistInputCheck
    {
        internal const int MaxInputBytes = 16 * 1024;
        internal const int MaxOfferedActions = 100;
        internal const int MaxFollowUpAnswers = 3;
        internal const int MaxExecutedActions = 3;
        // The health row of the company apps; its detail text names the apps.
        internal const string ApplicationsCheck = "Applications";
        internal static readonly string[] DeviceBlocks = { "windows", "uptimeDays", "disks", "health", "security", "network", "apps", "updates" };
        internal static readonly string[] RequiredBlocks = { "schemaVersion", "requestId", "client", "dataMode", "identity", "problem", "history", "catalog" };
        static readonly string[] AnalyzeKeys = { "schemaVersion", "requestId", "client", "dataMode", "identity", "problem", "device", "history", "catalog", "followUp" };
        // Keys of identity per field of Assist_IdentifiedFields (TargetHostnames and FreeTextUnmasked have no key of their own).
        static readonly Dictionary<string, string> IdentityKeys = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            ["ComputerName"] = "computerName",
            ["UserPrincipalName"] = "userPrincipalName",
            ["EntraDeviceId"] = "entraDeviceId",
            ["IntuneDeviceId"] = "intuneDeviceId",
            ["SerialNumber"] = "serialNumber",
            ["NetworkAddresses"] = "networkAddresses",
            ["ProxyAddress"] = "proxyAddress",
        };

        static AssistStopException Invalid(string reason) { return new AssistStopException(AssistExit.InputInvalid, reason); }

        /// <summary>Parses the UTF-8 bytes of stdin into one JSON object (no comments, no trailing commas, depth 16).</summary>
        internal static JsonObject ParseObject(byte[] bytes)
        {
            if (bytes.Length > MaxInputBytes) throw Invalid("The input is larger than 16 KB.");
            if (bytes.Length == 0) return new JsonObject();
            string text;
            try { text = new UTF8Encoding(false, true).GetString(bytes); }
            catch (DecoderFallbackException) { throw Invalid("The input is not UTF-8."); }
            if (text.Length > 0 && text[0] == '\uFEFF') text = text.Substring(1);
            if (text.Trim().Length == 0) return new JsonObject();
            try
            {
                JsonNode? node = JsonNode.Parse(text, new JsonNodeOptions { PropertyNameCaseInsensitive = false },
                    new JsonDocumentOptions { MaxDepth = 16, AllowTrailingCommas = false, CommentHandling = JsonCommentHandling.Disallow });
                if (node is JsonObject obj) return obj;
            }
            catch (JsonException) { }
            catch (ArgumentException) { }
            throw Invalid("The input is not a JSON object.");
        }

        static string? GetString(JsonObject obj, string key)
        {
            if (!obj.TryGetPropertyValue(key, out JsonNode? node) || node is not JsonValue value) return null;
            return value.TryGetValue(out string? text) ? text : null;
        }

        static void OnlyKeys(JsonObject obj, IEnumerable<string> allowed, string what)
        {
            HashSet<string> set = new HashSet<string>(allowed, StringComparer.Ordinal);
            foreach (var pair in obj) { if (!set.Contains(pair.Key)) throw Invalid(what + " has an unknown field."); }
        }

        /// <summary>Envelope of schema: nothing or an empty object.</summary>
        internal static void CheckSchemaInput(JsonObject envelope)
        {
            if (envelope.Count != 0) throw Invalid("schema takes no input.");
        }

        /// <summary>Envelope and arguments of analyze. The payload is never changed except for the device blocks (see Trim).</summary>
        internal static AssistInput CheckAnalyze(JsonObject envelope, AssistSettings settings)
        {
            OnlyKeys(envelope, new[] { "arguments", "previous" }, "The input");
            if (!envelope.TryGetPropertyValue("arguments", out JsonNode? argumentsNode) || argumentsNode is not JsonObject arguments) throw Invalid("arguments is missing.");
            OnlyKeys(arguments, AnalyzeKeys, "arguments");
            foreach (string key in RequiredBlocks) { if (!arguments.ContainsKey(key)) throw Invalid("A required block is missing."); }
            if (!(arguments["schemaVersion"] is JsonValue schemaValue && schemaValue.TryGetValue(out int schemaVersion) && schemaVersion == 1)) throw Invalid("schemaVersion is not 1.");
            string? requestId = GetString(arguments, "requestId");
            if (requestId == null || !AssistPatterns.Guid.IsMatch(requestId)) throw Invalid("requestId is not a GUID.");
            string? dataMode = GetString(arguments, "dataMode");
            if (dataMode != "Pseudonymized" && dataMode != "Identified") throw Invalid("dataMode is unknown.");
            if (dataMode == "Identified")
            {
                // The user can only lower the data mode, never raise it above the configuration.
                if (settings.DataMode != "Identified") throw Invalid("Identified is not allowed by the configuration.");
                if (arguments["identity"] is not JsonObject identity || identity.Count == 0) throw Invalid("identity is missing.");
                HashSet<string> allowedKeys = new HashSet<string>(settings.IdentifiedFields.Where(IdentityKeys.ContainsKey).Select(field => IdentityKeys[field]), StringComparer.Ordinal);
                foreach (var pair in identity) { if (!allowedKeys.Contains(pair.Key)) throw Invalid("identity has a field the configuration does not allow."); }
            }
            else if (arguments["identity"] != null) throw Invalid("identity must be null with Pseudonymized.");
            if (arguments.TryGetPropertyValue("device", out JsonNode? deviceNode))
            {
                if (deviceNode is not JsonObject device) throw Invalid("device is not an object.");
                OnlyKeys(device, DeviceBlocks, "device");
            }
            if (arguments["problem"] is not JsonObject || arguments["history"] is not JsonObject || arguments["client"] is not JsonObject) throw Invalid("A block has the wrong type.");
            if (arguments["catalog"] is not JsonObject catalog || catalog["offeredActionIds"] is not JsonArray offered || offered.Count > MaxOfferedActions) throw Invalid("catalog.offeredActionIds is invalid.");
            AssistInput input = new AssistInput { Arguments = arguments, RequestId = requestId, DataMode = dataMode };
            foreach (JsonNode? item in offered)
            {
                if (item is not JsonValue value || !value.TryGetValue(out string? id) || !AssistPatterns.ActionId.IsMatch(id)) throw Invalid("An offered action ID is invalid.");
                input.OfferedActionIds.Add(id);
            }

            bool hasFollowUp = arguments.ContainsKey("followUp");
            bool hasPrevious = envelope.ContainsKey("previous");
            if (hasFollowUp != hasPrevious) throw Invalid("followUp and previous belong together.");
            if (hasFollowUp)
            {
                if (envelope["previous"] is not JsonObject previous) throw Invalid("previous is not an object.");
                OnlyKeys(previous, new[] { "analysisId", "followUpQuestions" }, "previous");
                string? previousId = GetString(previous, "analysisId");
                if (previousId == null || !AssistPatterns.Guid.IsMatch(previousId)) throw Invalid("previous.analysisId is invalid.");
                // The questions of the first answer are checked again with the same rules as an answer of the gateway.
                List<AssistQuestion> questions = AssistResponseCheck.CheckQuestions(previous["followUpQuestions"]);
                if (questions.Count == 0) throw Invalid("previous has no valid question.");
                CheckFollowUp(arguments["followUp"], previousId, questions);
                input.IsFollowUp = true;
                input.PreviousAnalysisId = previousId;
                input.PreviousQuestions = questions;
            }
            return input;
        }

        /// <summary>followUp: the analysisId of the first answer and only question and answer IDs that the first answer gave.</summary>
        static void CheckFollowUp(JsonNode? node, string previousId, List<AssistQuestion> questions)
        {
            if (node is not JsonObject followUp) throw Invalid("followUp is not an object.");
            OnlyKeys(followUp, new[] { "analysisId", "answers" }, "followUp");
            string? analysisId = GetString(followUp, "analysisId");
            if (analysisId == null || !string.Equals(analysisId, previousId, StringComparison.OrdinalIgnoreCase)) throw Invalid("followUp.analysisId is not the one of the first answer.");
            if (followUp["answers"] is not JsonArray answers || answers.Count < 1 || answers.Count > MaxFollowUpAnswers) throw Invalid("followUp.answers is invalid.");
            HashSet<string> seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (JsonNode? item in answers)
            {
                if (item is not JsonObject answer) throw Invalid("A follow-up answer is not an object.");
                OnlyKeys(answer, new[] { "questionId", "answerId" }, "A follow-up answer");
                string? questionId = GetString(answer, "questionId");
                string? answerId = GetString(answer, "answerId");
                AssistQuestion? question = questions.FirstOrDefault(q => string.Equals(q.Id, questionId, StringComparison.Ordinal));
                if (question == null || answerId == null || !question.Answers.Any(a => string.Equals(a.Id, answerId, StringComparison.Ordinal))) throw Invalid("A follow-up answer was not offered by the first answer.");
                if (!seen.Add(question.Id)) throw Invalid("A question is answered twice.");
            }
        }

        /// <summary>Arguments of outcome (concept 6.3): exactly the fields of the schema, no free text.</summary>
        internal static JsonObject CheckOutcome(JsonObject envelope)
        {
            OnlyKeys(envelope, new[] { "arguments" }, "The input");
            if (envelope["arguments"] is not JsonObject arguments) throw Invalid("arguments is missing.");
            OnlyKeys(arguments, new[] { "schemaVersion", "analysisId", "helped", "executedActions", "escalatedToTicket" }, "arguments");
            if (!(arguments["schemaVersion"] is JsonValue s && s.TryGetValue(out int version) && version == 1)) throw Invalid("schemaVersion is not 1.");
            string? analysisId = GetString(arguments, "analysisId");
            if (analysisId == null || !AssistPatterns.Guid.IsMatch(analysisId)) throw Invalid("analysisId is invalid.");
            if (!(arguments["helped"] is JsonValue h && h.TryGetValue(out bool _))) throw Invalid("helped is not a boolean.");
            if (!(arguments["escalatedToTicket"] is JsonValue e && e.TryGetValue(out bool _))) throw Invalid("escalatedToTicket is not a boolean.");
            if (arguments["executedActions"] is not JsonArray actions || actions.Count > MaxExecutedActions) throw Invalid("executedActions is invalid.");
            foreach (JsonNode? item in actions)
            {
                if (item is not JsonObject action) throw Invalid("An executed action is not an object.");
                OnlyKeys(action, new[] { "actionId", "result", "exitCode" }, "An executed action");
                string? id = GetString(action, "actionId");
                string? result = GetString(action, "result");
                if (id == null || !AssistPatterns.ActionId.IsMatch(id) || (result != "Success" && result != "Failed")) throw Invalid("An executed action is invalid.");
                if (!(action["exitCode"] is JsonValue c && c.TryGetValue(out long code) && code >= int.MinValue && code <= uint.MaxValue)) throw Invalid("exitCode is invalid.");
            }
            return arguments;
        }

        /// <summary>
        /// Assist_Include_AppNames = False: the names of the company apps do not leave the device, also when the window sent them.
        /// Same rule as the window (DiagnosticPayload.ps1): device.apps without "name" (the error code stays) and the health row
        /// "Applications" without "detail" (it names the apps). Nothing is added.
        /// </summary>
        internal static void RemoveAppNames(JsonObject arguments, AssistSettings settings)
        {
            if (settings.IncludeAppNames) return;
            if (arguments["device"] is not JsonObject device) return;
            if (device["apps"] is JsonArray apps)
            {
                foreach (JsonNode? item in apps) { if (item is JsonObject app) app.Remove("name"); }
            }
            if (device["health"] is JsonArray health)
            {
                foreach (JsonNode? item in health)
                {
                    if (item is JsonObject row && string.Equals(GetString(row, "check"), ApplicationsCheck, StringComparison.Ordinal)) row.Remove("detail");
                }
            }
        }

        /// <summary>
        /// Device blocks of the gateway (concept 6.5): only blocks that the input schema names and that SelfX knows stay; a block is
        /// never added and no field inside a block is added. Returns the names that are sent.
        /// </summary>
        internal static string[] TrimDeviceBlocks(JsonObject arguments, IReadOnlyCollection<string> schemaBlocks)
        {
            if (arguments["device"] is not JsonObject device) return Array.Empty<string>();
            foreach (string name in device.Select(pair => pair.Key).ToArray())
            {
                if (!schemaBlocks.Contains(name)) device.Remove(name);
            }
            if (device.Count == 0) { arguments.Remove("device"); return Array.Empty<string>(); }
            return device.Select(pair => pair.Key).ToArray();
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Tools and input schema of the gateway.
    // ------------------------------------------------------------------------------------------------------------------------

    internal sealed class AssistToolInfo
    {
        public string Name = "";
        public JsonElement InputSchema;
    }

    internal sealed class AssistSchemaInfo
    {
        public string[] DeviceBlocks = Array.Empty<string>();
        public bool HasFollowUp;
    }

    internal static class AssistTools
    {
        internal const string AnalyzePrefix = "selfx_analyze_v";
        internal const string OutcomePrefix = "selfx_report_outcome_v";
        // The versions this build knows. A new schema gets a new tool name (concept 6.4).
        internal static readonly int[] KnownAnalyzeVersions = { 1 };
        internal static readonly int[] KnownOutcomeVersions = { 1 };
        internal const int MaxSchemaBytes = 16 * 1024;
        // Levels of the described data, not of the schema document (see DataDepth).
        internal const int MaxSchemaDepth = 8;

        /// <summary>The highest known version of prefix + N that the gateway offers, or null (exit 40).</summary>
        internal static AssistToolInfo? Select(IEnumerable<AssistToolInfo> tools, string prefix, int[] known)
        {
            AssistToolInfo? best = null;
            int bestVersion = 0;
            foreach (AssistToolInfo tool in tools)
            {
                if (tool.Name == null || !tool.Name.StartsWith(prefix, StringComparison.Ordinal)) continue;
                string number = tool.Name.Substring(prefix.Length);
                if (!Regex.IsMatch(number, @"^[1-9][0-9]{0,3}\z", RegexOptions.CultureInvariant)) continue;
                int version = int.Parse(number, NumberStyles.None, CultureInfo.InvariantCulture);
                if (!known.Contains(version) || version <= bestVersion) continue;
                best = tool;
                bestVersion = version;
            }
            return best;
        }

        static readonly string[] ChildSchemaMaps = { "properties", "patternProperties" };
        static readonly string[] ChildSchemaLists = { "prefixItems" };
        static readonly string[] SameLevelLists = { "oneOf", "anyOf", "allOf" };

        /// <summary>
        /// Levels of the described data (gateway contract 2.1): every object or array a schema describes is one level, a plain value
        /// none. The nesting of the schema document itself does not count. The arguments object is level 1.
        /// </summary>
        internal static int DataDepth(JsonElement schema)
        {
            if (schema.ValueKind != JsonValueKind.Object) return 0;
            int below = 0;
            bool container = false;
            foreach (string name in ChildSchemaMaps)
            {
                if (!schema.TryGetProperty(name, out JsonElement map) || map.ValueKind != JsonValueKind.Object) continue;
                container = true;
                foreach (JsonProperty property in map.EnumerateObject()) below = Math.Max(below, DataDepth(property.Value));
            }
            foreach (string name in new[] { "items", "additionalProperties" })
            {
                if (!schema.TryGetProperty(name, out JsonElement child) || child.ValueKind != JsonValueKind.Object) continue;
                container = true;
                below = Math.Max(below, DataDepth(child));
            }
            foreach (string name in ChildSchemaLists)
            {
                if (!schema.TryGetProperty(name, out JsonElement list) || list.ValueKind != JsonValueKind.Array) continue;
                container = true;
                foreach (JsonElement item in list.EnumerateArray()) below = Math.Max(below, DataDepth(item));
            }
            if (schema.TryGetProperty("type", out JsonElement type) && type.ValueKind == JsonValueKind.String)
            {
                string? kind = type.GetString();
                if (kind == "object" || kind == "array") container = true;
            }
            int same = 0;
            foreach (string name in SameLevelLists)
            {
                if (!schema.TryGetProperty(name, out JsonElement list) || list.ValueKind != JsonValueKind.Array) continue;
                foreach (JsonElement item in list.EnumerateArray()) same = Math.Max(same, DataDepth(item));
            }
            return Math.Max(same, container ? below + 1 : 0);
        }

        /// <summary>
        /// The annotation "x-mcp-header" (gateway contract 2.1: MUST NOT be used): a client that follows it copies a value of the
        /// payload into an HTTP header. A schema that names it anywhere is refused.
        /// </summary>
        internal const string HeaderAnnotation = "x-mcp-header";

        static bool HasHeaderAnnotation(JsonElement element)
        {
            if (element.ValueKind == JsonValueKind.Object)
            {
                foreach (JsonProperty property in element.EnumerateObject())
                {
                    if (property.NameEquals(HeaderAnnotation) || HasHeaderAnnotation(property.Value)) return true;
                }
            }
            else if (element.ValueKind == JsonValueKind.Array)
            {
                foreach (JsonElement item in element.EnumerateArray()) { if (HasHeaderAnnotation(item)) return true; }
            }
            return false;
        }

        static bool HasExternalReference(JsonElement element)
        {
            if (element.ValueKind == JsonValueKind.Object)
            {
                foreach (JsonProperty property in element.EnumerateObject())
                {
                    if (property.NameEquals("$ref") || property.NameEquals("$dynamicRef"))
                    {
                        // Only a reference inside the schema itself ("#...") is tolerated; it is never resolved.
                        if (property.Value.ValueKind != JsonValueKind.String || !(property.Value.GetString() ?? "").StartsWith("#", StringComparison.Ordinal)) return true;
                    }
                    if (HasExternalReference(property.Value)) return true;
                }
            }
            else if (element.ValueKind == JsonValueKind.Array)
            {
                foreach (JsonElement item in element.EnumerateArray()) { if (HasExternalReference(item)) return true; }
            }
            return false;
        }

        /// <summary>
        /// Reads the input schema of selfx_analyze_v1 without running it: size at most 16 KB, at most 8 levels of data, no external $ref,
        /// no x-mcp-header,
        /// every required block under properties. Returns the known device blocks it names under properties.device.properties.
        /// </summary>
        internal static AssistSchemaInfo ReadSchema(JsonElement schema)
        {
            if (schema.ValueKind != JsonValueKind.Object) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema is not an object.");
            if (Encoding.UTF8.GetByteCount(schema.GetRawText()) > MaxSchemaBytes) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema is larger than 16 KB.");
            if (DataDepth(schema) > MaxSchemaDepth) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema describes data that is nested too deeply.");
            if (HasHeaderAnnotation(schema)) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema asks for a value in an HTTP header.");
            if (HasExternalReference(schema)) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema refers to an external document.");
            if (!schema.TryGetProperty("properties", out JsonElement properties) || properties.ValueKind != JsonValueKind.Object) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema has no properties.");
            foreach (string required in AssistInputCheck.RequiredBlocks)
            {
                if (!properties.TryGetProperty(required, out _)) throw new AssistStopException(AssistExit.InvalidResponse, "The input schema lacks a required block.");
            }
            AssistSchemaInfo info = new AssistSchemaInfo { HasFollowUp = properties.TryGetProperty("followUp", out _) };
            List<string> blocks = new List<string>();
            if (properties.TryGetProperty("device", out JsonElement device) && device.ValueKind == JsonValueKind.Object
                && device.TryGetProperty("properties", out JsonElement deviceProperties) && deviceProperties.ValueKind == JsonValueKind.Object)
            {
                foreach (string known in AssistInputCheck.DeviceBlocks)
                {
                    if (deviceProperties.TryGetProperty(known, out _)) blocks.Add(known);
                }
            }
            info.DeviceBlocks = blocks.ToArray();
            return info;
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Answer of the gateway (concept 6.2 and 6.6).
    // ------------------------------------------------------------------------------------------------------------------------

    internal sealed class AssistAnswerFacts
    {
        public string AnswerSource = "Model";
        public int SourceCount;
        public string GeneratorService = "";
        public string GeneratorModel = "";
    }

    internal static class AssistResponseCheck
    {
        internal const int MaxOutputBytes = 32 * 1024;
        // Limits of the answer schema (docs\schemas).
        internal const int MaxSummaryLength = 600;
        internal const int MaxSteps = 5;
        internal const int MaxStepLength = 200;
        internal const int MaxSuggestions = 3;
        internal const int MaxReasonLength = 200;
        internal const int MaxQuestions = 3;
        internal const int MaxQuestionTextLength = 150;
        internal const int MinAnswersPerQuestion = 2;
        internal const int MaxAnswersPerQuestion = 4;
        internal const int MaxAnswerTextLength = 40;
        internal const int MaxSources = 5;
        internal const int MaxSourceTitleLength = 120;
        internal const int MaxGeneratorServiceLength = 40;
        internal const int MaxGeneratorModelLength = 60;
        internal const int MaxTicketHintLength = 500;
        static readonly string[] AnswerSources = { "KnowledgeBase", "Web", "Mixed", "Model" };
        static readonly string[] Confidences = { "Low", "Medium", "High" };

        static AssistStopException Invalid(string reason) { return new AssistStopException(AssistExit.InvalidResponse, reason); }

        /// <summary>Removes unwanted characters and trims; cuts to maxLength without splitting a surrogate pair.</summary>
        internal static string Clean(string text, int maxLength)
        {
            string clean = AssistPatterns.Unwanted.Replace(text ?? "", "").Trim();
            if (clean.Length <= maxLength) return clean;
            int length = maxLength;
            if (length > 0 && char.IsHighSurrogate(clean[length - 1])) length--;
            return clean.Substring(0, length).TrimEnd();
        }

        static bool TryString(JsonElement parent, string name, out string value)
        {
            value = "";
            if (!parent.TryGetProperty(name, out JsonElement element) || element.ValueKind != JsonValueKind.String) return false;
            value = element.GetString() ?? "";
            return true;
        }

        /// <summary>Question text without cutting: a text that is too long or empty after cleaning drops the question (concept 6.6).</summary>
        static bool TryExactText(JsonElement parent, string name, int maxLength, out string text)
        {
            text = "";
            if (!TryString(parent, name, out string raw)) return false;
            string clean = AssistPatterns.Unwanted.Replace(raw, "").Trim();
            if (clean.Length < 1 || clean.Length > maxLength) return false;
            text = clean;
            return true;
        }

        /// <summary>
        /// followUpQuestions: more than 3 = all dropped; a question with a wrong ID, a duplicate ID, a text that is too long or
        /// 2 to 4 answers not met is dropped. Used for the answer of the gateway and again for the questions the window sends back.
        /// </summary>
        internal static List<AssistQuestion> CheckQuestions(JsonNode? node)
        {
            if (node == null) return new List<AssistQuestion>();
            using JsonDocument document = JsonDocument.Parse(node.ToJsonString());
            return CheckQuestions(document.RootElement);
        }

        internal static List<AssistQuestion> CheckQuestions(JsonElement element)
        {
            List<AssistQuestion> questions = new List<AssistQuestion>();
            if (element.ValueKind != JsonValueKind.Array || element.GetArrayLength() > MaxQuestions) return questions;
            foreach (JsonElement item in element.EnumerateArray())
            {
                if (item.ValueKind != JsonValueKind.Object) continue;
                if (!TryString(item, "id", out string id) || !AssistPatterns.QuestionId.IsMatch(id)) continue;
                if (questions.Any(q => q.Id == id)) continue;
                if (!TryExactText(item, "text", MaxQuestionTextLength, out string text)) continue;
                if (!item.TryGetProperty("answers", out JsonElement answers) || answers.ValueKind != JsonValueKind.Array) continue;
                int count = answers.GetArrayLength();
                if (count < MinAnswersPerQuestion || count > MaxAnswersPerQuestion) continue;
                AssistQuestion question = new AssistQuestion { Id = id, Text = text };
                bool valid = true;
                foreach (JsonElement answer in answers.EnumerateArray())
                {
                    if (answer.ValueKind != JsonValueKind.Object || !TryString(answer, "id", out string answerId) || !AssistPatterns.QuestionId.IsMatch(answerId)
                        || question.Answers.Any(a => a.Id == answerId) || !TryExactText(answer, "text", MaxAnswerTextLength, out string answerText)) { valid = false; break; }
                    question.Answers.Add((answerId, answerText));
                }
                if (valid) questions.Add(question);
            }
            return questions;
        }

        /// <summary>
        /// Checks structuredContent of selfx_analyze_v1 and builds the answer for the window with known fields only. Missing or
        /// wrong required fields and aiGenerated not true = exit 40; optional fields that do not match are dropped.
        /// </summary>
        internal static JsonObject CheckAnalyzeResult(JsonElement content, AssistInput input, AssistSettings settings, bool allowQuestions, AssistAnswerFacts facts)
        {
            if (content.ValueKind != JsonValueKind.Object) throw Invalid("structuredContent is not an object.");
            if (!content.TryGetProperty("schemaVersion", out JsonElement version) || version.ValueKind != JsonValueKind.Number || !version.TryGetInt32(out int number) || number != 1) throw Invalid("schemaVersion is not 1.");
            if (!TryString(content, "analysisId", out string analysisId) || !AssistPatterns.Guid.IsMatch(analysisId)) throw Invalid("analysisId is invalid.");
            // The machine-readable AI mark of the gateway: without it the answer is not shown (concept 4.5).
            if (!content.TryGetProperty("aiGenerated", out JsonElement mark) || mark.ValueKind != JsonValueKind.True) throw Invalid("aiGenerated is not true.");
            if (!TryString(content, "summary", out string summaryText)) throw Invalid("summary is missing.");

            string answerSource = TryString(content, "answerSource", out string source) && AnswerSources.Contains(source, StringComparer.Ordinal) ? source : "Model";

            JsonObject result = new JsonObject
            {
                ["schemaVersion"] = 1,
                ["analysisId"] = analysisId,
                ["aiGenerated"] = true,
            };

            JsonObject? generator = null;
            if (content.TryGetProperty("generator", out JsonElement gen) && gen.ValueKind == JsonValueKind.Object
                && TryString(gen, "service", out string service) && TryString(gen, "model", out string model)
                && service.Length <= MaxGeneratorServiceLength && model.Length <= MaxGeneratorModelLength && AssistPatterns.Generator.IsMatch(service) && AssistPatterns.Generator.IsMatch(model))
            {
                generator = new JsonObject { ["service"] = service, ["model"] = model };
                facts.GeneratorService = service;
                facts.GeneratorModel = model;
            }

            JsonArray steps = new JsonArray();
            if (content.TryGetProperty("steps", out JsonElement stepList) && stepList.ValueKind == JsonValueKind.Array)
            {
                foreach (JsonElement step in stepList.EnumerateArray())
                {
                    if (steps.Count >= MaxSteps) break;
                    if (step.ValueKind != JsonValueKind.String) continue;
                    string text = Clean(step.GetString() ?? "", MaxStepLength);
                    if (text.Length > 0) steps.Add(text);
                }
            }

            JsonArray suggestions = new JsonArray();
            if (settings.ActionSuggestions && content.TryGetProperty("suggestedActions", out JsonElement actions) && actions.ValueKind == JsonValueKind.Array)
            {
                HashSet<string> seen = new HashSet<string>(StringComparer.Ordinal);
                foreach (JsonElement action in actions.EnumerateArray())
                {
                    if (suggestions.Count >= MaxSuggestions) break;
                    if (action.ValueKind != JsonValueKind.Object || !TryString(action, "actionId", out string id) || !AssistPatterns.ActionId.IsMatch(id)) continue;
                    // Only IDs that this request offered (the window checks them again against its own catalogue).
                    if (!input.OfferedActionIds.Contains(id) || !seen.Add(id)) continue;
                    JsonObject entry = new JsonObject { ["actionId"] = id };
                    if (TryString(action, "reason", out string reason))
                    {
                        string text = Clean(reason, MaxReasonLength);
                        if (text.Length > 0) entry["reason"] = text;
                    }
                    suggestions.Add(entry);
                }
            }

            JsonArray questions = new JsonArray();
            if (allowQuestions && content.TryGetProperty("followUpQuestions", out JsonElement questionList))
            {
                foreach (AssistQuestion question in CheckQuestions(questionList))
                {
                    JsonArray answers = new JsonArray();
                    foreach (var answer in question.Answers) answers.Add(new JsonObject { ["id"] = answer.Id, ["text"] = answer.Text });
                    questions.Add(new JsonObject { ["id"] = question.Id, ["text"] = question.Text, ["answers"] = answers });
                }
            }

            JsonArray sources = new JsonArray();
            if (content.TryGetProperty("sources", out JsonElement sourceList) && sourceList.ValueKind == JsonValueKind.Array && sourceList.GetArrayLength() <= MaxSources)
            {
                foreach (JsonElement item in sourceList.EnumerateArray())
                {
                    if (item.ValueKind != JsonValueKind.Object || !TryString(item, "kind", out string kind) || !TryString(item, "reference", out string reference)) continue;
                    if (!TryExactText(item, "title", MaxSourceTitleLength, out string title)) continue;
                    bool valid = kind switch
                    {
                        "KnowledgeBase" or "Document" => AssistPatterns.Reference.IsMatch(reference),
                        // A Web source names a host only: no scheme, path, port or credentials.
                        "Web" => AssistPatterns.WebHost.IsMatch(reference),
                        _ => false,
                    };
                    if (valid) sources.Add(new JsonObject { ["kind"] = kind, ["title"] = title, ["reference"] = reference });
                }
            }
            // A source without proof is no source: the answer then counts as general knowledge of the model.
            if (answerSource != "Model" && sources.Count == 0) answerSource = "Model";

            result["answerSource"] = answerSource;
            if (generator != null) result["generator"] = generator;
            string summary = Clean(summaryText, MaxSummaryLength);
            // An empty summary is an answer only together with a question (gateway contract 2.2); else nothing could be shown.
            if (summary.Length == 0 && questions.Count == 0) throw Invalid("summary is empty and there is no follow-up question.");
            result["summary"] = summary;
            result["steps"] = steps;
            result["suggestedActions"] = suggestions;
            result["followUpQuestions"] = questions;
            result["sources"] = sources;
            result["escalate"] = content.TryGetProperty("escalate", out JsonElement escalate) && escalate.ValueKind == JsonValueKind.True;
            if (TryString(content, "ticketHint", out string hint))
            {
                string text = Clean(hint, MaxTicketHintLength);
                if (text.Length > 0) result["ticketHint"] = text;
            }
            if (TryString(content, "confidence", out string confidence) && Confidences.Contains(confidence, StringComparer.Ordinal)) result["confidence"] = confidence;

            facts.AnswerSource = answerSource;
            facts.SourceCount = sources.Count;
            return result;
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Network (concept 8.4): private addresses only, allowed hosts only, no proxy, no redirect, response size limit.
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>Name resolution of the connect callback; the tests replace it.</summary>
    internal delegate Task<IPAddress[]> AssistResolver(string host, CancellationToken cancellationToken);

    internal static class OnPremNetworkGuard
    {
        // Connections are not kept longer than this, so a changed DNS answer is checked again on the next connection.
        internal static readonly TimeSpan ConnectionLifetime = TimeSpan.FromMinutes(2);
        // In kilobytes (unit of SocketsHttpHandler.MaxResponseHeadersLength).
        internal const int MaxResponseHeadersKilobytes = 64;
        // The connect timeout is never longer than this, also with a long Assist_TimeoutSeconds.
        internal const int MaxConnectTimeoutSeconds = 30;

        /// <summary>Private (RFC 1918, RFC 4193); loopback, link-local and everything else are not allowed.</summary>
        internal static bool IsPermittedAddress(IPAddress address)
        {
            if (address == null) return false;
            if (address.IsIPv4MappedToIPv6) address = address.MapToIPv4();
            if (IPAddress.IsLoopback(address)) return false;
            byte[] bytes = address.GetAddressBytes();
            return address.AddressFamily switch
            {
                AddressFamily.InterNetwork => bytes[0] == 10 || (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) || (bytes[0] == 192 && bytes[1] == 168),
                AddressFamily.InterNetworkV6 => (bytes[0] & 0xFE) == 0xFC,
                _ => false,
            };
        }

        /// <summary>
        /// Checks the resolved addresses: none = not reachable; with requirePrivate every address must be private (a mixed answer is
        /// refused as a whole, so an attacker cannot add one public address to the list).
        /// </summary>
        internal static IPAddress[] CheckResolved(IPAddress[] addresses, bool requirePrivate)
        {
            if (addresses == null || addresses.Length == 0) throw new HttpRequestException("The assistance endpoint could not be resolved.");
            if (requirePrivate && addresses.Any(a => !IsPermittedAddress(a))) throw new AssistNetworkPolicyException("The assistance endpoint resolves to a non-private address.");
            return addresses;
        }

        /// <summary>The primary handler: no proxy, no redirect, no default credentials, TLS 1.2/1.3, own connect callback.</summary>
        internal static SocketsHttpHandler CreateHandler(AssistSettings settings, TimeSpan connectTimeout, AssistResolver resolver)
        {
            string[] allowedHosts = settings.AllowedHosts;
            bool requirePrivate = settings.RequirePrivateNetwork;
            string[] pins = settings.PinnedCaThumbprints;
            SocketsHttpHandler handler = new SocketsHttpHandler
            {
                UseProxy = false,
                Proxy = null,
                AllowAutoRedirect = false,
                // No credentials at all, so the handler never answers a challenge itself (Negotiate could fall back to NTLM,
                // concept 8.4; SocketsHttpHandler has no switch for the default credentials, Credentials = null means none). Sign-in is done by
                // the delegating handler of the configured way only.
                Credentials = null,
                DefaultProxyCredentials = null,
                PreAuthenticate = false,
                UseCookies = false,
                ConnectTimeout = connectTimeout,
                PooledConnectionLifetime = ConnectionLifetime,
                MaxResponseHeadersLength = MaxResponseHeadersKilobytes,
                AutomaticDecompression = DecompressionMethods.None,
            };
            handler.SslOptions = new SslClientAuthenticationOptions
            {
                EnabledSslProtocols = SslProtocols.Tls12 | SslProtocols.Tls13,
                // A revoked certificate of the gateway is refused. A revocation list that cannot be reached is an error of the
                // chain too (fail closed): the devices must reach the CRL or OCSP address of the issuing CA.
                CertificateRevocationCheckMode = X509RevocationMode.Online,
                RemoteCertificateValidationCallback = (sender, certificate, chain, errors) => CheckCertificate(errors, chain, pins),
            };
            handler.ConnectCallback = (context, cancellationToken) => ConnectAsync(context.DnsEndPoint, allowedHosts, requirePrivate, resolver, cancellationToken);
            return handler;
        }

        /// <summary>
        /// The normal check of Windows decides first (any error = refused). Pinned fingerprints only add a check: one certificate above
        /// the server certificate in the chain must have one of the SHA-256 fingerprints.
        /// </summary>
        internal static bool CheckCertificate(SslPolicyErrors errors, X509Chain? chain, string[] pins)
        {
            if (errors != SslPolicyErrors.None) return false;
            if (pins == null || pins.Length == 0) return true;
            if (chain == null || chain.ChainElements.Count < 2) return false;
            for (int i = 1; i < chain.ChainElements.Count; i++)
            {
                string hash = Convert.ToHexString(SHA256.HashData(chain.ChainElements[i].Certificate.RawData));
                if (pins.Contains(hash, StringComparer.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        internal static async ValueTask<Stream> ConnectAsync(DnsEndPoint endPoint, string[] allowedHosts, bool requirePrivate, AssistResolver resolver, CancellationToken cancellationToken)
        {
            if (!allowedHosts.Contains(endPoint.Host.ToLowerInvariant(), StringComparer.Ordinal)) throw new AssistNetworkPolicyException("The host is not in Assist_AllowedHosts.");
            IPAddress[] addresses = CheckResolved(await resolver(endPoint.Host, cancellationToken).ConfigureAwait(false), requirePrivate);
            foreach (IPAddress address in addresses)
            {
                Socket socket = new Socket(address.AddressFamily, SocketType.Stream, ProtocolType.Tcp) { NoDelay = true };
                try
                {
                    await socket.ConnectAsync(new IPEndPoint(address, endPoint.Port), cancellationToken).ConfigureAwait(false);
                    // The connected address counts, not only the resolved one (DNS rebinding).
                    if (requirePrivate && socket.RemoteEndPoint is IPEndPoint remote && !IsPermittedAddress(remote.Address))
                    {
                        throw new AssistNetworkPolicyException("The connected address is not private.");
                    }
                    return new NetworkStream(socket, ownsSocket: true);
                }
                catch (SocketException)
                {
                    socket.Dispose();
                }
                catch
                {
                    socket.Dispose();
                    throw;
                }
            }
            throw new HttpRequestException("No address of the assistance endpoint is reachable.");
        }

        internal static Task<IPAddress[]> ResolveAsync(string host, CancellationToken cancellationToken)
        {
            return Dns.GetHostAddressesAsync(host, cancellationToken);
        }
    }

    /// <summary>
    /// Outermost handler: every request goes with https to one of the allowed hosts and the port of Assist_Url, or it is refused
    /// before anything is sent. Answers 429 are throttling (exit 50), 403 is a refused sign-in (exit 30), any redirect status is
    /// refused (exit 21).
    /// </summary>
    internal sealed class HostGuardHandler : DelegatingHandler
    {
        readonly string[] allowedHosts;
        readonly int port;

        public HostGuardHandler(AssistSettings settings)
        {
            allowedHosts = settings.AllowedHosts;
            port = new Uri(settings.Url).Port;
        }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Uri? uri = request.RequestUri;
            if (uri == null || !uri.IsAbsoluteUri || !string.Equals(uri.Scheme, "https", StringComparison.Ordinal) || uri.Port != port
                || uri.UserInfo.Length > 0 || !allowedHosts.Contains(uri.Host.ToLowerInvariant(), StringComparer.Ordinal))
            {
                throw new AssistNetworkPolicyException("The request does not go to an allowed host.");
            }
            HttpResponseMessage response = await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
            int status = (int)response.StatusCode;
            if (status == 429) { response.Dispose(); throw new AssistThrottledException(); }
            // Signed in, but not allowed (for example not in the group): a refused sign-in, no switch to another way.
            if (status == 403) { response.Dispose(); throw new AssistAuthenticationException("The assistance gateway refused the access (403)."); }
            if (status >= 300 && status < 400) { response.Dispose(); throw new AssistNetworkPolicyException("The gateway answered with a redirect."); }
            return response;
        }
    }

    /// <summary>Limits the body of every response (also streamed answers): more than the limit ends the run with exit 40.</summary>
    internal sealed class ResponseLimitHandler : DelegatingHandler
    {
        internal const long MaxResponseBytes = 256 * 1024;

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            HttpResponseMessage response = await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
            if (response.Content != null)
            {
                if (response.Content.Headers.ContentLength > MaxResponseBytes) { response.Dispose(); throw new AssistResponseTooLargeException(); }
                Stream inner = await response.Content.ReadAsStreamAsync(cancellationToken).ConfigureAwait(false);
                StreamContent limited = new StreamContent(new LimitedStream(inner, MaxResponseBytes));
                foreach (var header in response.Content.Headers) limited.Headers.TryAddWithoutValidation(header.Key, header.Value);
                response.Content = limited;
            }
            return response;
        }

        sealed class LimitedStream : Stream
        {
            readonly Stream inner;
            readonly long limit;
            long total;

            public LimitedStream(Stream inner, long limit) { this.inner = inner; this.limit = limit; }
            public override bool CanRead => true;
            public override bool CanSeek => false;
            public override bool CanWrite => false;
            public override long Length => throw new NotSupportedException();
            public override long Position { get => total; set => throw new NotSupportedException(); }
            public override void Flush() { }
            public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();
            public override void SetLength(long value) => throw new NotSupportedException();
            public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();

            void Count(int read)
            {
                total += read;
                if (total > limit) throw new AssistResponseTooLargeException();
            }

            public override int Read(byte[] buffer, int offset, int count)
            {
                int read = inner.Read(buffer, offset, count);
                Count(read);
                return read;
            }

            public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default)
            {
                int read = await inner.ReadAsync(buffer, cancellationToken).ConfigureAwait(false);
                Count(read);
                return read;
            }

            public override Task<int> ReadAsync(byte[] buffer, int offset, int count, CancellationToken cancellationToken)
            {
                return ReadAsync(buffer.AsMemory(offset, count), cancellationToken).AsTask();
            }

            protected override void Dispose(bool disposing)
            {
                if (disposing) inner.Dispose();
                base.Dispose(disposing);
            }
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Kerberos only (concept 8.6.1). NTLM is never used: package Kerberos, no Negotiate fallback, outgoing tokens are checked.
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>One security context of Kerberos; the tests replace it.</summary>
    internal interface IKerberosContext : IDisposable
    {
        byte[]? GetOutgoingBlob(ReadOnlySpan<byte> incoming, out NegotiateAuthenticationStatusCode status);
        bool IsMutuallyAuthenticated { get; }
    }

    internal sealed class KerberosContext : IKerberosContext
    {
        // The only package: "Kerberos". Never "Negotiate" (it could choose NTLM) and never "NTLM".
        internal const string PackageName = "Kerberos";
        readonly NegotiateAuthentication negotiate;

        public KerberosContext(string targetName)
        {
            negotiate = new NegotiateAuthentication(CreateOptions(targetName));
        }

        internal static NegotiateAuthenticationClientOptions CreateOptions(string targetName)
        {
            return new NegotiateAuthenticationClientOptions
            {
                Package = PackageName,
                TargetName = targetName,
                Credential = CredentialCache.DefaultNetworkCredentials,
                RequireMutualAuthentication = true,
                AllowedImpersonationLevel = TokenImpersonationLevel.Identification,
            };
        }

        public byte[]? GetOutgoingBlob(ReadOnlySpan<byte> incoming, out NegotiateAuthenticationStatusCode status) => negotiate.GetOutgoingBlob(incoming, out status);
        public bool IsMutuallyAuthenticated => negotiate.IsMutuallyAuthenticated;
        public void Dispose() => negotiate.Dispose();
    }

    internal static class KerberosTokens
    {
        static readonly byte[] NtlmSignature = Encoding.ASCII.GetBytes("NTLMSSP\0");
        // DER of the OID 1.3.6.1.4.1.311.2.2.10 (NTLMSSP mechanism in a SPNEGO token).
        static readonly byte[] NtlmOid = { 0x06, 0x0A, 0x2B, 0x06, 0x01, 0x04, 0x01, 0x82, 0x37, 0x02, 0x02, 0x0A };

        /// <summary>True when a token is or offers NTLM (raw NTLMSSP message or SPNEGO with the NTLM mechanism).</summary>
        internal static bool LooksLikeNtlm(ReadOnlySpan<byte> token)
        {
            return token.IndexOf(NtlmSignature) >= 0 || token.IndexOf(NtlmOid) >= 0;
        }
    }

    internal delegate IKerberosContext KerberosContextFactory(string targetName);

    internal sealed class KerberosOnlyHandler : DelegatingHandler
    {
        const string Scheme = "Negotiate";
        readonly string targetName;
        readonly KerberosContextFactory factory;

        public KerberosOnlyHandler(string targetName, KerberosContextFactory factory)
        {
            if (string.IsNullOrWhiteSpace(targetName)) throw new ArgumentException("The Kerberos target name is empty.", nameof(targetName));
            this.targetName = targetName;
            this.factory = factory;
        }

        /// <summary>
        /// Gets the first token without sending anything: no ticket = AssistCredentialUnavailableException (the next way of
        /// Assist_Auth may be tried), a token that would be NTLM = AssistAuthenticationException.
        /// </summary>
        internal static byte[] GetFirstToken(IKerberosContext context)
        {
            byte[]? token = context.GetOutgoingBlob(ReadOnlySpan<byte>.Empty, out NegotiateAuthenticationStatusCode status);
            if (token == null || token.Length == 0 || (status != NegotiateAuthenticationStatusCode.ContinueNeeded && status != NegotiateAuthenticationStatusCode.Completed))
            {
                throw new AssistCredentialUnavailableException("No Kerberos ticket for the assistance gateway (" + status + ").");
            }
            if (KerberosTokens.LooksLikeNtlm(token)) throw new AssistAuthenticationException("The security package produced an NTLM token; it is not sent.");
            return token;
        }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            using IKerberosContext context = factory(targetName);
            byte[] token = GetFirstToken(context);
            request.Headers.Authorization = new AuthenticationHeaderValue(Scheme, Convert.ToBase64String(token));
            HttpResponseMessage response = await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
            if (response.StatusCode == HttpStatusCode.Unauthorized)
            {
                response.Dispose();
                // No switch to another way and no second attempt (concept 8.6.3); a gateway that offers only NTLM ends here too.
                throw new AssistAuthenticationException("The assistance gateway refused the Kerberos ticket.");
            }
            // Only an answer whose content is used (2xx) must prove the identity of the gateway. Every other status (429,
            // redirects, 403, 4xx and 5xx of the gateway or of a device in front of it) is passed on unchanged: the handlers outside
            // and the MCP client turn it into its own exit code (50, 21, 30, 20), and nothing of such a response reaches the window.
            if (!response.IsSuccessStatusCode) return response;
            if (!TryGetServerToken(response, out byte[]? serverToken) || KerberosTokens.LooksLikeNtlm(serverToken))
            {
                response.Dispose();
                throw new AssistAuthenticationException("The assistance gateway did not prove its identity.");
            }
            byte[]? last = context.GetOutgoingBlob(serverToken, out NegotiateAuthenticationStatusCode status);
            if (status != NegotiateAuthenticationStatusCode.Completed || !context.IsMutuallyAuthenticated || (last != null && last.Length > 0 && KerberosTokens.LooksLikeNtlm(last)))
            {
                response.Dispose();
                throw new AssistAuthenticationException("Mutual authentication with the assistance gateway failed (" + status + ").");
            }
            return response;
        }

        static bool TryGetServerToken(HttpResponseMessage response, out byte[] token)
        {
            token = Array.Empty<byte>();
            foreach (AuthenticationHeaderValue value in response.Headers.WwwAuthenticate)
            {
                if (!string.Equals(value.Scheme, Scheme, StringComparison.OrdinalIgnoreCase) || string.IsNullOrEmpty(value.Parameter)) continue;
                try
                {
                    token = Convert.FromBase64String(value.Parameter);
                    return token.Length > 0;
                }
                catch (FormatException)
                {
                    return false;
                }
            }
            return false;
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // MCP gateway.
    // ------------------------------------------------------------------------------------------------------------------------

    internal sealed class AssistCallResult
    {
        public bool IsError;
        public JsonElement? StructuredContent;
    }

    /// <summary>The two operations SelfX needs. The real one uses the MCP SDK; the tests use a stand-in.</summary>
    internal interface IAssistGateway : IAsyncDisposable
    {
        Task<IReadOnlyList<AssistToolInfo>> ListToolsAsync(CancellationToken cancellationToken);
        Task<AssistCallResult> CallToolAsync(string name, JsonObject arguments, CancellationToken cancellationToken);
    }

    internal delegate Task<IAssistGateway> AssistGatewayFactory(AssistSettings settings, HttpClient httpClient, CancellationToken cancellationToken);

    internal sealed class McpGateway : IAssistGateway
    {
        // MCP revision of the concept (6.4). The client does not fall back to an older revision.
        internal const string ProtocolVersion = "2026-07-28";
        internal const int MaxTools = 200;
        readonly McpClient client;
        readonly HttpClientTransport transport;

        McpGateway(McpClient client, HttpClientTransport transport) { this.client = client; this.transport = transport; }

        internal static async Task<IAssistGateway> CreateAsync(AssistSettings settings, HttpClient httpClient, CancellationToken cancellationToken)
        {
            HttpClientTransportOptions options = new HttpClientTransportOptions
            {
                Endpoint = new Uri(settings.Url),
                TransportMode = HttpTransportMode.StreamableHttp,
                Name = "SelfX",
                // No standalone stream for messages the server starts and no reconnection loop: SelfX only asks and reads the answer.
                EnableStandaloneGetStream = false,
                MaxReconnectionAttempts = 0,
                ConnectionTimeout = TimeSpan.FromSeconds(settings.TimeoutSeconds),
            };
            HttpClientTransport transport = new HttpClientTransport(options, httpClient, null, false);
            McpClientOptions clientOptions = new McpClientOptions
            {
                ProtocolVersion = ProtocolVersion,
                // The version of SelfX travels in the arguments (client.version); the client info names only the contract of the helper.
                ClientInfo = new Implementation { Name = "SelfX.Assist", Version = "1" },
                // Empty: no sampling, no roots, no elicitation. Requests of the server are answered with an error by the SDK.
                Capabilities = new ClientCapabilities(),
                InitializationTimeout = TimeSpan.FromSeconds(settings.TimeoutSeconds),
            };
            McpClient client = await McpClient.CreateAsync(transport, clientOptions, null, cancellationToken).ConfigureAwait(false);
            return new McpGateway(client, transport);
        }

        public async Task<IReadOnlyList<AssistToolInfo>> ListToolsAsync(CancellationToken cancellationToken)
        {
            // One page only (concept 6.4: tools/list once per call); a cursor of the server is not followed.
            ListToolsResult result = await client.ListToolsAsync(new ListToolsRequestParams(), cancellationToken).ConfigureAwait(false);
            List<AssistToolInfo> tools = new List<AssistToolInfo>();
            foreach (Tool tool in result.Tools.Take(MaxTools))
            {
                tools.Add(new AssistToolInfo { Name = tool.Name ?? "", InputSchema = tool.InputSchema });
            }
            return tools;
        }

        public async Task<AssistCallResult> CallToolAsync(string name, JsonObject arguments, CancellationToken cancellationToken)
        {
            Dictionary<string, JsonElement> values = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
            using (JsonDocument document = JsonDocument.Parse(arguments.ToJsonString()))
            {
                foreach (JsonProperty property in document.RootElement.EnumerateObject()) values[property.Name] = property.Value.Clone();
            }
            CallToolResult result = await client.CallToolAsync(new CallToolRequestParams { Name = name, Arguments = values }, cancellationToken).ConfigureAwait(false);
            JsonElement? content = null;
            if (result.StructuredContent is JsonElement element) content = element.Clone();
            return new AssistCallResult { IsError = result.IsError == true, StructuredContent = content };
        }

        public async ValueTask DisposeAsync()
        {
            await client.DisposeAsync().ConfigureAwait(false);
            await transport.DisposeAsync().ConfigureAwait(false);
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Throttle and event log.
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>Times of the last analyses of this user. The tests replace it.</summary>
    internal interface IAssistThrottleStore
    {
        /// <summary>Times in Unix seconds, or null when the stored data cannot be read or is invalid.</summary>
        List<long>? Read();
        void Write(List<long> times);
    }

    internal static class AssistThrottle
    {
        // Assist_MaxRequestsPerHour counts the requests of this window.
        internal const long WindowSeconds = 3600;

        /// <summary>
        /// One more analysis in the last hour allowed? Invalid stored data counts as "limit reached" for this call (a changed file never
        /// gives more requests than a correct one) and is replaced. Times in the future count until they have passed.
        /// </summary>
        internal static bool TryTake(IAssistThrottleStore store, int maxPerHour, DateTimeOffset now)
        {
            long nowSeconds = now.ToUnixTimeSeconds();
            List<long>? times = null;
            try { times = store.Read(); } catch (Exception) { times = null; }
            if (times == null)
            {
                try { store.Write(new List<long>()); } catch (Exception) { }
                return false;
            }
            List<long> recent = times.Where(t => t > nowSeconds - WindowSeconds).OrderBy(t => t).ToList();
            if (recent.Count >= maxPerHour) return false;
            recent.Add(nowSeconds);
            // A store that cannot be written does not block the request (the gateway throttles too).
            try { store.Write(recent); } catch (Exception) { }
            return true;
        }
    }

    /// <summary>
    /// Counter file of the user: %ProgramData%\SelfX\Logs\Users\&lt;SID&gt;\Assist.Requests.txt when that folder belongs to the user and
    /// is no link (same rule as SelfXLog.ps1), otherwise %LOCALAPPDATA%\SelfX\Assist.Requests.txt. One Unix time per line.
    /// </summary>
    [SupportedOSPlatform("windows")]
    internal sealed class FileThrottleStore : IAssistThrottleStore
    {
        const string FileName = "Assist.Requests.txt";
        const int MaxBytes = 4096;
        string? path;

        // The folder is found at the first use: an error there is handled like an unreadable store (AssistThrottle.TryTake).
        string FilePath => path ??= Path.Combine(GetFolder(), FileName);

        static string GetFolder()
        {
            try
            {
                string sid = WindowsIdentity.GetCurrent().User?.Value ?? "";
                string users = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "SelfX", "Logs", "Users");
                DirectoryInfo folder = new DirectoryInfo(Path.Combine(users, sid));
                if (sid.Length > 0 && folder.Exists && (folder.Attributes & FileAttributes.ReparsePoint) == 0)
                {
                    IdentityReference? owner = folder.GetAccessControl().GetOwner(typeof(SecurityIdentifier));
                    if (owner != null && string.Equals(owner.Value, sid, StringComparison.OrdinalIgnoreCase)) return folder.FullName;
                }
            }
            catch (Exception) { }
            string local = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SelfX");
            Directory.CreateDirectory(local);
            return local;
        }

        public List<long>? Read()
        {
            string path = FilePath;
            FileInfo info = new FileInfo(path);
            if (!info.Exists) return new List<long>();
            if ((info.Attributes & FileAttributes.ReparsePoint) != 0 || info.Length > MaxBytes) return null;
            List<long> times = new List<long>();
            foreach (string line in File.ReadAllLines(path, Encoding.ASCII))
            {
                if (line.Length == 0) continue;
                if (!Regex.IsMatch(line, @"^[0-9]{1,12}\z") || !long.TryParse(line, NumberStyles.None, CultureInfo.InvariantCulture, out long value)) return null;
                times.Add(value);
            }
            return times;
        }

        public void Write(List<long> times)
        {
            string path = FilePath;
            FileInfo info = new FileInfo(path);
            if (info.Exists && (info.Attributes & FileAttributes.ReparsePoint) != 0) return;
            File.WriteAllLines(path, times.Select(t => t.ToString(CultureInfo.InvariantCulture)), Encoding.ASCII);
        }
    }

    /// <summary>One record of a call for the event log (concept 28c g): fixed fields, no contents.</summary>
    internal sealed class AssistRecord
    {
        public string Verb = "";
        public string RequestId = "-";
        public string DataMode = "-";
        public string Auth = "-";
        public string SignIn = "Silent";
        public string AnswerSource = "-";
        public int SourceCount;
        public string GeneratorService = "-";
        public string GeneratorModel = "-";
        public string DeviceBlocks = "-";
        public long DurationMs;
        public int ExitCode;
    }

    internal interface IAssistEventSink
    {
        void Write(int id, bool warning, string[] fields);
    }

    /// <summary>
    /// Writes to the event log SelfX with the source SelfXAssist (registered by Install.ps1). Normal users may write to the log (its
    /// default security); the entries come from the user context and are marked as such in docs\Installation.md. A failure is
    /// ignored: the event log is monitoring, not a protection.
    /// </summary>
    [SupportedOSPlatform("windows")]
    internal sealed class EventLogSink : IAssistEventSink
    {
        internal const string SourceName = "SelfXAssist";

        [DllImport("advapi32.dll", EntryPoint = "RegisterEventSourceW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern IntPtr RegisterEventSource(string? serverName, string sourceName);

        [DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool DeregisterEventSource(IntPtr eventLog);

        [DllImport("advapi32.dll", EntryPoint = "ReportEventW", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool ReportEvent(IntPtr eventLog, ushort type, ushort category, uint eventId, IntPtr userSid, ushort numStrings, uint dataSize, string[] strings, IntPtr rawData);

        const ushort EventlogInformationType = 0x0004;
        const ushort EventlogWarningType = 0x0002;

        public void Write(int id, bool warning, string[] fields)
        {
            try
            {
                IntPtr handle = RegisterEventSource(null, SourceName);
                if (handle == IntPtr.Zero) return;
                try { ReportEvent(handle, warning ? EventlogWarningType : EventlogInformationType, 0, (uint)id, IntPtr.Zero, (ushort)fields.Length, 0, fields, IntPtr.Zero); }
                finally { DeregisterEventSource(handle); }
            }
            catch (Exception) { }
        }
    }

    internal static class AssistEvents
    {
        internal const int EventFinished = 4020;
        internal const int EventFailed = 4021;
        internal const int MaxFieldLength = 64;
        internal const int RequestIdLength = 36;
        internal const int MaxDeviceBlocksLength = 200;

        /// <summary>Same cleaning as CleanEventField of the service: no control characters, no "%", length limit, "-" for empty.</summary>
        internal static string Clean(string text, int maxLength)
        {
            StringBuilder clean = new StringBuilder();
            foreach (char c in text ?? "")
            {
                if (clean.Length >= maxLength) break;
                if (char.IsControl(c) || c == '\u2028' || c == '\u2029' || c == '\u0085') continue;
                clean.Append(c == '%' ? '_' : c);
            }
            string value = clean.ToString().Trim();
            return value.Length == 0 ? "-" : value;
        }

        /// <summary>Fields in a fixed order (docs\Installation.md): message, verb, request ID, data mode, sign-in, silent or on click,
        /// answer source, number of sources, generator service, generator model, device blocks, duration in ms, exit code.</summary>
        internal static string[] Fields(AssistRecord record)
        {
            string message = record.ExitCode == 0 ? "AI help: request finished." : "AI help: request ended with an error.";
            return new[]
            {
                message,
                Clean(record.Verb, MaxFieldLength),
                Clean(record.RequestId, RequestIdLength),
                Clean(record.DataMode, MaxFieldLength),
                Clean(record.Auth, MaxFieldLength),
                Clean(record.SignIn, MaxFieldLength),
                Clean(record.AnswerSource, MaxFieldLength),
                record.SourceCount.ToString(CultureInfo.InvariantCulture),
                Clean(record.GeneratorService, AssistResponseCheck.MaxGeneratorServiceLength),
                Clean(record.GeneratorModel, AssistResponseCheck.MaxGeneratorModelLength),
                Clean(record.DeviceBlocks, MaxDeviceBlocksLength),
                record.DurationMs.ToString(CultureInfo.InvariantCulture),
                record.ExitCode.ToString(CultureInfo.InvariantCulture),
            };
        }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // The run.
    // ------------------------------------------------------------------------------------------------------------------------

    /// <summary>Everything a run needs from the outside. The program uses the real parts; the tests set stand-ins.</summary>
    internal sealed class AssistEnvironment
    {
        public Func<AssistPolicy> ReadPolicy = () => new AssistPolicy { Reason = "FileMissing" };
        public IAssistWindows Windows = null!;
        public IAssistThrottleStore Throttle = null!;
        public IAssistEventSink Events = null!;
        public AssistGatewayFactory GatewayFactory = McpGateway.CreateAsync;
        public KerberosContextFactory KerberosFactory = name => new KerberosContext(name);
        public AssistResolver Resolver = OnPremNetworkGuard.ResolveAsync;
        /// <summary>Tests only: the innermost handler instead of the network (a gateway stand-in). Never set by the program.</summary>
        public HttpMessageHandler? PrimaryHandlerForTest;
        public Func<DateTimeOffset> Clock = () => DateTimeOffset.UtcNow;
    }

    internal sealed class AssistRunResult
    {
        public AssistExit Exit;
        public string Output = "";
        public string Reason = "";
        public AssistRecord Record = new AssistRecord();
    }

    internal sealed class AssistRunner
    {
        readonly AssistEnvironment environment;

        // Output for the window: letters of every language stay readable, characters that matter in HTML or XML and control
        // characters stay escaped (the window shows the texts only as TextBlock.Text anyway).
        internal static readonly JsonSerializerOptions OutputOptions = new JsonSerializerOptions { Encoder = JavaScriptEncoder.Create(UnicodeRanges.All) };

        internal AssistRunner(AssistEnvironment environment) { this.environment = environment; }

        /// <summary>Finds the typed reason of an exception, also inside the exceptions of HttpClient and the MCP SDK.</summary>
        internal static AssistExit MapException(Exception exception, out string reason)
        {
            for (Exception? current = exception; current != null; current = current.InnerException)
            {
                switch (current)
                {
                    case AssistStopException stop: reason = stop.Message; return stop.Code;
                    case AssistNetworkPolicyException: reason = current.Message; return AssistExit.NetworkPolicy;
                    case AssistAuthenticationException: reason = current.Message; return AssistExit.AuthFailed;
                    case AssistCredentialUnavailableException: reason = current.Message; return AssistExit.NoCredential;
                    case AssistThrottledException: reason = current.Message; return AssistExit.Throttled;
                    case AssistResponseTooLargeException: reason = current.Message; return AssistExit.InvalidResponse;
                    case AuthenticationException: reason = "TLS: " + current.GetType().Name; return AssistExit.NotReachable;
                }
            }
            for (Exception? current = exception; current != null; current = current.InnerException)
            {
                if (current is OperationCanceledException || current is TimeoutException || current is SocketException || current is HttpRequestException || current is IOException)
                {
                    reason = "Not reachable: " + current.GetType().Name;
                    return AssistExit.NotReachable;
                }
            }
            reason = "Invalid answer: " + exception.GetType().Name;
            return AssistExit.InvalidResponse;
        }

        /// <summary>The ways of signing in that this call may try, in order (concept 8.6.3). A call with a window handle uses Entra ID only.</summary>
        internal static AssistAuthPlan PlanAuth(AssistSettings settings, bool withWindow)
        {
            if (withWindow)
            {
                if (!settings.Auth.Contains("EntraId") || !settings.EntraInteractive) throw new AssistStopException(AssistExit.NoCredential, "Sign-in on click is not allowed by the configuration.");
                throw new AssistStopException(AssistExit.ConfigInvalid, "Entra ID is not part of this build (step 28c-2).");
            }
            return new AssistAuthPlan(settings.Auth);
        }

        internal async Task<AssistRunResult> RunAsync(string[] args, byte[] input)
        {
            AssistRunResult run = new AssistRunResult();
            Stopwatch watch = Stopwatch.StartNew();
            try
            {
                AssistCommand command = AssistCommandLine.Parse(args) ?? throw new AssistStopException(AssistExit.InputInvalid, "Unknown arguments.");
                run.Record.Verb = command.Verb;
                if (!AssistWindowsCheck.IsWindows11(environment.Windows)) throw new AssistStopException(AssistExit.Unavailable, "Not Windows 11.");
                AssistPolicy policy = environment.ReadPolicy();
                if (!policy.Enabled || policy.Values == null)
                {
                    bool off = policy.Reason == "Disabled" || policy.Reason == "FileMissing";
                    throw new AssistStopException(off ? AssistExit.Unavailable : AssistExit.ConfigInvalid, "Configuration: " + policy.Reason);
                }
                AssistSettings settings = policy.Values;
                long? parentWindow = null;
                if (command.ParentWindowText != null)
                {
                    parentWindow = AssistWindowsCheck.CheckParentWindow(command.ParentWindowText, environment.Windows) ?? throw new AssistStopException(AssistExit.InputInvalid, "The window handle is invalid.");
                    run.Record.SignIn = "Click";
                }
                JsonObject envelope = AssistInputCheck.ParseObject(input);
                string output = command.Verb switch
                {
                    "analyze" => await AnalyzeAsync(envelope, settings, parentWindow != null, run.Record).ConfigureAwait(false),
                    "outcome" => await OutcomeAsync(envelope, settings, parentWindow != null, run.Record).ConfigureAwait(false),
                    _ => await SchemaAsync(envelope, settings, parentWindow != null, run.Record).ConfigureAwait(false),
                };
                if (Encoding.UTF8.GetByteCount(output) > AssistResponseCheck.MaxOutputBytes) throw new AssistStopException(AssistExit.InvalidResponse, "The answer is larger than 32 KB.");
                run.Exit = AssistExit.Success;
                run.Output = output;
            }
            catch (Exception ex)
            {
                run.Exit = MapException(ex, out string reason);
                run.Reason = reason;
                run.Output = "";
            }
            run.Record.DurationMs = watch.ElapsedMilliseconds;
            run.Record.ExitCode = (int)run.Exit;
            // A call that never got past the check of the arguments writes no entry (nothing was asked).
            if (run.Record.Verb.Length > 0)
            {
                environment.Events.Write(run.Exit == AssistExit.Success ? AssistEvents.EventFinished : AssistEvents.EventFailed, run.Exit != AssistExit.Success, AssistEvents.Fields(run.Record));
            }
            return run;
        }

        HttpClient CreateHttpClient(ServiceProvider provider) => provider.GetRequiredService<IHttpClientFactory>().CreateClient(HttpClientName);

        internal const string HttpClientName = "SelfX.Assist";

        /// <summary>
        /// HttpClient from IHttpClientFactory with the chain: host guard -> sign-in -> response limit -> primary handler (network guard).
        /// </summary>
        ServiceProvider BuildServices(AssistSettings settings, string way)
        {
            ServiceCollection services = new ServiceCollection();
            IHttpClientBuilder builder = services.AddHttpClient(HttpClientName, client =>
            {
                client.Timeout = TimeSpan.FromSeconds(settings.TimeoutSeconds);
                client.MaxResponseContentBufferSize = ResponseLimitHandler.MaxResponseBytes;
            });
            builder.RemoveAllLoggers();
            builder.SetHandlerLifetime(System.Threading.Timeout.InfiniteTimeSpan);
            builder.ConfigurePrimaryHttpMessageHandler(() => environment.PrimaryHandlerForTest
                ?? OnPremNetworkGuard.CreateHandler(settings, TimeSpan.FromSeconds(Math.Min(settings.TimeoutSeconds, OnPremNetworkGuard.MaxConnectTimeoutSeconds)), environment.Resolver));
            builder.AddHttpMessageHandler(() => new HostGuardHandler(settings));
            if (way == "Kerberos") builder.AddHttpMessageHandler(() => new KerberosOnlyHandler(settings.KerberosTargetName, environment.KerberosFactory));
            builder.AddHttpMessageHandler(() => new ResponseLimitHandler());
            return services.BuildServiceProvider();
        }

        /// <summary>
        /// Chooses the way of signing in before anything is sent: the first way of Assist_Auth for which a credential is there without the
        /// user. EntraId is not part of this build (exit 11).
        /// </summary>
        string ChooseWay(AssistSettings settings, bool withWindow, AssistRecord record)
        {
            AssistAuthPlan plan = PlanAuth(settings, withWindow);
            foreach (string way in plan.Ways)
            {
                record.Auth = way;
                if (way == "EntraId") throw new AssistStopException(AssistExit.ConfigInvalid, "Entra ID is not part of this build (step 28c-2).");
                if (way == "Kerberos")
                {
                    try
                    {
                        using IKerberosContext context = environment.KerberosFactory(settings.KerberosTargetName);
                        KerberosOnlyHandler.GetFirstToken(context);
                        return way;
                    }
                    catch (AssistCredentialUnavailableException)
                    {
                        // The next way of Assist_Auth may try; this happens only before anything was sent to the gateway.
                        continue;
                    }
                }
            }
            throw new AssistStopException(AssistExit.NoCredential, "No credential without the user.");
        }

        async Task<T> WithGatewayAsync<T>(AssistSettings settings, bool withWindow, AssistRecord record, Func<IAssistGateway, CancellationToken, Task<T>> work, Action? beforeConnect = null)
        {
            string way = ChooseWay(settings, withWindow, record);
            // Runs only when a credential is there and before anything is sent (the throttle of analyze).
            beforeConnect?.Invoke();
            using CancellationTokenSource timeout = new CancellationTokenSource(TimeSpan.FromSeconds(settings.TimeoutSeconds));
            using ServiceProvider provider = BuildServices(settings, way);
            HttpClient httpClient = CreateHttpClient(provider);
            await using IAssistGateway gateway = await environment.GatewayFactory(settings, httpClient, timeout.Token).ConfigureAwait(false);
            return await work(gateway, timeout.Token).ConfigureAwait(false);
        }

        async Task<string> SchemaAsync(JsonObject envelope, AssistSettings settings, bool withWindow, AssistRecord record)
        {
            AssistInputCheck.CheckSchemaInput(envelope);
            return await WithGatewayAsync(settings, withWindow, record, async (gateway, token) =>
            {
                IReadOnlyList<AssistToolInfo> tools = await gateway.ListToolsAsync(token).ConfigureAwait(false);
                AssistToolInfo tool = AssistTools.Select(tools, AssistTools.AnalyzePrefix, AssistTools.KnownAnalyzeVersions)
                    ?? throw new AssistStopException(AssistExit.InvalidResponse, "No known version of selfx_analyze.");
                AssistSchemaInfo schema = AssistTools.ReadSchema(tool.InputSchema);
                record.DeviceBlocks = schema.DeviceBlocks.Length == 0 ? "-" : string.Join(",", schema.DeviceBlocks);
                JsonArray list = new JsonArray();
                foreach (string block in schema.DeviceBlocks) list.Add(block);
                return list.ToJsonString(OutputOptions);
            }).ConfigureAwait(false);
        }

        async Task<string> AnalyzeAsync(JsonObject envelope, AssistSettings settings, bool withWindow, AssistRecord record)
        {
            AssistInput input = AssistInputCheck.CheckAnalyze(envelope, settings);
            record.RequestId = input.RequestId;
            record.DataMode = input.DataMode;
            AssistInputCheck.RemoveAppNames(input.Arguments, settings);
            return await WithGatewayAsync(settings, withWindow, record, async (gateway, token) =>
            {
                IReadOnlyList<AssistToolInfo> tools = await gateway.ListToolsAsync(token).ConfigureAwait(false);
                AssistToolInfo tool = AssistTools.Select(tools, AssistTools.AnalyzePrefix, AssistTools.KnownAnalyzeVersions)
                    ?? throw new AssistStopException(AssistExit.InvalidResponse, "No known version of selfx_analyze.");
                AssistSchemaInfo schema = AssistTools.ReadSchema(tool.InputSchema);
                if (input.IsFollowUp && !schema.HasFollowUp) throw new AssistStopException(AssistExit.InvalidResponse, "The gateway takes no follow-up answers.");
                string[] sent = AssistInputCheck.TrimDeviceBlocks(input.Arguments, schema.DeviceBlocks);
                record.DeviceBlocks = sent.Length == 0 ? "-" : string.Join(",", sent);
                if (Encoding.UTF8.GetByteCount(input.Arguments.ToJsonString()) > AssistInputCheck.MaxInputBytes) throw new AssistStopException(AssistExit.InputInvalid, "The arguments are larger than 16 KB.");
                AssistCallResult result = await gateway.CallToolAsync(tool.Name, input.Arguments, token).ConfigureAwait(false);
                if (result.IsError) throw new AssistStopException(AssistExit.InvalidResponse, "The gateway reported an error of the tool.");
                if (result.StructuredContent == null) throw new AssistStopException(AssistExit.InvalidResponse, "structuredContent is missing.");
                AssistAnswerFacts facts = new AssistAnswerFacts();
                // Questions only in the first round and only when the gateway can take the answers.
                JsonObject answer = AssistResponseCheck.CheckAnalyzeResult(result.StructuredContent.Value, input, settings, !input.IsFollowUp && schema.HasFollowUp, facts);
                record.AnswerSource = facts.AnswerSource;
                record.SourceCount = facts.SourceCount;
                if (facts.GeneratorService.Length > 0) { record.GeneratorService = facts.GeneratorService; record.GeneratorModel = facts.GeneratorModel; }
                return answer.ToJsonString(OutputOptions);
            }, () =>
            {
                // Counted only when the request can be sent (a call without a credential uses up nothing). The second round of
                // follow-up questions belongs to the same analysis and is not counted again (concept 6.6).
                if (!input.IsFollowUp && !AssistThrottle.TryTake(environment.Throttle, settings.MaxRequestsPerHour, environment.Clock()))
                {
                    throw new AssistStopException(AssistExit.Throttled, "Too many requests in the last hour.");
                }
            }).ConfigureAwait(false);
        }

        async Task<string> OutcomeAsync(JsonObject envelope, AssistSettings settings, bool withWindow, AssistRecord record)
        {
            if (!settings.SendOutcome) throw new AssistStopException(AssistExit.Unavailable, "Assist_SendOutcome is False.");
            JsonObject arguments = AssistInputCheck.CheckOutcome(envelope);
            return await WithGatewayAsync(settings, withWindow, record, async (gateway, token) =>
            {
                IReadOnlyList<AssistToolInfo> tools = await gateway.ListToolsAsync(token).ConfigureAwait(false);
                AssistToolInfo tool = AssistTools.Select(tools, AssistTools.OutcomePrefix, AssistTools.KnownOutcomeVersions)
                    ?? throw new AssistStopException(AssistExit.InvalidResponse, "No known version of selfx_report_outcome.");
                AssistCallResult result = await gateway.CallToolAsync(tool.Name, arguments, token).ConfigureAwait(false);
                if (result.IsError) throw new AssistStopException(AssistExit.InvalidResponse, "The gateway reported an error of the tool.");
                return new JsonObject { ["schemaVersion"] = 1, ["reported"] = true }.ToJsonString(OutputOptions);
            }).ConfigureAwait(false);
        }
    }

    internal sealed class AssistAuthPlan
    {
        public AssistAuthPlan(string[] ways) { Ways = ways; }
        public string[] Ways { get; }
    }

    // ------------------------------------------------------------------------------------------------------------------------
    // Program.
    // ------------------------------------------------------------------------------------------------------------------------

    [SupportedOSPlatform("windows")]
    internal static class Program
    {
        // Time to read stdin: the window writes the payload at once and closes the pipe.
        const int InputTimeoutMs = 10000;

        /// <summary>
        /// The configuration folder next to the code folder: this program is App\Assist\SelfX.Assist.exe, so the settings are
        /// App\..\Config\Assist_Config.xml (same rule as GetConfigRoot of the service). Nothing that a user sets takes part in it.
        /// </summary>
        internal static string? GetConfigFilePath(string baseDirectory)
        {
            string own = Path.GetFullPath(baseDirectory).TrimEnd('\\');
            if (!string.Equals(Path.GetFileName(own), "Assist", StringComparison.OrdinalIgnoreCase)) return null;
            string? app = Path.GetDirectoryName(own);
            if (string.IsNullOrEmpty(app) || !string.Equals(Path.GetFileName(app), "App", StringComparison.OrdinalIgnoreCase)) return null;
            string? root = Path.GetDirectoryName(app);
            if (string.IsNullOrEmpty(root)) return null;
            return Path.Combine(root, "Config", "Assist_Config.xml");
        }

        static byte[] ReadInput()
        {
            using Stream stdin = Console.OpenStandardInput();
            using MemoryStream buffer = new MemoryStream();
            byte[] chunk = new byte[4096];
            Task<byte[]> reading = Task.Run(() =>
            {
                int read;
                while ((read = stdin.Read(chunk, 0, chunk.Length)) > 0)
                {
                    buffer.Write(chunk, 0, read);
                    // One byte more than allowed is enough to refuse the input.
                    if (buffer.Length > AssistInputCheck.MaxInputBytes) break;
                }
                return buffer.ToArray();
            });
            if (!reading.Wait(InputTimeoutMs)) throw new AssistStopException(AssistExit.InputInvalid, "No input.");
            return reading.Result;
        }

        static int Main(string[] args)
        {
            // First step, before the program loads any library itself: DLLs by name only from the program folder and System32.
            // (The runtime and the imports of the host are loaded before Main; they come from System32 and the admin-only program folder.)
            if (!AssistDllSearch.Restrict()) return (int)AssistExit.Unavailable;
            AssistEnvironment environment = new AssistEnvironment
            {
                Windows = new NativeWindows(),
                Throttle = new FileThrottleStore(),
                Events = new EventLogSink(),
            };
            string? configPath = GetConfigFilePath(AppContext.BaseDirectory);
            environment.ReadPolicy = () => configPath == null ? new AssistPolicy { Reason = "FileInvalid" } : AssistConfig.ReadFile(configPath);
            byte[] input;
            try
            {
                // The arguments are checked first: an invalid call reads nothing.
                if (AssistCommandLine.Parse(args) == null) return (int)AssistExit.InputInvalid;
                input = ReadInput();
            }
            catch (Exception)
            {
                return (int)AssistExit.InputInvalid;
            }
            AssistRunResult run = new AssistRunner(environment).RunAsync(args, input).GetAwaiter().GetResult();
            if (run.Exit == AssistExit.Success)
            {
                try
                {
                    byte[] bytes = new UTF8Encoding(false).GetBytes(run.Output);
                    using Stream stdout = Console.OpenStandardOutput();
                    stdout.Write(bytes, 0, bytes.Length);
                    stdout.Flush();
                }
                catch (Exception)
                {
                    return (int)AssistExit.InvalidResponse;
                }
            }
            return (int)run.Exit;
        }
    }
}
