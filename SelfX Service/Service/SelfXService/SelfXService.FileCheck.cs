/*
Summary:
    Part of the service SelfXService.exe: File check: the two file lists, the configuration folder, script paths, the layout of the installation (Hash mode).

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
        // The two lists written at package build (tools\SelfXPackage.Common.ps1): code (same for every company) and configuration.
        const string CodeListName = "SelfX.Code.json";
        const string ConfigListName = "SelfX.Config.json";
        static readonly string[] FileListNames = { CodeListName, ConfigListName };
        static readonly string[] ConfigFileNames = { "Health_Config.xml", "Issues_List.xml", "Network_Test_Config.xml", "Ticket_Config.xml", "Tool_Config.xml" };
        static readonly Regex ConfigScriptPattern = new Regex(@"^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1\z", RegexOptions.CultureInvariant);
        static readonly Regex ConfigLanguagePattern = new Regex(@"^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z", RegexOptions.CultureInvariant);
        static readonly Regex ConfigTextPattern = new Regex(@"^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z", RegexOptions.CultureInvariant);
        const long MaxFileListBytes = 1048576;
        const int MaxFileProblems = 20;
        // Same rule as the generator (tools\SelfXPackage.Common.ps1): plain relative names with forward slashes.
        static readonly Regex ListedNamePattern = new Regex(@"^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z", RegexOptions.CultureInvariant);
        static readonly Regex Sha256Pattern = new Regex(@"^[0-9A-Fa-f]{64}\z", RegexOptions.CultureInvariant);
        // The generator lists every file of the installation (scripts, configuration, images, the audio libraries, both
        // programs), so no file of any type may exist in the install folder without an entry in the list (a stray .config,
        // .json, .cmd, .manifest or .dll.config next to a checked program would otherwise go unnoticed). Only the two lists
        // themselves are exempt. A replaced SelfXService.exe skips its own check: this detects accidents (broken update); the protection
        // against an attacker is the folder ACL and App Control.
        // Checked first, so that a long list of other problems cannot hide them: the configuration read by CheckInstalledFiles
        // (Service_FileCheck) and the action catalog.
        static readonly string[] PriorityFiles = { "Tool_Config.xml", "Issues_List.xml" };
        // Last entry of the problem list when the check stopped at MaxFileProblems (the list is then incomplete).
        const string TruncatedProblem = "check stopped: more problems may exist";
        // F8 (R38): problems of files that another program holds (IsFileInUse). A listed file is "in use: <name>" (before: "not readable:
        // <name>"; Service_FileCheck decides as before); a file list is FileInUseCheckProblem (it starts with "check failed:", so
        // Service_FileCheck=Audit is not used, as before with "check failed: IOException"); a list or catalog of the signature check ends
        // with InUseSignatureSuffix (before: " (not readable)"). They are logged as one fixed line (LogFilesInUse), never in the audit log.
        const string InUseProblemPrefix = "in use: ";
        const string FileInUseCheckProblem = "check failed: a file is in use";
        const string InUseSignatureSuffix = " (in use)";

        /// <summary>
        /// F8: true when an IOException says that another program holds the file: ERROR_SHARING_VIOLATION (32, the file is open without the
        /// sharing this read needs) or ERROR_LOCK_VIOLATION (33, a part of it is locked). .NET gives both as the HResult 0x80070020 and
        /// 0x80070021 (HRESULT_FROM_WIN32 of the Windows error).
        /// </summary>
        static bool IsFileInUse(Exception ex)
        {
            return ex is IOException && (ex.HResult == unchecked((int)0x80070020) || ex.HResult == unchecked((int)0x80070021));
        }

        /// <summary>F8: true for a problem of a file that another program holds (see InUseProblemPrefix).</summary>
        static bool IsInUseProblem(string problem)
        {
            return problem.StartsWith(InUseProblemPrefix, StringComparison.Ordinal) || problem == FileInUseCheckProblem ||
                (problem.StartsWith("signature: ", StringComparison.Ordinal) && problem.EndsWith(InUseSignatureSuffix, StringComparison.Ordinal));
        }

        /// <summary>
        /// Placement rule (same as Test-SelfXListPlacement in Install.ps1 and tools\SelfXPackage.Common.ps1): SelfX.Code.json may
        /// hold any file that is not a settings file or below Branding; SelfX.Config.json only settings files, files below Branding,
        /// own scripts in Scripts_to_run or HealthChecks, own language files and text overrides (Texts/&lt;culture&gt;.xml). Nothing
        /// below Texts may be in SelfX.Code.json. Both lists are written by the administrator of the package, but a file that does
        /// not belong in a list is refused, so no program or script of the project can be moved into the list that carries the
        /// company's own files.
        /// </summary>
        static bool IsAllowedInList(string name, string listName)
        {
            bool isConfigFile = name.StartsWith("Branding/", StringComparison.Ordinal) && name.Length > "Branding/".Length;
            bool isText = name.StartsWith("Texts/", StringComparison.Ordinal) && name.Length > "Texts/".Length;
            foreach (string known in ConfigFileNames)
            {
                if (string.Equals(known, name, StringComparison.Ordinal)) isConfigFile = true;
            }
            if (listName == CodeListName) return !(isConfigFile || isText);
            return isConfigFile || ConfigScriptPattern.IsMatch(name) || ConfigLanguagePattern.IsMatch(name) || ConfigTextPattern.IsMatch(name);
        }

        static bool HasDotSegment(string name)
        {
            foreach (string segment in name.Split('/'))
            {
                if (segment == "." || segment == "..") return true;
            }
            return false;
        }

        /// <summary>
        /// The configuration folder: the folder Config next to the code folder when the code folder is named App (installation),
        /// otherwise the code folder itself (flat layout of the repository and of tests). Same rule as Get-SelfXConfigRoot in
        /// SelfXPaths.ps1. Nothing that a user can set (environment, registry, request) takes part in it.
        /// </summary>
        static string GetConfigRoot(string codeRoot)
        {
            string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
            if (string.Equals(Path.GetFileName(code), "App", StringComparison.OrdinalIgnoreCase))
            {
                string parent = Path.GetDirectoryName(code);
                if (!string.IsNullOrEmpty(parent)) return Path.Combine(parent, "Config");
            }
            return code;
        }

        // F15/F16/F24: the private copy of the installation. Install.ps1 writes every file of App and Config a second time into
        // InstallFolder\System\App and System\Config (same names, same lists), with rights for SYSTEM and Administrators only. Users
        // must read App and Config (window, catalog, language files), and anyone who can read a file can open it with share mode 0 or
        // lock a byte range of it; SYSTEM then could not read it, and no action as SYSTEM started for anybody. Users cannot open a
        // file of the private copy at all, so they cannot lock it.
        const string SystemCopyFolderName = "System";

        /// <summary>
        /// The code folder that the service reads, checks and starts from: System\App next to the program folder when the program runs
        /// from a folder named App (installation), otherwise the program folder itself (flat layout of tests). Same rule of names as
        /// GetConfigRoot; nothing that a user can set (environment, registry, request) takes part in it.
        /// </summary>
        static string GetSystemCodeRoot(string programRoot)
        {
            string program = Path.GetFullPath(programRoot).TrimEnd('\\');
            if (string.Equals(Path.GetFileName(program), "App", StringComparison.OrdinalIgnoreCase))
            {
                string parent = Path.GetDirectoryName(program);
                if (!string.IsNullOrEmpty(parent)) return Path.Combine(Path.Combine(parent, SystemCopyFolderName), "App");
            }
            return program;
        }

        /// <summary>
        /// The only way the service builds the path of a settings file: one of the fixed names in the configuration folder.
        /// Any other name throws (no path from a request or a file can reach this method).
        /// </summary>
        string GetConfigFilePath(string name)
        {
            return GetConfigFilePath(configRoot, name);
        }

        static string GetConfigFilePath(string root, string name)
        {
            foreach (string known in ConfigFileNames)
            {
                if (string.Equals(known, name, StringComparison.Ordinal)) return Path.Combine(root, known);
            }
            throw new ArgumentException("Not a configuration file of SelfX.", "name");
        }

        /// <summary>
        /// Full path of a script named in the catalog or in Health_Config.xml, or null when it may not be started. folder is
        /// Scripts_to_run or HealthChecks, fileName a name checked by ScriptNamePattern. The script of the project (code folder)
        /// wins. An own script of the company (configuration folder, only in the layout App/Config) is used only when neither the
        /// script nor a folder below the configuration folder is a link and SelfX.Config.json lists "folder/fileName" with the
        /// SHA256 the file has now. This does not depend on Service_FileCheck, so an unlisted or changed own script never starts.
        /// Same rule as Resolve-SelfXScriptPath in SelfXPaths.ps1.
        /// </summary>
        static string ResolveScriptPath(string codeRoot, string configRoot, string folder, string fileName)
        {
            if (folder != "Scripts_to_run" && folder != "HealthChecks") return null;
            if (fileName == null || !ScriptNamePattern.IsMatch(fileName) || fileName.Contains("..") || fileName.IndexOfAny(new[] { '\\', '/', ':' }) >= 0) return null;
            string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
            string codeFolder = Path.Combine(code, folder);
            string codePath = Path.GetFullPath(Path.Combine(codeFolder, fileName));
            if (codePath.StartsWith(codeFolder + "\\", StringComparison.OrdinalIgnoreCase) && File.Exists(codePath)) return codePath;

            string config = Path.GetFullPath(configRoot).TrimEnd('\\');
            if (string.Equals(config, code, StringComparison.OrdinalIgnoreCase)) return null;
            string configFolder = Path.Combine(config, folder);
            string configPath = Path.GetFullPath(Path.Combine(configFolder, fileName));
            if (!configPath.StartsWith(configFolder + "\\", StringComparison.OrdinalIgnoreCase) || !File.Exists(configPath)) return null;
            try
            {
                if ((new DirectoryInfo(config).Attributes & FileAttributes.ReparsePoint) != 0 || IsLinkBelow(config, configPath)) return null;
                Dictionary<string, ListedFile> listed = new Dictionary<string, ListedFile>(StringComparer.OrdinalIgnoreCase);
                string problem;
                if (!ReadFileList(config, ConfigListName, listed, out problem)) return null;
                ListedFile entry;
                if (!listed.TryGetValue(folder + "/" + fileName, out entry)) return null;
                return string.Equals(HashFile(configPath), entry.Hash, StringComparison.OrdinalIgnoreCase) ? configPath : null;
            }
            catch (Exception)
            {
                // Fail closed: a list or a file that cannot be read starts nothing.
                return null;
            }
        }

        static string HashFile(string path)
        {
            using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (SHA256 sha = SHA256.Create())
            {
                return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "");
            }
        }

        /// <summary>One entry of a file list: the expected SHA256 and the folder the name is relative to.</summary>
        sealed class ListedFile
        {
            public string Hash;
            public string Root;
        }

        /// <summary>
        /// Reads one list (in root) into expected (name -> SHA256 and root, case-insensitive names). A name that is already in
        /// expected (listed twice or in both lists) or that is not allowed in this list is an invalid entry. Returns false and a
        /// problem text when the list is missing, a link, too large or invalid (fail closed).
        /// </summary>
        static bool ReadFileList(string root, string listName, Dictionary<string, ListedFile> expected, out string problem)
        {
            return ReadFileList(root, listName, expected, null, out problem);
        }

        /// <summary>
        /// As above. With pins (trust mode Signature) the list is read through its pinned handle: the bytes are the ones whose
        /// membership in the signed catalog was checked.
        /// </summary>
        static bool ReadFileList(string root, string listName, Dictionary<string, ListedFile> expected, PinnedFiles pins, out string problem)
        {
            problem = null;
            string listPath = Path.Combine(root, listName);
            FileInfo listInfo = new FileInfo(listPath);
            if (!listInfo.Exists) { problem = "file list: " + listName + " missing"; return false; }
            if ((listInfo.Attributes & FileAttributes.ReparsePoint) != 0) { problem = "file list: " + listName + " is a link"; return false; }
            if (listInfo.Length > MaxFileListBytes) { problem = "file list: " + listName + " too large"; return false; }
            byte[] content = pins == null ? File.ReadAllBytes(listPath) : pins.Open(listPath).ReadAll(MaxFileListBytes);
            if (content == null) { problem = "file list: " + listName + " too large"; return false; }
            int count = 0;
            using (JsonDocument document = JsonDocument.Parse(content, new JsonDocumentOptions { MaxDepth = 4 }))
            {
                JsonElement top = document.RootElement;
                JsonElement version, files;
                if (top.ValueKind != JsonValueKind.Object || !top.TryGetProperty("ManifestVersion", out version) ||
                    version.ValueKind != JsonValueKind.Number || version.GetInt32() != 1 ||
                    !top.TryGetProperty("Files", out files) || files.ValueKind != JsonValueKind.Object)
                {
                    problem = "file list: " + listName + " unsupported format";
                    return false;
                }
                foreach (JsonProperty entry in files.EnumerateObject())
                {
                    string hash = entry.Value.ValueKind == JsonValueKind.String ? entry.Value.GetString() : null;
                    if (!ListedNamePattern.IsMatch(entry.Name) || HasDotSegment(entry.Name) ||
                        hash == null || !Sha256Pattern.IsMatch(hash) || expected.ContainsKey(entry.Name) || !IsAllowedInList(entry.Name, listName))
                    {
                        problem = "file list: " + listName + " invalid entry";
                        return false;
                    }
                    expected[entry.Name] = new ListedFile { Hash = hash, Root = root };
                    count++;
                }
            }
            if (count == 0) { problem = "file list: " + listName + " empty"; return false; }
            return true;
        }

        /// <summary>
        /// Flat layout (code and configuration in one folder: repository, tests): see VerifyInstalledLayout.
        /// </summary>
        static bool VerifyInstalledFiles(string root, out List<string> problems)
        {
            return VerifyInstalledLayout(root, root, out problems);
        }

        /// <summary>
        /// Compare the installed files with SelfX.Code.json (in the code folder, names relative to it) and SelfX.Config.json (in the
        /// configuration folder, names relative to it), written at package build and copied by Install.ps1. Every listed file must
        /// exist with the listed SHA256, in exactly one of the two lists; no file in either folder may be missing from its list; no
        /// link (junction, symbolic link) may be in the way. In the layout App/Config the install folder above them may hold only the
        /// two folders (an empty folder left over from an older layout that is still in use is allowed; a file anywhere else is not
        /// listed). Returns false and the problems (at most 20, "kind: name", plus the entry TruncatedProblem when the check stopped
        /// there; Tool_Config.xml and Issues_List.xml are checked first) when anything differs, when a list is missing, too large or
        /// invalid (fail closed).
        /// </summary>
        static bool VerifyInstalledLayout(string codeRoot, string configRoot, out List<string> problems)
        {
            return VerifyLayout(codeRoot, configRoot, null, out problems);
        }

        /// <summary>
        /// As above. With pins (trust mode Signature) every list and every listed file is opened once through pins, hashed from
        /// that handle and stays open (nobody can change or replace it) until pins is disposed; the signed catalogs
        /// SelfX.Code.cat (code folder) and SelfX.Config.cat (configuration folder) are then allowed next to the lists. Without
        /// pins (trust mode Hash) a catalog is a file that is not listed.
        /// </summary>
        static bool VerifyLayout(string codeRoot, string configRoot, PinnedFiles pins, out List<string> problems)
        {
            problems = new List<string>();
            bool truncated = false;
            try
            {
                string code = Path.GetFullPath(codeRoot).TrimEnd('\\');
                string config = Path.GetFullPath(configRoot).TrimEnd('\\');
                bool split = !string.Equals(code, config, StringComparison.OrdinalIgnoreCase);
                if (split)
                {
                    // Both folders must be real folders of the installation, not links to somewhere else.
                    if (!Directory.Exists(config)) { problems.Add("missing: Config"); return false; }
                    if ((new DirectoryInfo(code).Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("link: App"); return false; }
                    if ((new DirectoryInfo(config).Attributes & FileAttributes.ReparsePoint) != 0) { problems.Add("link: Config"); return false; }
                }
                Dictionary<string, ListedFile> expected = new Dictionary<string, ListedFile>(StringComparer.OrdinalIgnoreCase);
                string listProblem;
                if (!ReadFileList(code, CodeListName, expected, pins, out listProblem)) { problems.Add(listProblem); return false; }
                if (!ReadFileList(config, ConfigListName, expected, pins, out listProblem)) { problems.Add(listProblem); return false; }

                // Configuration and catalog first, then the rest.
                List<KeyValuePair<string, ListedFile>> ordered = new List<KeyValuePair<string, ListedFile>>();
                foreach (KeyValuePair<string, ListedFile> entry in expected)
                {
                    if (IsPriorityFile(entry.Key)) ordered.Add(entry);
                }
                foreach (KeyValuePair<string, ListedFile> entry in expected)
                {
                    if (!IsPriorityFile(entry.Key)) ordered.Add(entry);
                }
                foreach (KeyValuePair<string, ListedFile> entry in ordered)
                {
                    string root = entry.Value.Root;
                    string full = Path.GetFullPath(Path.Combine(root, entry.Key.Replace('/', '\\')));
                    if (!full.StartsWith(root + "\\", StringComparison.OrdinalIgnoreCase)) { AddProblem(problems, "path: " + entry.Key, ref truncated); continue; }
                    if (!File.Exists(full)) { AddProblem(problems, "missing: " + entry.Key, ref truncated); continue; }
                    if (IsLinkBelow(root, full)) { AddProblem(problems, "link: " + entry.Key, ref truncated); continue; }
                    string actual;
                    try { actual = pins == null ? HashFile(full) : pins.Open(full).Hash; }
                    catch (IOException ex) { AddProblem(problems, (IsFileInUse(ex) ? InUseProblemPrefix : "not readable: ") + entry.Key, ref truncated); continue; }
                    if (!string.Equals(actual, entry.Value.Hash, StringComparison.OrdinalIgnoreCase)) AddProblem(problems, "changed: " + entry.Key, ref truncated);
                }
                bool signed = pins != null;
                if (split)
                {
                    FindUnlistedFiles(new DirectoryInfo(code), code, "", expected, signed ? new[] { CodeListName, CodeCatalogName } : new[] { CodeListName }, problems, ref truncated);
                    FindUnlistedFiles(new DirectoryInfo(config), config, "Config/", expected, signed ? new[] { ConfigListName, ConfigCatalogName } : new[] { ConfigListName }, problems, ref truncated);
                    FindForeignEntries(code, config, problems, ref truncated);
                }
                else
                {
                    FindUnlistedFiles(new DirectoryInfo(code), code, "", expected, signed ? new[] { CodeListName, ConfigListName, CodeCatalogName, ConfigCatalogName } : FileListNames, problems, ref truncated);
                }
                if (truncated) problems.Add(TruncatedProblem);
                return problems.Count == 0;
            }
            catch (JsonException)
            {
                problems.Add("file list: invalid JSON");
                return false;
            }
            catch (IOException ex) when (IsFileInUse(ex))
            {
                // F8 (R38): another program holds a file list; fail closed as below.
                problems.Add(FileInUseCheckProblem);
                return false;
            }
            catch (Exception ex)
            {
                // Fail closed: when a list or the files cannot be read, nothing is started.
                problems.Add("check failed: " + ex.GetType().Name);
                return false;
            }
        }

        /// <summary>
        /// Layout App/Config: the install folder above the two folders may hold nothing else. A file there or in another folder is
        /// "not listed", a link is "link"; an empty folder (left over from an older layout while a process still uses it as working
        /// folder) is allowed.
        /// </summary>
        static void FindForeignEntries(string code, string config, List<string> problems, ref bool truncated)
        {
            string parent = Path.GetDirectoryName(code);
            if (string.IsNullOrEmpty(parent) || !string.Equals(Path.GetDirectoryName(config), parent, StringComparison.OrdinalIgnoreCase)) { AddProblem(problems, "path: Config", ref truncated); return; }
            foreach (FileSystemInfo entry in new DirectoryInfo(parent).EnumerateFileSystemInfos())
            {
                string full = entry.FullName.TrimEnd('\\');
                if (string.Equals(full, code, StringComparison.OrdinalIgnoreCase) || string.Equals(full, config, StringComparison.OrdinalIgnoreCase)) continue;
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: ../" + entry.Name, ref truncated); continue; }
                DirectoryInfo folder = entry as DirectoryInfo;
                if (folder == null) { AddProblem(problems, "not listed: ../" + entry.Name, ref truncated); continue; }
                FindAnyFile(folder, parent, problems, ref truncated);
            }
        }

        static void FindAnyFile(DirectoryInfo folder, string parent, List<string> problems, ref bool truncated)
        {
            foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
            {
                string relative = "../" + entry.FullName.Substring(parent.Length + 1).Replace('\\', '/');
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: " + relative, ref truncated); continue; }
                DirectoryInfo sub = entry as DirectoryInfo;
                if (sub != null) { FindAnyFile(sub, parent, problems, ref truncated); continue; }
                AddProblem(problems, "not listed: " + relative, ref truncated);
            }
        }

        /// <summary>True when the file or one of its folders below the root is a link (junction, symbolic link).</summary>
        static bool IsLinkBelow(string root, string full)
        {
            FileSystemInfo item = new FileInfo(full);
            while (item != null && item.FullName.Length > root.Length)
            {
                if ((item.Attributes & FileAttributes.ReparsePoint) != 0) return true;
                item = item is FileInfo ? ((FileInfo)item).Directory : ((DirectoryInfo)item).Parent;
            }
            return false;
        }

        /// <summary>True for the files that are checked first (name relative to the root, case-insensitive).</summary>
        static bool IsPriorityFile(string relative)
        {
            foreach (string name in PriorityFiles)
            {
                if (string.Equals(relative, name, StringComparison.OrdinalIgnoreCase)) return true;
            }
            return false;
        }

        /// <summary>Adds a problem up to MaxFileProblems; a further problem only sets truncated (the check continues, so the flag means that more problems really exist).</summary>
        static void AddProblem(List<string> problems, string problem, ref bool truncated)
        {
            if (problems.Count >= MaxFileProblems) truncated = true;
            else problems.Add(problem);
        }

        /// <summary>
        /// Every file below root must be listed with root as its folder (a file of the code folder is not covered by an entry of the
        /// configuration list and the other way round). shownPrefix is put in front of the name in a problem ("Config/" for the
        /// configuration folder). The names in exempt (the list files of this folder) are skipped at the top of root.
        /// </summary>
        static void FindUnlistedFiles(DirectoryInfo folder, string root, string shownPrefix, Dictionary<string, ListedFile> listed, string[] exempt, List<string> problems, ref bool truncated)
        {
            foreach (FileSystemInfo entry in folder.EnumerateFileSystemInfos())
            {
                string relative = entry.FullName.Substring(root.Length + 1).Replace('\\', '/');
                if ((entry.Attributes & FileAttributes.ReparsePoint) != 0) { AddProblem(problems, "link: " + shownPrefix + relative, ref truncated); continue; }
                DirectoryInfo sub = entry as DirectoryInfo;
                if (sub != null) { FindUnlistedFiles(sub, root, shownPrefix, listed, exempt, problems, ref truncated); continue; }
                // Any file type: the lists are the complete content of the install folder (see the comment at PriorityFiles).
                bool isList = false;
                foreach (string listName in exempt)
                {
                    if (string.Equals(relative, listName, StringComparison.OrdinalIgnoreCase)) isList = true;
                }
                if (isList) continue;
                ListedFile file;
                if (!listed.TryGetValue(relative, out file) || !string.Equals(file.Root, root, StringComparison.OrdinalIgnoreCase)) AddProblem(problems, "not listed: " + shownPrefix + relative, ref truncated);
            }
        }

        /// <summary>
        /// Called before every start of a script. Reads the trust anchor and checks the installation in its mode. Returns false
        /// when nothing may be started. Mode Hash: the file check (CheckInstalledFiles(scriptName)), pinned stays null. Mode
        /// Signature: the signature check (VerifySignedLayout); on success pinned holds the open handles of all checked files and
        /// the caller disposes it after the script has ended, so the files that were checked are the files that run. A failed
        /// signature check never starts anything, also with Service_FileCheck=Audit; the setting only applies to differences
        /// between the files and the two lists, as in the mode Hash. A missing, invalid or unprotected anchor starts nothing.
        /// </summary>
        bool CheckInstalledFiles(string scriptName, string scriptPath, out PinnedFiles pinned)
        {
            pinned = null;
            string anchorProblem;
            TrustAnchor anchor = ReadTrustAnchor(RegistryHive.LocalMachine, TrustKeyPath, TrustAnchorWriterSids, out anchorProblem);
            if (anchor == null)
            {
                LogCheckProblem(ReasonTrustAnchor, ReasonTag(ReasonTrustAnchor) + "The trust anchor HKLM\\" + TrustKeyPath + " cannot be used (" + anchorProblem + "); '" + scriptName + "' was not started.");
                // Fixed text: the reason (it can name the SID of an account) is written to the SelfX log only.
                SecurityEvent(EventTrustAnchor, EventLogEntryType.Error, "The trust anchor HKLM\\" + TrustKeyPath + " is missing, invalid or can be changed by normal users; SelfX actions as SYSTEM are not started. Install SelfX again. See the SelfX log.");
                return false;
            }
            if (!anchor.Signature) return CheckInstalledFiles(scriptName);

            PinnedFiles pins = new PinnedFiles();
            bool keep = false;
            try
            {
                List<string> fileProblems, signatureProblems;
                VerifySignedLayout(installRoot, configRoot, anchor.Signers, signatureCache, pins, out fileProblems, out signatureProblems);
                // The script that is started must itself be one of the files whose signature was accepted. F8: when it could not be
                // opened because another program holds it (an "in use" problem of the file check names it), that is the reason (R38).
                if (signatureProblems.Count == 0 && !pins.IsSignatureChecked(scriptPath))
                {
                    bool scriptInUse = pins.Find(scriptPath) == null && fileProblems.Exists(delegate(string p)
                    {
                        return p.StartsWith(InUseProblemPrefix, StringComparison.Ordinal) && (p.Substring(InUseProblemPrefix.Length).Equals(scriptName, StringComparison.OrdinalIgnoreCase) ||
                            p.EndsWith("/" + scriptName, StringComparison.OrdinalIgnoreCase));
                    });
                    signatureProblems.Add("signature: " + scriptName + (scriptInUse ? InUseSignatureSuffix : " (not checked)"));
                }
                if (signatureProblems.Count > 0)
                {
                    // F8: lists, catalogs and the script that another program holds (R38) are one fixed line through the rate limit; the
                    // other problems keep the line of R29 (once per code and hour in the audit log). Nothing starts either way.
                    List<string> otherProblems = signatureProblems.FindAll(delegate(string p) { return !IsInUseProblem(p); });
                    if (otherProblems.Count < signatureProblems.Count) LogFilesInUse(scriptName, false);
                    if (otherProblems.Count > 0)
                    {
                        string shown = string.Join("; ", otherProblems.GetRange(0, Math.Min(5, otherProblems.Count)));
                        LogCheckProblem(ReasonSignature, ReasonTag(ReasonSignature) + "Trust mode Signature: the signature check failed (" + shown + (otherProblems.Count > 5 ? "; and " + (otherProblems.Count - 5) + " more" : "") + "). '" + scriptName + "' was not started.");
                    }
                    SecurityEvent(EventSignature, EventLogEntryType.Error, "Trust mode Signature: an installed SelfX file has no valid signature of an allowed signer, or a signed catalog is missing or does not match; SelfX actions as SYSTEM are not started. See the SelfX log.");
                    return false;
                }
                if (fileProblems.Count > 0 && !ReportFileProblems(scriptName, fileProblems)) return false;
                pinned = pins;
                keep = true;
                return true;
            }
            finally
            {
                if (!keep) pins.Dispose();
            }
        }

        /// <summary>
        /// Trust mode Hash. Returns true when the installed files match SelfX.Code.json and SelfX.Config.json. Otherwise
        /// nothing is started (Enforce, default); with Service_FileCheck=Audit in Tool_Config.xml the problem is only logged.
        /// The setting counts only when the file list is intact, Tool_Config.xml itself is not among the problems and the check
        /// was not cut off at the problem limit (Tool_Config.xml is checked first, but a cut-off list cannot prove it).
        /// Event 4005 notes a cut-off check.
        /// </summary>
        bool CheckInstalledFiles(string scriptName)
        {
            List<string> problems;
            if (VerifyInstalledLayout(installRoot, configRoot, out problems)) return true;
            return ReportFileProblems(scriptName, problems);
        }

        /// <summary>Logs the differences between the files and the lists (event 4005). Returns true when the script is started anyway (Audit).</summary>
        bool ReportFileProblems(string scriptName, List<string> problems)
        {
            bool audit = false;
            bool truncated = problems.Contains(TruncatedProblem);
            bool settingTrusted = !truncated && !problems.Exists(delegate(string p) { return p.StartsWith("file list:", StringComparison.Ordinal) || p.StartsWith("check failed:", StringComparison.Ordinal) || p.IndexOf("Tool_Config.xml", StringComparison.OrdinalIgnoreCase) >= 0; });
            // R7-R: Service_FileCheck is read here by a read of its own, never from the copy of the request: a HEALTH request reads
            // Tool_Config.xml before this check (TerminalServer_Health), and the setting must come from the file as it is now (as before R7).
            // Any error and a missing element mean "not Audit". Service_FileCheck is not a value of the policy (PolicyServiceValueNames).
            if (settingTrusted) audit = string.Equals(ReadToolConfigValueFromFile("Service_FileCheck"), "Audit", StringComparison.OrdinalIgnoreCase);
            string cutOff = truncated ? " The check stopped after " + MaxFileProblems + " problems; the list is incomplete." : "";
            // F8: files that another program holds (R38) are one fixed line through the rate limit; the other problems keep the line of
            // R30 (once per code and hour in the audit log). The decision above uses all problems, as before.
            List<string> otherProblems = problems.FindAll(delegate(string p) { return !IsInUseProblem(p); });
            if (otherProblems.Count < problems.Count) LogFilesInUse(scriptName, audit);
            if (otherProblems.Count > 0)
            {
                string shown = string.Join("; ", otherProblems.GetRange(0, Math.Min(5, otherProblems.Count)));
                LogCheckProblem(ReasonFilesDiffer, (audit ? "" : ReasonTag(ReasonFilesDiffer)) + "Installed files do not match " + CodeListName + " and " + ConfigListName + " (" + shown + ")." + cutOff + " '" + scriptName + (audit ? "' is started anyway (Service_FileCheck=Audit)." : "' was not started."));
            }
            SecurityEvent(EventFilesChanged, audit ? EventLogEntryType.Warning : EventLogEntryType.Error,
                (audit ? "Installed SelfX files do not match SelfX.Code.json and SelfX.Config.json (Audit: actions as SYSTEM are still started). See the SelfX log."
                       : "Installed SelfX files do not match SelfX.Code.json and SelfX.Config.json; SelfX actions as SYSTEM are not started. See the SelfX log.") + cutOff);
            return audit;
        }
    }
}
