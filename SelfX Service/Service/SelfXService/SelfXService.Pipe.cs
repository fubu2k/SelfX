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
        /// <summary>
        /// Accept pipe connections and dispatch each connection to the thread pool.
        /// </summary>
        void ListenLoop()
        {
            PipeSecurity security = CreatePipeSecurity();
            while (!stopping)
            {
                NamedPipeServerStream server = null;
                try
                {
                    PipeOptions pipeOptions = PipeOptions.Asynchronous;
                    if (!firstPipeInstanceCreated)
                    {
                        // Fails when any other process already owns this pipe name (for example a user process that
                        // was faster at start): the service must not serve under a name that it does not control.
                        pipeOptions |= PipeOptions.FirstPipeInstance;
                    }
#if NET
                    // .NET (since 5): the constructor with PipeSecurity no longer exists, the access rules are set by this factory.
                    server = NamedPipeServerStreamAcl.Create(pipeName, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                        PipeTransmissionMode.Byte, pipeOptions, 4096, 4096, security);
#else
                    server = new NamedPipeServerStream(pipeName, PipeDirection.InOut, NamedPipeServerStream.MaxAllowedServerInstances,
                        PipeTransmissionMode.Byte, pipeOptions, 4096, 4096, security);
#endif
                    if (!firstPipeInstanceCreated)
                    {
                        firstPipeInstanceCreated = true;
                        if (pipeInUseFailures > 0)
                        {
                            Log("The pipe name '" + pipeName + "' is free now; the service accepts connections.");
                        }
                        pipeInUseFailures = 0;
                    }
                    server.WaitForConnection();
                    if (stopping)
                    {
                        server.Dispose();
                        break;
                    }
                    NamedPipeServerStream connection = server;
                    server = null;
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
                    if (server != null)
                    {
                        server.Dispose();
                    }
                    if (!stopping && !firstPipeInstanceCreated)
                    {
                        // Logged on the first failure and then once a minute (the retry runs every second).
                        pipeInUseFailures++;
                        if (pipeInUseFailures == 1 || pipeInUseFailures % 60 == 0)
                        {
                            Log("The pipe name '" + pipeName + "' is already in use by another process or cannot be created (" + ex.GetType().Name + "); the service does not accept connections until it is free.");
                            SecurityEvent(EventPipeInUse, EventLogEntryType.Error, "The pipe name of the SelfX service is already in use by another process; the service does not accept connections until it is free.");
                        }
                        Thread.Sleep(1000);
                    }
                    else if (!stopping)
                    {
                        Log("Listener error: " + ex.Message);
                        Thread.Sleep(1000);
                    }
                }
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
        /// Key for the per-user limits: the SID from the client token, or the user name when the SID is unknown.
        /// </summary>
        static string LimitKey(string user, string callerSid)
        {
            return callerSid != null ? callerSid : "user:" + user;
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
                        // the log has the type and the cleaned message, never the request content.
                        Log(ReasonTag(ReasonInternalError) + "Request error (" + CleanLogText(user) + "): " + ex.GetType().Name + ": " + CleanLogText(ex.Message));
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
                Log("Connection error (" + user + "): " + ex.Message);
            }
            finally
            {
                LeaveUser(clientKey);
                Interlocked.Decrement(ref activeConnections);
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
        /// Rejected and Quiet share the rate limit of LogRejected (20 lines per minute); only Rejected writes a security event, for
        /// every refusal, also when its line is left out (the event has its own limit).
        /// </summary>
        string Refuse(string reasonCode, string answer, string message, RefusalLog log, int eventId = EventRejected, string eventText = null)
        {
            string line = ReasonTag(reasonCode) + message;
            lastRefusalCode = reasonCode;
            if (log == RefusalLog.Busy) Log(line);
            else LogRejected(line, log == RefusalLog.Rejected ? eventId : 0, eventText);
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
