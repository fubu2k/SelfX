/*
Summary:
    Part of the service SelfXService.exe: Pipe: listening loop, reading and writing one request, limits per user and connection, caller identity.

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
        // --- F9: the name of the pipe. Any local user can create a pipe under the fixed name while the service is stopped (update,
        // restart, crash); Windows does not protect pipe names. The service therefore never depends on getting the fixed name: when
        // another process holds it, the first instance is created under a fallback name (NewFallbackPipeName), with FirstPipeInstance
        // and the same ACL, and that name is published in a key that only SYSTEM and administrators may change, for the window and the
        // status icon (SelfXServiceClient.ps1 reads it only when the key is protected and accepts only the fixed form of a fallback name;
        // its check of the pipe server stays for every request). No request, file, environment variable or user-writable place reaches
        // the name: the fixed name comes from the command line of the service, the random part from the cryptographic random number
        // generator. The service writes the pipe name into the key and reads only the value DataFolder from it (ResolveDataFolder).
        const string ServiceKeyPath = @"SOFTWARE\SelfX\Service";
        const string PipeNameValueName = "PipeName";
        // F34: the data folder. Install.ps1 uses the fixed ProgramData\SelfXService, or, when that folder belongs to another account and
        // cannot be replaced (a standard user created it before the installation and holds it open), the fallback
        // SelfXService.<32 lower-case hexadecimal characters> and publishes its name in the value DataFolder of the service key. The service
        // reads it once at its start, only while the key is protected (IsKeyProtected with the writers of the trust anchor) and only in
        // that exact form; anything else, also a key or value that cannot be read, means the fixed name. The same rule as
        // Get-SelfXDataRoot (block SELFX-DATAROOT of the scripts). The folder itself is still checked before every use (VerifyDataFolder).
        const string DataFolderValueName = "DataFolder";
        internal const string DefaultDataFolderName = "SelfXService";
        static readonly Regex FallbackDataFolderPattern = new Regex(@"\ASelfXService\.[0-9a-f]{32}\z", RegexOptions.CultureInvariant);

        internal static string ResolveDataFolder()
        {
            string root = Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData);
            string name = DefaultDataFolderName;
            try
            {
                using (RegistryKey hive = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                using (RegistryKey key = hive.OpenSubKey(ServiceKeyPath, false))
                {
                    string problem;
                    if (key != null && IsKeyProtected(key, TrustAnchorWriterSids, out problem)
                        && Array.IndexOf(key.GetValueNames(), DataFolderValueName) >= 0
                        && key.GetValueKind(DataFolderValueName) == RegistryValueKind.String)
                    {
                        string value = key.GetValue(DataFolderValueName, null, RegistryValueOptions.DoNotExpandEnvironmentNames) as string;
                        if (value != null && FallbackDataFolderPattern.IsMatch(value)) name = value;
                    }
                }
            }
            catch (Exception) { name = DefaultDataFolderName; }
            return Path.Combine(root, name);
        }
        // Event of the log SelfX: the service key is not protected or cannot be written, the pipe name is not published (one field; a
        // security event like 4018 and 4019, rate limited by WriteEventRecord; at most one per start of the listener).
        const int EventServiceKeyUnsafe = 4020;
        // Tests only (Test-ServicePipe.ps1 sets them through reflection on a test instance): a key below HKCU that receives the pipe name,
        // with the current user as a further writer. No request, file or environment variable reaches these fields; null in the service.
        string serviceKeyForTest;
        string[] serviceKeyWritersForTest;

        /// <summary>
        /// Accept pipe connections and dispatch each connection to the thread pool.
        /// F9: a further instance is created only while an own instance still exists (the one that has just been connected or has
        /// failed), so the name is never free in between. When the listener holds no instance (at the start, or when the next instance
        /// could not be created), the next one is a first instance again (CreateFirstPipeInstance: FirstPipeInstance, the fixed name or a
        /// fallback name), never an instance that could join a pipe of another process.
        /// </summary>
        void ListenLoop()
        {
            PipeSecurity security = CreatePipeSecurity();
            // The own instance that waits for the next client; null while the listener holds none.
            NamedPipeServerStream server = null;
            while (!stopping)
            {
                NamedPipeServerStream current = null;
                try
                {
                    if (server == null)
                    {
                        // F9: the fixed name, or a fallback name when another process holds it; null when no name could be created.
                        server = CreateFirstPipeInstance(security);
                        if (server == null)
                        {
                            Thread.Sleep(1000);
                            continue;
                        }
                        firstPipeInstanceCreated = true;
                        // Only now, while an own instance holds the name, the name is published.
                        PublishPipeName();
                    }
                    current = server;
                    server = null;
                    Exception waitError = null;
                    try
                    {
                        // A client that connected before this call and is still connected (ERROR_PIPE_CONNECTED) is a good
                        // connection: .NET completes the wait with it.
                        current.WaitForConnection();
                    }
                    catch (IOException ex) when (ex.HResult == ErrorNoDataHResult && !stopping)
                    {
                        // F7: a client connected to the instance and closed it again before the wait (ERROR_NO_DATA). The instance is
                        // disconnected from it and waits again at once: no pause and no new instance, so a client that connects and
                        // closes in a loop cannot keep the pipe busy for the others. The line is rate limited with the rejected
                        // requests (LogRejected, no event).
                        if (DisconnectNamedPipe(current.SafePipeHandle))
                        {
                            server = current;
                            current = null;
                            LogRejected("A connection was closed by its client before the service accepted it; the pipe waits again.", 0);
                            continue;
                        }
                        waitError = ex;
                    }
                    catch (Exception ex)
                    {
                        waitError = ex;
                    }
                    if (stopping)
                    {
                        break;
                    }
                    // The next waiting instance is created while current still exists, so no other process can take the name in
                    // between (users have no right to create an instance of it, CreatePipeSecurity).
                    server = CreatePipeInstance(currentPipeName, PipeOptions.Asynchronous, security);
                    if (waitError != null)
                    {
                        current.Dispose();
                        current = null;
                        // F8: a client can cause it (a connection that breaks at once), so it goes to SelfXService.Requests.log
                        // through the rate limit of the rejected requests, without an event.
                        LogRejected("Listener error: " + waitError.Message, 0);
                        Thread.Sleep(1000);
                        continue;
                    }
                    NamedPipeServerStream connection = current;
                    current = null;
                    if (Interlocked.Increment(ref activeConnections) > MaxConnections)
                    {
                        Interlocked.Decrement(ref activeConnections);
                        connection.Dispose();
                        LogRejected("Connection limit (" + MaxConnections + ") reached; a connection was refused.");
                    }
                    else
                    {
                        // The per-user limit is applied before any data is read: the key is the owner of the client
                        // process (from the kernel, not from the client), so one user cannot fill the global slots.
                        string clientKey = GetClientProcessKey(connection);
                        if (!EnterUser(clientKey))
                        {
                            Interlocked.Decrement(ref activeConnections);
                            connection.Dispose();
                            LogRejected("Rate limit: more than " + MaxConnectionsPerUser + " open connections from " + clientKey + "; a connection was refused.");
                            continue;
                        }
                        // A thread of its own, so that waiting connections cannot starve the thread pool.
                        Thread worker = new Thread(delegate() { HandleConnection(connection, clientKey); });
                        worker.IsBackground = true;
                        worker.Name = "SelfX.Pipe";
                        worker.Start();
                    }
                }
                catch (Exception ex)
                {
                    if (!stopping)
                    {
                        // F8: a client can cause it (a connection that breaks at once), so it goes to SelfXService.Requests.log
                        // through the rate limit of the rejected requests, without an event.
                        LogRejected("Listener error: " + ex.Message, 0);
                        Thread.Sleep(1000);
                    }
                }
                finally
                {
                    // An instance that was neither handed to a worker nor kept as the next waiting one.
                    if (current != null)
                    {
                        current.Dispose();
                    }
                }
            }
            if (server != null)
            {
                server.Dispose();
            }
        }

        /// <summary>One server instance of the pipe with the ACL of the service.</summary>
        static NamedPipeServerStream CreatePipeInstance(string name, PipeOptions options, PipeSecurity security)
        {
#if NET
            // .NET (since 5): the constructor with PipeSecurity no longer exists, the access rules are set by this factory.
            return NamedPipeServerStreamAcl.Create(name, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                PipeTransmissionMode.Byte, options, 4096, 4096, security);
#else
            return new NamedPipeServerStream(name, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                PipeTransmissionMode.Byte, options, 4096, 4096, security);
#endif
        }

        /// <summary>
        /// F9: the first instance of the service. Always with FirstPipeInstance (CreateNamedPipe fails with ERROR_ACCESS_DENIED when any
        /// instance of the name already exists), so the service never joins a name that another process owns. First the fixed name
        /// (pipeName); when that fails (another process holds it, or it cannot be created), a fallback name (NewFallbackPipeName) with the
        /// same ACL; a fallback name that fails too (a collision) is replaced by a new one, at most MaxFallbackPipeNameAttempts times.
        /// Sets currentPipeName to the name of the instance. Returns null when no name could be created (the caller tries again after 1 s).
        /// Event 4001 keeps its meaning (the fixed name is taken): once per start of the listener when a fallback name works, otherwise
        /// on the first failure and then once a minute, with a log line each time.
        /// </summary>
        NamedPipeServerStream CreateFirstPipeInstance(PipeSecurity security)
        {
            const PipeOptions firstOptions = PipeOptions.Asynchronous | PipeOptions.FirstPipeInstance;
            Exception fixedError;
            try
            {
                NamedPipeServerStream server = CreatePipeInstance(pipeName, firstOptions, security);
                currentPipeName = pipeName;
                if (pipeInUseFailures > 0)
                {
                    Log("The pipe name '" + pipeName + "' is free now; the service accepts connections.");
                }
                pipeInUseFailures = 0;
                return server;
            }
            catch (Exception ex)
            {
                fixedError = ex;
            }
            pipeInUseFailures++;
            for (int attempt = 0; attempt < MaxFallbackPipeNameAttempts && !stopping; attempt++)
            {
                string fallback = NewFallbackPipeName(pipeName);
                NamedPipeServerStream server;
                try
                {
                    server = CreatePipeInstance(fallback, firstOptions, security);
                }
                catch (Exception)
                {
                    // A collision (another process holds this random name too) or an error: the next attempt takes a new random name.
                    continue;
                }
                currentPipeName = fallback;
                pipeInUseFailures = 0;
                Log("The pipe name '" + pipeName + "' is already in use by another process or cannot be created (" + fixedError.GetType().Name + "); the service accepts connections on the fallback name '" + fallback + "'.");
                SecurityEvent(EventPipeInUse, EventLogEntryType.Error, "The pipe name of the SelfX service is already in use by another process; the service accepts connections on a fallback name. Windows and status icons that do not read the published name reach the service only after a restart. See the SelfX log.");
                return server;
            }
            // Logged on the first failure and then once a minute (the retry runs every second).
            if (pipeInUseFailures == 1 || pipeInUseFailures % 60 == 0)
            {
                Log("The pipe name '" + pipeName + "' is already in use by another process or cannot be created (" + fixedError.GetType().Name + "), and no fallback name could be created; the service does not accept connections and tries again every second.");
                SecurityEvent(EventPipeInUse, EventLogEntryType.Error, "The pipe name of the SelfX service is already in use by another process and no fallback name could be created; the service does not accept connections and tries again. See the SelfX log.");
            }
            return null;
        }

        /// <summary>
        /// F9: a fallback name: the fixed name, a dot and FallbackPipeNameRandomLength lower-case hexadecimal characters drawn from the
        /// cryptographic random number generator (RandomNumberGenerator.GetHexString, 128 bits). Nothing of a request, the caller or the
        /// time is in it, so another process cannot create it in advance. For the fixed name SelfX.Service the client accepts exactly
        /// this form ($Script:SelfXFallbackPipeNamePattern in SelfXServiceClient.ps1; Test-ServicePipe.ps1 compares both).
        /// </summary>
        static string NewFallbackPipeName(string baseName)
        {
            return baseName + "." + RandomNumberGenerator.GetHexString(FallbackPipeNameRandomLength, true);
        }

        /// <summary>
        /// F9: publishes currentPipeName in the value PipeName of HKLM\SOFTWARE\SelfX\Service, after the first own instance exists. Only the
        /// service under the Service Control Manager (EnableSecurityEvents) with the fixed name SelfX.Service does it; console mode and a
        /// /pipe: name never write the key (the tests use a key below HKCU). The fixed name is published too, so a fallback name of an
        /// earlier start never stays. The service never creates the key: it writes only into the key of Install.ps1 and only while that key
        /// is protected (WritePipeName). A key that is missing, not protected or cannot be written gets nothing and one log line; a key that
        /// is not protected or cannot be written also event 4020. The window and the status icon then use the fixed name.
        /// </summary>
        void PublishPipeName()
        {
            string name = currentPipeName;
            string problem;
            bool unsafeKey;
            if (serviceKeyForTest != null)
            {
                problem = WritePipeName(RegistryHive.CurrentUser, serviceKeyForTest, serviceKeyWritersForTest ?? TrustAnchorWriterSids, name, out unsafeKey);
            }
            else if (securityEventsEnabled && string.Equals(pipeName, DefaultPipeName, StringComparison.Ordinal))
            {
                problem = WritePipeName(RegistryHive.LocalMachine, ServiceKeyPath, TrustAnchorWriterSids, name, out unsafeKey);
            }
            else
            {
                return;
            }
            if (problem == null)
            {
                Log("The pipe name '" + name + "' is published in HKLM\\" + ServiceKeyPath + " (" + PipeNameValueName + ").");
                return;
            }
            Log("The pipe name '" + name + "' is not published in HKLM\\" + ServiceKeyPath + " (" + problem + "); the window and the status icon use the fixed name '" + pipeName + "'" +
                (string.Equals(name, pipeName, StringComparison.Ordinal) ? "." : " and cannot reach the service until it listens on that name again."));
            if (unsafeKey)
            {
                SecurityEvent(EventServiceKeyUnsafe, EventLogEntryType.Warning, "The SelfX service key HKLM\\" + ServiceKeyPath + " can be changed by an account other than SYSTEM or Administrators, or the service cannot write it; the service does not publish its pipe name. See the SelfX log.");
            }
        }

        /// <summary>
        /// F9: writes name into the value PipeName of the key (64-bit view) through one handle: the key is opened with the rights to read
        /// it (and its rights) and to set a value, nothing more (no sub key, no deletion, no change of its rights); its rights
        /// are checked on that handle (IsKeyProtected: owner and every identity that may change it are writerSids) and the value is written
        /// through the same handle. Returns null or the problem; unsafeKey is true when the key is not protected or cannot be opened or
        /// written. A missing key is a problem without unsafeKey; the key is never created here. hive, subKey and writerSids are parameters
        /// for the tests only; the service passes HKLM, ServiceKeyPath and TrustAnchorWriterSids.
        /// </summary>
        static string WritePipeName(RegistryHive hive, string subKey, string[] writerSids, string name, out bool unsafeKey)
        {
            unsafeKey = false;
            try
            {
                using (RegistryKey baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (RegistryKey key = baseKey.OpenSubKey(subKey, RegistryKeyPermissionCheck.ReadWriteSubTree, RegistryRights.ReadKey | RegistryRights.SetValue))
                {
                    if (key == null) return "the key is missing";
                    string problem;
                    if (!IsKeyProtected(key, writerSids, out problem))
                    {
                        unsafeKey = true;
                        return problem;
                    }
                    key.SetValue(PipeNameValueName, name, RegistryValueKind.String);
                    return null;
                }
            }
            catch (Exception ex)
            {
                unsafeKey = true;
                return "the key cannot be written (" + ex.GetType().Name + ")";
            }
        }

        /// <summary>
        /// Wait for one overlapped pipe operation until the deadline. On a timeout the I/O of the pipe is cancelled
        /// (CancelIoEx works reliably for overlapped I/O, the pipe is opened with PipeOptions.Asynchronous); if it
        /// still does not complete, the handle is closed. Returns false on a timeout.
        /// </summary>
        static bool WaitForPipeIo(NamedPipeServerStream pipe, IAsyncResult pending, int milliseconds)
        {
            if (pending.CompletedSynchronously || pending.AsyncWaitHandle.WaitOne(Math.Max(0, milliseconds)))
            {
                return true;
            }
            try { CancelIoEx(pipe.SafePipeHandle, IntPtr.Zero); } catch { }
            if (!pending.AsyncWaitHandle.WaitOne(CancelGraceMs))
            {
                try { pipe.Dispose(); } catch { }
            }
            return false;
        }

        /// <summary>
        /// Read one request line (bytes up to '\n', at most maxBytes) within one deadline for the whole request.
        /// A client that sends slowly cannot extend the deadline. Returns null on a timeout or when the client
        /// closes the connection before sending anything.
        /// </summary>
        static string ReadRequest(NamedPipeServerStream pipe, int maxBytes, int deadlineMs)
        {
            Stopwatch elapsed = Stopwatch.StartNew();
            MemoryStream line = new MemoryStream();
            byte[] buffer = new byte[256];
            while (line.Length < maxBytes)
            {
                int remaining = deadlineMs - (int)elapsed.ElapsedMilliseconds;
                if (remaining <= 0) return null;
                IAsyncResult pending = pipe.BeginRead(buffer, 0, buffer.Length, null, null);
                if (!WaitForPipeIo(pipe, pending, remaining)) return null;
                int count;
                try { count = pipe.EndRead(pending); }
                catch (IOException) { return null; }
                catch (OperationCanceledException) { return null; }
                catch (ObjectDisposedException) { return null; }
                if (count <= 0) break;
                int newline = Array.IndexOf(buffer, (byte)'\n', 0, count);
                int take = newline >= 0 ? newline : count;
                take = (int)Math.Min(take, maxBytes - line.Length);
                line.Write(buffer, 0, take);
                if (newline >= 0) break;
            }
            if (line.Length == 0 && elapsed.ElapsedMilliseconds >= deadlineMs) return null;
            // Invalid UTF-8 becomes U+FFFD and is then rejected by the request patterns.
            return Encoding.UTF8.GetString(line.ToArray()).Trim();
        }

        /// <summary>
        /// Write the answer within the deadline. Returns false when the client does not read it in time.
        /// </summary>
        static bool WriteResponse(NamedPipeServerStream pipe, string response, int deadlineMs)
        {
            byte[] data = new UTF8Encoding(false).GetBytes(response + "\r\n");
            IAsyncResult pending = pipe.BeginWrite(data, 0, data.Length, null, null);
            if (!WaitForPipeIo(pipe, pending, deadlineMs)) return false;
            try { pipe.EndWrite(pending); }
            catch (IOException) { return false; }
            catch (OperationCanceledException) { return false; }
            catch (ObjectDisposedException) { return false; }
            return true;
        }

        /// <summary>
        /// Keep the connection until the client has read the answer and closed its end, at most until the deadline
        /// (replaces WaitForPipeDrain, which cannot be cancelled). Extra data from the client is discarded.
        /// </summary>
        static void WaitForClientClose(NamedPipeServerStream pipe, int deadlineMs)
        {
            Stopwatch elapsed = Stopwatch.StartNew();
            byte[] buffer = new byte[256];
            while (true)
            {
                int remaining = deadlineMs - (int)elapsed.ElapsedMilliseconds;
                if (remaining <= 0) return;
                IAsyncResult pending = pipe.BeginRead(buffer, 0, buffer.Length, null, null);
                if (!WaitForPipeIo(pipe, pending, remaining)) return;
                try
                {
                    if (pipe.EndRead(pending) <= 0) return;
                }
                catch { return; }
            }
        }

        /// <summary>
        /// Key for the connection limit before anything is read: "sid:" + the owner SID of the client process.
        /// The process ID comes from the kernel (GetNamedPipeClientProcessId); a client cannot choose it. When the
        /// owner cannot be read (process already ended, access denied) the shared unknown bucket is used.
        /// </summary>
        static string GetClientProcessKey(NamedPipeServerStream pipe)
        {
            uint processId;
            try
            {
                if (!GetNamedPipeClientProcessId(pipe.SafePipeHandle, out processId) || processId == 0) return UnknownClientKey;
            }
            catch { return UnknownClientKey; }
            IntPtr process = OpenProcess(ProcessQueryLimitedInformation, false, processId);
            if (process == IntPtr.Zero) return UnknownClientKey;
            try
            {
                IntPtr token;
                if (!OpenProcessToken(process, TokenQuery, out token)) return UnknownClientKey;
                try
                {
                    using (WindowsIdentity owner = new WindowsIdentity(token))
                    {
                        return owner.User != null ? "sid:" + owner.User.Value : UnknownClientKey;
                    }
                }
                catch { return UnknownClientKey; }
                finally { CloseHandle(token); }
            }
            finally { CloseHandle(process); }
        }

        /// <summary>
        /// Key for the per-user limits: the SID from the client token only. F8: there is no fallback to the user name (a shared or
        /// chosen key); RUN, APPRETRY and HEALTH refuse a caller without a readable SID (R37) before a limit is used, so a missing SID
        /// here is an error of the service (fail closed).
        /// </summary>
        static string LimitKey(string callerSid)
        {
            if (!IsCallerSidKnown(callerSid)) throw new InvalidOperationException("A limit per user needs the SID of the caller.");
            return callerSid;
        }

        /// <summary>F8: true when the SID of the pipe client token could be read and has the form of a SID (SidFormPattern).</summary>
        static bool IsCallerSidKnown(string callerSid)
        {
            return !string.IsNullOrEmpty(callerSid) && SidFormPattern.IsMatch(callerSid);
        }

        /// <summary>
        /// F8: takes one start of a System action (RUN or APPRETRY) for the caller when fewer than MaxActionStartsPerUserPerHour starts
        /// of that SID lie in the last ActionStartWindow (sliding); false otherwise. take = false only checks. Under limitLock; above
        /// MaxActionStartKeys SIDs the ones without a start in the window are removed. A start that was taken is written to the record
        /// AuditLimitsFileName (SaveAuditLimits, after limitLock), so the limit holds over a restart.
        /// </summary>
        bool TryTakeActionStart(string key, bool take)
        {
            lock (limitLock)
            {
                DateTime now = eventClockForTest ?? DateTime.UtcNow;
                Queue<DateTime> starts;
                if (actionStarts.TryGetValue(key, out starts))
                {
                    while (starts.Count > 0 && (now - starts.Peek() >= ActionStartWindow || starts.Peek() > now)) starts.Dequeue();
                }
                if (starts != null && starts.Count >= MaxActionStartsPerUserPerHour) return false;
                if (!take) return true;
                if (starts == null)
                {
                    if (actionStarts.Count >= MaxActionStartKeys)
                    {
                        List<string> idle = new List<string>();
                        foreach (KeyValuePair<string, Queue<DateTime>> entry in actionStarts)
                        {
                            while (entry.Value.Count > 0 && (now - entry.Value.Peek() >= ActionStartWindow || entry.Value.Peek() > now)) entry.Value.Dequeue();
                            if (entry.Value.Count == 0) idle.Add(entry.Key);
                        }
                        foreach (string idleKey in idle) actionStarts.Remove(idleKey);
                    }
                    starts = new Queue<DateTime>();
                    actionStarts[key] = starts;
                }
                starts.Enqueue(now);
            }
            // F8: the start is in the record before the action runs, so a restart of the device during or after it gives no new starts.
            SaveAuditLimits();
            return true;
        }

        /// <summary>
        /// F10: the gate of the slot for RUN and APPRETRY (Action), HEALTH (Health) and the background check (Background); key = the SID of
        /// the caller or BackgroundTurnKey. The check of the turn and the take of the slot are one step under limitLock, so nobody can take
        /// the slot between them. Refused while the free slot is kept for another caller (TurnOfAnother), while an action holds it
        /// (ActionRunning) and while a health run holds it (HealthRunning; a HEALTH request may wait instead, see below). An action is
        /// refused because of a health run only while another caller waits in the queue for an action before it (R38); otherwise it takes
        /// the run slot next to the check, as before F10 (R6b: checks never push a repair out). A refused caller is put at the end of the
        /// queue, or its entry is renewed, except a caller that holds the action slot or the health slot (its own requests would otherwise
        /// put it before a caller that arrives after it) and the background check before BackgroundTurnAfterPostponements busy tries in a
        /// row. queueFull is true when the caller should have been put in the queue but the queue was full. A HEALTH request behind a health
        /// run waits (WaitForHealth) only as the first caller of the queue and with the one waiting place; its entry stays until
        /// FinishHealthWait. A reservation ends only with the take of the slot by its caller (or when it runs out unused).
        /// </summary>
        SlotResult TryEnterSlot(string key, SlotKind kind, out bool queueFull)
        {
            queueFull = false;
            lock (limitLock)
            {
                DateTime now = DateTime.UtcNow;
                PruneTurnsLocked(now);
                SlotResult result;
                if (turnReservedFor != null && !string.Equals(turnReservedFor, key, StringComparison.Ordinal)) result = SlotResult.TurnOfAnother;
                else if (runLock.CurrentCount == 0) result = SlotResult.ActionRunning;
                else if (healthLock.CurrentCount == 0 && (kind != SlotKind.Action || HasActionTurnBeforeLocked(key))) result = SlotResult.HealthRunning;
                else
                {
                    SemaphoreSlim slot = kind == SlotKind.Action ? runLock : healthLock;
                    if (slot.Wait(0))
                    {
                        if (kind == SlotKind.Action) actionHolder = key;
                        else healthHolder = key;
                        // The reservation was this caller's (checked above), or there was none: it ends with the take.
                        turnReservedFor = null;
                        RemoveTurnLocked(key);
                        if (kind == SlotKind.Background) backgroundBusyPostponements = 0;
                        return SlotResult.Taken;
                    }
                    result = kind == SlotKind.Action ? SlotResult.ActionRunning : SlotResult.HealthRunning;
                }
                if (string.Equals(actionHolder, key, StringComparison.Ordinal) || string.Equals(healthHolder, key, StringComparison.Ordinal)) return result;
                if (kind == SlotKind.Background)
                {
                    if (backgroundBusyPostponements < BackgroundTurnAfterPostponements) backgroundBusyPostponements++;
                    if (backgroundBusyPostponements >= BackgroundTurnAfterPostponements) queueFull = !QueueTurnLocked(key, now, true, false);
                    return result;
                }
                if (kind == SlotKind.Health && result == SlotResult.HealthRunning && IsFirstInQueueLocked(key) && healthWaiting.Wait(0))
                {
                    // The queue is empty or starts with this caller, so the entry is always possible; it stays first while the request waits.
                    if (QueueTurnLocked(key, now, true, false)) return SlotResult.WaitForHealth;
                    healthWaiting.Release();
                }
                queueFull = !QueueTurnLocked(key, now, false, kind == SlotKind.Action);
                return result;
            }
        }

        /// <summary>
        /// F10: ends the wait of a HEALTH request in the waiting place (TryEnterSlot gave WaitForHealth); called once after healthLock.Wait,
        /// also after an exception. acquired = the request got healthLock. Taken: the request holds the slot (free it with LeaveSlot).
        /// HealthRunning: the wait ran out (R07). ActionRunning: an action holds the slot (R06). TurnOfAnother: the slot is kept for another
        /// caller. After a refusal healthLock is given back and the caller stays in the queue as any refused caller; a turn kept for it
        /// goes to the next caller.
        /// </summary>
        SlotResult FinishHealthWait(string key, bool acquired)
        {
            lock (limitLock)
            {
                DateTime now = DateTime.UtcNow;
                TurnEntry own = FindTurnLocked(key);
                if (own != null)
                {
                    own.Pinned = false;
                    own.LastSeenUtc = now;
                }
                PruneTurnsLocked(now);
                bool ownTurn = turnReservedFor == null || string.Equals(turnReservedFor, key, StringComparison.Ordinal);
                if (acquired && ownTurn && runLock.CurrentCount > 0)
                {
                    healthHolder = key;
                    turnReservedFor = null;
                    RemoveTurnLocked(key);
                    return SlotResult.Taken;
                }
                SlotResult result = !acquired ? SlotResult.HealthRunning : (runLock.CurrentCount == 0 ? SlotResult.ActionRunning : SlotResult.TurnOfAnother);
                if (string.Equals(turnReservedFor, key, StringComparison.Ordinal)) turnReservedFor = null;
                if (FindTurnLocked(key) == null) QueueTurnLocked(key, now, false, false);
                // The free slot is kept for the first caller of the queue before healthLock is free again.
                bool freeAfter = runLock.CurrentCount > 0 && (acquired || healthLock.CurrentCount > 0);
                if (turnReservedFor == null && freeAfter) ReserveForFirstLocked(now);
                if (acquired) healthLock.Release();
                return result;
            }
        }

        /// <summary>
        /// F10: frees the slot that TryEnterSlot or FinishHealthWait gave (always in a finally block). When the other slot is free too, the
        /// free slot is kept for the first caller of the queue before it is released, so nobody can take it in between; the caller that
        /// held it is not in the queue and comes after every caller that waits when it asks again. While an action still runs next to a
        /// check (or the reverse), nothing is kept: the end of the other run keeps it.
        /// </summary>
        void LeaveSlot(string key, SlotKind kind)
        {
            lock (limitLock)
            {
                SemaphoreSlim slot = kind == SlotKind.Action ? runLock : healthLock;
                SemaphoreSlim other = kind == SlotKind.Action ? healthLock : runLock;
                if (kind == SlotKind.Action)
                {
                    if (string.Equals(actionHolder, key, StringComparison.Ordinal)) actionHolder = null;
                }
                else if (string.Equals(healthHolder, key, StringComparison.Ordinal)) healthHolder = null;
                DateTime now = DateTime.UtcNow;
                PruneTurnsLocked(now);
                if (turnReservedFor == null && other.CurrentCount > 0) ReserveForFirstLocked(now);
                slot.Release();
            }
        }

        /// <summary>
        /// F10: the slot as the background check sees it, without taking it: 1 = kept for the background check (its turn), 0 = free and kept
        /// for nobody, -1 = busy or kept for another caller. Only for the decision about the processor load; TryEnterSlot decides.
        /// </summary>
        int PeekBackgroundSlot()
        {
            lock (limitLock)
            {
                PruneTurnsLocked(DateTime.UtcNow);
                if (turnReservedFor != null) return string.Equals(turnReservedFor, BackgroundTurnKey, StringComparison.Ordinal) ? 1 : -1;
                return runLock.CurrentCount > 0 && healthLock.CurrentCount > 0 ? 0 : -1;
            }
        }

        /// <summary>
        /// F10: the background check does not want the slot now (not due, switched off, on battery, no checks on this terminal server): its
        /// entry of the queue ends, a turn kept for it goes to the next caller that still waits (the entries that ran out are removed
        /// first, as before every other reservation), and its counts of postponements start again.
        /// </summary>
        void WithdrawBackgroundTurn()
        {
            lock (limitLock)
            {
                RemoveTurnLocked(BackgroundTurnKey);
                backgroundBusyPostponements = 0;
                if (string.Equals(turnReservedFor, BackgroundTurnKey, StringComparison.Ordinal))
                {
                    DateTime now = DateTime.UtcNow;
                    turnReservedFor = null;
                    PruneTurnsLocked(now);
                    if (runLock.CurrentCount > 0 && healthLock.CurrentCount > 0) ReserveForFirstLocked(now);
                }
            }
            backgroundLoadPostponements = 0;
        }

        /// <summary>
        /// F10, under limitLock: removes the entries whose caller did not ask again within TurnEntryExpirySeconds (pinned entries stay: the
        /// background check and a HEALTH request in the waiting place), then gives a reservation that ran out unused to the next caller.
        /// </summary>
        void PruneTurnsLocked(DateTime now)
        {
            TimeSpan expiry = TimeSpan.FromSeconds(TurnEntryExpirySeconds);
            turnQueue.RemoveAll(delegate(TurnEntry entry) { return !entry.Pinned && now - entry.LastSeenUtc >= expiry; });
            if (turnReservedFor != null && now >= turnReservedUntil)
            {
                turnReservedFor = null;
                if (runLock.CurrentCount > 0 && healthLock.CurrentCount > 0) ReserveForFirstLocked(now);
            }
        }

        /// <summary>F10, under limitLock: keeps the free slot for the first caller of the queue (its entry ends) and wakes the background check for its turn.</summary>
        void ReserveForFirstLocked(DateTime now)
        {
            if (turnQueue.Count == 0) return;
            TurnEntry first = turnQueue[0];
            turnQueue.RemoveAt(0);
            turnReservedFor = first.Key;
            turnReservedUntil = now.AddSeconds(TurnReservationSeconds);
            if (string.Equals(first.Key, BackgroundTurnKey, StringComparison.Ordinal)) backgroundTurn.Set();
        }

        /// <summary>
        /// F10, under limitLock: puts the caller at the end of the queue or renews its entry; false when the queue is full. action = the
        /// caller was refused a RUN or APPRETRY (the entry then holds back an action that would run next to a check, R38).
        /// </summary>
        bool QueueTurnLocked(string key, DateTime now, bool pinned, bool action)
        {
            TurnEntry entry = FindTurnLocked(key);
            if (entry != null)
            {
                entry.LastSeenUtc = now;
                if (pinned) entry.Pinned = true;
                if (action) entry.Action = true;
                return true;
            }
            if (turnQueue.Count >= TurnQueueMaxLength) return false;
            turnQueue.Add(new TurnEntry { Key = key, LastSeenUtc = now, Pinned = pinned, Action = action });
            return true;
        }

        /// <summary>
        /// F10, under limitLock: true when another caller waits in the queue for an action (RUN or APPRETRY) before this caller (anywhere in
        /// the queue when the caller has no entry). Only such a caller makes an action wait for a running check (R38): the run slot is free,
        /// and without this rule it would go to the caller that asks fastest instead of the one that waits. Callers that wait for a check
        /// (HEALTH, the background check) do not hold an action back (R6b); they get the slot when both slots are free.
        /// </summary>
        bool HasActionTurnBeforeLocked(string key)
        {
            foreach (TurnEntry entry in turnQueue)
            {
                if (string.Equals(entry.Key, key, StringComparison.Ordinal)) return false;
                if (entry.Action) return true;
            }
            return false;
        }

        /// <summary>F10, under limitLock: the entry of the caller in the queue, or null.</summary>
        TurnEntry FindTurnLocked(string key)
        {
            foreach (TurnEntry entry in turnQueue)
            {
                if (string.Equals(entry.Key, key, StringComparison.Ordinal)) return entry;
            }
            return null;
        }

        /// <summary>F10, under limitLock: removes the entry of the caller from the queue.</summary>
        void RemoveTurnLocked(string key)
        {
            turnQueue.RemoveAll(delegate(TurnEntry entry) { return string.Equals(entry.Key, key, StringComparison.Ordinal); });
        }

        /// <summary>F10, under limitLock: true when the queue is empty or starts with the caller.</summary>
        bool IsFirstInQueueLocked(string key)
        {
            return turnQueue.Count == 0 || string.Equals(turnQueue[0].Key, key, StringComparison.Ordinal);
        }

        /// <summary>
        /// F10: the refusal of RUN or APPRETRY at the slot (TryEnterSlot), answer BUSY: R19 while an action runs, R38 while a health run is
        /// in progress and another caller waits for an action before this one, R37 while the free slot is kept for another caller. All
        /// three are rate limited without an event (the caller did nothing wrong): the window asks again every 5 s while it waits for its
        /// turn, so a line without a limit would let one waiting user rotate SelfXService.log. "what" names the request ("request for
        /// 'x.ps1' from SID (user)"). The line never names the caller that has the turn.
        /// </summary>
        string RefuseActionSlot(SlotResult slot, bool queueFull, string what)
        {
            string full = queueFull ? TurnQueueFullNote() : "";
            if (slot == SlotResult.TurnOfAnother)
            {
                return Refuse(ReasonTurnOfAnother, "BUSY", "Busy: " + what + " refused (the free slot is kept for another caller for at most " + TurnReservationSeconds + " s)." + full, RefusalLog.Quiet);
            }
            if (slot == SlotResult.HealthRunning)
            {
                return Refuse(ReasonActionWaitsForHealth, "BUSY", "Busy: " + what + " refused (a health run is in progress and another caller waits for an action before this one)." + full, RefusalLog.Quiet);
            }
            return Refuse(ReasonRunSlotBusy, "BUSY", "Busy: " + what + " refused." + full, RefusalLog.Quiet);
        }

        /// <summary>F10: the note of a refusal whose caller found the queue of the slot full.</summary>
        static string TurnQueueFullNote()
        {
            return " The queue of the slot is full (" + TurnQueueMaxLength + " callers wait); the caller has no place in it.";
        }

        bool EnterUser(string key)
        {
            lock (limitLock)
            {
                int count;
                connectionsPerUser.TryGetValue(key, out count);
                if (count >= MaxConnectionsPerUser) return false;
                connectionsPerUser[key] = count + 1;
                return true;
            }
        }

        void LeaveUser(string key)
        {
            lock (limitLock)
            {
                int count;
                if (!connectionsPerUser.TryGetValue(key, out count)) return;
                if (count <= 1) connectionsPerUser.Remove(key);
                else connectionsPerUser[key] = count - 1;
            }
        }

        /// <summary>R6b-R1: counts a HEALTH request of a user as in progress; false when the user already has MaxHealthRequestsPerUser.</summary>
        bool EnterHealthRequest(string key)
        {
            lock (limitLock)
            {
                int count;
                healthRequestsPerUser.TryGetValue(key, out count);
                if (count >= MaxHealthRequestsPerUser) return false;
                healthRequestsPerUser[key] = count + 1;
                return true;
            }
        }

        /// <summary>R6b-R1: ends a HEALTH request of a user that EnterHealthRequest counted (always in a finally block).</summary>
        void LeaveHealthRequest(string key)
        {
            lock (limitLock)
            {
                int count;
                if (!healthRequestsPerUser.TryGetValue(key, out count)) return;
                if (count <= 1) healthRequestsPerUser.Remove(key);
                else healthRequestsPerUser[key] = count - 1;
            }
        }

        bool InCooldown(string key)
        {
            lock (limitLock)
            {
                DateTime until;
                return cooldowns.TryGetValue(key, out until) && DateTime.UtcNow < until;
            }
        }

        void StartCooldown(string key, int seconds)
        {
            lock (limitLock)
            {
                DateTime now = DateTime.UtcNow;
                if (cooldowns.Count > 500)
                {
                    List<string> expired = new List<string>();
                    foreach (KeyValuePair<string, DateTime> entry in cooldowns)
                    {
                        if (entry.Value <= now) expired.Add(entry.Key);
                    }
                    foreach (string expiredKey in expired) cooldowns.Remove(expiredKey);
                }
                cooldowns[key] = now.AddSeconds(seconds);
            }
        }

        /// <summary>
        /// Read one UTF-8 request, identify its caller and return one protocol response.
        /// </summary>
        void HandleConnection(NamedPipeServerStream pipe, string clientKey)
        {
            string user = "unknown";
            // F8: what a connection causes goes to SelfXService.Requests.log (rate limited), except the lines of an action (RunScript).
            LogScope previousScope = logScope;
            logScope = LogScope.Request;
            try
            {
                using (pipe)
                {
                    // One deadline for the whole request: a client that sends nothing or sends slowly is closed.
                    string request = ReadRequest(pipe, MaxRequestLength, RequestReadTimeoutMs);
                    if (request == null)
                    {
                        LogRejected("No complete request within " + (RequestReadTimeoutMs / 1000) + " s from " + clientKey + "; the connection was closed.");
                        return;
                    }
                    try { user = pipe.GetImpersonationUserName(); } catch { }
                    string callerSid = GetCallerSid(pipe);
                    bool callerIsAdmin = GetCallerIsAdmin(pipe);
                    long callerSession = -1;
                    try { uint sessionId; if (GetNamedPipeClientSessionId(pipe.SafePipeHandle, out sessionId)) callerSession = sessionId; } catch { }

                    string response;
                    // R1: the pipe trace of debug mode (decided before the request, so one request is traced or not as a whole).
                    bool trace = IsDebugActive();
                    Stopwatch traceWatch = trace ? Stopwatch.StartNew() : null;
                    lastRefusalCode = null;
                    try
                    {
                        response = ProcessRequest(request, user, callerSid, callerIsAdmin, callerSession);
                    }
                    catch (Exception ex)
                    {
                        // N5: the client gets a fixed answer without details (instead of waiting for a timeout);
                        // the log has the type and the cleaned message, never the request content. F8: rate limited, no event.
                        LogRejected(ReasonTag(ReasonInternalError) + "Request error (" + CleanLogText(user) + "): " + ex.GetType().Name + ": " + CleanLogText(ex.Message), 0);
                        response = "ERROR Internal error";
                        lastRefusalCode = ReasonInternalError;
                    }
                    if (trace)
                    {
                        LogTrace(TraceLine(request, response, lastRefusalCode, traceWatch.ElapsedMilliseconds));
                    }
                    // A client that does not read the answer must not block this thread.
                    if (WriteResponse(pipe, response, ResponseWriteTimeoutMs))
                    {
                        WaitForClientClose(pipe, ClientCloseTimeoutMs);
                    }
                }
            }
            catch (Exception ex)
            {
                // F8: a client can cause it at will (it closes the pipe early); rate limited, no event.
                LogRejected("Connection error (" + user + "): " + ex.Message, 0);
            }
            finally
            {
                LeaveUser(clientKey);
                Interlocked.Decrement(ref activeConnections);
                logScope = previousScope;
            }
        }

        /// <summary>
        /// True only when the pipe client token has the local Administrators group enabled
        /// (an elevated administrator). Any error returns false (fail closed: reduced view).
        /// </summary>
        static bool GetCallerIsAdmin(NamedPipeServerStream pipe)
        {
            bool isAdmin = false;
            try
            {
                pipe.RunAsClient(delegate
                {
                    using (WindowsIdentity client = WindowsIdentity.GetCurrent(true))
                    {
                        if (client != null)
                        {
                            isAdmin = new WindowsPrincipal(client).IsInRole(WindowsBuiltInRole.Administrator);
                        }
                    }
                });
            }
            catch
            {
                return false;
            }
            return isAdmin;
        }

        /// <summary>
        /// Return the SID of the pipe client, or null when it cannot be read.
        /// </summary>
        static string GetCallerSid(NamedPipeServerStream pipe)
        {
            string sid = null;
            try
            {
                // Identification-level impersonation is enough to query the client token.
                // GetCurrent(true) returns null without a thread token, never the service identity.
                pipe.RunAsClient(delegate
                {
                    using (WindowsIdentity client = WindowsIdentity.GetCurrent(true))
                    {
                        if (client != null && client.User != null)
                        {
                            sid = client.User.Value;
                        }
                    }
                });
            }
            catch
            {
                return null;
            }
            return sid;
        }

        /// <summary>
        /// Log one refusal with its reason code at the start of the line ("[R15] ...") and return the unchanged answer for the client.
        /// Every refusal (Rejected and Quiet) shares the rate limit of LogRejected (20 lines per minute) in SelfXService.Requests.log;
        /// only Rejected writes a security event, for every refusal, also when its line is left out (the event has its own limit). F8,
        /// F10: there is no refusal without the limit.
        /// </summary>
        string Refuse(string reasonCode, string answer, string message, RefusalLog log, int eventId = EventRejected, string eventText = null)
        {
            string line = ReasonTag(reasonCode) + message;
            lastRefusalCode = reasonCode;
            LogRejected(line, log == RefusalLog.Rejected ? eventId : 0, eventText);
            return answer;
        }

        /// <summary>The prefix of a log line with a reason code: "[R15] ".</summary>
        static string ReasonTag(string reasonCode)
        {
            return "[" + reasonCode + "] ";
        }

        /// <summary>
        /// A new run ID: RunIdLength characters from RunIdAlphabet, chosen by the cryptographic random number generator without bias
        /// (RandomNumberGenerator.GetString). It depends on nothing of the request, the caller or the time.
        /// </summary>
        static string NewRunId()
        {
            return RandomNumberGenerator.GetString(RunIdAlphabet, RunIdLength);
        }
    }
}
