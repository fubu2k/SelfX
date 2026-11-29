/*
.SYNOPSIS
    Tests of SelfX.Assist.exe (Service\SelfXAssist.cs). Built and run by Test-AssistClient.ps1; not part of the package.
.DESCRIPTION
    Plain checks with their own assertions (no test framework): "FAIL <name>" for every failed check, a summary line and exit code
    0 (all passed) or 1. Nothing is sent over a network and nothing is changed on the device: the gateway is a stand-in, either
    behind the interface IAssistGateway or as the innermost HTTP handler (internal field PrimaryHandlerForTest of the helper); the
    Windows calls, the throttle store, the event log and Kerberos are stand-ins as well. No loopback address is used.

    Modes:
        SelfX.Assist.Tests.exe                  all checks
        SelfX.Assist.Tests.exe --policy <file>  reads a JSON list of {"name","text"} and writes the result of the C# configuration
                                                check for each text as JSON (Test-AssistClient.ps1 compares it with
                                                Get-SelfXAssistPolicy of AssistPolicy.ps1)

    Name    : SelfXAssistTests.cs
    Package : SelfX Service (tests only)
    Context : Build machine / CI (any user)

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (step 28c).
    3.1.0    2026-11-29  fubu2k               DLL search of the helper (AssistDllSearch): flags, a DLL in the working folder or in PATH is not loaded
                                              after the restriction, a DLL in the program folder is (runs last: the setting cannot be undone).
*/
#nullable enable
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Net.Security;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using System.Threading.Tasks;

namespace SelfX.Assist.Tests
{
    sealed class FakeWindows : IAssistWindows
    {
        public (byte, ushort, int)? Version = (1, 0x0100, 26200);
        public HashSet<long> Windows = new HashSet<long> { 4242 };
        public uint OwnSession = 1;
        public Dictionary<long, uint> WindowSessions = new Dictionary<long, uint> { [4242] = 1, [5555] = 2 };
        public (byte ProductType, ushort SuiteMask, int Build)? GetVersion() => Version;
        public bool IsWindow(long handle) => Windows.Contains(handle);
        public uint? GetWindowSession(long handle) => WindowSessions.TryGetValue(handle, out uint s) ? s : null;
        public uint? GetOwnSession() => OwnSession;
    }

    sealed class MemoryThrottle : IAssistThrottleStore
    {
        public List<long>? Times = new List<long>();
        public bool Broken;
        public List<long>? Read() => Broken ? null : (Times == null ? null : new List<long>(Times));
        public void Write(List<long> times) { Broken = false; Times = new List<long>(times); }
    }

    sealed class ListSink : IAssistEventSink
    {
        public List<(int Id, bool Warning, string[] Fields)> Entries = new List<(int, bool, string[])>();
        public void Write(int id, bool warning, string[] fields) => Entries.Add((id, warning, fields));
    }

    sealed class FakeKerberos : IKerberosContext
    {
        public bool NoTicket;
        public bool Ntlm;
        public bool NotMutual;
        public NegotiateAuthenticationStatusCode SecondStatus = NegotiateAuthenticationStatusCode.Completed;
        int calls;
        public byte[]? GetOutgoingBlob(ReadOnlySpan<byte> incoming, out NegotiateAuthenticationStatusCode status)
        {
            calls++;
            if (calls == 1)
            {
                if (NoTicket) { status = NegotiateAuthenticationStatusCode.UnknownCredentials; return null; }
                status = NegotiateAuthenticationStatusCode.ContinueNeeded;
                return Ntlm ? Encoding.ASCII.GetBytes("NTLMSSP\0\u0001\0\0\0") : new byte[] { 0x60, 0x82, 0x01, 0x00, 0x06, 0x09, 0x2A, 0x86, 0x48 };
            }
            status = SecondStatus;
            return null;
        }
        public bool IsMutuallyAuthenticated => !NotMutual;
        public void Dispose() { }
    }

    /// <summary>Gateway stand-in behind the interface: tools, schema and the answer are set by each check.</summary>
    sealed class FakeGateway : IAssistGateway
    {
        public List<AssistToolInfo> Tools = new List<AssistToolInfo>();
        public string? Answer;
        public bool IsError;
        public List<(string Name, string Arguments)> Calls = new List<(string, string)>();
        public Exception? ListThrows;
        public Task<IReadOnlyList<AssistToolInfo>> ListToolsAsync(CancellationToken cancellationToken)
        {
            if (ListThrows != null) throw ListThrows;
            return Task.FromResult<IReadOnlyList<AssistToolInfo>>(Tools);
        }
        public Task<AssistCallResult> CallToolAsync(string name, JsonObject arguments, CancellationToken cancellationToken)
        {
            Calls.Add((name, arguments.ToJsonString()));
            JsonElement? content = null;
            if (Answer != null) { using JsonDocument d = JsonDocument.Parse(Answer); content = d.RootElement.Clone(); }
            return Task.FromResult(new AssistCallResult { IsError = IsError, StructuredContent = content });
        }
        public ValueTask DisposeAsync() => ValueTask.CompletedTask;
    }

    /// <summary>Innermost HTTP handler instead of the network; records the requests and answers with a fixed function.</summary>
    sealed class RecordingHandler : HttpMessageHandler
    {
        public List<HttpRequestMessage> Requests = new List<HttpRequestMessage>();
        public List<string> AuthorizationHeaders = new List<string>();
        public List<string> Bodies = new List<string>();
        public Func<HttpRequestMessage, string, HttpResponseMessage> Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.OK);
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Requests.Add(request);
            if (request.Headers.Authorization != null) AuthorizationHeaders.Add(request.Headers.Authorization.ToString());
            string body = request.Content == null ? "" : await request.Content.ReadAsStringAsync(cancellationToken).ConfigureAwait(false);
            Bodies.Add(body);
            HttpResponseMessage response = Respond(request, body);
            response.RequestMessage = request;
            return response;
        }
    }

    static class Program
    {
        static int checks;
        static readonly List<string> failures = new List<string>();

        static void Check(bool condition, string name)
        {
            checks++;
            if (!condition) { failures.Add(name); Console.WriteLine("FAIL " + name); }
        }

        const string Tenant = "00000000-0000-0000-0000-000000000000";
        const string Client = "11111111-1111-1111-1111-111111111111";
        const string Scope = "api://22222222-2222-2222-2222-222222222222/Assist.Use";
        const string AnalysisId = "a7c0e1f2-3b4d-4e5f-8a9b-0c1d2e3f4a5b";
        const string RequestId = "6f1d2c3a-6b0e-4c1e-9a55-1b2f3c4d5e6f";

        static string Xml(Dictionary<string, string>? set = null, string extra = "")
        {
            Dictionary<string, string> values = new Dictionary<string, string>
            {
                ["Assist_Enabled"] = "True",
                ["Assist_Url"] = "https://assist.contoso.example/mcp",
                ["Assist_AllowedHosts"] = "assist.contoso.example",
                ["Assist_Auth"] = "Kerberos",
            };
            if (set != null) foreach (var pair in set) values[pair.Key] = pair.Value;
            StringBuilder body = new StringBuilder();
            foreach (var pair in values) body.Append('<').Append(pair.Key).Append('>').Append(System.Security.SecurityElement.Escape(pair.Value)).Append("</").Append(pair.Key).Append('>');
            return "<?xml version=\"1.0\" encoding=\"utf-8\"?><Assist_Config SchemaVersion=\"1\">" + body + extra + "</Assist_Config>";
        }

        static AssistSettings Settings(Dictionary<string, string>? set = null)
        {
            AssistPolicy policy = AssistConfig.Check(Xml(set));
            if (!policy.Enabled || policy.Values == null) throw new InvalidOperationException("Test settings are invalid: " + policy.Reason);
            return policy.Values;
        }

        static string SchemaJson(string[]? blocks = null, bool followUp = true, string extraDevice = "", string extraRoot = "")
        {
            blocks ??= new[] { "windows", "network" };
            string device = string.Join(",", blocks.Select(b => "\"" + b + "\":{\"type\":\"object\"}"));
            if (extraDevice.Length > 0) device = device.Length > 0 ? device + "," + extraDevice : extraDevice;
            string props = "\"schemaVersion\":{},\"requestId\":{},\"client\":{},\"dataMode\":{},\"identity\":{},\"problem\":{},\"history\":{},\"catalog\":{},"
                + "\"device\":{\"type\":\"object\",\"properties\":{" + device + "}}" + (followUp ? ",\"followUp\":{}" : "");
            return "{\"type\":\"object\",\"properties\":{" + props + "}" + extraRoot + "}";
        }

        static AssistToolInfo Tool(string name, string schema)
        {
            using JsonDocument d = JsonDocument.Parse(schema);
            return new AssistToolInfo { Name = name, InputSchema = d.RootElement.Clone() };
        }

        static JsonObject Arguments(string dataMode = "Pseudonymized", string identity = "null", string device = "{\"windows\":{\"build\":\"26200\"},\"network\":{\"vpn\":false},\"apps\":[]}", string followUp = "")
        {
            string text = "{\"schemaVersion\":1,\"requestId\":\"" + RequestId + "\",\"client\":{\"product\":\"SelfX\",\"version\":\"3.1.0\",\"locale\":\"de-DE\",\"audience\":\"User\"},"
                + "\"dataMode\":\"" + dataMode + "\",\"identity\":" + identity + ",\"problem\":{\"trigger\":\"Help\",\"description\":\"Teams startet nicht\"},"
                + (device.Length > 0 ? "\"device\":" + device + "," : "")
                + "\"history\":{\"actions\":[],\"healthIssues\":[]},\"catalog\":{\"version\":\"2026.11.1\",\"offeredActionIds\":[\"Teams_ClearCache\",\"Teams_Reset\",\"Network_DnsFlush\"]}"
                + (followUp.Length > 0 ? ",\"followUp\":" + followUp : "") + "}";
            return JsonNode.Parse(text)!.AsObject();
        }

        static string Answer(string extra = "", string source = "\"answerSource\":\"KnowledgeBase\",\"sources\":[{\"kind\":\"KnowledgeBase\",\"title\":\"Teams-Oberfläche bleibt weiß\",\"reference\":\"KB-0123\"}]", string mark = "\"aiGenerated\":true")
        {
            return "{\"schemaVersion\":1,\"analysisId\":\"" + AnalysisId + "\"," + mark + "," + source + ",\"summary\":\"Teams lädt nicht.\",\"steps\":[\"Schließ Teams.\"],"
                + "\"suggestedActions\":[{\"actionId\":\"Teams_Reset\",\"reason\":\"Setzt Teams zurück.\"}],\"escalate\":false,\"confidence\":\"Medium\"" + (extra.Length > 0 ? "," + extra : "") + "}";
        }

        static (JsonObject? Result, AssistExit Exit) CheckAnswer(string answer, bool allowQuestions = true, AssistSettings? settings = null, AssistAnswerFacts? facts = null)
        {
            settings ??= Settings();
            AssistInput input = AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments() }, settings);
            try
            {
                using JsonDocument d = JsonDocument.Parse(answer);
                return (AssistResponseCheck.CheckAnalyzeResult(d.RootElement, input, settings, allowQuestions, facts ?? new AssistAnswerFacts()), AssistExit.Success);
            }
            catch (AssistStopException ex) { return (null, ex.Code); }
        }

        static AssistExit InputExit(Func<object> code)
        {
            try { code(); return AssistExit.Success; }
            catch (AssistStopException ex) { return ex.Code; }
        }

        static byte[] Utf8(string text) => new UTF8Encoding(false).GetBytes(text);

        sealed class Harness
        {
            public FakeWindows Windows = new FakeWindows();
            public MemoryThrottle Throttle = new MemoryThrottle();
            public ListSink Events = new ListSink();
            public FakeGateway Gateway = new FakeGateway();
            public string ConfigText = Xml();
            public FakeKerberos Kerberos = new FakeKerberos();
            public int KerberosCreated;
            public RecordingHandler? Http;
            public bool UseRealGateway;

            public AssistRunner Runner()
            {
                AssistEnvironment environment = new AssistEnvironment
                {
                    ReadPolicy = () => AssistConfig.Check(ConfigText),
                    Windows = Windows,
                    Throttle = Throttle,
                    Events = Events,
                    KerberosFactory = name => { KerberosCreated++; return new FakeKerberos { NoTicket = Kerberos.NoTicket, Ntlm = Kerberos.Ntlm, NotMutual = Kerberos.NotMutual, SecondStatus = Kerberos.SecondStatus }; },
                    PrimaryHandlerForTest = Http,
                    Resolver = (host, token) => Task.FromResult(new[] { IPAddress.Parse("10.0.0.5") }),
                };
                if (!UseRealGateway) environment.GatewayFactory = (s, h, t) => Task.FromResult<IAssistGateway>(Gateway);
                return new AssistRunner(environment);
            }

            public AssistRunResult Run(string[] args, string input) => Runner().RunAsync(args, Utf8(input)).GetAwaiter().GetResult();
        }

        static string Envelope(JsonObject arguments, string previous = "")
        {
            return "{\"arguments\":" + arguments.ToJsonString() + (previous.Length > 0 ? ",\"previous\":" + previous : "") + "}";
        }

        static int Main(string[] args)
        {
            if (args.Length == 2 && args[0] == "--policy") return PolicyMode(args[1]);
            TestCommandLine();
            TestWindows();
            TestConfigFile();
            TestInput();
            TestTools();
            TestAnswer();
            TestQuestions();
            TestNetwork();
            TestKerberos();
            TestThrottle();
            TestRunner();
            TestRealSdk();
            // Last: SetDefaultDllDirectories holds for the rest of the process.
            TestDllSearch();
            Console.WriteLine("checks=" + checks + " failures=" + failures.Count);
            return failures.Count == 0 ? 0 : 1;
        }

        /// <summary>Configuration check of the C# helper for every text of the file (compared with AssistPolicy.ps1 by the caller).</summary>
        static int PolicyMode(string file)
        {
            JsonArray cases = JsonNode.Parse(File.ReadAllText(file, Encoding.UTF8))!.AsArray();
            JsonArray results = new JsonArray();
            foreach (JsonNode? item in cases)
            {
                string name = item!["name"]!.GetValue<string>();
                string text = item["text"]!.GetValue<string>();
                AssistPolicy policy = AssistConfig.Check(text);
                JsonObject result = new JsonObject { ["name"] = name, ["enabled"] = policy.Enabled, ["reason"] = policy.Reason, ["warnings"] = policy.Warnings.Count };
                if (policy.Values != null)
                {
                    AssistSettings v = policy.Values;
                    result["values"] = string.Join("|", new[]
                    {
                        v.DisplayName, v.Host, string.Join(",", v.AllowedHosts), v.RequirePrivateNetwork.ToString(), string.Join(",", v.Auth), v.EntraTenantId,
                        v.EntraClientId, v.EntraScope, v.EntraInteractive.ToString(), v.KerberosTargetName, string.Join(",", v.PinnedCaThumbprints), v.DataMode,
                        string.Join(",", v.IdentifiedFields), v.UserMayPseudonymize.ToString(), v.PrivacyNotice, v.IncludeAppNames.ToString(), v.ActionSuggestions.ToString(),
                        v.SendOutcome.ToString(), v.TimeoutSeconds.ToString(), v.MaxRequestsPerHour.ToString(),
                    });
                }
                results.Add(result);
            }
            Console.OutputEncoding = new UTF8Encoding(false);
            Console.Write(results.ToJsonString());
            return 0;
        }

        static void TestCommandLine()
        {
            Check(AssistCommandLine.Parse(new[] { "analyze" })?.Verb == "analyze", "args: analyze");
            Check(AssistCommandLine.Parse(new[] { "outcome" })?.Verb == "outcome", "args: outcome");
            Check(AssistCommandLine.Parse(new[] { "schema" })?.Verb == "schema", "args: schema");
            Check(AssistCommandLine.Parse(new[] { "analyze", "--parent-window", "4242" })?.ParentWindowText == "4242", "args: analyze with a window");
            foreach (string[] bad in new[]
            {
                Array.Empty<string>(), new[] { "Analyze" }, new[] { "run" }, new[] { "analyze", "schema" }, new[] { "analyze", "--parent-window" },
                new[] { "analyze", "--Parent-Window", "1" }, new[] { "analyze", "--parent-window", "1", "x" }, new[] { "analyze", "--url", "https://x" },
                new[] { "--parent-window", "1", "analyze" }, new[] { "analyze ", }, new[] { "analyze", "-parent-window", "1" },
            })
            {
                Check(AssistCommandLine.Parse(bad) == null, "args refused: " + string.Join(" ", bad));
            }
            Harness h = new Harness();
            Check(h.Run(new[] { "analyze", "--debug" }, "{}").Exit == AssistExit.InputInvalid, "args: unknown argument = exit 60");
            Check(h.Events.Entries.Count == 0, "args: an invalid call writes no event");
        }

        static void TestWindows()
        {
            FakeWindows w = new FakeWindows();
            Check(AssistWindowsCheck.IsWindows11(w), "windows: 26200 workstation = Windows 11");
            foreach (int build in new[] { 26300, 28000, 30000 }) { w.Version = (1, 0x0100, build); Check(AssistWindowsCheck.IsWindows11(w), "windows: newer build " + build + " is supported"); }
            w.Version = (1, 0x0100, 26100); Check(!AssistWindowsCheck.IsWindows11(w), "windows: 26100 is refused");
            w.Version = (3, 0x0110, 26100); Check(!AssistWindowsCheck.IsWindows11(w), "windows: server is refused");
            w.Version = (2, 0, 26200); Check(!AssistWindowsCheck.IsWindows11(w), "windows: domain controller is refused");
            w.Version = (1, 0x0010, 26200); Check(!AssistWindowsCheck.IsWindows11(w), "windows: workstation in application server mode is refused");
            w.Version = null; Check(!AssistWindowsCheck.IsWindows11(w), "windows: unreadable version is refused");

            w = new FakeWindows();
            Check(AssistWindowsCheck.CheckParentWindow("4242", w) == 4242, "window: own window of the own session");
            foreach (string bad in new[] { "0", "-1", "abc", "42a", "0x10A2", " 4242", "4242 ", "+4242", "", "00042", "99999999999999999999" })
            {
                Check(AssistWindowsCheck.CheckParentWindow(bad, w) == null, "window refused: '" + bad + "'");
            }
            Check(AssistWindowsCheck.CheckParentWindow("1234", w) == null, "window: no such window");
            w.Windows.Add(5555);
            Check(AssistWindowsCheck.CheckParentWindow("5555", w) == null, "window: window of another session");
            w.Windows.Add(6666);
            Check(AssistWindowsCheck.CheckParentWindow("6666", w) == null, "window: session of the window unreadable");

            Harness h = new Harness();
            h.Windows.Version = (3, 0x0110, 20348);
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Unavailable, "run: Windows Server = exit 10");
            h = new Harness();
            foreach (string bad in new[] { "abc", "0", "1234", "5555" })
            {
                h.Windows.Windows.Add(5555);
                Check(h.Run(new[] { "analyze", "--parent-window", bad }, Envelope(Arguments())).Exit == AssistExit.InputInvalid, "run: window '" + bad + "' = exit 60");
            }
        }

        static void TestConfigFile()
        {
            string folder = Path.Combine(Path.GetTempPath(), "SelfXAssistTest_" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(folder);
            try
            {
                string path = Path.Combine(folder, "Assist_Config.xml");
                Check(AssistConfig.ReadFile(path).Reason == "FileMissing", "file: missing");
                File.WriteAllText(path, Xml(), new UTF8Encoding(true));
                Check(AssistConfig.ReadFile(path).Enabled, "file: with byte order mark");
                File.WriteAllText(path, Xml(new Dictionary<string, string> { ["Assist_PrivacyNotice"] = new string('x', 70000) }));
                Check(AssistConfig.ReadFile(path).Reason == "FileTooLarge", "file: larger than 64 KB");
                File.WriteAllText(path, "not xml");
                Check(AssistConfig.ReadFile(path).Reason == "FileInvalid", "file: not XML");
                // The file of the repository is off by default.
                string? repo = FindRepositoryFile(Path.Combine("SelfX Service", "Sources", "Assist_Config.xml"));
                if (repo != null) Check(AssistConfig.ReadFile(repo).Reason == "Disabled", "file: the delivered Assist_Config.xml is off");
            }
            finally { Directory.Delete(folder, true); }

            Check(Program_GetConfigPath(@"C:\Program Files\SelfX\App\Assist") == @"C:\Program Files\SelfX\Config\Assist_Config.xml", "path: App\\Assist -> Config\\Assist_Config.xml");
            Check(Program_GetConfigPath(@"C:\Program Files\SelfX\App\Assist\") == @"C:\Program Files\SelfX\Config\Assist_Config.xml", "path: with trailing backslash");
            Check(Program_GetConfigPath(@"C:\Temp\Assist") == null, "path: not below App = no configuration");
            Check(Program_GetConfigPath(@"C:\Program Files\SelfX\App") == null, "path: not in the folder Assist = no configuration");
            Check(Program_GetConfigPath(@"C:\Users\x\Downloads") == null, "path: a copy elsewhere reads no configuration");
        }

        static string? Program_GetConfigPath(string folder)
        {
            var method = typeof(AssistRunner).Assembly.GetType("SelfX.Assist.Program")!.GetMethod("GetConfigFilePath", System.Reflection.BindingFlags.Static | System.Reflection.BindingFlags.NonPublic);
            return (string?)method!.Invoke(null, new object[] { folder });
        }

        static string? FindRepositoryFile(string relative)
        {
            DirectoryInfo? dir = new DirectoryInfo(AppContext.BaseDirectory);
            while (dir != null)
            {
                string candidate = Path.Combine(dir.FullName, relative);
                if (File.Exists(candidate)) return candidate;
                dir = dir.Parent;
            }
            string? env = Environment.GetEnvironmentVariable("SELFX_TEST_REPOSITORY");
            if (env != null && File.Exists(Path.Combine(env, relative))) return Path.Combine(env, relative);
            return null;
        }

        static void TestInput()
        {
            AssistSettings pseudo = Settings();
            AssistSettings identified = Settings(new Dictionary<string, string> { ["Assist_DataMode"] = "Identified", ["Assist_PrivacyNotice"] = "Die Daten bleiben im internen Netz.", ["Assist_IdentifiedFields"] = "ComputerName,UserPrincipalName" });
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments() }, pseudo)) == AssistExit.Success, "input: valid pseudonymized payload");
            string identity = "{\"computerName\":\"PC-0815\",\"userPrincipalName\":\"max.muster@contoso.com\"}";
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Identified", identity) }, pseudo)) == AssistExit.InputInvalid, "input: Identified with a Pseudonymized configuration = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Identified", identity) }, identified)) == AssistExit.Success, "input: Identified with an Identified configuration");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Pseudonymized") }, identified)) == AssistExit.Success, "input: the user lowers Identified to Pseudonymized");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Pseudonymized", identity) }, identified)) == AssistExit.InputInvalid, "input: identity with Pseudonymized = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Identified", "{\"serialNumber\":\"X1\"}") }, identified)) == AssistExit.InputInvalid, "input: identity field the configuration does not allow = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Identified", "null") }, identified)) == AssistExit.InputInvalid, "input: Identified without identity = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments("Anonymous") }, pseudo)) == AssistExit.InputInvalid, "input: unknown data mode = exit 60");

            JsonObject extra = Arguments(); extra["url"] = "https://evil.example";
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = extra }, pseudo)) == AssistExit.InputInvalid, "input: unknown top level field (an address) = exit 60");
            JsonObject missing = Arguments(); missing.Remove("history");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = missing }, pseudo)) == AssistExit.InputInvalid, "input: missing required block = exit 60");
            JsonObject badDevice = Arguments(device: "{\"browserHistory\":[]}");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = badDevice }, pseudo)) == AssistExit.InputInvalid, "input: unknown device block from the window = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = Arguments(), ["host"] = "x" }, pseudo)) == AssistExit.InputInvalid, "input: unknown envelope field = exit 60");
            JsonObject badRequest = Arguments(); badRequest["requestId"] = "1";
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = badRequest }, pseudo)) == AssistExit.InputInvalid, "input: requestId not a GUID = exit 60");
            JsonObject badVersion = Arguments(); badVersion["schemaVersion"] = 2;
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = badVersion }, pseudo)) == AssistExit.InputInvalid, "input: schemaVersion 2 = exit 60");
            JsonObject badOffered = Arguments(); badOffered["catalog"]!["offeredActionIds"] = new JsonArray("..\\x");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(new JsonObject { ["arguments"] = badOffered }, pseudo)) == AssistExit.InputInvalid, "input: invalid offered action ID = exit 60");

            Check(InputExit(() => AssistInputCheck.ParseObject(new byte[16 * 1024 + 1])) == AssistExit.InputInvalid, "input: more than 16 KB = exit 60");
            Check(InputExit(() => AssistInputCheck.ParseObject(new byte[] { 0xC3, 0x28 })) == AssistExit.InputInvalid, "input: invalid UTF-8 = exit 60");
            Check(InputExit(() => AssistInputCheck.ParseObject(Utf8("[1,2]"))) == AssistExit.InputInvalid, "input: JSON array = exit 60");
            Check(InputExit(() => AssistInputCheck.ParseObject(Utf8("{\"a\":1,}"))) == AssistExit.InputInvalid, "input: trailing comma = exit 60");
            Check(InputExit(() => AssistInputCheck.ParseObject(Utf8("{/*x*/}"))) == AssistExit.InputInvalid, "input: comment = exit 60");
            Check(InputExit(() => { AssistInputCheck.CheckSchemaInput(AssistInputCheck.ParseObject(Array.Empty<byte>())); return 0; }) == AssistExit.Success, "input: schema without input");
            Check(InputExit(() => { AssistInputCheck.CheckSchemaInput(AssistInputCheck.ParseObject(Utf8("{\"arguments\":{}}"))); return 0; }) == AssistExit.InputInvalid, "input: schema takes no device data = exit 60");

            // Device blocks: intersection with the schema; nothing is added.
            JsonObject trimmed = Arguments();
            string[] sent = AssistInputCheck.TrimDeviceBlocks(trimmed, new[] { "network", "updates" });
            Check(sent.Length == 1 && sent[0] == "network", "blocks: schema asks for network and updates, the payload has network = only network");
            Check(trimmed["device"]!.AsObject().Count == 1 && trimmed["device"]!["network"]!["vpn"]!.GetValue<bool>() == false, "blocks: the content of a kept block is unchanged");
            JsonObject none = Arguments();
            Check(AssistInputCheck.TrimDeviceBlocks(none, Array.Empty<string>()).Length == 0 && !none.ContainsKey("device"), "blocks: no block in the schema = no device object");

            // Outcome
            string outcome = "{\"schemaVersion\":1,\"analysisId\":\"" + AnalysisId + "\",\"helped\":true,\"executedActions\":[{\"actionId\":\"Teams_Reset\",\"result\":\"Success\",\"exitCode\":0}],\"escalatedToTicket\":false}";
            Check(InputExit(() => AssistInputCheck.CheckOutcome(JsonNode.Parse("{\"arguments\":" + outcome + "}")!.AsObject())) == AssistExit.Success, "outcome: valid");
            Check(InputExit(() => AssistInputCheck.CheckOutcome(JsonNode.Parse("{\"arguments\":" + outcome.Replace("\"helped\":true", "\"helped\":true,\"description\":\"x\"") + "}")!.AsObject())) == AssistExit.InputInvalid, "outcome: free text = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckOutcome(JsonNode.Parse("{\"arguments\":" + outcome.Replace("Success", "Cancelled") + "}")!.AsObject())) == AssistExit.InputInvalid, "outcome: unknown result = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckOutcome(JsonNode.Parse("{\"arguments\":" + outcome.Replace("\"helped\":true", "\"helped\":\"yes\"") + "}")!.AsObject())) == AssistExit.InputInvalid, "outcome: helped not a boolean = exit 60");
        }

        static void TestTools()
        {
            string schema = SchemaJson();
            AssistToolInfo? chosen = AssistTools.Select(new[] { Tool("selfx_analyze_v1", schema), Tool("selfx_analyze_v2", schema) }, AssistTools.AnalyzePrefix, AssistTools.KnownAnalyzeVersions);
            Check(chosen?.Name == "selfx_analyze_v1", "tools: v1 and v2 offered = v1 (highest known)");
            Check(AssistTools.Select(new[] { Tool("selfx_analyze_v2", schema) }, AssistTools.AnalyzePrefix, AssistTools.KnownAnalyzeVersions) == null, "tools: only v2 offered = none");
            Check(AssistTools.Select(new[] { Tool("run_shell", schema), Tool("selfx_analyze_v01", schema), Tool("selfx_analyze_v1x", schema), Tool("SELFX_ANALYZE_V1", schema) }, AssistTools.AnalyzePrefix, AssistTools.KnownAnalyzeVersions) == null, "tools: foreign and malformed names are not chosen");
            Check(AssistTools.Select(new[] { Tool("selfx_report_outcome_v1", schema) }, AssistTools.OutcomePrefix, AssistTools.KnownOutcomeVersions)?.Name == "selfx_report_outcome_v1", "tools: outcome v1");

            AssistExit SchemaExit(string text)
            {
                try { using JsonDocument d = JsonDocument.Parse(text); AssistTools.ReadSchema(d.RootElement); return AssistExit.Success; }
                catch (AssistStopException ex) { return ex.Code; }
            }
            using (JsonDocument d = JsonDocument.Parse(SchemaJson(new[] { "network" }, true, "\"browserHistory\":{\"type\":\"array\"}")))
            {
                AssistSchemaInfo info = AssistTools.ReadSchema(d.RootElement);
                Check(info.DeviceBlocks.Length == 1 && info.DeviceBlocks[0] == "network", "schema: network and unknown browserHistory = only network");
                Check(info.HasFollowUp, "schema: followUp is named");
            }
            using (JsonDocument d = JsonDocument.Parse(SchemaJson(new[] { "windows" }, true, "", "").Replace("\"windows\":{\"type\":\"object\"}", "\"windows\":{\"type\":\"object\",\"properties\":{\"edition\":{},\"serial\":{}}}")))
            {
                Check(AssistTools.ReadSchema(d.RootElement).DeviceBlocks.SequenceEqual(new[] { "windows" }), "schema: an extra field in a block changes nothing (no field is added to the payload)");
            }
            Check(SchemaExit(SchemaJson().Replace("\"history\":{},", "")) == AssistExit.InvalidResponse, "schema: required block missing = exit 40");
            Check(SchemaExit("{\"type\":\"object\"}") == AssistExit.InvalidResponse, "schema: no properties = exit 40");
            Check(SchemaExit(SchemaJson(extraRoot: ",\"x\":\"" + new string('a', 17000) + "\"")) == AssistExit.InvalidResponse, "schema: larger than 16 KB = exit 40");
            // Levels of the described data count, not the nesting of the schema document (gateway contract 2.1).
            string Nested(int levels)
            {
                string inner = "{\"type\":\"string\"}";
                for (int i = 0; i < levels; i++) inner = i % 2 == 0 ? "{\"type\":\"object\",\"properties\":{\"x\":" + inner + "}}" : "{\"type\":\"array\",\"items\":" + inner + "}";
                return inner;
            }
            // The arguments object is level 1, so "catalog" with 7 levels of its own is level 8.
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":" + Nested(7))) == AssistExit.Success, "schema: 8 levels of data are accepted");
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":" + Nested(8))) == AssistExit.InvalidResponse, "schema: 9 levels of data = exit 40");
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":{\"oneOf\":[{\"type\":\"null\"}," + Nested(8) + "]}")) == AssistExit.InvalidResponse, "schema: 9 levels of data inside oneOf = exit 40");
            Check(SchemaExit(SchemaJson(extraRoot: ",\"a\":{\"b\":{\"c\":{\"d\":{\"e\":{\"f\":{\"g\":{\"h\":{\"i\":{\"j\":{}}}}}}}}}}")) == AssistExit.Success, "schema: the nesting of the schema document itself does not count");
            using (JsonDocument d = JsonDocument.Parse("{\"type\":\"object\",\"properties\":{\"a\":{\"type\":\"array\",\"items\":{\"type\":\"object\",\"properties\":{\"b\":{\"type\":\"string\"}}}}}}"))
            {
                Check(AssistTools.DataDepth(d.RootElement) == 3, "schema: object, array, object = 3 levels of data");
            }
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":{\"type\":\"string\",\"x-mcp-header\":\"X-Catalog\"}")) == AssistExit.InvalidResponse, "schema: x-mcp-header = exit 40");
            Check(SchemaExit(SchemaJson(new[] { "network" }, true, "\"targets\":{\"type\":\"array\",\"items\":{\"x-mcp-header\":\"X-Host\"}}")) == AssistExit.InvalidResponse, "schema: x-mcp-header deep inside = exit 40");

            // The schema the repository delivers as the template of the gateway must pass (docs\schemas).
            string? delivered = FindRepositoryFile(Path.Combine("docs", "schemas", "selfx_analyze_v1.input.json"));
            Check(delivered != null, "schema: docs\\schemas\\selfx_analyze_v1.input.json found");
            if (delivered != null)
            {
                using JsonDocument d = JsonDocument.Parse(File.ReadAllText(delivered));
                AssistSchemaInfo? info = null;
                try { info = AssistTools.ReadSchema(d.RootElement); } catch (AssistStopException) { }
                Check(info != null, "schema: the delivered input schema is accepted");
                Check(info != null && info.HasFollowUp && AssistInputCheck.DeviceBlocks.All(b => info.DeviceBlocks.Contains(b)), "schema: the delivered input schema names every device block and followUp");
                Check(AssistTools.DataDepth(d.RootElement) <= AssistTools.MaxSchemaDepth, "schema: the delivered input schema is at most 8 levels of data deep (" + AssistTools.DataDepth(d.RootElement) + ")");
            }
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":{\"$ref\":\"https://evil.example/s.json\"}")) == AssistExit.InvalidResponse, "schema: external $ref = exit 40");
            Check(SchemaExit(SchemaJson().Replace("\"catalog\":{}", "\"catalog\":{\"$ref\":\"#/$defs/c\"}")) == AssistExit.Success, "schema: internal $ref is tolerated (not resolved)");
            Check(SchemaExit("[1]") == AssistExit.InvalidResponse, "schema: not an object = exit 40");
        }

        static void TestAnswer()
        {
            var (ok, exit) = CheckAnswer(Answer());
            Check(exit == AssistExit.Success && ok != null, "answer: valid example of 6.2");
            Check(ok?["aiGenerated"]?.GetValue<bool>() == true && ok?["answerSource"]?.GetValue<string>() == "KnowledgeBase", "answer: mark and source kept");
            Check(ok?["suggestedActions"]?.AsArray().Count == 1, "answer: offered action kept");

            Check(CheckAnswer(Answer(mark: "\"aiGeneratedX\":true")).Exit == AssistExit.InvalidResponse, "answer: aiGenerated missing = exit 40");
            Check(CheckAnswer(Answer(mark: "\"aiGenerated\":false")).Exit == AssistExit.InvalidResponse, "answer: aiGenerated false = exit 40");
            Check(CheckAnswer(Answer(mark: "\"aiGenerated\":\"true\"")).Exit == AssistExit.InvalidResponse, "answer: aiGenerated as text = exit 40");
            Check(CheckAnswer(Answer().Replace("\"schemaVersion\":1", "\"schemaVersion\":\"1\"")).Exit == AssistExit.InvalidResponse, "answer: schemaVersion of the wrong type = exit 40");
            Check(CheckAnswer(Answer().Replace(AnalysisId, "x")).Exit == AssistExit.InvalidResponse, "answer: analysisId invalid = exit 40");
            Check(CheckAnswer(Answer().Replace("\"summary\":\"Teams lädt nicht.\",", "")).Exit == AssistExit.InvalidResponse, "answer: summary missing = exit 40");
            Check(CheckAnswer(Answer().Replace("\"summary\":\"Teams lädt nicht.\"", "\"summary\":5")).Exit == AssistExit.InvalidResponse, "answer: summary of the wrong type = exit 40");
            // An empty summary is an answer only together with a follow-up question (gateway contract 2.2).
            string emptySummary = Answer(extra: "\"followUpQuestions\":" + Questions(1)).Replace("\"summary\":\"Teams lädt nicht.\"", "\"summary\":\"\"");
            Check(CheckAnswer(emptySummary).Exit == AssistExit.Success, "answer: empty summary with a follow-up question is accepted");
            Check(CheckAnswer(emptySummary, allowQuestions: false).Exit == AssistExit.InvalidResponse, "answer: empty summary in the second round (questions dropped) = exit 40");
            Check(CheckAnswer(Answer().Replace("\"summary\":\"Teams lädt nicht.\"", "\"summary\":\"\"")).Exit == AssistExit.InvalidResponse, "answer: empty summary without a question = exit 40");
            Check(CheckAnswer(Answer().Replace("\"summary\":\"Teams lädt nicht.\"", "\"summary\":\" \\u200E\\u0007 \"")).Exit == AssistExit.InvalidResponse, "answer: summary that is empty after cleaning = exit 40");
            Check(CheckAnswer("[]").Exit == AssistExit.InvalidResponse, "answer: not an object = exit 40");

            var (unknownSource, _) = CheckAnswer(Answer(source: "\"answerSource\":\"Oracle\",\"sources\":[]"));
            Check(unknownSource?["answerSource"]?.GetValue<string>() == "Model", "answer: unknown answerSource = Model");
            var (noSource, _) = CheckAnswer(Answer(source: "\"answerSource\":\"Web\",\"sources\":[]"));
            Check(noSource?["answerSource"]?.GetValue<string>() == "Model", "answer: Web without sources = Model");
            var (missingSource, _) = CheckAnswer(Answer(source: "\"sources\":[]"));
            Check(missingSource?["answerSource"]?.GetValue<string>() == "Model", "answer: answerSource missing = Model");

            string web(string reference) => "\"answerSource\":\"Web\",\"sources\":[{\"kind\":\"Web\",\"title\":\"Teams\",\"reference\":\"" + reference + "\"}]";
            Check(CheckAnswer(Answer(source: web("learn.microsoft.com"))).Result?["sources"]?.AsArray().Count == 1, "answer: web source as host name");
            foreach (string bad in new[] { "https://learn.microsoft.com", "learn.microsoft.com/teams", "learn.microsoft.com:443", "user:pw@learn.microsoft.com", "Learn.Microsoft.com", "localhost", "learn.microsoft.com." })
            {
                var (r, _) = CheckAnswer(Answer(source: web(bad)));
                Check(r?["sources"]?.AsArray().Count == 0 && r?["answerSource"]?.GetValue<string>() == "Model", "answer: web source refused and answer becomes Model: " + bad);
            }
            string six = string.Join(",", Enumerable.Range(1, 6).Select(i => "{\"kind\":\"KnowledgeBase\",\"title\":\"T" + i + "\",\"reference\":\"KB-" + i + "\"}"));
            var (tooMany, _) = CheckAnswer(Answer(source: "\"answerSource\":\"KnowledgeBase\",\"sources\":[" + six + "]"));
            Check(tooMany?["sources"]?.AsArray().Count == 0 && tooMany?["answerSource"]?.GetValue<string>() == "Model", "answer: more than 5 sources are dropped");
            var (longTitle, _) = CheckAnswer(Answer(source: "\"answerSource\":\"KnowledgeBase\",\"sources\":[{\"kind\":\"KnowledgeBase\",\"title\":\"" + new string('t', 121) + "\",\"reference\":\"KB-1\"}]"));
            Check(longTitle?["sources"]?.AsArray().Count == 0, "answer: source title longer than 120 is dropped");
            var (badKind, _) = CheckAnswer(Answer(source: "\"answerSource\":\"KnowledgeBase\",\"sources\":[{\"kind\":\"Link\",\"title\":\"x\",\"reference\":\"KB-1\"}]"));
            Check(badKind?["sources"]?.AsArray().Count == 0, "answer: unknown source kind is dropped");

            AssistAnswerFacts facts = new AssistAnswerFacts();
            var (gen, _) = CheckAnswer(Answer("\"generator\":{\"service\":\"KI-Gateway Contoso\",\"model\":\"example-model-32b\"}"), facts: facts);
            Check(gen?["generator"]?["model"]?.GetValue<string>() == "example-model-32b" && facts.GeneratorService == "KI-Gateway Contoso", "answer: generator kept");
            Check(CheckAnswer(Answer("\"generator\":{\"service\":\"" + new string('s', 41) + "\",\"model\":\"m\"}")).Result?.ContainsKey("generator") == false, "answer: generator service longer than 40 is dropped");
            Check(CheckAnswer(Answer("\"generator\":{\"service\":\"s\",\"model\":\"" + new string('m', 61) + "\"}")).Result?.ContainsKey("generator") == false, "answer: generator model longer than 60 is dropped");
            Check(CheckAnswer(Answer("\"generator\":{\"service\":\"s\\u0007\",\"model\":\"m\"}")).Result?.ContainsKey("generator") == false, "answer: generator with a control character is dropped");
            Check(CheckAnswer(Answer("\"generator\":{\"service\":\"s<script>\",\"model\":\"m\"}")).Result?.ContainsKey("generator") == false, "answer: generator with markup is dropped");

            var (foreign, _) = CheckAnswer(Answer().Replace("Teams_Reset", "Device_Format"));
            Check(foreign?["suggestedActions"]?.AsArray().Count == 0, "answer: action ID that was not offered is dropped");
            var (path, _) = CheckAnswer(Answer().Replace("Teams_Reset", "..\\\\Teams_Reset"));
            Check(path?["suggestedActions"]?.AsArray().Count == 0, "answer: action ID with a path is dropped");
            var (off, _) = CheckAnswer(Answer(), settings: Settings(new Dictionary<string, string> { ["Assist_ActionSuggestions"] = "False" }));
            Check(off?["suggestedActions"]?.AsArray().Count == 0, "answer: Assist_ActionSuggestions False = no suggestion");

            var (control, _) = CheckAnswer(Answer().Replace("Teams lädt nicht.", "Teams\\u0000 lädt\\u202E nicht.\\r\\n"));
            Check(control?["summary"]?.GetValue<string>() == "Teams lädt nicht.", "answer: control and direction characters removed");
            var (longSummary, _) = CheckAnswer(Answer().Replace("Teams lädt nicht.", new string('a', 900)));
            Check(longSummary?["summary"]?.GetValue<string>().Length == 600, "answer: summary cut to 600");
            var (manySteps, _) = CheckAnswer(Answer().Replace("[\"Schließ Teams.\"]", "[" + string.Join(",", Enumerable.Range(1, 8).Select(i => "\"" + new string('s', 300) + "\"")) + "]"));
            Check(manySteps?["steps"]?.AsArray().Count == 5 && manySteps?["steps"]?[0]?.GetValue<string>().Length == 200, "answer: at most 5 steps of at most 200");
            var (wrongSteps, _) = CheckAnswer(Answer().Replace("[\"Schließ Teams.\"]", "\"x\""));
            Check(wrongSteps?["steps"]?.AsArray().Count == 0, "answer: steps of the wrong type are dropped");
            var (unknownField, _) = CheckAnswer(Answer("\"html\":\"<b>x</b>\",\"link\":\"https://x\""));
            Check(unknownField != null && !unknownField.ContainsKey("html") && !unknownField.ContainsKey("link"), "answer: unknown fields are dropped");
            var (badConfidence, _) = CheckAnswer(Answer().Replace("\"Medium\"", "\"Sure\""));
            Check(badConfidence != null && !badConfidence.ContainsKey("confidence"), "answer: unknown confidence is dropped");
        }

        static string Questions(int count, string id = "q", int answers = 3, string text = "Tritt das Problem auch im Browser auf?")
        {
            return "[" + string.Join(",", Enumerable.Range(1, count).Select(i => "{\"id\":\"" + id + i + "\",\"text\":\"" + text + "\",\"answers\":["
                + string.Join(",", Enumerable.Range(1, answers).Select(a => "{\"id\":\"a" + a + "\",\"text\":\"Antwort " + a + "\"}")) + "]}")) + "]";
        }

        static void TestQuestions()
        {
            var (one, _) = CheckAnswer(Answer("\"followUpQuestions\":" + Questions(2)));
            Check(one?["followUpQuestions"]?.AsArray().Count == 2, "questions: two valid questions");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(4))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: more than 3 = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1, "Q"))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: ID in upper case = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1, answers: 1))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: one answer only = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1, answers: 5))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: five answers = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1, text: new string('t', 151)))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: text longer than 150 = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1).Replace("Antwort 1", new string('a', 41)))).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: answer longer than 40 = dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(2).Replace("\"q2\"", "\"q1\""))).Result?["followUpQuestions"]?.AsArray().Count == 1, "questions: duplicate ID = second dropped");
            Check(CheckAnswer(Answer("\"followUpQuestions\":" + Questions(1)), allowQuestions: false).Result?["followUpQuestions"]?.AsArray().Count == 0, "questions: dropped in the second round");

            // The second round: only IDs of the first answer.
            AssistSettings settings = Settings();
            string previous = "{\"analysisId\":\"" + AnalysisId + "\",\"followUpQuestions\":" + Questions(2) + "}";
            AssistExit Round(string followUp, string prev) => InputExit(() => AssistInputCheck.CheckAnalyze(JsonNode.Parse(Envelope(Arguments(followUp: followUp), prev))!.AsObject(), settings));
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a2\"}]}", previous) == AssistExit.Success, "follow-up: offered question and answer");
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q9\",\"answerId\":\"a1\"}]}", previous) == AssistExit.InputInvalid, "follow-up: foreign questionId = exit 60");
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a9\"}]}", previous) == AssistExit.InputInvalid, "follow-up: foreign answerId = exit 60");
            Check(Round("{\"analysisId\":\"" + Tenant + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\"}]}", previous) == AssistExit.InputInvalid, "follow-up: other analysisId = exit 60");
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\"},{\"questionId\":\"q1\",\"answerId\":\"a2\"}]}", previous) == AssistExit.InputInvalid, "follow-up: question answered twice = exit 60");
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\",\"text\":\"frei\"}]}", previous) == AssistExit.InputInvalid, "follow-up: free text = exit 60");
            Check(Round("{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\"}]}", "") == AssistExit.InputInvalid, "follow-up without the first answer = exit 60");
            Check(InputExit(() => AssistInputCheck.CheckAnalyze(JsonNode.Parse(Envelope(Arguments(), previous))!.AsObject(), settings)) == AssistExit.InputInvalid, "first answer without followUp = exit 60");
        }

        static void TestNetwork()
        {
            foreach (string ok in new[] { "10.1.2.3", "172.16.0.1", "172.31.255.255", "192.168.1.1", "fd00::1", "fc00::1" })
                Check(OnPremNetworkGuard.IsPermittedAddress(IPAddress.Parse(ok)), "address allowed: " + ok);
            foreach (string bad in new[] { "127.0.0.1", "::1", "169.254.1.1", "fe80::1", "8.8.8.8", "172.32.0.1", "172.15.0.1", "192.169.0.1", "100.64.0.1", "::ffff:8.8.8.8", "2001:db8::1", "0.0.0.0", "255.255.255.255" })
                Check(!OnPremNetworkGuard.IsPermittedAddress(IPAddress.Parse(bad)), "address refused: " + bad);
            Check(OnPremNetworkGuard.IsPermittedAddress(IPAddress.Parse("::ffff:10.0.0.1")), "address allowed: IPv4-mapped private");

            bool Throws<T>(Action action) where T : Exception { try { action(); return false; } catch (T) { return true; } catch (Exception) { return false; } }
            Check(Throws<AssistNetworkPolicyException>(() => OnPremNetworkGuard.CheckResolved(new[] { IPAddress.Parse("10.0.0.1"), IPAddress.Parse("8.8.8.8") }, true)), "resolve: mixed private and public = refused");
            Check(Throws<HttpRequestException>(() => OnPremNetworkGuard.CheckResolved(Array.Empty<IPAddress>(), true)), "resolve: no address = not reachable");
            Check(OnPremNetworkGuard.CheckResolved(new[] { IPAddress.Parse("8.8.8.8") }, false).Length == 1, "resolve: RequirePrivateNetwork False allows a public address");

            bool ConnectRefused(string host, IPAddress address, bool requirePrivate)
            {
                try
                {
                    OnPremNetworkGuard.ConnectAsync(new DnsEndPoint(host, 443), new[] { "assist.contoso.example" }, requirePrivate, (h, t) => Task.FromResult(new[] { address }), CancellationToken.None).AsTask().GetAwaiter().GetResult();
                    return false;
                }
                catch (AssistNetworkPolicyException) { return true; }
            }
            Check(ConnectRefused("assist.contoso.example", IPAddress.Parse("8.8.8.8"), true), "connect: public address refused before any connection");
            Check(ConnectRefused("assist.contoso.example", IPAddress.Loopback, true), "connect: loopback refused");
            Check(ConnectRefused("other.contoso.example", IPAddress.Parse("10.0.0.1"), true), "connect: host not in the list refused");

            AssistSettings settings = Settings();
            using (SocketsHttpHandler handler = OnPremNetworkGuard.CreateHandler(settings, TimeSpan.FromSeconds(5), OnPremNetworkGuard.ResolveAsync))
            {
                Check(!handler.AllowAutoRedirect, "handler: no redirect");
                Check(!handler.UseProxy && handler.Proxy == null, "handler: no proxy");
                Check(handler.Credentials == null && handler.DefaultProxyCredentials == null && !handler.PreAuthenticate, "handler: no credentials (no Negotiate by the handler)");
                Check(handler.SslOptions.EnabledSslProtocols == (System.Security.Authentication.SslProtocols.Tls12 | System.Security.Authentication.SslProtocols.Tls13), "handler: TLS 1.2 and 1.3 only");
                Check(handler.ConnectCallback != null, "handler: own connect callback");
            }
            Check(!OnPremNetworkGuard.CheckCertificate(SslPolicyErrors.RemoteCertificateChainErrors, null, Array.Empty<string>()), "certificate: chain error refused");
            Check(!OnPremNetworkGuard.CheckCertificate(SslPolicyErrors.RemoteCertificateNameMismatch, null, Array.Empty<string>()), "certificate: name mismatch refused");
            Check(OnPremNetworkGuard.CheckCertificate(SslPolicyErrors.None, null, Array.Empty<string>()), "certificate: valid without pins");
            Check(!OnPremNetworkGuard.CheckCertificate(SslPolicyErrors.None, null, new[] { new string('A', 64) }), "certificate: pins without chain refused");

            // Host guard: wrong host, http, other port, redirect, 429.
            RecordingHandler inner = new RecordingHandler();
            HttpClient client = new HttpClient(new HostGuardHandler(settings) { InnerHandler = inner });
            AssistExit Send(string url)
            {
                try { client.GetAsync(url).GetAwaiter().GetResult(); return AssistExit.Success; }
                catch (Exception ex) { return AssistRunner.MapException(ex, out _); }
            }
            Check(Send("https://assist.contoso.example/mcp") == AssistExit.Success, "host guard: allowed host");
            Check(Send("https://evil.example/mcp") == AssistExit.NetworkPolicy, "host guard: other host = exit 21");
            Check(Send("http://assist.contoso.example/mcp") == AssistExit.NetworkPolicy, "host guard: http = exit 21");
            Check(Send("https://assist.contoso.example:8443/mcp") == AssistExit.NetworkPolicy, "host guard: other port = exit 21");
            int before = inner.Requests.Count;
            Send("https://evil.example/mcp");
            Check(inner.Requests.Count == before, "host guard: nothing is sent to another host");
            inner.Respond = (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.Found); m.Headers.Location = new Uri("https://evil.example/"); return m; };
            Check(Send("https://assist.contoso.example/mcp") == AssistExit.NetworkPolicy, "host guard: redirect = exit 21 (not followed)");
            inner.Respond = (r, b) => new HttpResponseMessage((HttpStatusCode)429);
            Check(Send("https://assist.contoso.example/mcp") == AssistExit.Throttled, "host guard: 429 = exit 50");

            // The order of BuildServices with Kerberos: host guard outside, Kerberos inside. 429 and redirects carry no server
            // token, so the Kerberos handler passes them on and the host guard gives exit 50 or 21, not exit 30.
            RecordingHandler kerberosInner = new RecordingHandler();
            HttpClient chain = new HttpClient(new HostGuardHandler(settings)
            {
                InnerHandler = new KerberosOnlyHandler("HTTP/assist.contoso.example", name => new FakeKerberos()) { InnerHandler = kerberosInner },
            });
            AssistExit SendChain()
            {
                try { chain.GetAsync("https://assist.contoso.example/mcp").GetAwaiter().GetResult(); return AssistExit.Success; }
                catch (Exception ex) { return AssistRunner.MapException(ex, out _); }
            }
            kerberosInner.Respond = (r, b) => { var m = new HttpResponseMessage((HttpStatusCode)429); m.Headers.TryAddWithoutValidation("Retry-After", "60"); return m; };
            Check(SendChain() == AssistExit.Throttled, "host guard + kerberos: 429 without server token = exit 50");
            kerberosInner.Respond = (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.Found); m.Headers.Location = new Uri("https://evil.example/"); return m; };
            Check(SendChain() == AssistExit.NetworkPolicy, "host guard + kerberos: redirect without server token = exit 21");
            kerberosInner.Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.OK);
            Check(SendChain() == AssistExit.AuthFailed, "host guard + kerberos: 200 without server token stays exit 30");
            kerberosInner.Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.Accepted);
            Check(SendChain() == AssistExit.AuthFailed, "host guard + kerberos: 202 without server token stays exit 30 (every 2xx must prove the gateway)");
            kerberosInner.Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.Unauthorized);
            Check(SendChain() == AssistExit.AuthFailed, "host guard + kerberos: 401 stays exit 30");
            kerberosInner.Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.Forbidden);
            Check(SendChain() == AssistExit.AuthFailed, "host guard + kerberos: 403 without server token = exit 30");
            kerberosInner.Respond = (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.Forbidden); m.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("Negotiate", "oYGZMIGWoAMKAQA=")); return m; };
            Check(SendChain() == AssistExit.AuthFailed, "host guard + kerberos: 403 with server token = exit 30 (not in the group)");
            // Errors of the gateway or of a device in front of it are no sign-in errors: they reach the caller as a status.
            foreach (HttpStatusCode code in new[] { HttpStatusCode.BadRequest, HttpStatusCode.NotFound, HttpStatusCode.InternalServerError, HttpStatusCode.BadGateway, HttpStatusCode.ServiceUnavailable })
            {
                kerberosInner.Respond = (r, b) => new HttpResponseMessage(code);
                HttpStatusCode? seenStatus = null;
                AssistExit chainExit = AssistExit.Success;
                try { seenStatus = chain.GetAsync("https://assist.contoso.example/mcp").GetAwaiter().GetResult().StatusCode; }
                catch (Exception ex) { chainExit = AssistRunner.MapException(ex, out _); }
                Check(chainExit == AssistExit.Success && seenStatus == code, "host guard + kerberos: " + (int)code + " without server token is passed on, not exit 30");
                AssistExit ensured;
                try { new HttpResponseMessage(code).EnsureSuccessStatusCode(); ensured = AssistExit.Success; }
                catch (Exception ex) { ensured = AssistRunner.MapException(ex, out _); }
                Check(ensured == AssistExit.NotReachable, "status " + (int)code + " as an HTTP error = exit 20");
            }
            Check(kerberosInner.Requests.Count == 12, "host guard + kerberos: one request per call, no second attempt");
            HttpClient guardOnly = new HttpClient(new HostGuardHandler(settings) { InnerHandler = new RecordingHandler { Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.Forbidden) } });
            AssistExit forbidden;
            try { guardOnly.GetAsync("https://assist.contoso.example/mcp").GetAwaiter().GetResult(); forbidden = AssistExit.Success; }
            catch (Exception ex) { forbidden = AssistRunner.MapException(ex, out _); }
            Check(forbidden == AssistExit.AuthFailed, "host guard: 403 = exit 30");

            // Response limit.
            RecordingHandler big = new RecordingHandler { Respond = (r, b) => new HttpResponseMessage(HttpStatusCode.OK) { Content = new ByteArrayContent(new byte[300 * 1024]) } };
            HttpClient limited = new HttpClient(new ResponseLimitHandler { InnerHandler = big });
            AssistExit exit;
            try { limited.GetByteArrayAsync("https://assist.contoso.example/mcp").GetAwaiter().GetResult(); exit = AssistExit.Success; }
            catch (Exception ex) { exit = AssistRunner.MapException(ex, out _); }
            Check(exit == AssistExit.InvalidResponse, "response limit: more than 256 KB = exit 40");
        }

        static void TestKerberos()
        {
            NegotiateAuthenticationClientOptions options = KerberosContext.CreateOptions("HTTP/assist.contoso.example");
            Check(options.Package == "Kerberos", "kerberos: package Kerberos only");
            Check(options.RequireMutualAuthentication, "kerberos: mutual authentication required");
            Check(options.AllowedImpersonationLevel == System.Security.Principal.TokenImpersonationLevel.Identification, "kerberos: impersonation Identification");
            Check(options.TargetName == "HTTP/assist.contoso.example", "kerberos: target name");

            Check(KerberosTokens.LooksLikeNtlm(Encoding.ASCII.GetBytes("NTLMSSP\0\u0001\0\0\0")), "ntlm: raw NTLMSSP token detected");
            Check(KerberosTokens.LooksLikeNtlm(new byte[] { 0x60, 0x30, 0x06, 0x0A, 0x2B, 0x06, 0x01, 0x04, 0x01, 0x82, 0x37, 0x02, 0x02, 0x0A }), "ntlm: SPNEGO with the NTLM mechanism detected");
            Check(!KerberosTokens.LooksLikeNtlm(new byte[] { 0x60, 0x82, 0x01, 0x00, 0x06, 0x09, 0x2A, 0x86, 0x48 }), "ntlm: Kerberos token is not NTLM");

            AssistExit Send(FakeKerberos kerberos, Func<HttpRequestMessage, string, HttpResponseMessage> respond, RecordingHandler? record = null)
            {
                RecordingHandler inner = record ?? new RecordingHandler();
                inner.Respond = respond;
                HttpClient client = new HttpClient(new KerberosOnlyHandler("HTTP/assist.contoso.example", name => kerberos) { InnerHandler = inner });
                try { client.GetAsync("https://assist.contoso.example/mcp").GetAwaiter().GetResult(); return AssistExit.Success; }
                catch (Exception ex) { return AssistRunner.MapException(ex, out _); }
            }
            HttpResponseMessage Mutual(HttpRequestMessage r, string b) { var m = new HttpResponseMessage(HttpStatusCode.OK); m.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("Negotiate", "oYGZMIGWoAMKAQA=")); return m; }
            RecordingHandler seen = new RecordingHandler();
            Check(Send(new FakeKerberos(), Mutual, seen) == AssistExit.Success, "kerberos: mutual authentication");
            Check(seen.AuthorizationHeaders.Count == 1 && seen.AuthorizationHeaders[0].StartsWith("Negotiate ", StringComparison.Ordinal), "kerberos: token sent with the scheme Negotiate");
            Check(Send(new FakeKerberos { NoTicket = true }, Mutual) == AssistExit.NoCredential, "kerberos: no ticket = exit 31");
            Check(Send(new FakeKerberos(), (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.Unauthorized); m.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("Negotiate")); return m; }) == AssistExit.AuthFailed, "kerberos: 401 = exit 30");
            Check(Send(new FakeKerberos(), (r, b) => new HttpResponseMessage(HttpStatusCode.OK)) == AssistExit.AuthFailed, "kerberos: 200 without answer token = exit 30");
            Check(Send(new FakeKerberos(), (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.OK); m.Headers.TryAddWithoutValidation("WWW-Authenticate", "Negotiate !!!notbase64"); return m; }) == AssistExit.AuthFailed, "kerberos: invalid base64 in the answer token = exit 30");
            Check(Send(new FakeKerberos { NotMutual = true }, Mutual) == AssistExit.AuthFailed, "kerberos: mutual authentication failed = exit 30");
            Check(Send(new FakeKerberos { SecondStatus = NegotiateAuthenticationStatusCode.InvalidToken }, Mutual) == AssistExit.AuthFailed, "kerberos: invalid answer token = exit 30");
            Check(Send(new FakeKerberos(), (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.OK); m.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("Negotiate", Convert.ToBase64String(Encoding.ASCII.GetBytes("NTLMSSP\0\u0002\0\0\0")))); return m; }) == AssistExit.AuthFailed, "kerberos: NTLM answer token = exit 30");

            // A gateway that offers only NTLM: 401, exit 30, and no NTLM token goes out.
            RecordingHandler ntlmGateway = new RecordingHandler();
            Check(Send(new FakeKerberos(), (r, b) => { var m = new HttpResponseMessage(HttpStatusCode.Unauthorized); m.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("NTLM")); return m; }, ntlmGateway) == AssistExit.AuthFailed, "kerberos: gateway offers only NTLM = exit 30");
            Check(ntlmGateway.AuthorizationHeaders.All(h => !h.StartsWith("NTLM", StringComparison.OrdinalIgnoreCase)), "kerberos: no header with the scheme NTLM");
            Check(ntlmGateway.AuthorizationHeaders.All(h => !KerberosTokens.LooksLikeNtlm(Convert.FromBase64String(h.Substring("Negotiate ".Length)))), "kerberos: no NTLMSSP token in the Negotiate header");
            Check(ntlmGateway.Requests.Count == 1, "kerberos: no second attempt after 401");
            RecordingHandler ntlmContext = new RecordingHandler();
            Check(Send(new FakeKerberos { Ntlm = true }, Mutual, ntlmContext) == AssistExit.AuthFailed && ntlmContext.Requests.Count == 0, "kerberos: an NTLM token of the security package is never sent");
        }

        static void TestThrottle()
        {
            MemoryThrottle store = new MemoryThrottle();
            DateTimeOffset now = new DateTimeOffset(2026, 11, 29, 10, 0, 0, TimeSpan.Zero);
            for (int i = 0; i < 3; i++) Check(AssistThrottle.TryTake(store, 3, now.AddMinutes(i)), "throttle: request " + (i + 1) + " of 3");
            Check(!AssistThrottle.TryTake(store, 3, now.AddMinutes(10)), "throttle: fourth request in the hour refused");
            Check(AssistThrottle.TryTake(store, 3, now.AddMinutes(61)), "throttle: after an hour allowed again");
            MemoryThrottle broken = new MemoryThrottle { Broken = true };
            Check(!AssistThrottle.TryTake(broken, 10, now), "throttle: invalid store = refused (a changed file never gives more requests)");
            Check(AssistThrottle.TryTake(broken, 10, now), "throttle: the invalid store was replaced");
            MemoryThrottle future = new MemoryThrottle { Times = Enumerable.Repeat(now.AddHours(5).ToUnixTimeSeconds(), 10).ToList() };
            Check(!AssistThrottle.TryTake(future, 10, now), "throttle: times in the future count");
        }

        static void TestRunner()
        {
            string schema = SchemaJson();
            Harness h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema));
            h.Gateway.Tools.Add(Tool("selfx_analyze_v2", schema));
            h.Gateway.Tools.Add(Tool("run_shell", schema));
            h.Gateway.Answer = Answer();
            AssistRunResult run = h.Run(new[] { "analyze" }, Envelope(Arguments()));
            Check(run.Exit == AssistExit.Success, "run: analyze succeeds (" + run.Reason + ")");
            Check(h.Gateway.Calls.Count == 1 && h.Gateway.Calls[0].Name == "selfx_analyze_v1", "run: only selfx_analyze_v1 is called");
            Check(h.Gateway.Calls.Count == 1 && !h.Gateway.Calls[0].Arguments.Contains("\"apps\"") && h.Gateway.Calls[0].Arguments.Contains("\"network\""), "run: only the device blocks of the schema are sent");
            Check(run.Output.Contains("\"aiGenerated\":true"), "run: answer on stdout");
            Check(h.Events.Entries.Count == 1 && h.Events.Entries[0].Id == AssistEvents.EventFinished && h.Events.Entries[0].Fields.Length == 13, "run: one event 4020 with 13 fields");
            string[] fields = h.Events.Entries[0].Fields;
            Check(fields[1] == "analyze" && fields[2] == RequestId && fields[3] == "Pseudonymized" && fields[4] == "Kerberos" && fields[5] == "Silent" && fields[6] == "KnowledgeBase" && fields[7] == "1" && fields[10] == "windows,network" && fields[12] == "0", "run: event fields");
            string all = string.Join("|", fields);
            Check(!all.Contains("contoso") && !all.Contains("Teams startet") && !all.Contains("Negotiate") && !all.Contains("YIIBAAYJKoZI"), "run: event without host, description and token");

            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v2", schema));
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.InvalidResponse && h.Gateway.Calls.Count == 0, "run: only v2 offered = exit 40, nothing called");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("run_shell", schema));
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.InvalidResponse && h.Gateway.Calls.Count == 0, "run: foreign tool is never called");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema));
            h.Gateway.Answer = null;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.InvalidResponse, "run: structuredContent missing = exit 40");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema));
            h.Gateway.Answer = Answer(); h.Gateway.IsError = true;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.InvalidResponse, "run: tool error = exit 40");

            // Configuration and mode.
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Enabled"] = "False" }) };
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Unavailable, "run: switched off = exit 10");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Url"] = "http://x" }) };
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.ConfigInvalid, "run: invalid configuration = exit 11");
            h = new Harness();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments("Identified", "{\"computerName\":\"PC-0815\"}"))).Exit == AssistExit.InputInvalid, "run: Identified payload with a Pseudonymized configuration = exit 60");

            // Ways of signing in (28c: EntraId follows in 28c-2).
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Auth"] = "EntraId,Kerberos", ["Assist_EntraTenantId"] = Tenant, ["Assist_EntraClientId"] = Client, ["Assist_EntraScope"] = Scope }) };
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema)); h.Gateway.Answer = Answer();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.ConfigInvalid && h.KerberosCreated == 0 && h.Gateway.Calls.Count == 0, "auth: EntraId first = exit 11 in this build, no Kerberos attempt, nothing sent");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Auth"] = "Kerberos,EntraId", ["Assist_EntraTenantId"] = Tenant, ["Assist_EntraClientId"] = Client, ["Assist_EntraScope"] = Scope }) };
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema)); h.Gateway.Answer = Answer();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Success, "auth: Kerberos first with a ticket = Kerberos is used");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Auth"] = "Kerberos,EntraId", ["Assist_EntraTenantId"] = Tenant, ["Assist_EntraClientId"] = Client, ["Assist_EntraScope"] = Scope }) };
            h.Kerberos.NoTicket = true;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.ConfigInvalid, "auth: Kerberos without a ticket, then EntraId = exit 11 in this build");
            h = new Harness();
            h.Kerberos.NoTicket = true;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.NoCredential && h.Gateway.Calls.Count == 0, "auth: Kerberos only without a ticket = exit 31");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Auth"] = "EntraId", ["Assist_EntraTenantId"] = Tenant, ["Assist_EntraClientId"] = Client, ["Assist_EntraScope"] = Scope, ["Assist_EntraInteractive"] = "False" }) };
            Check(h.Run(new[] { "analyze", "--parent-window", "4242" }, Envelope(Arguments())).Exit == AssistExit.NoCredential, "auth: window with EntraInteractive False = exit 31");
            h = new Harness();
            Check(h.Run(new[] { "analyze", "--parent-window", "4242" }, Envelope(Arguments())).Exit == AssistExit.NoCredential && h.KerberosCreated == 0, "auth: window with Kerberos only = exit 31, a call with a window uses Entra ID only");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Auth"] = "EntraId,Kerberos", ["Assist_EntraTenantId"] = Tenant, ["Assist_EntraClientId"] = Client, ["Assist_EntraScope"] = Scope }) };
            AssistRunResult click = h.Run(new[] { "analyze", "--parent-window", "4242" }, Envelope(Arguments()));
            Check(click.Exit == AssistExit.ConfigInvalid && h.KerberosCreated == 0 && h.Events.Entries.Last().Fields[5] == "Click", "auth: window with EntraId = exit 11 in this build, sign-in on click recorded, no Kerberos");

            // Throttle (the second round of follow-up questions is not counted).
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_MaxRequestsPerHour"] = "1" }) };
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema)); h.Gateway.Answer = Answer();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Success, "throttle: first analysis");
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Throttled, "throttle: second analysis in the hour = exit 50");
            string previous = "{\"analysisId\":\"" + AnalysisId + "\",\"followUpQuestions\":" + Questions(1) + "}";
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments(followUp: "{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\"}]}"), previous)).Exit == AssistExit.Success, "throttle: the follow-up round is not counted");
            // A call without a credential uses up nothing of the hour; the throttle still comes before anything is sent.
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_MaxRequestsPerHour"] = "1" }) };
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema)); h.Gateway.Answer = Answer();
            h.Kerberos.NoTicket = true;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.NoCredential && h.Throttle.Times!.Count == 0, "throttle: a call without a ticket is not counted");
            h.Kerberos.NoTicket = false;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Success && h.Throttle.Times!.Count == 1, "throttle: the call with a ticket is counted");
            int callsBefore = h.Gateway.Calls.Count;
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.Throttled && h.Gateway.Calls.Count == callsBefore, "throttle: a refused call sends nothing");

            // Assist_Include_AppNames = False: the names do not leave the device, also when the window sent them.
            string withNames = "{\"windows\":{\"build\":\"26200\"},\"apps\":[{\"name\":\"Contoso Viewer\",\"errorCode\":\"0x87D1041C\"},{\"errorCode\":\"Stalled\"}],"
                + "\"health\":[{\"check\":\"Applications\",\"status\":\"Error\",\"detail\":\"Contoso Viewer failed\"},{\"check\":\"Disk\",\"status\":\"Ok\",\"detail\":\"12 GB free\"}]}";
            string allBlocks = SchemaJson(new[] { "windows", "apps", "health" });
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_Include_AppNames"] = "False" }) };
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", allBlocks)); h.Gateway.Answer = Answer();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments(device: withNames))).Exit == AssistExit.Success, "app names: analysis with Assist_Include_AppNames False");
            string sentWithout = h.Gateway.Calls.Last().Arguments;
            Check(!sentWithout.Contains("Contoso Viewer") && sentWithout.Contains("0x87D1041C") && sentWithout.Contains("Stalled"), "app names: False = no app name is sent, the error codes stay");
            Check(sentWithout.Contains("12 GB free") && sentWithout.Contains("\"check\":\"Applications\""), "app names: False = only the detail of the row Applications is removed");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", allBlocks)); h.Gateway.Answer = Answer();
            h.Run(new[] { "analyze" }, Envelope(Arguments(device: withNames)));
            Check(h.Gateway.Calls.Last().Arguments.Contains("Contoso Viewer failed") && h.Gateway.Calls.Last().Arguments.Contains("\"name\":\"Contoso Viewer\""), "app names: True = the payload is unchanged");

            // Follow-up round: the questions of the second answer are dropped.
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", schema)); h.Gateway.Answer = Answer("\"followUpQuestions\":" + Questions(1));
            AssistRunResult second = h.Run(new[] { "analyze" }, Envelope(Arguments(followUp: "{\"analysisId\":\"" + AnalysisId + "\",\"answers\":[{\"questionId\":\"q1\",\"answerId\":\"a1\"}]}"), previous));
            Check(second.Exit == AssistExit.Success && second.Output.Contains("\"followUpQuestions\":[]"), "follow-up: questions of the second answer are dropped");
            Check(h.Gateway.Calls.Count == 1 && h.Gateway.Calls[0].Arguments.Contains("\"followUp\"") && !h.Gateway.Calls[0].Arguments.Contains("\"previous\""), "follow-up: followUp is sent, the first answer is not");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", SchemaJson(followUp: false))); h.Gateway.Answer = Answer("\"followUpQuestions\":" + Questions(1));
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Output.Contains("\"followUpQuestions\":[]"), "follow-up: schema without followUp = questions dropped");

            // Schema verb and outcome.
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", SchemaJson(new[] { "windows", "apps" }, true, "\"browserHistory\":{}")));
            AssistRunResult blocks = h.Run(new[] { "schema" }, "");
            Check(blocks.Exit == AssistExit.Success && blocks.Output == "[\"windows\",\"apps\"]", "schema: only the known block names (" + blocks.Output + ")");
            Check(h.Gateway.Calls.Count == 0, "schema: no tool is called, no device data is sent");
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_analyze_v1", SchemaJson().Replace("\"identity\":{},", "")));
            Check(h.Run(new[] { "schema" }, "").Exit == AssistExit.InvalidResponse, "schema: required block missing = exit 40");
            string outcome = "{\"arguments\":{\"schemaVersion\":1,\"analysisId\":\"" + AnalysisId + "\",\"helped\":false,\"executedActions\":[],\"escalatedToTicket\":true}}";
            h = new Harness();
            h.Gateway.Tools.Add(Tool("selfx_report_outcome_v1", "{\"type\":\"object\"}"));
            Check(h.Run(new[] { "outcome" }, outcome).Exit == AssistExit.Success && h.Gateway.Calls.Single().Name == "selfx_report_outcome_v1", "outcome: selfx_report_outcome_v1 is called");
            h = new Harness { ConfigText = Xml(new Dictionary<string, string> { ["Assist_SendOutcome"] = "False" }) };
            h.Gateway.Tools.Add(Tool("selfx_report_outcome_v1", "{\"type\":\"object\"}"));
            Check(h.Run(new[] { "outcome" }, outcome).Exit == AssistExit.Unavailable && h.Gateway.Calls.Count == 0, "outcome: Assist_SendOutcome False = exit 10, nothing sent");

            // Error mapping.
            h = new Harness();
            h.Gateway.ListThrows = new HttpRequestException("x", new System.Net.Sockets.SocketException(10061));
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.NotReachable, "errors: connection refused = exit 20");
            h = new Harness();
            h.Gateway.ListThrows = new HttpRequestException("x", new AssistNetworkPolicyException("public"));
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.NetworkPolicy, "errors: network rule = exit 21");
            h = new Harness();
            h.Gateway.ListThrows = new TaskCanceledException();
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.NotReachable, "errors: timeout = exit 20");
            h = new Harness();
            h.Gateway.ListThrows = new InvalidOperationException("protocol");
            Check(h.Run(new[] { "analyze" }, Envelope(Arguments())).Exit == AssistExit.InvalidResponse, "errors: unexpected answer = exit 40");
        }

        /// <summary>
        /// The DLL search of the helper. A copy of a DLL of System32 under a new name stands in for a planted library; it is loaded
        /// the way DllImport loads a library by name (with the assembly of the caller). Before the
        /// restriction the copy in the working folder is loaded (control); after it neither a copy in the working folder nor one in a
        /// folder of PATH is loaded, while a DLL next to the program still is.
        /// </summary>
        static void TestDllSearch()
        {
            Check(AssistDllSearch.Directories == 0x00000A00u, "dll search: program folder and System32 only (0x200 | 0x800)");
            string root = Path.Combine(Path.GetTempPath(), "SelfXAssistDllTest_" + Guid.NewGuid().ToString("N"));
            string work = Path.Combine(root, "work");
            string onPath = Path.Combine(root, "path");
            Directory.CreateDirectory(work);
            Directory.CreateDirectory(onPath);
            string source = Path.Combine(Environment.SystemDirectory, "version.dll");
            // The build folder of the test program (a temporary folder of Test-AssistClient.ps1) stands in for App\Assist.
            string besideProgram = Path.Combine(AppContext.BaseDirectory, "selfx_plant_program.dll");
            string oldWork = Environment.CurrentDirectory;
            string? oldPath = Environment.GetEnvironmentVariable("PATH");
            try
            {
                File.Copy(source, Path.Combine(work, "selfx_plant_control.dll"));
                File.Copy(source, Path.Combine(work, "selfx_plant_work.dll"));
                File.Copy(source, Path.Combine(onPath, "selfx_plant_path.dll"));
                File.Copy(source, besideProgram, true);
                Environment.CurrentDirectory = work;
                Environment.SetEnvironmentVariable("PATH", onPath + ";" + oldPath);
                bool control = NativeLibrary.TryLoad("selfx_plant_control.dll", typeof(Program).Assembly, null, out IntPtr controlHandle);
                Check(control, "dll search: control, without the restriction a DLL of the working folder is loaded");
                if (control) NativeLibrary.Free(controlHandle);
                Check(AssistDllSearch.Restrict(), "dll search: SetDefaultDllDirectories succeeds");
                bool fromWork = NativeLibrary.TryLoad("selfx_plant_work.dll", typeof(Program).Assembly, null, out IntPtr workHandle);
                Check(!fromWork, "dll search: a DLL in the working folder is not loaded");
                if (fromWork) NativeLibrary.Free(workHandle);
                bool fromPath = NativeLibrary.TryLoad("selfx_plant_path.dll", typeof(Program).Assembly, null, out IntPtr pathHandle);
                Check(!fromPath, "dll search: a DLL in a folder of PATH is not loaded");
                if (fromPath) NativeLibrary.Free(pathHandle);
                bool beside = NativeLibrary.TryLoad("selfx_plant_program.dll", typeof(Program).Assembly, null, out IntPtr besideHandle);
                Check(beside, "dll search: a DLL next to the program is still loaded by name");
                if (beside) NativeLibrary.Free(besideHandle);
            }
            finally
            {
                Environment.CurrentDirectory = oldWork;
                Environment.SetEnvironmentVariable("PATH", oldPath);
                // Clean-up of the temporary files only; a file that is still in use stays in the temporary folder.
                try { Directory.Delete(root, true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
                try { File.Delete(besideProgram); } catch (IOException) { } catch (UnauthorizedAccessException) { }
            }
        }

        /// <summary>
        /// The real MCP SDK against a gateway stand-in in the innermost handler (no network, no loopback): tools/list and tools/call
        /// go through the host guard, Kerberos (stand-in context) and the response limit.
        /// </summary>
        static void TestRealSdk()
        {
            string schema = SchemaJson();
            Harness h = new Harness { UseRealGateway = true };
            List<string> methods = new List<string>();
            RecordingHandler server = new RecordingHandler();
            server.Respond = (request, body) =>
            {
                HttpResponseMessage response;
                JsonNode? message = body.Length > 0 ? JsonNode.Parse(body) : null;
                string method = message?["method"]?.GetValue<string>() ?? request.Method.Method;
                methods.Add(method);
                JsonNode? id = message?["id"]?.DeepClone();
                if (request.Method != HttpMethod.Post || id == null)
                {
                    response = new HttpResponseMessage(request.Method == HttpMethod.Post ? HttpStatusCode.Accepted : HttpStatusCode.MethodNotAllowed);
                }
                else
                {
                    JsonNode result = method switch
                    {
                        "server/discover" => JsonNode.Parse("{\"supportedVersions\":[\"2026-07-28\"],\"capabilities\":{\"tools\":{}},\"serverInfo\":{\"name\":\"stand-in\",\"version\":\"1\"}}")!,
                        "initialize" => JsonNode.Parse("{\"protocolVersion\":\"2026-07-28\",\"capabilities\":{\"tools\":{}},\"serverInfo\":{\"name\":\"stand-in\",\"version\":\"1\"}}")!,
                        "tools/list" => JsonNode.Parse("{\"tools\":[{\"name\":\"selfx_analyze_v1\",\"inputSchema\":" + schema + "},{\"name\":\"run_shell\",\"inputSchema\":{\"type\":\"object\"}}]}")!,
                        "tools/call" => JsonNode.Parse("{\"content\":[],\"structuredContent\":" + Answer() + "}")!,
                        _ => JsonNode.Parse("{}")!,
                    };
                    JsonObject reply = new JsonObject { ["jsonrpc"] = "2.0", ["id"] = id, ["result"] = result };
                    response = new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(reply.ToJsonString(), Encoding.UTF8, "application/json") };
                }
                // The final Kerberos token only in answers whose content is used (gateway contract 3.2: every 2xx answer).
                if (response.IsSuccessStatusCode) response.Headers.WwwAuthenticate.Add(new AuthenticationHeaderValue("Negotiate", "oYGZMIGWoAMKAQA="));
                return response;
            };
            h.Http = server;
            AssistRunResult run = h.Run(new[] { "analyze" }, Envelope(Arguments()));
            Check(run.Exit == AssistExit.Success, "sdk: analyze through the MCP SDK (" + run.Exit + ": " + run.Reason + "; methods " + string.Join(",", methods) + ")");
            Check(methods.Contains("tools/list") && methods.Contains("tools/call"), "sdk: tools/list and tools/call were used");
            Check(!methods.Contains("sampling/createMessage") && !methods.Contains("roots/list"), "sdk: no client capability was used");
            Check(server.Requests.All(r => r.RequestUri?.Host == "assist.contoso.example" && r.RequestUri.Scheme == "https"), "sdk: every request went to the configured host with https");
            Check(server.AuthorizationHeaders.Count == server.Requests.Count && server.AuthorizationHeaders.All(a => a.StartsWith("Negotiate ", StringComparison.Ordinal)), "sdk: every request carried the Kerberos token");
            Check(server.Requests.All(r => !r.Headers.Contains("Cookie")), "sdk: no cookies");
            string bodies = string.Join("\n", server.Bodies);
            Check(!bodies.Contains("run_shell\",\"arguments"), "sdk: the foreign tool was not called");
            Check(!bodies.Contains("\"sampling\"") && !bodies.Contains("\"roots\"") && !bodies.Contains("\"elicitation\""), "sdk: client capabilities are empty");
        }
    }
}
