/*
Summary:
    Part of the service SelfXService.exe: Trust: the anchor, signatures (Signature mode), rights of PowerShell 7 and of the installation.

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
        // --- Trust mode (docs\Architecture.md). Install.ps1 writes the anchor; the service only reads it. ---
        const string TrustKeyPath = @"SOFTWARE\SelfX\Trust";
        const string CodeCatalogName = "SelfX.Code.cat";
        const string ConfigCatalogName = "SelfX.Config.cat";
        const int MaxTrustedSigners = 10;
        const long MaxCatalogBytes = 4 * 1048576;
        // The only identities that may own or change the anchor (same rule as Test-SelfXTrustAnchorState in Install.ps1).
        static readonly string[] TrustAnchorWriterSids = { "S-1-5-18", "S-1-5-32-544" };
        static readonly Regex ThumbprintPattern = new Regex(@"^[0-9A-Fa-f]{40}\z", RegexOptions.CultureInvariant);
        // Files of the lists that carry an embedded signature and are loaded by a script that the service starts. The two
        // programs (.exe) are not loaded by a script; they stay bound by their SHA256 in the signed list.
        static readonly string[] SignedExtensions = { ".ps1", ".psm1", ".psd1", ".dll" };
        static readonly TimeSpan SignatureCacheLifetime = TimeSpan.FromMinutes(60);
        const int MaxSignatureCacheEntries = 2000;

        /// <summary>The trust anchor as Install.ps1 wrote it.</summary>
        sealed class TrustAnchor
        {
            public bool Signature;
            public string[] Signers = new string[0];
        }

        /// <summary>
        /// Reads the trust anchor (64-bit view of the registry). Returns null and the problem when the key is missing, when it is
        /// owned by an identity outside writerSids, when any other identity may change it (set a value, create a sub key or a
        /// link, delete, change rights, take ownership; generic write and generic all count too), when Mode is not the text Hash
        /// or Signature, or when the mode Signature has no valid list of signers (REG_MULTI_SZ, 1 to 10 SHA1 thumbprints of 40
        /// hexadecimal characters). Anything that cannot be read is a problem (fail closed). hive, subKey and writerSids are
        /// parameters for the tests only; the service passes HKLM, TrustKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static TrustAnchor ReadTrustAnchor(RegistryHive hive, string subKey, string[] writerSids, out string problem)
        {
            problem = null;
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) { problem = "the key is missing"; return null; }
                    if (!IsKeyProtected(key, writerSids, out problem)) return null;
                    string mode = key.GetValue("Mode", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
                    if (mode == null || key.GetValueKind("Mode") != RegistryValueKind.String) { problem = "Mode is missing or not a text"; return null; }
                    TrustAnchor anchor = new TrustAnchor();
                    if (mode == "Hash") return anchor;
                    if (mode != "Signature") { problem = "Mode is neither Hash nor Signature"; return null; }
                    string[] signers = key.GetValue("Signers", null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string[];
                    if (signers == null || key.GetValueKind("Signers") != RegistryValueKind.MultiString || signers.Length == 0 || signers.Length > MaxTrustedSigners) { problem = "Signers is missing or not a list of 1 to " + MaxTrustedSigners + " thumbprints"; return null; }
                    List<string> list = new List<string>();
                    foreach (string signer in signers)
                    {
                        if (signer == null || !ThumbprintPattern.IsMatch(signer)) { problem = "Signers holds an entry that is not a SHA1 thumbprint"; return null; }
                        list.Add(signer.ToUpperInvariant());
                    }
                    anchor.Signature = true;
                    anchor.Signers = list.ToArray();
                    return anchor;
                }
            }
            catch (Exception ex)
            {
                problem = "the key cannot be read (" + ex.GetType().Name + ")";
                return null;
            }
        }

        /// <summary>
        /// The rights check of a registry key that the service trusts (the trust anchor and, R1, the diagnostics key): the owner is
        /// one of writerSids and no other identity has an Allow rule that may change the key (set a value, create a sub key or a link,
        /// delete, change rights, take ownership; generic write and generic all count too). Deny rules and read rights do not matter.
        /// problem names the owner or the identity that may change the key. Throws when the rights cannot be read (the callers catch
        /// it and fail closed).
        /// </summary>
        static bool IsKeyProtected(RegistryKey key, string[] writerSids, out string problem)
        {
            problem = null;
            RegistrySecurity security = key.GetAccessControl(AccessControlSections.Owner | AccessControlSections.Access);
            SecurityIdentifier owner = security.GetOwner(typeof(SecurityIdentifier)) as SecurityIdentifier;
            if (owner == null || Array.IndexOf(writerSids, owner.Value) < 0) { problem = "the key is owned by " + (owner == null ? "an unknown identity" : owner.Value); return false; }
            const int write = (int)(RegistryRights.SetValue | RegistryRights.CreateSubKey | RegistryRights.CreateLink | RegistryRights.Delete | RegistryRights.ChangePermissions | RegistryRights.TakeOwnership) | 0x10000000 | 0x40000000;
            foreach (RegistryAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
            {
                if (rule.AccessControlType != AccessControlType.Allow) continue;
                if (((int)rule.RegistryRights & write) == 0) continue;
                if (Array.IndexOf(writerSids, rule.IdentityReference.Value) >= 0) continue;
                problem = "the key can be changed by " + rule.IdentityReference.Value;
                return false;
            }
            return true;
        }

        /// <summary>
        /// The files of one check, each opened once: others may read the file, nobody may write, replace, rename or delete it
        /// while the handle is open (FileShare.Read). The SHA256, the size and the write time are read from that handle. The
        /// handles stay open until Dispose, which the service calls after the started script has ended: what was checked is what
        /// runs, without a second look at the file by path that could find other content.
        /// </summary>
        internal sealed class PinnedFiles : IDisposable
        {
            internal sealed class Entry
            {
                public FileStream Stream;
                public string Hash;
                public long Length;
                public DateTime WriteTimeUtc;
                public bool SignatureChecked;

                /// <summary>The whole file from the handle, or null when it is larger than max.</summary>
                public byte[] ReadAll(long max)
                {
                    if (Length > max) return null;
                    byte[] content = new byte[(int)Length];
                    Stream.Position = 0;
                    int done = 0;
                    while (done < content.Length)
                    {
                        int read = Stream.Read(content, done, content.Length - done);
                        if (read <= 0) throw new IOException("The file ended early.");
                        done += read;
                    }
                    return content;
                }
            }

            readonly Dictionary<string, Entry> entries = new Dictionary<string, Entry>(StringComparer.OrdinalIgnoreCase);

            public int Count { get { return entries.Count; } }
            public IEnumerable<KeyValuePair<string, Entry>> Entries { get { return entries; } }

            /// <summary>Opens the file (full path) once and hashes it; a second call returns the same entry. Throws when it cannot be opened.</summary>
            public Entry Open(string fullPath)
            {
                Entry entry;
                if (entries.TryGetValue(fullPath, out entry)) return entry;
                FileStream stream = new FileStream(fullPath, FileMode.Open, FileAccess.Read, FileShare.Read);
                try
                {
                    entry = new Entry();
                    entry.Stream = stream;
                    entry.Length = stream.Length;
                    entry.WriteTimeUtc = File.GetLastWriteTimeUtc(stream.SafeFileHandle);
                    using (SHA256 sha = SHA256.Create()) { entry.Hash = BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", ""); }
                }
                catch
                {
                    stream.Dispose();
                    throw;
                }
                entries[fullPath] = entry;
                return entry;
            }

            public Entry Find(string fullPath)
            {
                Entry entry;
                return fullPath != null && entries.TryGetValue(fullPath, out entry) ? entry : null;
            }

            public bool IsSignatureChecked(string fullPath)
            {
                Entry entry = Find(fullPath);
                return entry != null && entry.SignatureChecked;
            }

            public void Dispose()
            {
                foreach (Entry entry in entries.Values)
                {
                    try { entry.Stream.Dispose(); } catch { }
                }
                entries.Clear();
            }
        }

        /// <summary>
        /// Positive results of the signature check, kept for SignatureCacheLifetime. An entry is used only when the path, the
        /// write time, the size and the SHA256 read from the open handle are the same (and, for a member of a catalog, the SHA256
        /// of the catalog, which is part of the key). The stored value is the thumbprint of the signer; whether that signer is
        /// allowed is decided at every start from the anchor. Negative results are never kept. The lifetime bounds what can change
        /// without the file changing: a certificate that expires, is revoked or is no longer trusted.
        /// </summary>
        internal sealed class SignatureCache
        {
            sealed class Item
            {
                public string Hash;
                public long Length;
                public DateTime WriteTimeUtc;
                public string Thumbprint;
                public DateTime Expires;
            }

            readonly Dictionary<string, Item> items = new Dictionary<string, Item>(StringComparer.OrdinalIgnoreCase);
            readonly object gate = new object();
            public int Hits;
            public int Misses;

            public string Find(string key, PinnedFiles.Entry file, DateTime now)
            {
                lock (gate)
                {
                    Item item;
                    if (items.TryGetValue(key, out item) && now < item.Expires && item.Length == file.Length && item.WriteTimeUtc == file.WriteTimeUtc &&
                        string.Equals(item.Hash, file.Hash, StringComparison.Ordinal))
                    {
                        Hits++;
                        return item.Thumbprint;
                    }
                    Misses++;
                    return null;
                }
            }

            public void Store(string key, PinnedFiles.Entry file, string thumbprint, DateTime now)
            {
                lock (gate)
                {
                    if (items.Count >= MaxSignatureCacheEntries) items.Clear();
                    items[key] = new Item { Hash = file.Hash, Length = file.Length, WriteTimeUtc = file.WriteTimeUtc, Thumbprint = thumbprint, Expires = now + SignatureCacheLifetime };
                }
            }
        }

        static bool IsAllowedSigner(string thumbprint, string[] signers)
        {
            if (thumbprint == null || signers == null) return false;
            foreach (string signer in signers)
            {
                if (string.Equals(signer, thumbprint, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>
        /// Embedded Authenticode signature of a pinned file. Returns null when Windows accepts the signature and the signer is
        /// allowed, otherwise the reason (NoSignature, BadDigest, UntrustedRoot, Expired, Revoked, SignerNotAllowed, ...).
        /// </summary>
        static string CheckEmbeddedSignature(string fullPath, PinnedFiles.Entry file, string[] signers, SignatureCache cache)
        {
            DateTime now = DateTime.UtcNow;
            string key = "E|" + fullPath;
            string thumbprint = cache == null ? null : cache.Find(key, file, now);
            if (thumbprint == null)
            {
                SelfXTrust.Verdict verdict = SelfXTrust.VerifyEmbedded(fullPath, file.Stream);
                if (verdict.Reason != "Ok") return verdict.Reason;
                if (!ThumbprintPattern.IsMatch(verdict.Thumbprint)) return "SignerUnknown";
                thumbprint = verdict.Thumbprint;
                if (cache != null) cache.Store(key, file, thumbprint, now);
            }
            if (!IsAllowedSigner(thumbprint, signers)) return "SignerNotAllowed";
            file.SignatureChecked = true;
            return null;
        }

        /// <summary>
        /// A pinned file as a member of a pinned, signed catalog: the catalog hash of the file (SHA256, from its handle) is in the
        /// catalog, Windows accepts the signature of the catalog and its signer is allowed. Returns null or the reason.
        /// </summary>
        static string CheckCatalogMember(string catalogPath, PinnedFiles.Entry catalog, string fullPath, PinnedFiles.Entry file, string[] signers, SignatureCache cache)
        {
            DateTime now = DateTime.UtcNow;
            string key = "C|" + catalog.Hash + "|" + fullPath;
            string thumbprint = cache == null ? null : cache.Find(key, file, now);
            if (thumbprint == null)
            {
                SelfXTrust.Verdict verdict = SelfXTrust.VerifyCatalogMember(catalogPath, fullPath, file.Stream);
                if (verdict.Reason != "Ok") return verdict.Reason == "NoSignature" ? "NotInCatalogOrCatalogUnsigned" : verdict.Reason;
                if (!ThumbprintPattern.IsMatch(verdict.Thumbprint)) return "SignerUnknown";
                thumbprint = verdict.Thumbprint;
                if (cache != null) cache.Store(key, file, thumbprint, now);
            }
            if (!IsAllowedSigner(thumbprint, signers)) return "SignerNotAllowed";
            file.SignatureChecked = true;
            return null;
        }

        /// <summary>Pins a list and its catalog and checks that the list is a member of the signed catalog. Returns the catalog entry or null (problem added).</summary>
        static PinnedFiles.Entry CheckSignedList(string root, string listName, string catalogName, string[] signers, SignatureCache cache, PinnedFiles pins, List<string> problems)
        {
            string catalogPath = Path.Combine(root, catalogName);
            string listPath = Path.Combine(root, listName);
            PinnedFiles.Entry catalog = null, list = null;
            foreach (string name in new[] { catalogName, listName })
            {
                string path = Path.Combine(root, name);
                try
                {
                    FileInfo info = new FileInfo(path);
                    if (!info.Exists) { problems.Add("signature: " + name + " (missing)"); return null; }
                    if ((info.Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("signature: " + name + " (link)"); return null; }
                    if (info.Length > MaxCatalogBytes) { problems.Add("signature: " + name + " (too large)"); return null; }
                    PinnedFiles.Entry entry = pins.Open(path);
                    if (name == catalogName) catalog = entry; else list = entry;
                }
                catch (Exception ex)
                {
                    if (!(ex is IOException) && !(ex is UnauthorizedAccessException)) throw;
                    // F8 (R40): a list or catalog that another program holds.
                    problems.Add("signature: " + name + (IsFileInUse(ex) ? InUseSignatureSuffix : " (not readable)"));
                    return null;
                }
            }
            string reason = CheckCatalogMember(catalogPath, catalog, listPath, list, signers, cache);
            if (reason != null) { problems.Add("signature: " + listName + " against " + catalogName + " (" + reason + ")"); return null; }
            return catalog;
        }

        /// <summary>
        /// Trust mode Signature, the whole check of one start. Every file is opened through pins and stays open:
        ///  1. SelfX.Code.json is a member of the signed catalog SelfX.Code.cat next to it (code folder), SelfX.Config.json a member
        ///     of SelfX.Config.cat (configuration folder); both catalogs are signed by an allowed signer. The names in SelfX.Code.cat
        ///     are paths of the package, so the list is found by its hash, and the list binds the installed names.
        ///  2. The file check (VerifyLayout) on the pinned handles: every listed file exists with the listed SHA256, no file
        ///     without an entry, no link. Differences go to fileProblems (Service_FileCheck decides, as in the mode Hash).
        ///  3. Every listed .ps1, .psm1, .psd1 and .dll that could be opened has an embedded signature of an allowed signer.
        ///  4. Every settings file of the configuration folder (Issues_List.xml, Health_Config.xml, Tool_Config.xml, ...) is a member
        ///     of SelfX.Config.cat.
        /// Everything of 1, 3 and 4 that fails goes to signatureProblems (at most 20). Returns true when both lists are empty.
        /// Anything unexpected is a signature problem (fail closed).
        /// </summary>
        static bool VerifySignedLayout(string codeRoot, string configRoot, string[] signers, SignatureCache cache, PinnedFiles pins, out List<string> fileProblems, out List<string> signatureProblems)
        {
            fileProblems = new List<string>();
            signatureProblems = new List<string>();
            try
            {
                if (signers == null || signers.Length == 0) { signatureProblems.Add("signature: no allowed signer"); return false; }
                string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
                string config = Path.GetFullPath(configRoot).TrimEnd('\\');
                PinnedFiles.Entry codeCatalog = CheckSignedList(code, CodeListName, CodeCatalogName, signers, cache, pins, signatureProblems);
                PinnedFiles.Entry configCatalog = CheckSignedList(config, ConfigListName, ConfigCatalogName, signers, cache, pins, signatureProblems);
                if (codeCatalog == null || configCatalog == null) return false;

                VerifyLayout(code, config, pins, out fileProblems);

                bool truncated = false;
                List<KeyValuePair<string, PinnedFiles.Entry>> files = new List<KeyValuePair<string, PinnedFiles.Entry>>(pins.Entries);
                foreach (KeyValuePair<string, PinnedFiles.Entry> file in files)
                {
                    string extension = Path.GetExtension(file.Key);
                    bool signedType = false;
                    foreach (string known in SignedExtensions)
                    {
                        if (string.Equals(known, extension, StringComparison.OrdinalIgnoreCase)) signedType = true;
                    }
                    if (!signedType) continue;
                    string reason = CheckEmbeddedSignature(file.Key, file.Value, signers, cache);
                    if (reason != null) AddProblem(signatureProblems, "signature: " + ShownName(code, config, file.Key) + " (" + reason + ")", ref truncated);
                }
                string configCatalogPath = Path.Combine(config, ConfigCatalogName);
                foreach (string name in ConfigFileNames)
                {
                    string full = Path.Combine(config, name);
                    PinnedFiles.Entry entry = pins.Find(full);
                    // A settings file that is not listed or could not be opened is a problem of the file check (step 2).
                    if (entry == null) continue;
                    string reason = CheckCatalogMember(configCatalogPath, configCatalog, full, entry, signers, cache);
                    if (reason != null) AddProblem(signatureProblems, "signature: " + name + " against " + ConfigCatalogName + " (" + reason + ")", ref truncated);
                }
                if (truncated) signatureProblems.Add(TruncatedProblem);
                return fileProblems.Count == 0 && signatureProblems.Count == 0;
            }
            catch (Exception ex)
            {
                signatureProblems.Add("signature: check failed (" + ex.GetType().Name + ")");
                return false;
            }
        }

        /// <summary>Name of an installed file for the log: relative to the code folder, or Config/... for the configuration folder.</summary>
        static string ShownName(string code, string config, string full)
        {
            if (full.StartsWith(code + "\\", StringComparison.OrdinalIgnoreCase)) return full.Substring(code.Length + 1).Replace('\\', '/');
            if (full.StartsWith(config + "\\", StringComparison.OrdinalIgnoreCase)) return "Config/" + full.Substring(config.Length + 1).Replace('\\', '/');
            return Path.GetFileName(full);
        }

        /// <summary>
        /// Minimum version of PowerShell 7 for every start: the first release on .NET 10 LTS. An older pwsh.exe starts nothing as SYSTEM.
        /// The only place of this value in the service; Install.ps1 has its own ($MinimumVersion) for the warning of the installation.
        /// </summary>
        const int MinimumPowerShellMajor = 7;
        const int MinimumPowerShellMinor = 6;

        /// <summary>
        /// The roots under which PowerShell 7 must be signed (Microsoft Root Certificate Authority 2011 and 2010, by thumbprint) and
        /// the name of its signer: the same values as Test-SelfXPowerShell7Signature in Install.ps1, Uninstall.ps1 and
        /// Collect-DeviceLogs.ps1 (Test-ServicePipe.ps1 compares them). When Microsoft signs PowerShell 7 under another root or
        /// with another signer, the service starts nothing as SYSTEM (R42, event 4003) until these values are updated.
        /// </summary>
        static readonly string[] PowerShellRootThumbprints = { "8F43288AD272F3103B6FB1428485EA3014C0BCFE", "3B1EFD3A66EA28B16697394703A72CA340A05BD5" };
        const string PowerShellSignerName = "Microsoft Corporation";

        /// <summary>
        /// '' when the subject of a signer certificate, as Decode(UseNewLines) gives it, has exactly one line CN=signerName and exactly
        /// one line O=signerName (compared exactly, with case); otherwise the reason. A subject with a quotation mark is refused as a
        /// whole: Windows puts a value with separators or a line break in quotation marks, and such a value can hold lines that look like
        /// fields. Same rule as Test-SelfXSignerSubject in Install.ps1.
        /// </summary>
        static string SignerSubjectProblem(string subject, string signerName)
        {
            if (subject == null) return "its signer name cannot be read";
            if (subject.IndexOf('"') >= 0) return "its signer name cannot be read safely";
            int names = 0, organizations = 0;
            bool nameMatches = false, organizationMatches = false;
            foreach (string field in subject.Split(new[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries))
            {
                if (field.StartsWith("CN=", StringComparison.Ordinal)) { names++; nameMatches = string.Equals(field, "CN=" + signerName, StringComparison.Ordinal); }
                else if (field.StartsWith("O=", StringComparison.Ordinal)) { organizations++; organizationMatches = string.Equals(field, "O=" + signerName, StringComparison.Ordinal); }
            }
            return names == 1 && organizations == 1 && nameMatches && organizationMatches ? "" : "its signer is not " + signerName;
        }

        /// <summary>
        /// The signature of PowerShell 7 at the open handle (the caller keeps it open without write and delete sharing until the
        /// script has ended, so the file that is started is the file that was checked): a valid embedded Authenticode signature,
        /// a chain that ends in one of PowerShellRootThumbprints and a signer named PowerShellSignerName. No revocation check and no
        /// network: the service works offline, and the rights of PowerShell 7 are checked before (IsPowerShellProtected). Never
        /// throws; false with the reason otherwise (fail closed).
        /// </summary>
        static bool IsPowerShellSigned(string path, FileStream pinned, out string reason)
        {
            SelfXTrust.Verdict verdict = SelfXTrust.VerifyPowerShellEmbedded(path, pinned);
            return IsPowerShellVerdictAccepted(verdict, out reason);
        }

        /// <summary>The rule behind IsPowerShellSigned (tests: a verdict of any file).</summary>
        static bool IsPowerShellVerdictAccepted(SelfXTrust.Verdict verdict, out string reason)
        {
            reason = "";
            if (verdict == null || verdict.Reason != "Ok") { reason = "it has no valid signature (" + (verdict == null ? "Error" : verdict.Reason) + ")"; return false; }
            if (Array.IndexOf(PowerShellRootThumbprints, verdict.RootThumbprint) < 0)
            {
                reason = "it is not signed under a Microsoft root of the list (root " + (verdict.RootThumbprint.Length == 0 ? "unknown" : verdict.RootThumbprint) + ")";
                return false;
            }
            string problem = SignerSubjectProblem(verdict.SignerSubject, PowerShellSignerName);
            if (problem.Length > 0) { reason = problem + " (root " + verdict.RootThumbprint + ")"; return false; }
            return true;
        }

        /// <summary>Fixed path of PowerShell 7 (machine-wide installation, writable only by administrators).</summary>
        static string PowerShellPath
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"PowerShell\7\pwsh.exe"); }
        }

        // The only identities that may change PowerShell 7 or the folders above it: SYSTEM, Administrators and TrustedInstaller
        // (NT SERVICE\TrustedInstaller). Everything else (Everyone, Users, Authenticated Users, Interactive, CREATOR OWNER,
        // a domain or local group, a single account) counts as "normal users".
        static readonly string[] TrustedWriterSids =
        {
            "S-1-5-18", "S-1-5-32-544", "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464"
        };

        /// <summary>
        /// The installer checks the rights of PowerShell 7 only when SelfX is installed. PowerShell 7 can arrive later
        /// (Autopilot installs apps in any order), so the service checks it again before every start: pwsh.exe and its folder
        /// may only be changed by SYSTEM, Administrators and TrustedInstaller (any other identity with write, delete,
        /// permission or ownership rights is refused), and so may the folders above it up to the drive root (nobody else may
        /// delete or take over the folder that contains pwsh.exe). The owner is not compared (a device where another
        /// account owns the folder must keep working); what counts is who may change it. A SYSTEM process must never run a program that normal users can replace.
        /// </summary>
        static bool IsPowerShellProtected(string executable, out string reason)
        {
            return IsPathChainProtected(executable, null, null, out reason);
        }

        /// <summary>
        /// The check behind IsPowerShellProtected. Tests only: stopBefore (null = whole chain) is the first folder above the
        /// file that is no longer checked, so a test folder below %TEMP% is not judged by the rights of the user profile;
        /// trustedSids (null = TrustedWriterSids) lets a test that runs as a normal user trust its own account.
        /// </summary>
        // A file that SelfX runs and its own folder (pwsh.exe, the installation): any right that changes, replaces or adds code.
        const FileSystemRights DirectChangeRights = FileSystemRights.WriteData | FileSystemRights.AppendData | FileSystemRights.Delete |
            FileSystemRights.DeleteSubdirectoriesAndFiles | FileSystemRights.ChangePermissions | FileSystemRights.TakeOwnership;
        // Folders above it: rights that remove or take over the folder below them. Creating new entries (drive root: normal
        // users may create folders) does not replace an existing folder; rules that only apply to children are skipped.
        // Delete on the folder itself lets an account rename it away and put another one there; GENERIC_ALL holds all of them (the same
        // mask as for the .NET runtime, 0x100D0040, also in Install.ps1).
        const FileSystemRights ParentChangeRights = RuntimeParentChangeRights;

        static bool IsPathChainProtected(string executable, string stopBefore, string[] trustedSids, out string reason)
        {
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                FileInfo file = new FileInfo(executable);
                if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(file), executable, DirectChangeRights, trustedSids, out reason)) return false;
                DirectoryInfo folder = file.Directory;
                if (folder == null) { reason = "'" + executable + "' has no folder"; return false; }
                if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(folder), folder.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                return AreParentsProtected(folder, stopBefore, trustedSids, out reason);
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, nothing is started.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        /// <summary>
        /// The folders above start, up to the drive root (tests only: up to stopBefore, see IsPathChainProtected), with
        /// ParentChangeRights. Throws when rights cannot be read; the callers fail closed.
        /// </summary>
        static bool AreParentsProtected(DirectoryInfo start, string stopBefore, string[] trustedSids, out string reason)
        {
            return AreParentsProtected(start, stopBefore, trustedSids, ParentChangeRights, out reason);
        }

        /// <summary>AreParentsProtected with the rights that count (the .NET runtime counts more of them, SelfXService.Runtime.cs).</summary>
        static bool AreParentsProtected(DirectoryInfo start, string stopBefore, string[] trustedSids, FileSystemRights dangerous, out string reason)
        {
            reason = "";
            string limit = stopBefore == null ? null : Path.GetFullPath(stopBefore).TrimEnd('\\');
            for (DirectoryInfo parent = start.Parent; parent != null; parent = parent.Parent)
            {
                if (limit != null && string.Equals(parent.FullName.TrimEnd('\\'), limit, StringComparison.OrdinalIgnoreCase)) break;
                // Nobody can rename or delete the root of a drive: Delete there says nothing (Windows gives it to Authenticated Users on a data drive).
                FileSystemRights counted = parent.Parent == null ? dangerous & ~FileSystemRights.Delete : dangerous;
                if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(parent), parent.FullName, counted, trustedSids, out reason)) return false;
            }
            return true;
        }

        /// <summary>
        /// S1: the second line of defense behind the rights that Install.ps1 sets. In the trust mode Hash a script and the lists that
        /// bind it (SelfX.Code.json, SelfX.Config.json) are in the same folders: a normal user who may change them could exchange a
        /// script together with its entry, and the file check would accept it. So before every start (RUN, APPRETRY, HEALTH,
        /// background check) only SYSTEM, Administrators and TrustedInstaller may change the install folder that holds App and Config,
        /// the two folders and every file and folder below them (DirectChangeRights); the folders above the install folder up to
        /// the drive root are checked as the folders above pwsh.exe (ParentChangeRights). Every entry is checked, not only the
        /// folders: a right added to one file or subfolder is not visible on its folder. Links below the roots are neither read
        /// nor followed (the file check refuses them, event 4005); a root that is a link is refused. The owner is not compared (same
        /// rule as IsPathChainProtected). Returns false with missing = true when a folder or an entry is not there (an update
        /// exchanges Config by two renames), with missing = false when another identity may change something or the rights cannot
        /// be read. Both start nothing. Flat layout (code folder = configuration folder, tests): that folder and the folders above.
        /// Tests only: stopBefore and trustedSids as in IsPathChainProtected.
        /// </summary>
        static bool IsInstallationProtected(string codeRoot, string configRoot, string stopBefore, string[] trustedSids, out bool missing, out string reason)
        {
            missing = false;
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                DirectoryInfo code = new DirectoryInfo(Path.GetFullPath(codeRoot).TrimEnd('\\'));
                DirectoryInfo config = new DirectoryInfo(Path.GetFullPath(configRoot).TrimEnd('\\'));
                bool flat = string.Equals(code.FullName, config.FullName, StringComparison.OrdinalIgnoreCase);
                DirectoryInfo top = code;
                if (!flat)
                {
                    // Layout App/Config: the install folder holds both and is checked like them.
                    top = code.Parent;
                    if (top == null || config.Parent == null || !string.Equals(top.FullName, config.Parent.FullName, StringComparison.OrdinalIgnoreCase))
                    {
                        reason = "the code and configuration folders are not in one install folder";
                        return false;
                    }
                    if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(top), top.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                }
                // The folders above first: a user who may take over one of them could replace everything below it.
                if (!AreParentsProtected(top, stopBefore, trustedSids, out reason)) return false;
                foreach (DirectoryInfo root in flat ? new DirectoryInfo[] { code } : new DirectoryInfo[] { code, config })
                {
                    if (!root.Exists)
                    {
                        missing = true;
                        reason = "'" + root.FullName + "' is missing";
                        return false;
                    }
                    if (!IsTreeProtected(root, trustedSids, out reason)) return false;
                }
                return true;
            }
            catch (DirectoryNotFoundException)
            {
                missing = true;
                reason = "a folder disappeared during the check";
                return false;
            }
            catch (FileNotFoundException)
            {
                missing = true;
                reason = "a file disappeared during the check";
                return false;
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, nothing is started.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        // Tests only: stop folder and trusted identities of the installation check of a test instance (null = the whole chain and
        // TrustedWriterSids, as on a device).
        string installationStopForTest;
        string[] installationTrustedForTest;

        /// <summary>
        /// Called by RunScript before every start, before the file check (IsInstallationProtected). Returns false when nothing may be
        /// started. Applies in both trust modes; Service_FileCheck=Audit is not read here, so it cannot let a start through. A finding
        /// or unreadable rights: log with the reason, event 4005 (Error) with a fixed text. A missing folder or entry (Config during
        /// an update with -ConfigOnly): log only, no security event, so the short moment of the exchange does not flood the event log.
        /// </summary>
        bool CheckInstallationRights(string scriptName)
        {
            bool missing;
            string reason;
            bool ok = IsInstallationProtected(installRoot, configRoot, installationStopForTest, installationTrustedForTest, out missing, out reason);
            // The private copy: nobody but SYSTEM and Administrators (TrustedInstaller) may open any part of it (F15/F16/F24).
            if (ok && systemCopy) ok = IsSystemCopyPrivate(installRoot, installationTrustedForTest, out missing, out reason);
            if (ok) return true;
            if (missing)
            {
                LogCheckProblem(ReasonInstallationIncomplete, ReasonTag(ReasonInstallationIncomplete) + "The installation is incomplete (" + reason + "; an update may be running); '" + scriptName + "' was not started.");
                return false;
            }
            LogCheckProblem(ReasonInstallationUnprotected, ReasonTag(ReasonInstallationUnprotected) + "The installation is not protected: " + reason + "; '" + scriptName + "' was not started.");
            // Fixed text: the reason (it can name the SID of an account and a path) is written to the SelfX log only.
            SecurityEvent(EventFilesChanged, EventLogEntryType.Error, "The SelfX installation folder or a file in it can be changed by normal users, its private copy for SYSTEM can be opened by them, or its rights cannot be read; SelfX actions as SYSTEM are not started (also with Service_FileCheck=Audit). Install SelfX again. See the SelfX log.");
            return false;
        }

        /// <summary>
        /// The root and every file and folder below it with DirectChangeRights. Entries that are links (reparse points) are neither
        /// read nor followed; a root that is a link is refused. Throws when rights or entries cannot be read.
        /// </summary>
        static bool IsTreeProtected(DirectoryInfo root, string[] trustedSids, out string reason)
        {
            reason = "";
            if ((root.Attributes & FileAttributes.ReparsePoint) != 0)
            {
                reason = "'" + root.FullName + "' is a link";
                return false;
            }
            if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(root), root.FullName, DirectChangeRights, trustedSids, out reason)) return false;
            Stack<DirectoryInfo> folders = new Stack<DirectoryInfo>();
            folders.Push(root);
            while (folders.Count > 0)
            {
                DirectoryInfo folder = folders.Pop();
                foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
                {
                    if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) continue;
                    DirectoryInfo subfolder = entry as DirectoryInfo;
                    FileSystemSecurity security = SafeTree.ReadSecurityNoWait(entry);
                    if (!IsProtectedAgainstChange(security, entry.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                    if (subfolder != null) folders.Push(subfolder);
                }
            }
            return true;
        }

        /// <summary>
        /// F15/F16/F24: the private copy (GetSystemCodeRoot) is what the service reads, hashes, pins and starts. Anyone who may open a
        /// file can open it with share mode 0 or lock a byte range of it, and SYSTEM then cannot read it; the same holds for listing a
        /// folder. So before every start the folder System and every file and folder below it must be owned by SYSTEM or Administrators
        /// (TrustedInstaller; an owner may always change the rights) and no allow rule may name another identity, whatever the right and
        /// also when it only applies to child items. A link below System is refused here (it is never followed). App and Config of the
        /// users next to System are checked only as folders (DirectChangeRights): their rights are read with READ_CONTROL, which a lock
        /// of a user does not block, and they are never listed or read. codeRoot is System\App. Returns false with missing = true when a
        /// folder is not there (an update exchanges System by renames), otherwise with the reason; both start nothing. Tests only:
        /// trustedSids as in IsPathChainProtected.
        /// </summary>
        static bool IsSystemCopyPrivate(string codeRoot, string[] trustedSids, out bool missing, out string reason)
        {
            missing = false;
            reason = "";
            if (trustedSids == null) trustedSids = TrustedWriterSids;
            try
            {
                DirectoryInfo system = new DirectoryInfo(Path.GetFullPath(codeRoot).TrimEnd('\\')).Parent;
                if (system == null || system.Parent == null || !string.Equals(system.Name, SystemCopyFolderName, StringComparison.OrdinalIgnoreCase))
                {
                    reason = "the code folder is not in the folder " + SystemCopyFolderName;
                    return false;
                }
                // The install folder that holds System: whoever may change it could put another System there.
                if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(system.Parent), system.Parent.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                foreach (string name in new[] { "App", "Config" })
                {
                    DirectoryInfo userCopy = new DirectoryInfo(Path.Combine(system.Parent.FullName, name));
                    if (!userCopy.Exists)
                    {
                        missing = true;
                        reason = "'" + userCopy.FullName + "' is missing";
                        return false;
                    }
                    if (!IsProtectedAgainstChange(SafeTree.ReadSecurityNoWait(userCopy), userCopy.FullName, DirectChangeRights, trustedSids, out reason)) return false;
                }
                if (!system.Exists)
                {
                    missing = true;
                    reason = "'" + system.FullName + "' is missing";
                    return false;
                }
                Stack<DirectoryInfo> folders = new Stack<DirectoryInfo>();
                if (!IsEntryPrivate(system, trustedSids, out reason)) return false;
                folders.Push(system);
                while (folders.Count > 0)
                {
                    DirectoryInfo folder = folders.Pop();
                    foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
                    {
                        if (!IsEntryPrivate(entry, trustedSids, out reason)) return false;
                        DirectoryInfo subfolder = entry as DirectoryInfo;
                        if (subfolder != null) folders.Push(subfolder);
                    }
                }
                return true;
            }
            catch (DirectoryNotFoundException)
            {
                missing = true;
                reason = "a folder disappeared during the check";
                return false;
            }
            catch (FileNotFoundException)
            {
                missing = true;
                reason = "a file disappeared during the check";
                return false;
            }
            catch (Exception ex)
            {
                // Fail closed: when the rights cannot be read, nothing is started.
                reason = "the rights could not be read (" + ex.GetType().Name + ")";
                return false;
            }
        }

        /// <summary>One entry of the private copy: no link, a trusted owner, no allow rule of another identity. Throws when the rights cannot be read.</summary>
        static bool IsEntryPrivate(FileSystemInfo entry, string[] trustedSids, out string reason)
        {
            reason = "";
            if ((entry.Attributes & FileAttributes.ReparsePoint) != 0)
            {
                reason = "'" + entry.FullName + "' is a link";
                return false;
            }
            FileSystemSecurity security = SafeTree.ReadSecurityNoWait(entry);
            IdentityReference owner = security.GetOwner(typeof(SecurityIdentifier));
            if (owner == null || Array.IndexOf(trustedSids, owner.Value) < 0)
            {
                reason = "'" + entry.FullName + "' of the private copy is owned by " + (owner == null ? "nobody" : owner.Value);
                return false;
            }
            foreach (FileSystemAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
            {
                if (rule.AccessControlType != AccessControlType.Allow) continue;
                if (Array.IndexOf(trustedSids, rule.IdentityReference.Value) >= 0) continue;
                reason = "'" + entry.FullName + "' of the private copy can be opened by normal users (" + rule.IdentityReference.Value + ")";
                return false;
            }
            return true;
        }

        static bool IsProtectedAgainstChange(FileSystemSecurity security, string path, FileSystemRights dangerous, string[] trustedSids, out string reason)
        {
            reason = "";
            foreach (FileSystemAccessRule rule in security.GetAccessRules(true, true, typeof(SecurityIdentifier)))
            {
                if (rule.AccessControlType != AccessControlType.Allow) continue;
                // A rule that only applies to child items (for example CREATOR OWNER in Program Files) says nothing about this item;
                // the children are checked with their own rights.
                if ((rule.PropagationFlags & PropagationFlags.InheritOnly) != 0) continue;
                if ((rule.FileSystemRights & dangerous) == 0) continue;
                if (Array.IndexOf(trustedSids, rule.IdentityReference.Value) >= 0) continue;
                reason = "'" + path + "' can be changed by normal users (" + rule.IdentityReference.Value + ")";
                return false;
            }
            return true;
        }
    }
}
