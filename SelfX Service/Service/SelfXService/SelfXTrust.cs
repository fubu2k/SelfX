/*
Summary:
    Part of the service SelfXService.exe: Authenticode checks with WinVerifyTrust (Signature mode).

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
    /// Authenticode checks of Windows (WinVerifyTrust) for the trust mode Signature. Every check works on a handle that the
    /// caller keeps open, never shows a window and never asks the network: revocation is checked for the chain without the
    /// root from the local cache only (WTD_CACHE_ONLY_URL_RETRIEVAL), so a device without a network does not wait. A revocation
    /// list that is not in the cache does not make a signature invalid (the rule of Windows for Authenticode); a certificate that
    /// is known as revoked does. The thumbprint (SHA1) of the signer is read from the state data of the same call.
    /// </summary>
    internal static class SelfXTrust
    {
        internal sealed class Verdict
        {
            public string Reason = "Error";
            public string Thumbprint = "";
            // Thumbprint of the last certificate of the chain that WinVerifyTrust built for the signer (its root), and the subject of the
            // signer as Decode(UseNewLines) gives it. Read for PowerShell 7 (VerifyEmbedded with noRevocation).
            public string RootThumbprint = "";
            public string SignerSubject = "";
        }

        static readonly Guid GenericVerifyV2 = new Guid("00AAC56B-CD44-11d0-8CC2-00C04FC295EE");
        const uint WTD_UI_NONE = 2;
        const uint WTD_REVOKE_NONE = 0;
        const uint WTD_REVOKE_WHOLECHAIN = 1;
        const uint WTD_CHOICE_FILE = 1;
        const uint WTD_CHOICE_CATALOG = 2;
        const uint WTD_STATEACTION_VERIFY = 1;
        const uint WTD_STATEACTION_CLOSE = 2;
        const uint WTD_REVOCATION_CHECK_NONE = 0x10;
        const uint WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT = 0x80;
        const uint WTD_CACHE_ONLY_URL_RETRIEVAL = 0x1000;
        const uint WTD_DISABLE_MD2_MD4 = 0x2000;

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_FILE_INFO
        {
            public uint cbStruct;
            public IntPtr pcwszFilePath;
            public IntPtr hFile;
            public IntPtr pgKnownSubject;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_CATALOG_INFO
        {
            public uint cbStruct;
            public uint dwCatalogVersion;
            public IntPtr pcwszCatalogFilePath;
            public IntPtr pcwszMemberTag;
            public IntPtr pcwszMemberFilePath;
            public IntPtr hMemberFile;
            public IntPtr pbCalculatedFileHash;
            public uint cbCalculatedFileHash;
            public IntPtr pcCatalogContext;
            public IntPtr hCatAdmin;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct WINTRUST_DATA
        {
            public uint cbStruct;
            public IntPtr pPolicyCallbackData;
            public IntPtr pSIPClientData;
            public uint dwUIChoice;
            public uint fdwRevocationChecks;
            public uint dwUnionChoice;
            public IntPtr pInfo;
            public uint dwStateAction;
            public IntPtr hWVTStateData;
            public IntPtr pwszURLReference;
            public uint dwProvFlags;
            public uint dwUIContext;
            public IntPtr pSignatureSettings;
        }

        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern int WinVerifyTrust(IntPtr window, ref Guid action, ref WINTRUST_DATA data);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperProvDataFromStateData(IntPtr stateData);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperGetProvSignerFromChain(IntPtr providerData, uint signerIndex, [MarshalAs(UnmanagedType.Bool)] bool counterSigner, uint counterSignerIndex);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        static extern IntPtr WTHelperGetProvCertFromChain(IntPtr signer, uint certificateIndex);
        [DllImport("wintrust.dll", ExactSpelling = true, SetLastError = true, CharSet = CharSet.Unicode)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminAcquireContext2(out IntPtr catAdmin, IntPtr subsystem, string hashAlgorithm, IntPtr strongHashPolicy, uint flags);
        [DllImport("wintrust.dll", ExactSpelling = true, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminCalcHashFromFileHandle2(IntPtr catAdmin, SafeFileHandle file, ref uint hashSize, byte[] hash, uint flags);
        [DllImport("wintrust.dll", ExactSpelling = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool CryptCATAdminReleaseContext(IntPtr catAdmin, uint flags);

        /// <summary>Fixed text for a result of WinVerifyTrust (for the log; no text of the system is passed on).</summary>
        static string ReasonOf(int code)
        {
            switch (unchecked((uint)code))
            {
                case 0: return "Ok";
                case 0x800B0100: return "NoSignature";
                case 0x80096010: return "BadDigest";
                case 0x800B0109: return "UntrustedRoot";
                case 0x800B010A: return "Chaining";
                case 0x800B0101: return "Expired";
                case 0x800B010C: return "Revoked";
                case 0x800B0111: return "ExplicitDistrust";
                case 0x800B0004: return "SubjectNotTrusted";
                case 0x800B0003: return "SubjectFormUnknown";
                case 0x800B0001: return "ProviderUnknown";
                case 0x80092026: return "SecuritySettings";
                default: return "Error 0x" + code.ToString("X8", CultureInfo.InvariantCulture);
            }
        }

        /// <summary>WinVerifyTrust with the state data kept, the thumbprint of the signer read, the state data closed.</summary>
        // CRYPT_PROVIDER_SGNR: DWORD cbStruct, FILETIME sftVerifyAsOf (two DWORDs), then DWORD csCertChain (number of certificates of the
        // chain, the signer first and the root last). The offset is the same in 32-bit and 64-bit processes.
        const int SignerChainCountOffset = 12;
        // Most certificates read from one chain (a chain of Microsoft has three).
        const int MaxChainLength = 16;

        /// <summary>
        /// WinVerifyTrust with the state data kept, the thumbprint of the signer read, the state data closed. noRevocation (PowerShell 7
        /// only): no revocation check (WTD_REVOKE_NONE, WTD_REVOCATION_CHECK_NONE) and only the cache for URLs, so the check works the
        /// same without a network; the subject of the signer and the thumbprint of the root are read too.
        /// </summary>
        static void Verify(uint choice, IntPtr info, Verdict verdict, bool noRevocation)
        {
            Guid action = GenericVerifyV2;
            WINTRUST_DATA data = new WINTRUST_DATA();
            data.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_DATA));
            data.dwUIChoice = WTD_UI_NONE;
            data.fdwRevocationChecks = noRevocation ? WTD_REVOKE_NONE : WTD_REVOKE_WHOLECHAIN;
            data.dwUnionChoice = choice;
            data.pInfo = info;
            data.dwStateAction = WTD_STATEACTION_VERIFY;
            data.dwProvFlags = (noRevocation ? WTD_REVOCATION_CHECK_NONE : WTD_REVOCATION_CHECK_CHAIN_EXCLUDE_ROOT) | WTD_CACHE_ONLY_URL_RETRIEVAL | WTD_DISABLE_MD2_MD4;
            IntPtr noWindow = new IntPtr(-1);
            try
            {
                int code = WinVerifyTrust(noWindow, ref action, ref data);
                string thumbprint = "";
                if (data.hWVTStateData != IntPtr.Zero)
                {
                    IntPtr provider = WTHelperProvDataFromStateData(data.hWVTStateData);
                    IntPtr signer = provider == IntPtr.Zero ? IntPtr.Zero : WTHelperGetProvSignerFromChain(provider, 0, false, 0);
                    IntPtr providerCert = signer == IntPtr.Zero ? IntPtr.Zero : WTHelperGetProvCertFromChain(signer, 0);
                    if (providerCert != IntPtr.Zero)
                    {
                        // CRYPT_PROVIDER_CERT: DWORD cbStruct, then (aligned to the pointer size) PCCERT_CONTEXT pCert.
                        IntPtr context = Marshal.ReadIntPtr(providerCert, IntPtr.Size);
                        if (context != IntPtr.Zero)
                        {
                            using (X509Certificate2 certificate = new X509Certificate2(context))
                            {
                                thumbprint = certificate.Thumbprint.ToUpperInvariant();
                                if (noRevocation) verdict.SignerSubject = certificate.SubjectName.Decode(X500DistinguishedNameFlags.UseNewLines);
                            }
                        }
                    }
                    if (noRevocation && signer != IntPtr.Zero)
                    {
                        int count = Marshal.ReadInt32(signer, SignerChainCountOffset);
                        IntPtr rootCert = count >= 2 && count <= MaxChainLength ? WTHelperGetProvCertFromChain(signer, (uint)(count - 1)) : IntPtr.Zero;
                        IntPtr rootContext = rootCert == IntPtr.Zero ? IntPtr.Zero : Marshal.ReadIntPtr(rootCert, IntPtr.Size);
                        if (rootContext != IntPtr.Zero)
                        {
                            using (X509Certificate2 root = new X509Certificate2(rootContext)) { verdict.RootThumbprint = root.Thumbprint.ToUpperInvariant(); }
                        }
                    }
                }
                verdict.Thumbprint = thumbprint;
                verdict.Reason = ReasonOf(code);
            }
            finally
            {
                data.dwStateAction = WTD_STATEACTION_CLOSE;
                WinVerifyTrust(noWindow, ref action, ref data);
            }
        }

        /// <summary>
        /// Embedded signature of the file behind the open handle. The path names the file type (Windows chooses the reader for
        /// .ps1 or .dll by the extension); the content is the one of the handle, which the caller keeps open without write and
        /// delete sharing. Never throws: anything unexpected is the reason "Error".
        /// </summary>
        internal static Verdict VerifyEmbedded(string path, FileStream pinned)
        {
            return VerifyEmbeddedCore(path, pinned, false);
        }

        /// <summary>VerifyEmbedded for PowerShell 7: no revocation check, with the root and the subject of the signer (see Verify).</summary>
        internal static Verdict VerifyPowerShellEmbedded(string path, FileStream pinned)
        {
            return VerifyEmbeddedCore(path, pinned, true);
        }

        static Verdict VerifyEmbeddedCore(string path, FileStream pinned, bool noRevocation)
        {
            Verdict verdict = new Verdict();
            IntPtr pathText = IntPtr.Zero, info = IntPtr.Zero;
            try
            {
                pinned.Position = 0;
                pathText = Marshal.StringToHGlobalUni(path);
                info = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WINTRUST_FILE_INFO)));
                WINTRUST_FILE_INFO file = new WINTRUST_FILE_INFO();
                file.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_FILE_INFO));
                file.pcwszFilePath = pathText;
                file.hFile = pinned.SafeFileHandle.DangerousGetHandle();
                Marshal.StructureToPtr(file, info, false);
                Verify(WTD_CHOICE_FILE, info, verdict, noRevocation);
            }
            catch (Exception)
            {
                verdict.Reason = "Error";
                verdict.Thumbprint = "";
            }
            finally
            {
                if (info != IntPtr.Zero) Marshal.FreeHGlobal(info);
                if (pathText != IntPtr.Zero) Marshal.FreeHGlobal(pathText);
                GC.KeepAlive(pinned);
            }
            return verdict;
        }

        /// <summary>
        /// The file behind the open handle is a member of the given catalog, and the catalog is signed: the catalog hash of the
        /// handle (CryptCATAdminCalcHashFromFileHandle2, SHA256; for XML and JSON the SHA256 of the bytes) is looked up in the
        /// catalog (WINTRUST_CATALOG_INFO with the calculated hash; the member tag is the hash as text, as New-FileCatalog writes
        /// it). The thumbprint is the one of the signer of the catalog. The caller keeps the catalog file pinned too. Never
        /// throws. A file that is not in the catalog and an unsigned catalog both give NoSignature.
        /// </summary>
        internal static Verdict VerifyCatalogMember(string catalogPath, string memberPath, FileStream pinned)
        {
            Verdict verdict = new Verdict();
            IntPtr admin = IntPtr.Zero, catalogText = IntPtr.Zero, memberText = IntPtr.Zero, tagText = IntPtr.Zero, hashMemory = IntPtr.Zero, info = IntPtr.Zero;
            try
            {
                if (!CryptCATAdminAcquireContext2(out admin, IntPtr.Zero, "SHA256", IntPtr.Zero, 0)) { admin = IntPtr.Zero; return verdict; }
                pinned.Position = 0;
                byte[] buffer = new byte[64];
                uint size = (uint)buffer.Length;
                if (!CryptCATAdminCalcHashFromFileHandle2(admin, pinned.SafeFileHandle, ref size, buffer, 0) || size != 32) return verdict;
                StringBuilder tag = new StringBuilder(64);
                for (int i = 0; i < 32; i++) tag.Append(buffer[i].ToString("X2", CultureInfo.InvariantCulture));
                pinned.Position = 0;
                catalogText = Marshal.StringToHGlobalUni(catalogPath);
                memberText = Marshal.StringToHGlobalUni(memberPath);
                tagText = Marshal.StringToHGlobalUni(tag.ToString());
                hashMemory = Marshal.AllocHGlobal(32);
                Marshal.Copy(buffer, 0, hashMemory, 32);
                WINTRUST_CATALOG_INFO catalog = new WINTRUST_CATALOG_INFO();
                catalog.cbStruct = (uint)Marshal.SizeOf(typeof(WINTRUST_CATALOG_INFO));
                catalog.pcwszCatalogFilePath = catalogText;
                catalog.pcwszMemberTag = tagText;
                catalog.pcwszMemberFilePath = memberText;
                catalog.hMemberFile = pinned.SafeFileHandle.DangerousGetHandle();
                catalog.pbCalculatedFileHash = hashMemory;
                catalog.cbCalculatedFileHash = 32;
                catalog.hCatAdmin = admin;
                info = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(WINTRUST_CATALOG_INFO)));
                Marshal.StructureToPtr(catalog, info, false);
                Verify(WTD_CHOICE_CATALOG, info, verdict, false);
            }
            catch (Exception)
            {
                verdict.Reason = "Error";
                verdict.Thumbprint = "";
            }
            finally
            {
                if (info != IntPtr.Zero) Marshal.FreeHGlobal(info);
                if (hashMemory != IntPtr.Zero) Marshal.FreeHGlobal(hashMemory);
                if (tagText != IntPtr.Zero) Marshal.FreeHGlobal(tagText);
                if (memberText != IntPtr.Zero) Marshal.FreeHGlobal(memberText);
                if (catalogText != IntPtr.Zero) Marshal.FreeHGlobal(catalogText);
                if (admin != IntPtr.Zero) CryptCATAdminReleaseContext(admin, 0);
                GC.KeepAlive(pinned);
            }
            return verdict;
        }
    }
}
