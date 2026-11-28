# Anforderungen an das KI-Gateway der On-Premises-KI-Schnittstelle

[English](../Assist-Gateway-Requirements.md) | **Deutsch**

SelfX liefert nur den Client; das Gateway baut und betreibt das Rechenzentrum. Dieses Dokument beschreibt, was ein
Gateway leisten muss, damit SelfX es nutzen kann, und was SelfX dem Betreiber empfiehlt. Es richtet sich an das
Team, das das Gateway baut und betreibt. SelfX enthält kein Gateway und keine Referenzumsetzung.

Die Client-Seite der Schnittstelle (der Helfer `SelfX.Assist.exe`, seine Einstellungen in `Assist_Config.xml` und
der Dialog im Fenster) ist noch in keinem Release enthalten. Dieses Dokument und die JSON-Schemas unten sind der
Vertrag, nach dem der Client gebaut wird.

Die englische Fassung ist führend. **MUSS**, **DARF NICHT**, **SOLLTE** und **KANN** werden wie in RFC 2119
verwendet (MUST, MUST NOT, SHOULD, MAY).

## Inhalt

1. [Überblick](#1-überblick)
2. [Vertrag](#2-vertrag)
3. [Anmeldung](#3-anmeldung)
4. [Netzwerk und Firewall](#4-netzwerk-und-firewall)
5. [Anforderungen](#5-anforderungen)
6. [Prüfliste vor dem Pilot](#6-prüfliste-vor-dem-pilot)

## 1. Überblick

```
Windows 11, angemeldeter Nutzer                Rechenzentrum
+---------------------------+                  +--------------------------------------------+
| SelfX-Fenster             |                  | KI-Gateway = MCP-Server (Streamable HTTP)  |
|  baut die Anfrage,        |   HTTPS          |  Werkzeuge: selfx_analyze_v1,              |
|  zeigt sie, sendet per    |   Entra-Token    |             selfx_report_outcome_v1        |
|  Klick                    |   (Fallback      |  prüft Anmeldung, Eingaben, fester         |
|        |                  |    Kerberos)     |  Systemprompt                              |
|        v                  |                  |        |                    |              |
| SelfX.Assist.exe          | ---------------> |        v                    v              |
|  MCP-Client, nur private  | <--------------- | Modell-Server          Wissensdatenbank    |
|  Adressen                 |   Antwort mit    | (beliebiges Modell)    (Analysen,          |
+---------------------------+   KI-Kennzeichen |                        Rückmeldungen)      |
 Der SelfX-Dienst (SYSTEM)      und Quellen    | optional: Websuche über einen Proxy        |
 ist nicht beteiligt.                          +--------------------------------------------+
```

- SelfX spricht mit dem Gateway **nur MCP**, nie direkt mit einem Modell. Welches Modell das Gateway nutzt, wie es
  eine Antwort findet und welche Werkzeuge das Modell im Gateway bekommt, entscheidet der Betreiber. SelfX kennt
  kein Modell und setzt keines voraus.
- Auf dem Gerät läuft alles im Kontext des angemeldeten Nutzers. Der SelfX-Dienst (SYSTEM) ist nicht beteiligt.
- Das Modell führt nie etwas auf dem Gerät aus. Es kann nur IDs von SelfX-Aktionen vorschlagen. SelfX prüft jede ID
  gegen den eigenen, signierten Katalog, und der Nutzer bestätigt jede Aktion im normalen Bestätigungsdialog.
- SelfX vertraut dem Gateway nur so weit wie nötig: Es prüft jede Antwort erneut (Abschnitt 2.3) und zeigt sie nur
  als Text.
- Das Ticket bleibt bei SelfX (per Mail wie heute). Das Gateway legt kein Ticket an.

## 2. Vertrag

### 2.1 Protokoll

| Punkt | Anforderung |
|---|---|
| Protokoll | MCP, Revision **2026-07-28**, Transport **Streamable HTTP**. Die Revision ist zustandslos: kein `initialize`, keine `Mcp-Session-Id`. Das Gateway DARF eine Sitzungs- oder Anfrage-ID NICHT als Anmeldung werten. |
| Adresse | Eine HTTPS-Adresse (zum Beispiel `https://assist.contoso.com/mcp`). Der Host ist ein DNS-Name, keine IP-Adresse. Port 443 oder 1024-65535. Keine Abfrage, kein Fragment, keine Zugangsdaten in der Adresse. |
| Weiterleitungen | SelfX folgt keiner Weiterleitung. Das Gateway MUSS unter der eingestellten Adresse antworten. |
| Werkzeuge | Genau `selfx_analyze_v1` und `selfx_report_outcome_v1`, mit `inputSchema` und `outputSchema` aus `docs/schemas/` (Abschnitt 2.5). Das Gateway KANN weitere Werkzeuge anbieten; SelfX ruft sie nie auf. |
| `tools/list` | SOLLTE beide Werkzeuge mit ihren Schemas liefern. SelfX nutzt es höchstens, um zu prüfen, dass beide vorhanden sind. |
| Client-Fähigkeiten | SelfX meldet keine an. Das Gateway DARF NICHT auf Sampling, Roots, Elicitation, Logging oder Abos angewiesen sein. |
| Zwischenergebnisse | Das Gateway DARF auf `tools/call` NICHT mit `resultType` = `input_required` antworten. SelfX wertet das als ungültige Antwort. |
| Anfragen des Servers | SelfX lehnt Anfragen des Servers ab und ignoriert Benachrichtigungen. |
| `x-mcp-header` | DARF an keinem Parameter verwendet werden. Ein Client, der einen solchen Parameter spiegelt, würde Gerätedaten in einen HTTP-Header schreiben, den Proxys sehen können. |
| Ergebnis | `resultType` = `complete` mit `structuredContent`, das zum `outputSchema` passt. Dasselbe JSON SOLLTE zusätzlich als ein `text`-Block zurückkommen (wie die MCP-Spezifikation empfiehlt). |
| Fehler | Ungültige Eingabe: ein Ausführungsfehler des Werkzeugs (`isError` = `true`) mit kurzem Text ohne Eingabedaten, Pfade, Hostnamen oder Stack-Traces. SelfX zeigt dem Nutzer eine allgemeine Meldung und nicht den Text. |
| Größe | Argumente höchstens 16 KB (UTF-8-JSON). Das ganze Ergebnis SOLLTE unter 32 KB bleiben. |
| Zeit | SelfX wartet standardmäßig 60 Sekunden (einstellbar 10-180). Mit Websuche im Gateway mit 90-120 Sekunden planen. |
| Drosselung | Je Nutzer und Gerät. Ist die Grenze erreicht, SOLLTE das Gateway mit HTTP `429` und `Retry-After` antworten. SelfX begrenzt die Anfragen je Nutzer und Stunde zusätzlich auf dem Gerät. |
| Versionen | Der Werkzeugname trägt die Version (`_v1`). Ein geändertes Schema bekommt einen neuen Werkzeugnamen (`_v2`). SelfX ruft nur die Version, die es kennt. |

### 2.2 `selfx_analyze_v1`: Argumente

Schema: [`schemas/selfx_analyze_v1.input.json`](../schemas/selfx_analyze_v1.input.json).

| Feld | Inhalt |
|---|---|
| `schemaVersion` | Immer `1`. |
| `requestId` | Zufällige GUID dieser Anfrage. |
| `client` | `product` (`SelfX`), `version`, `locale` (Sprache der Antwort, zum Beispiel `de-DE`), `audience` (`User` = Person ohne IT-Kenntnisse, `Admin` = IT-Personal). |
| `dataMode` | `Pseudonymized` (Standard) oder `Identified`; der für diese Anfrage tatsächlich verwendete Modus. Bei `Identified` kann ein Nutzer eine einzelne Anfrage auf `Pseudonymized` herabsetzen, nie umgekehrt. |
| `identity` | `null` bei `Pseudonymized`. Bei `Identified` nur die Felder, die der Administrator ausgewählt hat: `computerName`, `userPrincipalName`, `entraDeviceId`, `intuneDeviceId`, `serialNumber`, `networkAddresses`, `proxyAddress`. |
| `problem` | `trigger` (`Help`, `FailedAction`, `HealthCard`), `failedActionId` (Pflicht bei `FailedAction`), `description` (Text des Nutzers, höchstens 2000 Zeichen, von SelfX bereinigt). |
| `device` | Angaben aus einer festen Liste: Windows-Ausgabe, Version und Build; Betriebszeit; Laufwerke; Zeilen des Gerätestatus; Defender, BitLocker, Firewall, Secure Boot, TPM; ausstehende Updates; Neustart ausstehend; Firmen-Apps mit Fehlercode; Netzwerk (Verbindung, VPN, Proxy-Art, Messwerte als „Target 1“ …). Jedes Feld ist optional. |
| `history` | Die letzten fünf SelfX-Aktionen der Sitzung (ID, Ergebnis, Exitcode). |
| `catalog` | `version` des Aktionskatalogs und `offeredActionIds`: die Aktionen, die dieser Nutzer auf diesem Gerät starten kann (höchstens 100). |

Was SelfX vor dem Senden tut (in beiden Datenmodi): Es entfernt Geheimnisse (Token, `password=`, PEM-Blöcke, lange
Base64- und Hex-Folgen, Verbindungszeichenfolgen), Steuerzeichen und zu lange Texte. Bei `Pseudonymized` ersetzt
es Namen, UPN, IP- und MAC-Adressen, GUIDs, Hostnamen und Nutzerpfade. Der Nutzer sieht die Anfrage vor dem Senden
und sendet sie per Klick. Die Pseudonymisierung per Muster ist nicht vollständig: Ein Freitext kann trotzdem einen
Namen enthalten.

Beispiel (`Pseudonymized`):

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
  "history": [ { "actionId": "Teams_ClearCache", "result": "Failed", "exitCode": 1 } ],
  "catalog": { "version": "2026.11.1", "offeredActionIds": [ "Teams_ClearCache", "Teams_Reset", "Network_DnsFlush" ] }
}
```

Beispiel (`Identified` mit zwei Feldern):

```json
{
  "schemaVersion": 1,
  "requestId": "00000000-0000-0000-0000-000000000011",
  "client": { "product": "SelfX", "version": "3.1.0", "locale": "en-US", "audience": "User" },
  "dataMode": "Identified",
  "identity": { "computerName": "PC-0001", "userPrincipalName": "user1@contoso.com" },
  "problem": { "trigger": "Help", "description": "OneDrive does not sync since this morning." },
  "device": { "windows": { "edition": "Enterprise", "version": "25H2", "build": "26200.1234" } },
  "history": [],
  "catalog": { "version": "2026.11.1", "offeredActionIds": [ "OneDrive_Restart" ] }
}
```

### 2.3 `selfx_analyze_v1`: Ergebnis

Schema: [`schemas/selfx_analyze_v1.output.json`](../schemas/selfx_analyze_v1.output.json).

| Feld | Pflicht | Inhalt |
|---|---|---|
| `schemaVersion` | ja | Immer `1`. |
| `analysisId` | ja | GUID, die das Gateway erzeugt. SelfX schickt sie mit der Rückmeldung zurück. |
| `aiGenerated` | ja | Immer `true`: maschinenlesbares Kennzeichen, dass ein KI-System die Antwort erstellt hat. |
| `answerSource` | ja | `KnowledgeBase`, `Web`, `Mixed` oder `Model`. `Model`, wenn die Antwort auf keiner Quelle beruht. |
| `generator` | nein | `service` (höchstens 40 Zeichen) und `model` (höchstens 60 Zeichen): Name des Dienstes und des Modells. Empfohlen. |
| `summary` | ja | Erklärung in einfacher Sprache, höchstens 600 Zeichen, in der Sprache von `client.locale`. |
| `steps` | nein | Höchstens 5 Schritte, je höchstens 200 Zeichen. |
| `suggestedActions` | nein | Höchstens 3 Einträge `actionId` (aus `offeredActionIds` der Anfrage) und `reason` (höchstens 200 Zeichen). |
| `sources` | bei `KnowledgeBase`, `Web`, `Mixed` | Höchstens 5 Einträge `kind` (`KnowledgeBase`, `Document`, `Web`), `title` (höchstens 120 Zeichen), `reference`. |
| `escalate` | nein | `true`, wenn das Gateway ein Ticket empfiehlt. |
| `ticketHint` | nein | Kurzer Text für das Ticket, höchstens 500 Zeichen. |
| `confidence` | nein | `Low`, `Medium` oder `High`. |

Muster (gleich im Schema und in der Prüfung von SelfX):

| Feld | Muster |
|---|---|
| `actionId` | `^[A-Za-z0-9_.-]{1,64}$` |
| `reference` bei `KnowledgeBase` oder `Document` | `^[A-Za-z0-9_.-]{1,32}$` |
| `reference` bei `Web` (nur Hostname: kein Schema, kein Pfad, kein Port, keine Zugangsdaten) | `^(?=.{1,253}$)[a-z0-9-]{1,63}(\.[a-z0-9-]{1,63})+$` |
| `generator.service`, `generator.model` | `^[\p{L}\p{N} ._:/()-]{1,60}$` |
| alle Texte | keine Steuerzeichen (C0, DEL, C1), keine Zeilen- oder Absatztrenner, keine Zeichen, die die Leserichtung ändern (Marken, Einbettungen, Überschreibungen, Isolierungen) |

Beispiel:

```json
{
  "schemaVersion": 1,
  "analysisId": "11111111-1111-1111-1111-111111111110",
  "aiGenerated": true,
  "answerSource": "Mixed",
  "generator": { "service": "AI Gateway Contoso", "model": "example-model" },
  "summary": "Teams lädt seine Oberfläche nicht. Wahrscheinlich ist das App-Paket beschädigt.",
  "steps": [ "Schließe Teams vollständig.", "Starte in SelfX die Aktion zum Zurücksetzen von Teams." ],
  "suggestedActions": [ { "actionId": "Teams_Reset", "reason": "Setzt das Teams-Paket zurück, Chats bleiben erhalten." } ],
  "sources": [
    { "kind": "KnowledgeBase", "title": "Teams-Oberfläche bleibt weiß", "reference": "KB-0123" },
    { "kind": "Web", "title": "Microsoft Teams zurücksetzen", "reference": "learn.microsoft.com" }
  ],
  "escalate": false,
  "ticketHint": "Teams-Oberfläche bleibt weiß, Cache-Leeren ohne Erfolg.",
  "confidence": "Medium"
}
```

`example-model` ist ein Platzhalter. Tragen Sie den Namen des Modells ein, das das Rechenzentrum betreibt.

Was SelfX mit dem Ergebnis tut, egal was das Gateway sendet:

- Ohne `aiGenerated` = `true`, ohne gültiges `structuredContent` oder mit einer anderen `schemaVersion` wird die
  Antwort verworfen, und der Nutzer bekommt eine allgemeine Meldung.
- Ein unbekannter Wert in `answerSource` zählt als `Model`. `KnowledgeBase`, `Web` oder `Mixed` ohne gültige Quelle
  zählt ebenfalls als `Model`; der Nutzer sieht dann, dass es für die Antwort keinen Beleg gibt.
- Ungültige Einträge in `sources` und ein ungültiger `generator` werden verworfen. Unbekannte Felder werden
  verworfen, Steuerzeichen entfernt, zu lange Texte gekürzt.
- Ein Vorschlag erscheint nur, wenn seine ID in `offeredActionIds` der Anfrage **und** im lokalen Katalog steht.
  Seine Beschriftung kommt aus dem lokalen Katalog, nie vom Gateway. Ein Klick öffnet den normalen
  Bestätigungsdialog.
- Jede Antwort erscheint mit der festen Kennzeichnung „KI-generierte Antwort“ und der Zeile zur Quelle. Diese Texte
  lassen sich über die Konfiguration weder abschalten noch ersetzen.
- Alles erscheint als reiner Text: keine Links, keine Auszeichnung, nichts Anklickbares in den Quellen.

### 2.4 `selfx_report_outcome_v1`

Schema: [`schemas/selfx_report_outcome_v1.input.json`](../schemas/selfx_report_outcome_v1.input.json).

Nach „Hat das geholfen?“ sendet SelfX höchstens eine Rückmeldung je `analysisId`: `helped`, die bestätigten und
ausgeführten Vorschläge mit Ergebnis und Exitcode und `escalatedToTicket`. Keine Beschreibung, keine Gerätedaten,
kein Freitext.

```json
{
  "schemaVersion": 1,
  "analysisId": "11111111-1111-1111-1111-111111111110",
  "helped": true,
  "executedActions": [ { "actionId": "Teams_Reset", "result": "Success", "exitCode": 0 } ],
  "escalatedToTicket": false
}
```

Das Gateway:

- MUSS eine Rückmeldung nur zu einer `analysisId` annehmen, die es **derselben** angemeldeten Identität ausgestellt
  hat, und nur einmal. Sonst antwortet es mit einem Ausführungsfehler und speichert nichts. So kann kein Nutzer die
  Einträge eines anderen in der Wissensdatenbank verändern.
- KANN Einträge in `executedActions` ignorieren, deren `actionId` in dieser Analyse nicht vorgeschlagen wurde.
- SOLLTE ein leeres Ergebnis ohne `isError` liefern. SelfX liest nichts daraus und zeigt nichts an.

### 2.5 Schemadateien

| Datei | Verwenden als |
|---|---|
| [`schemas/selfx_analyze_v1.input.json`](../schemas/selfx_analyze_v1.input.json) | `inputSchema` von `selfx_analyze_v1` |
| [`schemas/selfx_analyze_v1.output.json`](../schemas/selfx_analyze_v1.output.json) | `outputSchema` von `selfx_analyze_v1` |
| [`schemas/selfx_report_outcome_v1.input.json`](../schemas/selfx_report_outcome_v1.input.json) | `inputSchema` von `selfx_report_outcome_v1` |

- JSON Schema 2020-12 (der Standard von MCP). Kein `$ref`, es muss also nichts aufgelöst werden.
- Jedes Objekt hat `additionalProperties` = `false`: Das Gateway MUSS unbekannte Felder in den Argumenten ablehnen.
- Manche Grenzen lassen sich in JSON Schema nicht ausdrücken. Das Gateway prüft sie selbst: die Größe von 16 KB,
  dass `suggestedActions` nur IDs aus `offeredActionIds` nutzt, eine Rückmeldung je `analysisId`.
- `maxLength` zählt Zeichen (Unicode-Codepunkte).
- Die Muster folgen ECMA-262 (JSON Schema): `$` passt nur am Ende des Textes, und `\p{L}` / `\p{N}` brauchen
  Unicode-Unterstützung. In .NET und Python passt `$` auch vor einem letzten Zeilenumbruch, sodass `Teams_Reset` mit
  einem Zeilenumbruch dahinter ein einfaches `Regex.IsMatch` oder `re.search` bestehen würde. Prüft das Gateway ein
  Muster selbst, verankern Sie das Ende mit `\z` (.NET) bzw. `\Z` (Python), nutzen Sie einen vollständigen Abgleich
  oder einen Validator, der JSON Schema 2020-12 umsetzt.
- `tools\Test-SelfXAssistSchemas.ps1` prüft die Dateien und die Beispiele dieses Dokuments.

## 3. Anmeldung

Entra ID ist führend, Kerberos der Fallback. Der Client versucht die Verfahren in der Reihenfolge von `Assist_Auth`
(Standard `EntraId,Kerberos`; außerdem `EntraId`, `Kerberos` oder `Kerberos,EntraId`):

- Das nächste Verfahren kommt nur zum Zug, wenn das Gerät für das vorige ohne Zutun des Nutzers keine
  Anmeldeinformation hat (kein Entra-Token still, kein Kerberos-Ticket).
- Lehnt das Gateway eine Anmeldung ab (`401`, `403`) oder scheitert die gegenseitige Anmeldung, wechselt SelfX
  **nicht** zu einem anderen Verfahren. So kann ein Angreifer kein schwächeres Verfahren erzwingen, und Fehler
  fallen auf.
- In seiner `401`-Antwort SOLLTE das Gateway beide Verfahren ankündigen, die es unterstützt
  (`WWW-Authenticate: Bearer ...` und `WWW-Authenticate: Negotiate`). SelfX verlässt sich nicht darauf und folgt nur
  der eigenen Konfiguration.

Nicht unterstützt und von SelfX nie verwendet: **NTLM** (auch nicht als Rückfall innerhalb von Negotiate), Basic,
anonymer Zugriff, **AD FS**, SAML. **SelfX lehnt ein Gateway ab, das nur NTLM anbietet,** und sendet keine
NTLM-Nachricht.

### 3.1 Entra ID (führend)

Für Entra-joined und Hybrid-joined Geräte mit Entra-Konto, auch reine Cloud-Konten. SelfX holt das Token über den
Windows-Broker (WAM), meist still mit dem Windows-Konto (Single Sign-on). Ist eine Anmeldung nötig (zum Beispiel
MFA durch Conditional Access), startet der Nutzer sie mit einer Schaltfläche in SelfX. Das Token liegt nur im
Speicher des Helfers und geht nur an den Host der eingestellten Adresse.

**Objekte im Mandanten (einmal je Mandant, von Hand):**

| Objekt | Einstellungen, die für das Gateway zählen |
|---|---|
| App-Registrierung des Gateways (die API) | Nur dieser Mandant. Application-ID-URI (zum Beispiel `api://11111111-1111-1111-1111-111111111111`). Scope `Assist.Use` (Zustimmung durch Admins). App-Rolle `Assist.User` für Benutzer und Gruppen. Zugriffstoken-Version 2 (`requestedAccessTokenVersion` = `2`). Enterprise-App mit „Zuweisung erforderlich“ = Ja; die berechtigten Benutzer oder Gruppen bekommen die Rolle `Assist.User`. |
| App-Registrierung des SelfX-Clients | Nur dieser Mandant, öffentlicher Client (kein Secret, kein Zertifikat), Redirect-URI des Brokers, delegierte Berechtigung auf `Assist.Use` mit Admin-Zustimmung. |
| Conditional Access (optional) | Eine Richtlinie für die Gateway-App, zum Beispiel nur konforme oder Hybrid-joined Geräte, MFA nach Risiko. |

**Werte für das Gateway** (Beispiele mit Platzhalter-IDs):

| Wert | Beispiel |
|---|---|
| Mandanten-ID | `00000000-0000-0000-0000-000000000000` |
| Audience (`aud` eines Tokens der Version 2 = Anwendungs-ID (Client-ID) der Gateway-App, nicht die Application-ID-URI) | `11111111-1111-1111-1111-111111111111` |
| Scope | `Assist.Use` |
| Rolle | `Assist.User` |
| Erlaubter Client (`azp`), empfohlen | Anwendungs-ID (Client-ID) der SelfX-Client-App, zum Beispiel `00000000-0000-0000-0000-000000000001` |

Im Client werden die Mandanten-ID, die Client-ID der SelfX-Client-App und der volle Scope
`api://11111111-1111-1111-1111-111111111111/Assist.Use` eingestellt. Auf einzelnen Geräten wird nichts eingerichtet.

**Prüfung des Tokens im Gateway (MUSS):**

- Signatur mit den Signaturschlüsseln des eigenen Mandanten
  (`https://login.microsoftonline.com/<Mandanten-ID>/v2.0/.well-known/openid-configuration`). Nutzen Sie eine
  gepflegte Bibliothek, keinen eigenen Code.
- `iss` = `https://login.microsoftonline.com/<Mandanten-ID>/v2.0` und `tid` = eigene Mandanten-ID. Kein anderer
  Mandant.
- `aud` = Client-ID der Gateway-App.
- `scp` enthält `Assist.Use`; `roles` enthält `Assist.User`.
- `exp` und `nbf` gültig.
- Empfohlen: `azp` = Client-ID der SelfX-Client-App.
- Fehlendes oder ungültiges Token: `401` mit
  `WWW-Authenticate: Bearer resource_metadata="https://assist.contoso.com/.well-known/oauth-protected-resource"`.
  Gültiges Token ohne Scope oder Rolle: `403`.
- Protected Resource Metadata (RFC 9728) unter `/.well-known/oauth-protected-resource`, zum Beispiel:

```text
{
  "resource": "https://assist.contoso.com/mcp",
  "authorization_servers": [ "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000/v2.0" ],
  "scopes_supported": [ "api://11111111-1111-1111-1111-111111111111/Assist.Use" ],
  "bearer_methods_supported": [ "header" ]
}
```

- **Kein Token Passthrough:** Das Token des Nutzers wird nie weitergegeben. Das Gateway nutzt für den Modell-Server,
  die Datenbank und jeden weiteren Dienst eine eigene Identität.
- Token und Claims, die eine Person erkennen lassen, kommen nie ins Protokoll.

### 3.2 Kerberos (Fallback)

Für AD-joined und Hybrid-joined Geräte mit AD-Konto, die einen Domänencontroller erreichen. Kerberos kommt nur zum
Zug, wenn `Assist_Auth` es nennt und ohne Zutun des Nutzers kein Entra-Token vorliegt, oder wenn eine Organisation
nur `Kerberos` einstellt. Reine Cloud-Konten haben kein Kerberos-Ticket für das lokale AD.

Was SelfX tut: Sicherheitspaket ausdrücklich `Kerberos` (nie `Negotiate` mit Rückfall auf NTLM), Zielname
`HTTP/<Host der Adresse>` (ein anderer SPN nur über `Assist_KerberosTargetName`, dessen Host ein erlaubter Host sein
muss), gegenseitige Anmeldung Pflicht, Impersonation-Stufe `Identification`. Die Standard-Anmeldedaten des
HTTP-Handlers sind abgeschaltet, damit Windows nie von sich aus verhandelt.

Das Gateway MUSS:

- unter einem gruppenverwalteten Dienstkonto (gMSA) oder einem Dienstkonto mit genau dem SPN `HTTP/<Host>` laufen
  (zum Beispiel `HTTP/assist.contoso.com`);
- ohne Delegierung eingerichtet sein (weder uneingeschränkte noch eingeschränkte Delegierung): Es darf den Nutzer
  erkennen, aber nicht in seinem Namen handeln;
- innerhalb von `Negotiate` nur Kerberos annehmen. Eine NTLM-Nachricht (auch in SPNEGO verpackt) wird mit `401`
  abgelehnt. Einen NTLM-Anbieter des Webservers zu entfernen, kann allein zu wenig sein, weil ein
  `Negotiate`-Anbieter NTLM trotzdem annehmen kann. Zusätzlich empfohlen: die Richtlinie „Netzwerksicherheit:
  NTLM einschränken: Eingehender NTLM-Datenverkehr“ = „Alle Konten verweigern“ auf dem Gateway-Server. Prüfen Sie
  das mit einem Test (Abschnitt 6);
- das letzte Kerberos-Token des Servers in der erfolgreichen Antwort mitsenden (`WWW-Authenticate: Negotiate <Token>`
  in der `200`-Antwort). Ohne dieses Token kann SelfX die Identität des Gateways nicht prüfen und verwirft die
  Antwort;
- in der `401`-Antwort `WWW-Authenticate: Negotiate` ankündigen (nicht `NTLM`);
- über eine AD-Gruppe berechtigen, verglichen per SID, nicht per Name.

### 3.3 Welches Verfahren für welches Gerät

| Gerät / Konto | Entra ID | Kerberos | Einstellung im Client |
|---|---|---|---|
| Entra-joined, reines Cloud-Konto | ja | nein | `EntraId` |
| Entra-joined, synchronisiertes Konto | ja | ja, bei erreichbarem Domänencontroller | `EntraId,Kerberos` (Standard) |
| Hybrid-joined, synchronisiertes Konto | ja | ja, bei erreichbarem Domänencontroller | `EntraId,Kerberos` (Standard) |
| AD-joined, AD-Konto, ohne Entra ID | nein | ja | `Kerberos` |

## 4. Netzwerk und Firewall

| Von | Nach | Protokoll / Port | Zweck |
|---|---|---|---|
| Client-Netz | KI-Gateway | TCP 443 (oder der eingestellte Port) | MCP über HTTPS; Rückkanal Established/Related |
| Client-Netz | interne DNS-Server | UDP/TCP 53 | Namensauflösung (besteht) |
| Client-Netz | Entra-Anmeldung (`login.microsoftonline.com` u. a.) | TCP 443 | bei `EntraId` (besteht meist über die Microsoft-365-Freigaben) |
| Client-Netz | Domänencontroller | TCP/UDP 88 | Kerberos als Fallback (besteht) |
| KI-Gateway | Entra (Signaturschlüssel des Mandanten) | TCP 443 | bei `EntraId`, Abruf der Signaturschlüssel |
| KI-Gateway | Domänencontroller | TCP/UDP 88 | nur bei Kerberos, Prüfung der Tickets und der PAC (besteht für Mitgliedsserver) |
| KI-Gateway | Modell-Server | TCP, Port des Servers | Modellaufrufe, nur vom Gateway |
| KI-Gateway | Datenbank der Wissensdatenbank | TCP, Port der Datenbank | nur vom Gateway |
| KI-Gateway (nur Such-Komponente) | interner Proxy | TCP 443 bzw. Proxy-Port | nur bei eingeschalteter Websuche (Abschnitt 5.3); Rückkanal Established/Related |
| Interner Proxy | Internet, nur erlaubte Domains | TCP 443 | nur bei Websuche; Allowlist im Proxy |
| Modell-Server | Internet | - | gesperrt |

- Keine Any-to-Any-Regeln. Das Client-Netz erreicht den Modell-Server nicht direkt. Kein Proxy auf dem Weg vom
  Client zum Gateway (SelfX nutzt keinen).
- Standardmäßig verbindet SelfX nur zu privaten Adressen: `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`,
  `fc00::/7`. Jede Adresse, auf die der Hostname auflöst, MUSS in diesen Bereichen liegen; eine gemischte Antwort
  wird abgelehnt. SelfX prüft auch die Adresse, mit der es tatsächlich verbunden ist. Loopback- und
  Link-Local-Adressen werden abgelehnt.
- TLS 1.2 oder 1.3 mit einem Zertifikat einer internen CA, der die Geräte vertrauen (Windows-Zertifikatspeicher);
  der Hostname steht in den alternativen Antragstellernamen. SelfX kann zusätzlich den SHA-256-Fingerabdruck der
  ausstellenden CA festlegen; das ersetzt nie die normale Prüfung.

## 5. Anforderungen

### 5.1 Muss

- **Vertrag:** MCP-Server nach Abschnitt 2, beide Werkzeuge mit den Schemas aus Abschnitt 2.5. Alle Argumente
  streng prüfen (Größe, Typen, Muster) und unbekannte Felder ablehnen.
- **KI-Kennzeichen:** Jede Antwort hat `aiGenerated` = `true` und `answerSource`. `sources` nennt die Einzelquellen,
  wenn die Antwort auf der Wissensdatenbank, einem Dokument oder einer Webseite beruht. `answerSource` = `Model`,
  wenn es keine Quelle gibt. `generator` (Name des Dienstes und des Modells) ist empfohlen.
- **Vorschläge:** nur Aktions-IDs aus `offeredActionIds` der Anfrage, nach dem Modell erneut geprüft.
- **Anmeldung:** Entra ID nach Abschnitt 3.1 und, wenn Kerberos als Fallback genutzt wird, Kerberos nach
  Abschnitt 3.2. Kein NTLM, kein AD FS. SelfX lehnt ein Gateway ab, das nur NTLM anbietet.
- **Kein Token Passthrough:** eigene Identität für den Modell-Server, die Datenbank und weitere Dienste.
- **Umgang mit Daten:** Die Identität aus der Anmeldung dient nur der Berechtigung und der Drosselung. Bei
  `Pseudonymized` wird sie nicht mit der Analyse in der Wissensdatenbank gespeichert. Eine Aufbewahrungsfrist ist
  eingestellt (Empfehlung: 90 Tage). Keine Inhalte und keine Token im Protokoll.
- **Betrieb:** Drosselung je Nutzer und Gerät; den `Origin`-Header prüfen, wenn einer gesendet wird; der
  Modell-Server hat keinen direkten Internetzugang und ist nur vom Gateway erreichbar; TLS mit einem Zertifikat
  einer internen CA.
- **Kein Ticketsystem:** Das Gateway legt kein Ticket an; das Ticket sendet SelfX wie bisher per Mail.

### 5.2 Empfohlen

- **Beliebiges Modell:** jedes Modell, das das Rechenzentrum betreibt, angebunden zum Beispiel über eine
  OpenAI-kompatible Chat-Completions-Schnittstelle. Strukturierte Ausgabe per JSON-Schema. Eine ungültige
  Modellantwort bekommt einen neuen Versuch, danach `escalate` = `true`. Ein Modellwechsel braucht keine Änderung
  an SelfX.
- **Systemprompt:** fest und versioniert. Die Daten des Nutzers sind ein abgegrenzter Datenblock, nie eine
  Anweisung.
- **Werkzeuge des Modells:** Das Gateway entscheidet, welche Werkzeuge das Modell anfordern darf (zum Beispiel eine
  Suche in der Wissensdatenbank). Die Anforderung eines unbekannten Werkzeugs wird verworfen.
- **Erster Inhalt der Wissensdatenbank:** die Aktionsbeschreibungen aus dem SelfX-Katalog, bereinigte gelöste
  Tickets, eine lokale Kopie geprüfter Herstellerdokumentation (zum Beispiel Microsoft Learn zu Teams, OneDrive,
  Intune, Windows Update).
- **Freigabe neuer Lösungen:** Lösungen aus Webquellen oder vom Modell kommen erst nach Prüfung durch das IT-Team
  oder nach mehreren Rückmeldungen mit `helped` = `true` in die Wissensdatenbank.
- **Hochverfügbarkeit und Überwachung** nach dem Standard des Rechenzentrums; Modelldateien per Hash prüfen.

### 5.3 Websuche (optional)

Schaltet der Betreiber eine Websuche ein, empfiehlt SelfX:

- Standard aus. Eine eigene Such-Komponente im Gateway; der Modell-Server bleibt ohne Internet.
- Das Modell schlägt nur Suchbegriffe vor. Das Gateway baut die Anfrage selbst und lässt nur erlaubte Begriffe
  durch (Fehlercodes, Produktnamen, KB-Nummern, allgemeine Wörter). Nie die Beschreibung im Wortlaut, nie Daten
  aus `identity`, auch nicht bei `Identified`.
- Seiten werden über einen internen Proxy mit Allowlist abgerufen (zum Beispiel `learn.microsoft.com`,
  `support.microsoft.com`, Herstellerseiten), wenige Abrufe je Anfrage, Größengrenze je Seite.
- Suchergebnisse gehen als abgegrenzter Datenblock an das Modell, nie als Anweisung.
- Die Antwort hat `answerSource` = `Web` oder `Mixed` und die Hostnamen in `sources`.
- Jede Suchanfrage und jede abgerufene Adresse wird protokolliert, ohne Nutzerdaten.
- SelfX bleibt davon unberührt: Auch bei einem falsch eingestellten Gateway führt SelfX nur geprüfte Katalog-IDs
  nach einer Bestätigung aus und sendet keine zusätzlichen Daten.

## 6. Prüfliste vor dem Pilot

Nichts aus dieser Liste wurde mit einem echten Gateway probiert; sie ist der Testplan für den Betreiber.

- [ ] `tools/list` zeigt beide Werkzeuge; ihre Schemas sind die Dateien aus `docs/schemas/` ohne Änderung.
- [ ] Argumente mit unbekanntem Feld, zu langem Text oder mehr als 16 KB werden abgelehnt (`isError`).
- [ ] Jede Antwort hat `aiGenerated` = `true` und eine `answerSource`; bei `KnowledgeBase`, `Web` oder `Mixed`
      mindestens eine Quelle; eine `Web`-Quelle ist nur ein Hostname.
- [ ] Eine vorgeschlagene Aktions-ID, die nicht in `offeredActionIds` steht, erreicht nie die Antwort.
- [ ] Kein Parameter hat `x-mcp-header`; keine Antwort hat `resultType` = `input_required`.
- [ ] Entra: Nutzer mit Rolle bekommt eine Antwort; Nutzer ohne Rolle bekommt `403`; ein Token eines anderen
      Mandanten oder mit anderem `aud` bekommt `401`; die `401`-Antwort nennt die Adresse der Metadaten; das
      Metadaten-Dokument ist erreichbar.
- [ ] Kerberos: Eine Anfrage mit NTLM-Nachricht bekommt `401` (mit einem Netzwerkmitschnitt prüfen); die
      `200`-Antwort trägt das letzte `Negotiate`-Token; das Dienstkonto ist ohne Delegierung eingerichtet.
- [ ] Eine zweite Rückmeldung zur selben `analysisId` und eine Rückmeldung eines anderen Nutzers werden abgelehnt.
- [ ] Die Drosselung antwortet mit `429` und `Retry-After`.
- [ ] Jede Adresse, auf die der Hostname auflöst, ist privat; die Zertifikatskette endet bei der internen CA.
- [ ] Das Protokoll des Gateways enthält keine Beschreibung, kein Token und keine Daten aus `identity`.
