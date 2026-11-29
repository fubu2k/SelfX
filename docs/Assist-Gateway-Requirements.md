# Requirements for the AI gateway of the on-premises AI interface

**English** | [Deutsch](de/Assist-Gateway-Anforderungen.md)

SelfX delivers only the client; the gateway is built and run by the data centre. This document describes what a
gateway must do so that SelfX can use it, and what SelfX recommends to the operator. It is written for the team
that builds and runs the gateway. SelfX contains no gateway and no reference implementation.

The client side of the interface (the helper `SelfX.Assist.exe`, its settings in `Assist_Config.xml` and the dialog
in the window) is not part of a release yet. This document and the JSON schemas below are the contract that the
client is built against.

The words **MUST**, **MUST NOT**, **SHOULD** and **MAY** are used as in RFC 2119.

## Contents

1. [Overview](#1-overview)
2. [Contract](#2-contract)
3. [Sign-in](#3-sign-in)
4. [Network and firewall](#4-network-and-firewall)
5. [Requirements](#5-requirements)
6. [Checklist before the pilot](#6-checklist-before-the-pilot)

## 1. Overview

```
Windows 11, signed-in user                     Data centre
+---------------------------+                  +--------------------------------------------+
| SelfX window              |                  | AI gateway = MCP server (Streamable HTTP)  |
|  builds the request,      |   HTTPS          |  tools: selfx_analyze_v1,                  |
|  shows it, sends on click |   Entra token    |         selfx_report_outcome_v1            |
|        |                  |   (fallback      |  checks sign-in, input, fixed system prompt|
|        v                  |    Kerberos)     |        |                    |              |
| SelfX.Assist.exe          | ---------------> |        v                    v              |
|  MCP client, private      | <--------------- | model server           knowledge base      |
|  addresses only           |   answer with    | (any model)            (analyses, outcomes)|
+---------------------------+   AI mark and    | optional: web search through a proxy       |
 The SelfX service (SYSTEM)     sources        +--------------------------------------------+
 is not involved.
```

- SelfX talks **only MCP** with the gateway, never with a model directly. Which model the gateway uses, how it
  finds an answer and which tools the model gets inside the gateway is decided by the operator. SelfX knows no
  model and needs none.
- Everything on the device runs in the context of the signed-in user. The SelfX service (SYSTEM) takes no part.
- The model never runs anything on the device. It can only suggest IDs of SelfX actions. SelfX checks each ID
  against its own signed catalogue, and the user confirms each action in the normal confirmation dialog.
- SelfX trusts the gateway only as far as needed: it checks every answer again (section 2.5) and shows it as
  text only.
- The ticket stays with SelfX (e-mail as today). The gateway creates no ticket.

## 2. Contract

### 2.1 Protocol

| Point | Requirement |
|---|---|
| Protocol | MCP, revision **2026-07-28**, transport **Streamable HTTP**. The revision is stateless: no `initialize`, no `Mcp-Session-Id`. The gateway MUST NOT treat any session or request ID as a sign-in. |
| Address | One HTTPS address (for example `https://assist.contoso.com/mcp`). Host is a DNS name, not an IP address. Port 443 or 1024-65535. No query, no fragment, no credentials in the address. |
| Redirects | SelfX follows no redirect. The gateway MUST answer at the configured address. |
| Client capabilities | SelfX declares none. The gateway MUST NOT depend on sampling, roots, elicitation, logging or subscriptions. |
| Interim results | The gateway MUST NOT answer `tools/call` with `resultType` = `input_required`. SelfX treats that as an invalid answer. Questions to the user go into the normal answer (section 2.6). |
| Server requests | SelfX refuses requests of the server and ignores notifications. |
| `x-mcp-header` | MUST NOT be used on any parameter. A client that mirrors such a parameter would put device data into an HTTP header that proxies can see. |
| Result | `resultType` = `complete` with `structuredContent` that matches the `outputSchema`. The same JSON SHOULD also be returned as one `text` content block (as the MCP specification recommends). |
| Errors | Invalid input: a tool execution error (`isError` = `true`) with a short text without input data, paths, host names or stack traces. SelfX shows the user a general message and does not show the text. |
| Size | Arguments at most 16 KB (UTF-8 JSON). The whole result SHOULD stay below 32 KB. |
| Time | SelfX waits 60 seconds by default (10-180 can be set). With web search in the gateway, plan 90-120 seconds. |
| Rate limit | Per user and device. When the limit is reached the gateway SHOULD answer HTTP `429` with `Retry-After`. SelfX also limits the requests per user and hour on the device. Follow-up questions and the second call count as one analysis. |

### 2.2 Tools and versions

- SelfX calls `tools/list` once per call of its helper and keeps the result only in memory. The gateway MUST list
  `selfx_analyze_v1` and `selfx_report_outcome_v1` there, each with its `inputSchema` (and for `selfx_analyze_v1`
  its `outputSchema`).
- The tool name carries the version (`_v1`). A changed schema gets a new tool name (`_v2`). SelfX calls the
  **highest version it knows** (today `v1`) and never a tool with another name or an unknown version. When the
  gateway offers only unknown versions, SelfX ends with an error. A gateway that adds `_v2` SHOULD keep offering
  `_v1` as long as devices with an older SelfX use it.
- The gateway MAY offer other tools; SelfX never calls them.
- Behind its entrance the gateway MAY give the model as many internal tools as the operator allows (for example a
  search in the knowledge base). These tools are not visible to SelfX. When the model asks for a tool that the
  gateway does not offer to it, the gateway drops the request.
- Every tool that the model can call MUST be read only and MUST return only released content without a person
  reference (released solutions, documents, catalogue descriptions). It MUST NOT return stored analyses, outcomes
  or `identity` data of other requests, and it MUST NOT change anything. The description of the user is free text
  and can try to make the model call a tool (prompt injection); whatever a tool returns can reach the answer that
  this user sees. Results of tools go to the model as a separate data block, never as an instruction.

### 2.3 Data blocks the gateway asks for

The gateway decides in the `inputSchema` of `selfx_analyze_v1` which parts of `device` it needs. A gateway for
network problems gets the network data; a gateway only for Office does not.

- [`schemas/selfx_analyze_v1.input.json`](schemas/selfx_analyze_v1.input.json) is a template with every block
  SelfX knows. Keep all required blocks (`schemaVersion`, `requestId`, `client`, `dataMode`, `identity`,
  `problem`, `history`, `catalog`) and, when the gateway asks follow-up questions, the optional `followUp`. Under
  `properties.device.properties` keep only the blocks the gateway evaluates: `windows`, `uptimeDays`, `disks`,
  `health`, `security`, `network`, `apps`, `updates`. Do not change the fields inside a block.
- SelfX reads from the schema only the names under `properties.device.properties`. It does not run the schema,
  resolves no `$ref` and loads nothing. SelfX sends the intersection of: the blocks the schema names, the blocks
  SelfX knows, and the fields that its data list and data mode allow. A block SelfX does not know stays empty;
  SelfX never fills additional fields inside a block.
- When a required block is missing in the schema, SelfX treats the tool as invalid.
- The `inputSchema` MUST NOT contain a `$ref` to an external address, MUST stay at most 16 KB and at most 8 levels
  of data deep (objects and arrays of the described data, not the nesting of the schema document; the template has
  5).
- The user sees in the preview exactly the blocks that will be sent.

### 2.4 `selfx_analyze_v1`: arguments

| Field | Content |
|---|---|
| `schemaVersion` | Always `1`. |
| `requestId` | Random GUID of this request. |
| `client` | `product` (`SelfX`), `version`, `locale` (language of the answer, for example `de-DE`), `audience` (`User` = person without IT knowledge, `Admin` = IT staff). |
| `dataMode` | `Pseudonymized` (default) or `Identified`; the mode actually used for this request. With `Identified` a user can switch a single request to `Pseudonymized`, never the other way. |
| `identity` | `null` with `Pseudonymized`. With `Identified` only the fields that the administrator selected: `computerName`, `userPrincipalName`, `entraDeviceId`, `intuneDeviceId`, `serialNumber`, `networkAddresses`, `proxyAddress`. |
| `problem` | `trigger` (`Help`, `FailedAction`, `HealthCard`), `failedActionId` (required with `FailedAction`), `description` (the user's own words, at most 2000 characters, cleaned by SelfX). |
| `device` | Optional blocks (section 2.3): `windows` (edition, version, build), `uptimeDays`, `disks`, `health` (device status rows), `security` (Defender, BitLocker, firewall, Secure Boot, TPM), `network` (connection, VPN, proxy kind, measurements as "Target 1" ...), `apps` (company apps with an error code), `updates` (pending KB numbers, restart pending). |
| `history` | `actions`: up to 10 SelfX actions of the last 7 days, newest first (`actionId`, `result` = `Success`/`Failed`/`Cancelled`, `exitCode`, `minutesAgo` 0-10080, `origin` = `User` or `AiSuggestion`). `healthIssues`: up to 5 device status checks that were last not OK (`check`, `status`, `minutesAgo`). Only fixed fields from the SelfX log of this user and the device status cache: no free text of earlier requests, no earlier answers, no data of other users. |
| `catalog` | `version` of the action catalogue and `offeredActionIds`: the actions this user can start on this device (at most 100). |
| `followUp` | Only in the second call after follow-up questions (section 2.6). |

What SelfX does before it sends (in both data modes): it removes secrets (tokens, `password=`, PEM blocks, long
Base64 and hex strings, connection strings), control characters and too long texts. With `Pseudonymized` it
replaces names, UPN, IP and MAC addresses, GUIDs, host names and user paths. The user sees the request before it
is sent and sends it with a click. Pseudonymization by patterns is not complete: a free text can still contain a
name.

Example (`Pseudonymized`):

```json
{
  "schemaVersion": 1,
  "requestId": "00000000-0000-0000-0000-000000000010",
  "client": { "product": "SelfX", "version": "3.1.0", "locale": "de-DE", "audience": "User" },
  "dataMode": "Pseudonymized",
  "identity": null,
  "problem": {
    "trigger": "FailedAction",
    "failedActionId": "Teams_ClearCache",
    "description": "Teams startet nicht, nach dem Leeren des Caches immer noch weißes Fenster."
  },
  "device": {
    "windows": { "edition": "Enterprise", "version": "25H2", "build": "26200.1234" },
    "uptimeDays": 6,
    "disks": [ { "drive": "C", "usedPercent": 71, "freeGb": 68 } ],
    "health": [ { "check": "Applications", "status": "Error", "detail": "<app 1>: 0x87D1041C" } ],
    "security": { "defender": "On", "signatureAgeDays": 0, "bitLocker": "On", "firewall": "On", "secureBoot": "On", "tpm": "On" },
    "network": { "connection": "LAN", "vpn": false, "proxy": "Script" }
  },
  "history": {
    "actions": [ { "actionId": "Teams_ClearCache", "result": "Failed", "exitCode": 1, "minutesAgo": 20, "origin": "User" } ],
    "healthIssues": [ { "check": "Applications", "status": "Error", "minutesAgo": 45 } ]
  },
  "catalog": { "version": "2026.11.1", "offeredActionIds": [ "Teams_ClearCache", "Teams_Reset", "Network_DnsFlush" ] }
}
```

Example (`Identified` with two fields, gateway asks only for `windows` and `apps`):

```json
{
  "schemaVersion": 1,
  "requestId": "00000000-0000-0000-0000-000000000011",
  "client": { "product": "SelfX", "version": "3.1.0", "locale": "en-US", "audience": "User" },
  "dataMode": "Identified",
  "identity": { "computerName": "PC-0001", "userPrincipalName": "user1@contoso.com" },
  "problem": { "trigger": "Help", "description": "OneDrive does not sync since this morning." },
  "device": {
    "windows": { "edition": "Enterprise", "version": "25H2", "build": "26200.1234" },
    "apps": [ { "name": "<app 1>", "errorCode": "0x87D1041C" } ]
  },
  "history": { "actions": [], "healthIssues": [] },
  "catalog": { "version": "2026.11.1", "offeredActionIds": [ "OneDrive_Restart" ] }
}
```

### 2.5 `selfx_analyze_v1`: result

Schema: [`schemas/selfx_analyze_v1.output.json`](schemas/selfx_analyze_v1.output.json).

| Field | Required | Content |
|---|---|---|
| `schemaVersion` | yes | Always `1`. |
| `analysisId` | yes | GUID created by the gateway. SelfX sends it back with the follow-up answers and the outcome. |
| `aiGenerated` | yes | Always `true`: machine-readable mark that an AI system created the answer. |
| `answerSource` | yes | `KnowledgeBase`, `Web`, `Mixed` or `Model`. `Model` when the answer rests on no source. |
| `generator` | no | `service` (at most 40 characters) and `model` (at most 60 characters): name of the service and of the model. Recommended. |
| `summary` | yes | Explanation in plain language, at most 600 characters, in the language of `client.locale`. Empty only together with `followUpQuestions`. |
| `steps` | no | At most 5 steps, each at most 200 characters. |
| `suggestedActions` | no | At most 3 entries `actionId` (from `offeredActionIds` of the request) and `reason` (at most 200 characters). |
| `followUpQuestions` | no | At most 3 questions with fixed answers, only in the answer to the first call (section 2.6). |
| `sources` | with `KnowledgeBase`, `Web`, `Mixed` | At most 5 entries `kind` (`KnowledgeBase`, `Document`, `Web`), `title` (at most 120 characters), `reference`. |
| `escalate` | no | `true` when the gateway recommends a ticket. |
| `ticketHint` | no | Short text for the ticket, at most 500 characters. |
| `confidence` | no | `Low`, `Medium` or `High`. |

There is no field `knowledgeRefs`; single sources are only in `sources`.

Patterns (the same in the schema and in the check of SelfX):

| Field | Pattern |
|---|---|
| `actionId` | `^[A-Za-z0-9_.-]{1,64}$` |
| `reference` with `KnowledgeBase` or `Document` | `^[A-Za-z0-9_.-]{1,32}$` |
| `reference` with `Web` (host name only: no scheme, path, port or credentials) | `^(?=.{1,253}$)[a-z0-9-]{1,63}(\.[a-z0-9-]{1,63})+$` |
| `generator.service`, `generator.model` | `^[\p{L}\p{N} ._:/()-]{1,60}$` |
| `id` of a question or an answer | `^[a-z0-9_]{1,32}$` |
| all texts | no control characters (C0, DEL, C1), no line or paragraph separators, no characters that change the reading direction (marks, embeddings, overrides, isolates) |

Example:

```json
{
  "schemaVersion": 1,
  "analysisId": "11111111-1111-1111-1111-111111111110",
  "aiGenerated": true,
  "answerSource": "Mixed",
  "generator": { "service": "AI Gateway Contoso", "model": "example-model" },
  "summary": "Teams lädt seine Oberfläche nicht. Wahrscheinlich ist das App-Paket beschädigt.",
  "steps": [ "Schließ Teams vollständig.", "Starte in SelfX die Aktion zum Zurücksetzen von Teams." ],
  "suggestedActions": [ { "actionId": "Teams_Reset", "reason": "Setzt das Teams-Paket zurück, Chats bleiben erhalten." } ],
  "followUpQuestions": [],
  "sources": [
    { "kind": "KnowledgeBase", "title": "Teams-Oberfläche bleibt weiß", "reference": "KB-0123" },
    { "kind": "Web", "title": "Microsoft Teams zurücksetzen", "reference": "learn.microsoft.com" }
  ],
  "escalate": false,
  "ticketHint": "Teams-Oberfläche bleibt weiß, Cache-Leeren ohne Erfolg.",
  "confidence": "Medium"
}
```

`example-model` is a placeholder. Use the name of the model that the data centre runs.

What SelfX does with the result, whatever the gateway sends:

- Without `aiGenerated` = `true`, without valid `structuredContent` or with another `schemaVersion` the answer is
  dropped and the user gets a general message.
- An unknown `answerSource` counts as `Model`. `KnowledgeBase`, `Web` or `Mixed` without a valid source counts as
  `Model` too; the user then sees that there is no source for the answer.
- Invalid entries of `sources`, an invalid `generator` and invalid follow-up questions are dropped. Unknown fields
  are dropped, control characters removed, too long texts shortened.
- A suggested action appears only when its ID is in `offeredActionIds` of the request **and** in the local
  catalogue. Its label comes from the local catalogue, never from the gateway. A click opens the normal
  confirmation dialog.
- Every answer is shown with a fixed mark "AI-generated answer" and the source line. These texts cannot be
  switched off or replaced by the configuration.
- Everything is shown as plain text: no links, no markup, nothing to click in sources.

### 2.6 Follow-up questions

When the gateway lacks a detail, it MAY return short questions with fixed answers instead of a solution. MCP
elicitation stays off; the questions are part of the normal answer.

- At most 3 questions. `id` matches `^[a-z0-9_]{1,32}$` and is unique; `text` has at most 150 characters.
  Each question has 2 to 4 answers; answer `id` matches the same pattern and is unique within the question, answer
  `text` has at most 40 characters. SelfX drops invalid questions. The uniqueness of the IDs cannot be written in
  JSON Schema; the gateway MUST keep it.
- SelfX shows the questions as text with option buttons. There is no free input.
- Second call: the same arguments as before plus `followUp` with the `analysisId` of the first answer and the
  chosen IDs. Only IDs that the gateway gave come back. The gateway MUST check that every `questionId` and
  `answerId` comes from its first answer to the same signed-in identity, and refuse the call otherwise.
- The gateway MUST accept a second call only **once** per `analysisId` and only when `dataMode`, `identity`,
  `problem`, `history` and `catalog` are the same as in the first call. Otherwise it refuses the call; a refused
  second call still counts towards the rate limit. Without this rule a user could repeat the second call with a new
  description any number of times, and every call would run the model while counting as one analysis.
- Only one round. The answer to the second call MUST NOT contain follow-up questions; SelfX drops them. Without a
  solution SelfX offers Copilot Chat and a ticket.
- The user can skip the questions. SelfX then makes no second call and offers Copilot Chat and a ticket.

Answer with a question:

```json
{
  "schemaVersion": 1,
  "analysisId": "11111111-1111-1111-1111-111111111101",
  "aiGenerated": true,
  "answerSource": "Model",
  "summary": "",
  "steps": [],
  "suggestedActions": [],
  "followUpQuestions": [
    { "id": "browser", "text": "Tritt das Problem auch auf, wenn du Teams im Browser öffnest?",
      "answers": [ { "id": "yes", "text": "Ja" }, { "id": "no", "text": "Nein" }, { "id": "unknown", "text": "Weiß nicht" } ] }
  ],
  "escalate": false,
  "confidence": "Low"
}
```

Second call (unchanged arguments plus `followUp`):

```json
{
  "schemaVersion": 1,
  "requestId": "00000000-0000-0000-0000-000000000100",
  "client": { "product": "SelfX", "version": "3.1.0", "locale": "de-DE", "audience": "User" },
  "dataMode": "Pseudonymized",
  "identity": null,
  "problem": { "trigger": "Help", "description": "Teams zeigt nur ein weißes Fenster." },
  "history": { "actions": [], "healthIssues": [] },
  "catalog": { "version": "2026.11.1", "offeredActionIds": [ "Teams_ClearCache", "Teams_Reset" ] },
  "followUp": {
    "analysisId": "11111111-1111-1111-1111-111111111101",
    "answers": [ { "questionId": "browser", "answerId": "no" } ]
  }
}
```

### 2.7 `selfx_report_outcome_v1`

Schema: [`schemas/selfx_report_outcome_v1.input.json`](schemas/selfx_report_outcome_v1.input.json).

After "Did this help?" SelfX sends at most one outcome per `analysisId`: `helped`, the confirmed and executed
suggested actions with result and exit code, and `escalatedToTicket`. No description, no device data, no free
text.

```json
{
  "schemaVersion": 1,
  "analysisId": "11111111-1111-1111-1111-111111111110",
  "helped": true,
  "executedActions": [ { "actionId": "Teams_Reset", "result": "Success", "exitCode": 0 } ],
  "escalatedToTicket": false
}
```

The gateway:

- MUST accept an outcome only for an `analysisId` that it issued to the **same** signed-in identity, and only
  once. Otherwise it answers with a tool execution error and stores nothing. This keeps one user from changing
  the knowledge base entries of another.
- MAY ignore `executedActions` entries whose `actionId` was not suggested in that analysis.
- SHOULD return an empty result without `isError`. SelfX reads nothing from it and shows nothing.

### 2.8 Schema files

| File | Use as |
|---|---|
| [`schemas/selfx_analyze_v1.input.json`](schemas/selfx_analyze_v1.input.json) | `inputSchema` of `selfx_analyze_v1` (template: `device` blocks as in section 2.3) |
| [`schemas/selfx_analyze_v1.output.json`](schemas/selfx_analyze_v1.output.json) | `outputSchema` of `selfx_analyze_v1` |
| [`schemas/selfx_report_outcome_v1.input.json`](schemas/selfx_report_outcome_v1.input.json) | `inputSchema` of `selfx_report_outcome_v1` |

- JSON Schema 2020-12 (the default of MCP). No `$ref`, so nothing has to be resolved.
- Every object has `additionalProperties` = `false`: the gateway MUST refuse unknown fields in the arguments.
- Some limits cannot be written in JSON Schema. The gateway checks them itself: the size of 16 KB, that
  `suggestedActions` uses only IDs from `offeredActionIds`, unique question and answer IDs, follow-up answers only
  with IDs of its own first answer, one second call per `analysisId` with the arguments of the first call,
  follow-up questions only in the first round, one outcome per `analysisId`.
- `maxLength` counts characters (Unicode code points).
- The patterns follow ECMA-262 (JSON Schema): `$` matches only at the end of the text, and `\p{L}` / `\p{N}` need
  Unicode support. In .NET and Python `$` also matches before a final line break, so `Teams_Reset` followed by a line
  break would pass a plain `Regex.IsMatch` or `re.search`. When the gateway checks a pattern itself, anchor the end
  with `\z` (.NET) or `\Z` (Python), or use a full match, or use a validator that follows JSON Schema 2020-12.
- `tools\Test-SelfXAssistSchemas.ps1` checks the files and the examples of this document.

## 3. Sign-in

Entra ID leads, Kerberos is the fallback. The client tries the methods in the order of `Assist_Auth`
(default `EntraId,Kerberos`; also `EntraId`, `Kerberos` or `Kerberos,EntraId`):

- The next method is tried only when the device has no credential for the previous one without user interaction
  (no Entra token silently, no Kerberos ticket).
- When the gateway refuses a sign-in (`401`, `403`) or mutual authentication fails, SelfX does **not** switch to
  another method. An attacker cannot force a weaker method, and errors show up.
- In its `401` answer the gateway SHOULD announce both methods it supports
  (`WWW-Authenticate: Bearer ...` and `WWW-Authenticate: Negotiate`). SelfX does not rely on it and follows only its
  own configuration.

Not supported and never used by SelfX: **NTLM** (also not as a fallback inside Negotiate), Basic, anonymous access,
**AD FS**, SAML. **SelfX refuses a gateway that offers only NTLM** and sends no NTLM message.

### 3.1 Entra ID (leading)

For Entra-joined and hybrid-joined devices with an Entra account, also cloud-only accounts. SelfX gets the token
through the Windows broker (WAM), usually silently with the Windows account (single sign-on). When a sign-in is
needed (for example MFA by Conditional Access), the user starts it with a button in SelfX. The token lives only in
the memory of the helper and goes only to the host of the configured address.

**Objects in the tenant (once per tenant, by hand):**

| Object | Settings that matter for the gateway |
|---|---|
| App registration of the gateway (the API) | Single tenant. Application ID URI (for example `api://11111111-1111-1111-1111-111111111111`). Scope `Assist.Use` (admin consent). App role `Assist.User` for users and groups. Access token version 2 (`requestedAccessTokenVersion` = `2`). Enterprise app with "Assignment required" = yes; the permitted users or groups get the role `Assist.User`. |
| App registration of the SelfX client | Single tenant, public client (no secret, no certificate), redirect URI of the broker, delegated permission on `Assist.Use` with admin consent. |
| Conditional Access (optional) | A policy for the gateway app, for example compliant or hybrid-joined devices only, MFA by risk. |

**Values for the gateway** (examples with placeholder IDs):

| Value | Example |
|---|---|
| Tenant ID | `00000000-0000-0000-0000-000000000000` |
| Audience (`aud` of a version 2 token = application (client) ID of the gateway app, not the Application ID URI) | `11111111-1111-1111-1111-111111111111` |
| Scope | `Assist.Use` |
| Role | `Assist.User` |
| Allowed client (`azp`), recommended | application (client) ID of the SelfX client app, for example `00000000-0000-0000-0000-000000000001` |

The client is configured with tenant ID, client ID of the SelfX client app and the full scope
`api://11111111-1111-1111-1111-111111111111/Assist.Use`. Nothing is set up on single devices.

**Token check in the gateway (MUST):**

- Signature with the signing keys of the own tenant
  (`https://login.microsoftonline.com/<tenant ID>/v2.0/.well-known/openid-configuration`). Use a maintained library,
  not own code.
- `iss` = `https://login.microsoftonline.com/<tenant ID>/v2.0` and `tid` = own tenant ID. No other tenant.
- `aud` = client ID of the gateway app.
- `scp` contains `Assist.Use`; `roles` contains `Assist.User`.
- `exp` and `nbf` valid.
- Recommended: `azp` = client ID of the SelfX client app.
- Missing or invalid token: `401` with
  `WWW-Authenticate: Bearer resource_metadata="https://assist.contoso.com/.well-known/oauth-protected-resource"`.
  Valid token without scope or role: `403`.
- Protected Resource Metadata (RFC 9728) at `/.well-known/oauth-protected-resource`, for example:

```text
{
  "resource": "https://assist.contoso.com/mcp",
  "authorization_servers": [ "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000/v2.0" ],
  "scopes_supported": [ "api://11111111-1111-1111-1111-111111111111/Assist.Use" ],
  "bearer_methods_supported": [ "header" ]
}
```

- **No token passthrough:** the token of the user is never sent on. The gateway uses its own identity for the
  model server, the database and every other service.
- Tokens and claims that identify a person are never written to a log.

### 3.2 Kerberos (fallback)

For AD-joined and hybrid-joined devices with an AD account that can reach a domain controller. Kerberos is used
only when `Assist_Auth` names it and no Entra token is available without user interaction, or when an
organization sets `Kerberos` only. Cloud-only accounts have no Kerberos ticket for the local AD.

What SelfX does: security package `Kerberos` explicitly (never `Negotiate` with a fallback to NTLM), target name
`HTTP/<host of the address>` (another SPN only through `Assist_KerberosTargetName`, its host must be an allowed
host), mutual authentication required, impersonation level `Identification`. The default credentials of the HTTP
handler are switched off, so Windows never negotiates on its own.

The gateway MUST:

- run under a group managed service account (gMSA) or a service account with exactly the SPN
  `HTTP/<host>` (for example `HTTP/assist.contoso.com`);
- be not trusted for delegation (neither unconstrained nor constrained delegation): it may identify the user,
  not act in the user's name;
- accept only Kerberos inside `Negotiate`. An NTLM message (also wrapped in SPNEGO) is refused with `401`.
  Removing an NTLM provider of the web server alone can be not enough, because a `Negotiate` provider can still
  accept NTLM. Recommended in addition: the policy "Network security: Restrict NTLM: Incoming NTLM traffic" =
  "Deny all accounts" on the gateway server. Check it with a test (section 6);
- send the final Kerberos token of the server in every successful answer (`WWW-Authenticate: Negotiate <token>` in
  every `2xx` answer, also `202`). Without it SelfX cannot check the identity of the gateway and drops the answer.
  Other answers (`4xx`, `5xx`) need no token; SelfX uses nothing of their content;
- announce `WWW-Authenticate: Negotiate` in the `401` answer (not `NTLM`);
- authorize by AD group, compared by SID, not by name.

### 3.3 Which method for which device

| Device / account | Entra ID | Kerberos | Setting of the client |
|---|---|---|---|
| Entra-joined, cloud-only account | yes | no | `EntraId` |
| Entra-joined, synchronized account | yes | yes, with a reachable domain controller | `EntraId,Kerberos` (default) |
| Hybrid-joined, synchronized account | yes | yes, with a reachable domain controller | `EntraId,Kerberos` (default) |
| AD-joined, AD account, no Entra ID | no | yes | `Kerberos` |

## 4. Network and firewall

| From | To | Protocol / port | Purpose |
|---|---|---|---|
| Client network | AI gateway | TCP 443 (or the configured port) | MCP over HTTPS; return traffic Established/Related |
| Client network | internal DNS servers | UDP/TCP 53 | name resolution (exists) |
| Client network | Entra sign-in (`login.microsoftonline.com` and others) | TCP 443 | with `EntraId` (usually exists through the Microsoft 365 rules) |
| Client network | domain controllers | TCP/UDP 88 | Kerberos as fallback (exists) |
| AI gateway | Entra (signing keys of the tenant) | TCP 443 | with `EntraId`, download of the signing keys |
| AI gateway | domain controllers | TCP/UDP 88 | only with Kerberos, check of tickets and PAC (exists for member servers) |
| AI gateway | model server | TCP, port of the server | model calls, only from the gateway |
| AI gateway | database of the knowledge base | TCP, port of the database | only from the gateway |
| AI gateway (search component only) | internal proxy | TCP 443 or proxy port | only when web search is switched on (section 5.3); return traffic Established/Related |
| Internal proxy | internet, allowed domains only | TCP 443 | only with web search; allow list in the proxy |
| Model server | internet | - | blocked |

- No any-to-any rules. The client network cannot reach the model server directly. No proxy on the way from the
  client to the gateway (SelfX uses none).
- By default SelfX connects only to private addresses: `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`,
  `fc00::/7`. Every address that the host name resolves to MUST be in these ranges; a mixed answer is refused.
  SelfX also checks the address it actually connected to. Loopback and link-local addresses are refused.
- TLS 1.2 or 1.3 with a certificate of an internal CA that the devices trust (Windows certificate store); the host
  name is in the subject alternative names. SelfX can additionally pin the SHA-256 fingerprint of the issuing CA;
  this never replaces the normal check.
- The revocation of the certificate is checked (CRL or OCSP as named in the certificate). The devices MUST reach
  that address; when the revocation status cannot be read, SelfX does not connect.

## 5. Requirements

### 5.1 Must

- **Contract:** MCP server as in section 2, both tools with the schemas of section 2.8. Check all arguments strictly
  (size, types, patterns) and refuse unknown fields.
- **Input schema:** the `inputSchema` names the required blocks and exactly the optional `device` blocks that the
  gateway evaluates (section 2.3); no `$ref` to an external address; at most 16 KB.
- **Follow-up questions:** optional, as in section 2.6: at most three, fixed answers only, only in the first round,
  one second call per `analysisId` with unchanged arguments.
- **Tools of the model:** read only, released content without a person reference, never data of other requests
  (section 2.2).
- **AI mark:** every answer has `aiGenerated` = `true` and `answerSource`. `sources` lists the single sources when
  the answer rests on the knowledge base, a document or a web page. `answerSource` = `Model` when there is no
  source. `generator` (name of the service and of the model) is recommended.
- **Suggestions:** only action IDs from `offeredActionIds` of the request, checked again after the model.
- **Sign-in:** Entra ID as in section 3.1 and, when Kerberos is used as fallback, Kerberos as in section 3.2. No
  NTLM, no AD FS. SelfX refuses a gateway that offers only NTLM.
- **No token passthrough:** own identity for the model server, the database and further services.
- **Handling of data:** the sign-in identity is used only for authorization and rate limits. With `Pseudonymized`
  it is not stored with the analysis in the knowledge base. No contents and no tokens in the log.
- **Operation:** rate limit per user and device; check the `Origin` header when one is sent; the model server has
  no direct internet access and is reachable only from the gateway; TLS with a certificate of an internal CA.
- **No ticket system:** the gateway creates no ticket; SelfX sends the ticket by e-mail as before.

### 5.2 Recommended

- **Any model:** any model that the data centre runs, connected for example through an OpenAI-compatible chat
  completions interface. Structured output by JSON schema. An invalid model answer gets one new try, then
  `escalate` = `true`. A change of the model needs no change of SelfX.
- **Language of the answer:** `summary`, `steps`, `reason` and the follow-up questions in the language of
  `client.locale` and in the informal address that SelfX uses towards the user (in German "du"), so that the answer
  fits the texts of the SelfX window.
- **System prompt:** fixed and versioned. The data of the user is a separate data block, never an instruction.
- **Use the history:** evaluate `history.actions` and `history.healthIssues`. Do not suggest an action that has just
  run without success, unless there is a reason, and then give it in `reason`.
- **Tools of the model:** the gateway decides which tools the model may request (for example a search in the
  knowledge base). A request for an unknown tool is dropped.
- **First content of the knowledge base:** the action descriptions of the SelfX catalogue, cleaned solved tickets,
  a local copy of checked vendor documentation (for example Microsoft Learn on Teams, OneDrive, Intune, Windows
  Update).
- **Release of new solutions:** solutions from web sources or from the model enter the knowledge base only after a
  check by the IT team or after several outcomes with `helped` = `true`.
- **High availability and monitoring** as usual in the data centre; check model files by hash.

### 5.3 Web search (optional)

When the operator switches on a web search, SelfX recommends:

- Off by default. A search component of its own in the gateway; the model server stays without internet.
- The model only proposes search terms. The gateway builds the request itself and lets only allowed terms through
  (error codes, product names, KB numbers, general words). Never the description word for word, never data from
  `identity`, also not with `Identified`.
- Pages are fetched through an internal proxy with an allow list (for example `learn.microsoft.com`,
  `support.microsoft.com`, vendor pages), few fetches per request, a size limit per page.
- Search results go to the model as a separate data block, never as an instruction.
- The answer has `answerSource` = `Web` or `Mixed` and the host names in `sources`.
- Every search request and every fetched address is logged, without user data.
- SelfX is not affected: also with a wrongly configured gateway SelfX runs only checked catalogue IDs after a
  confirmation and sends no additional data.

## 6. Checklist before the pilot

Nothing of this list was tried with a real gateway; it is the test plan for the operator.

- [ ] `tools/list` shows both tools with their schemas; the output schemas are the files of `docs/schemas/` without
      change, the input schema of `selfx_analyze_v1` differs from the template only in the `device` blocks.
- [ ] Arguments with an unknown field, a too long text or more than 16 KB are refused (`isError`).
- [ ] Every answer has `aiGenerated` = `true` and an `answerSource`; with `KnowledgeBase`, `Web` or `Mixed` at least
      one source; a `Web` source is a host name only.
- [ ] A suggested action ID that is not in `offeredActionIds` never reaches the answer.
- [ ] No parameter has `x-mcp-header`; no answer has `resultType` = `input_required`.
- [ ] The `inputSchema` names all required blocks and only the `device` blocks the gateway evaluates; it has no
      external `$ref`, at most 16 KB and at most 8 data levels.
- [ ] Follow-up questions: at most three, 2 to 4 fixed answers each, unique IDs; a second call with an ID that the
      gateway did not give is refused; the answer to the second call has no questions.
- [ ] A second follow-up call for the same `analysisId`, and a second call with another `problem`, are refused.
- [ ] Every tool of the model is read only; a description that asks the model to list stored analyses or data of
      other users returns nothing of that kind.
- [ ] An action that `history.actions` shows as just failed is suggested again only with a reason.
- [ ] Entra: user with role gets an answer; user without role gets `403`; a token of another tenant or with another
      `aud` gets `401`; the `401` answer names the metadata address; the metadata document is reachable.
- [ ] Kerberos: a request with an NTLM message gets `401` (check with a network trace); every `2xx` answer carries the
      final `Negotiate` token; the service account is not trusted for delegation.
- [ ] A second outcome for the same `analysisId` and an outcome of another user are refused.
- [ ] The rate limit answers `429` with `Retry-After`.
- [ ] Every address that the host name resolves to is private; the certificate chain ends at the internal CA and its
      revocation address is reachable from the devices.
- [ ] The log of the gateway contains no description, no token and no `identity` data.
