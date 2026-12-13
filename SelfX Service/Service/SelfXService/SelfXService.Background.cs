/*
Summary:
    Part of the service SelfXService.exe: Status cache and background checks.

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
        /// Return the cached health result: STATUS &lt;time UTC|NONE&gt; &lt;interval minutes&gt; &lt;state&gt; &lt;base64 JSON|-&gt;.
        /// </summary>
        string GetStatusResponse()
        {
            string state = backgroundState;
            string prefix = "STATUS ";
            string suffix = " " + backgroundInterval.ToString(CultureInfo.InvariantCulture) + " " + state + " ";
            if (!dataFolderSafe) return prefix + "NONE" + suffix + "-";
            for (int attempt = 0; attempt < 3; attempt++)
            {
                try
                {
                    if (!File.Exists(cacheFile)) return prefix + "NONE" + suffix + "-";
                    DateTime written = File.GetLastWriteTimeUtc(cacheFile);
                    byte[] bytes = File.ReadAllBytes(cacheFile);
                    if (bytes.Length == 0 || bytes.Length > MaxCacheLength) return prefix + "NONE" + suffix + "-";
                    return prefix + written.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture) + suffix + Convert.ToBase64String(bytes);
                }
                catch (IOException)
                {
                    // The cache is replaced by a rename; retry once it is complete.
                    Thread.Sleep(100);
                }
            }
            return "ERROR Status cache not readable";
        }

        /// <summary>
        /// Read the Background element of Health_Config.xml; missing or invalid values use the defaults.
        /// </summary>
        BackgroundSettings ReadBackgroundSettings()
        {
            BackgroundSettings result = new BackgroundSettings();
            try
            {
                string healthConfig = GetConfigFilePath("Health_Config.xml");
                if (!File.Exists(healthConfig)) return result;
                XmlReaderSettings settings = new XmlReaderSettings();
                settings.DtdProcessing = DtdProcessing.Prohibit;
                settings.XmlResolver = null;
                XmlDocument document = new XmlDocument();
                document.XmlResolver = null;
                using (XmlReader reader = XmlReader.Create(healthConfig, settings)) { document.Load(reader); }
                XmlElement node = document.SelectSingleNode("/HealthConfig/Background") as XmlElement;
                if (node == null) return result;
                int value;
                if (node.HasAttribute("Enabled")) result.Enabled = !string.Equals(node.GetAttribute("Enabled"), "false", StringComparison.OrdinalIgnoreCase);
                if (node.HasAttribute("PauseOnBattery")) result.PauseOnBattery = !string.Equals(node.GetAttribute("PauseOnBattery"), "false", StringComparison.OrdinalIgnoreCase);
                if (int.TryParse(node.GetAttribute("IntervalMinutes"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 5 && value <= 1440) result.IntervalMinutes = value;
                if (int.TryParse(node.GetAttribute("MaxCpuPercent"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 10 && value <= 100) result.MaxCpuPercent = value;
                if (int.TryParse(node.GetAttribute("StartDelaySeconds"), NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value >= 0 && value <= 3600) result.StartDelaySeconds = value;
            }
            catch (Exception ex)
            {
                LogBackgroundNote("Background settings not readable, defaults are used: " + ex.Message);
            }
            return result;
        }

        /// <summary>
        /// True when the device runs on battery (AC line offline).
        /// </summary>
        static bool IsOnBattery()
        {
            SystemPowerStatus status;
            return GetSystemPowerStatus(out status) && status.ACLineStatus == 0;
        }

        /// <summary>
        /// Processor load in percent over one second, or 0 when it cannot be measured.
        /// </summary>
        int GetCpuPercent()
        {
            long idle1, kernel1, user1, idle2, kernel2, user2;
            if (!GetSystemTimes(out idle1, out kernel1, out user1)) return 0;
            if (stopEvent.WaitOne(1000)) return 0;
            if (!GetSystemTimes(out idle2, out kernel2, out user2)) return 0;
            // Kernel time includes idle time.
            long total = (kernel2 - kernel1) + (user2 - user1);
            if (total <= 0) return 0;
            return (int)Math.Round(100.0 * (total - (idle2 - idle1)) / total);
        }

        /// <summary>
        /// Log a background note only when it differs from the previous one (no repeated lines every minute).
        /// </summary>
        void LogBackgroundNote(string note)
        {
            if (note == lastBackgroundNote) return;
            lastBackgroundNote = note;
            Log(note);
        }

        /// <summary>
        /// The time from which the interval of the background check counts: the latest of the last background start, the end of the last
        /// full health run of this process (background or a full HEALTH request) and the time of the status cache at the start of the
        /// service. A single check is not among them. A time of the cache in the future counts as now (the check is then due one interval
        /// later, not only at that time).
        /// </summary>
        static DateTime GetLastFullCheck(DateTime lastBackgroundAttempt, DateTime lastFullRun, DateTime cacheAtStart, DateTime now)
        {
            if (cacheAtStart > now) cacheAtStart = now;
            DateTime last = lastBackgroundAttempt;
            if (lastFullRun > last) last = lastFullRun;
            if (cacheAtStart > last) last = cacheAtStart;
            return last;
        }

        /// <summary>R6b-R6: the background check is due one interval after the last full check (GetLastFullCheck).</summary>
        static bool IsBackgroundCheckDue(DateTime last, DateTime now, int intervalMinutes)
        {
            return now - last >= TimeSpan.FromMinutes(intervalMinutes);
        }

        /// <summary>
        /// F10: true when the background check has been postponed BackgroundMaxLoadPostponements times in a row because of the processor
        /// load; it then starts without the check of the load, so a busy loop of a user above MaxCpuPercent cannot postpone it for good.
        /// </summary>
        static bool IsBackgroundLoadCapReached(int loadPostponementsInRow)
        {
            return loadPostponementsInRow >= BackgroundMaxLoadPostponements;
        }

        /// <summary>
        /// R6b-R6: says once after the start of the service why the background check does not run yet, with the time of the next check. Only
        /// until the first background run of this service process; afterwards the interval is normal and the line is not written again.
        /// "last" is the last full check (GetLastFullCheck): a full run of this process or, after the start, the time of the status cache.
        /// </summary>
        void NoteBackgroundNotDue(DateTime last, int intervalMinutes)
        {
            if (backgroundRunStarted) return;
            LogBackgroundNote("Background health check not due yet: last full check " + last.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture) +
                " UTC (a full check of a user or the status cache at the start), next check at the earliest " + last.AddMinutes(intervalMinutes).ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture) +
                " UTC (every " + intervalMinutes + " minutes).");
        }

        /// <summary>
        /// Run the full health collection at the configured interval while the device is idle enough.
        /// </summary>
        void BackgroundLoop()
        {
            BackgroundSettings settings = ReadBackgroundSettings();
            // STATUS reports the configured interval and state already before the first run.
            backgroundInterval = settings.Enabled ? settings.IntervalMinutes : 0;
            backgroundState = !settings.Enabled ? "Disabled" : (settings.PauseOnBattery && IsOnBattery() ? "Battery" : "Active");
            // The time of the status cache counts once, as the last full check before the start: a restart does not start a check at
            // once when the last one is recent. After that only full runs count (a single check of a user would otherwise delay the
            // background check for as long as users check single rows).
            DateTime cacheAtStart = DateTime.MinValue;
            try { if (dataFolderSafe && !IsLinkOrFolder(cacheFile) && File.Exists(cacheFile)) cacheAtStart = File.GetLastWriteTimeUtc(cacheFile); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            if (stopEvent.WaitOne(TimeSpan.FromSeconds(settings.StartDelaySeconds))) return;
            while (!stopping)
            {
                TimeSpan wait = TimeSpan.FromSeconds(60);
                // The rights of the data folder can change while the service runs: check them every minute, so a right for another
                // account stops the logs within a minute and a repaired folder is used again without a restart.
                VerifyDataFolder();
                // Log housekeeping once a day, also when the background checks are disabled or paused.
                if (DateTime.UtcNow - lastHousekeeping >= TimeSpan.FromHours(24))
                {
                    lastHousekeeping = DateTime.UtcNow;
                    CleanupLogs();
                    // F27: on a thread of its own with a time limit per folder of a user; this loop never waits for it.
                    StartReportHousekeeping();
                    // R1: run files of debug mode (14 days, 200 files), also after debug mode has ended.
                    CleanupRunFiles(MaxRunFiles);
                }
                // The rights of the runtime of the service (every RuntimeCheckInterval), then a newer patch.
                VerifyRuntime(false);
                CheckRuntimeUpdate();
                if (stopping) return;
                try
                {
                    settings = ReadBackgroundSettings();
                    bool healthOff = ReadHealthAccess() == HealthAccess.Off;
                    backgroundInterval = settings.Enabled && !healthOff ? settings.IntervalMinutes : 0;
                    if (healthOff)
                    {
                        // Mode TerminalServer with TerminalServer_Health Off: no checks and no status cache; Background Enabled
                        // is ignored. The housekeeping above still runs.
                        backgroundState = "Disabled";
                        LogBackgroundNote("Background health checks are off: terminal server (mode TerminalServer) with TerminalServer_Health Off.");
                        WithdrawBackgroundTurn();
                    }
                    else if (!settings.Enabled)
                    {
                        backgroundState = "Disabled";
                        LogBackgroundNote("Background health checks are disabled in Health_Config.xml.");
                        WithdrawBackgroundTurn();
                    }
                    else if (settings.PauseOnBattery && IsOnBattery())
                    {
                        backgroundState = "Battery";
                        LogBackgroundNote("Background health checks paused: the device runs on battery.");
                        WithdrawBackgroundTurn();
                    }
                    else
                    {
                        backgroundState = "Active";
                        DateTime last = GetLastFullCheck(lastBackgroundAttempt, new DateTime(Interlocked.Read(ref lastFullHealthTicks), DateTimeKind.Utc), cacheAtStart, DateTime.UtcNow);
                        if (!IsBackgroundCheckDue(last, DateTime.UtcNow, settings.IntervalMinutes))
                        {
                            // R6b: say once why nothing runs after a start (the status cache is younger than the interval); R6b-R6: only until
                            // the first background run of this process.
                            NoteBackgroundNotDue(last, settings.IntervalMinutes);
                            WithdrawBackgroundTurn();
                        }
                        else
                        {
                            // F10: the background check passes the gate of the slot like a request (TryEnterSlot, key BackgroundTurnKey):
                            // it counts the tries that found the slot busy and joins the queue after BackgroundTurnAfterPostponements of
                            // them; its turn is cleared only when it takes the slot. The processor load is measured only while the slot is
                            // free and kept for nobody: on its turn of the queue the check starts without it, and after
                            // BackgroundMaxLoadPostponements postponements for the load in a row it starts without it as well.
                            string postpone = null;
                            int slotState = PeekBackgroundSlot();
                            if (slotState == 0 && settings.MaxCpuPercent < 100)
                            {
                                if (IsBackgroundLoadCapReached(backgroundLoadPostponements))
                                {
                                    LogBackgroundNote("Background health check starts without the check of the processor load: it was postponed " + backgroundLoadPostponements + " times in a row because of the processor load.");
                                }
                                else
                                {
                                    int cpu = GetCpuPercent();
                                    if (stopping) return;
                                    // The slot can have become the turn of the background check during the measurement: then it starts.
                                    if (cpu > settings.MaxCpuPercent && PeekBackgroundSlot() != 1)
                                    {
                                        postpone = "processor load " + cpu + " %";
                                        backgroundLoadPostponements++;
                                    }
                                }
                            }
                            if (postpone == null)
                            {
                                bool queueFull;
                                SlotResult slot = TryEnterSlot(BackgroundTurnKey, SlotKind.Background, out queueFull);
                                if (slot == SlotResult.Taken)
                                {
                                    try
                                    {
                                        backgroundLoadPostponements = 0;
                                        lastBackgroundAttempt = DateTime.UtcNow;
                                        backgroundRunStarted = true;
                                        string healthScript = Path.Combine(installRoot, "HealthStatus.ps1");
                                        if (File.Exists(healthScript))
                                        {
                                            LogBackgroundNote("Background health checks active (every " + settings.IntervalMinutes + " minutes).");
                                            RunScript(healthScript, "HealthStatus.ps1", HealthTimeoutSeconds, "background", true, "", null, true);
                                        }
                                    }
                                    finally { LeaveSlot(BackgroundTurnKey, SlotKind.Background); }
                                }
                                else if (slot == SlotResult.ActionRunning) postpone = "a repair is running";
                                else if (slot == SlotResult.HealthRunning) postpone = "a health check is running";
                                else postpone = "the free slot is kept for the turn of another caller";
                            }
                            if (postpone != null)
                            {
                                LogBackgroundNote("Background health check postponed: " + postpone + ".");
                                wait = TimeSpan.FromSeconds(120);
                            }
                        }
                    }
                }
                catch (Exception ex)
                {
                    Log("Background health check error: " + ex.Message);
                }
                // F10: when the free slot is kept for the background check (backgroundTurn, set by ReserveForFirstLocked) the loop runs again
                // at once, so the check starts within TurnReservationSeconds; otherwise it waits as before.
                if (WaitHandle.WaitAny(new WaitHandle[] { stopEvent, backgroundTurn }, wait) == 0) return;
            }
        }
    }
}
