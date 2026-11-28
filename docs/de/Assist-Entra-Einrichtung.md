# Entra ID für die KI-Hilfe einrichten

[English](../Assist-Entra-Setup.md) | **Deutsch**

Diese Anleitung ist nur für Organisationen, die sich mit Microsoft Entra ID an ihrem eigenen KI-Gateway anmelden
(Einstellung `Assist_Auth` mit `EntraId`, siehe [Configuration](Configuration.md#on-premises-ki-schnittstelle)).
Du machst sie **einmal je Mandant, von Hand**. Auf den Geräten ist nichts einzurichten: Die drei Werte, die du am
Ende hast, gehen mit dem Intune-Paket auf die Geräte. Ein Einrichtungsskript gibt es mit Absicht nicht.

Alle IDs in dieser Anleitung sind Beispiele aus Nullen und Einsen. Nimm deine eigenen.

**Nicht auf einem Gerät getestet.** Die Schritte und Namen folgen Microsoft Learn (Stand November 2026). Das Entra
Admin Center ändert Bezeichnungen von Zeit zu Zeit; heißt etwas anders, such die ähnlichste Bezeichnung. Geh vor dem
Pilot die Prüfliste in Teil E durch.

## Was du brauchst

- Einen Microsoft-Entra-Mandanten und ein Konto, das App-Registrierungen anlegen und für den ganzen Mandanten die
  Administratorzustimmung erteilen darf. Für die Zustimmung in B4 und die Zuweisung in A5 reicht mindestens die
  Rolle *Cloud-Anwendungsadministrator*. (Microsoft Learn nennt für die mandantenweite Zustimmung zu einer API die
  Rollen *Administrator für privilegierte Rollen*, *Cloud-Anwendungsadministrator* und
  *Anwendungsadministrator*.)
- Um eine **Gruppe** einer Anwendung zuzuweisen, brauchst du Microsoft Entra ID P1 oder P2. Ohne weist du einzelne
  Nutzer zu.
- Die Adresse deines KI-Gateways und den Namen der Person, die es betreibt. Ihr gibst du die Werte aus Teil D.

Du legst zwei App-Registrierungen an: eine für das Gateway (die API) und eine für SelfX (das Programm auf den
Geräten).

## A. App-Registrierung "SelfX Assist Gateway" (die API)

1. Öffne das Microsoft Entra Admin Center. Geh zu **Entra ID** > **App-Registrierungen** > **Neue Registrierung**.
2. Name: `SelfX Assist Gateway`. Unterstützte Kontotypen: **Nur Konten in diesem Organisationsverzeichnis**
   (einzelner Mandant). Kein Umleitungs-URI. Wähle **Registrieren**.
3. Notiere die **Anwendungs-ID (Client)** (zum Beispiel `11111111-1111-1111-1111-111111111111`) und die
   **Verzeichnis-ID (Mandant)** (zum Beispiel `00000000-0000-0000-0000-000000000000`).
4. Öffne **API verfügbar machen**. Wähle neben **Anwendungs-ID-URI** **Hinzufügen**, lass `api://<Anwendungs-ID>`
   stehen und speichere. Wähle **Bereich hinzufügen**: Name `Assist.Use`, Wer kann zustimmen: **Nur Administratoren**,
   trag die beiden Texte für die Administratorzustimmung ein (zum Beispiel "KI-Hilfe der IT nutzen" / "Erlaubt SelfX,
   im Namen des angemeldeten Nutzers eine Anfrage an den KI-Dienst der IT zu senden"), Status **Aktiviert**. Wähle
   **Bereich hinzufügen**.
5. Öffne **App-Rollen** > **App-Rolle erstellen**: Anzeigename `Assist user`, Zulässige Membertypen
   **Benutzer/Gruppen**, Wert `Assist.User`, eine Beschreibung, aktiviert. Wähle **Übernehmen**.
6. Öffne **Manifest**. Setze im Teil `api` den Wert `requestedAccessTokenVersion` auf `2` (älteres
   Manifest-Layout: `accessTokenAcceptedVersion`). Speichere. So kann das Gateway für jedes Token denselben Aussteller
   (v2) prüfen.
7. Geh zu **Entra ID** > **Unternehmensanwendungen** und öffne `SelfX Assist Gateway`. Setze unter **Eigenschaften**
   **Zuweisung erforderlich?** auf **Ja** und speichere.
8. Wähle unter **Benutzer und Gruppen** **Benutzer/Gruppe hinzufügen**, such die Gruppe (oder die Nutzer) aus, die die
   KI-Hilfe nutzen dürfen, wähle die Rolle `Assist user` und **Zuweisen**. Ohne diesen Schritt lehnt das Gateway alle
   ab (Exit 30).

## B. App-Registrierung "SelfX Client" (das Programm auf den Geräten)

1. **App-Registrierungen** > **Neue Registrierung**. Name: `SelfX Client`. Kontotypen: nur dieses Verzeichnis. Noch
   kein Umleitungs-URI. Wähle **Registrieren**. Notiere die **Anwendungs-ID (Client)** dieser App (zum Beispiel
   `22222222-2222-2222-2222-222222222222`).
2. Öffne **Authentifizierung** > **Plattform hinzufügen** > **Mobil- und Desktopanwendungen**. Trag unter
   benutzerdefinierte Umleitungs-URIs `ms-appx-web://Microsoft.AAD.BrokerPlugin/<Client-ID von SelfX Client>` ein
   (mit deiner eigenen Client-ID) und wähle **Konfigurieren**. Setze unter **Erweiterte Einstellungen** **Öffentliche
   Clientflows zulassen** auf **Ja** und speichere. Leg kein Clientgeheimnis und kein Zertifikat an: SelfX ist ein
   öffentlicher Client.
3. Öffne **API-Berechtigungen** > **Berechtigung hinzufügen** > **Meine APIs** > `SelfX Assist Gateway` >
   **Delegierte Berechtigungen**: Häkchen bei `Assist.Use`. Wähle **Berechtigungen hinzufügen**. (Steht die
   Gateway-App nicht in der Liste, mach dich zuerst bei beiden Apps zum Besitzer: **Besitzer** > **Besitzer
   hinzufügen**.)
4. Wähle **Administratorzustimmung für <dein Mandant> erteilen** und bestätige. Das machst du einmal. Ohne sie
   bekommen die Geräte kein Token ohne Fenster (Exit 31).

## C. Optional: Bedingter Zugriff

Du kannst für die App `SelfX Assist Gateway` eine Richtlinie für bedingten Zugriff anlegen, zum Beispiel "nur
konforme oder Hybrid-joined Geräte" oder "Mehrfaktor-Authentifizierung". Folgen: Ein Gerät, das die Bedingung nicht
erfüllt, bekommt kein Token. Ist Mehrfaktor-Authentifizierung verlangt, zeigt SelfX die Schaltfläche "Anmelden"
(Einstellung `Assist_EntraInteractive` = `True`); das Anmeldefenster öffnet sich erst nach dem Klick des Nutzers.

## D. Werte eintragen

| Wert | Woher | Wohin |
|---|---|---|
| Mandanten-ID | A3 (Verzeichnis-ID) | `Assist_EntraTenantId`; Gateway |
| Client-ID | B1 (App `SelfX Client`) | `Assist_EntraClientId` |
| Scope | `api://<Anwendungs-ID der Gateway-App>/Assist.Use` (A3, A4) | `Assist_EntraScope` |
| Audience | Anwendungs-ID oder Anwendungs-ID-URI der Gateway-App | Gateway |
| Rolle | `Assist.User` | Gateway |

Mit den Beispiel-IDs lautet der Scope `api://11111111-1111-1111-1111-111111111111/Assist.Use`.

Im Paket-Assistenten trägst du die drei Werte auf der Seite "KI-Hilfe (On-Premises)" ein. Ohne Assistenten schreibst
du sie in `Assist_Config.xml` (`Assist_Auth` = `EntraId,Kerberos` oder `EntraId`). Die Person, die das Gateway
betreibt, braucht die Mandanten-ID, die Audience und den Rollennamen.

## E. Prüfliste vor dem Pilot

- [ ] Testnutzer mit Rolle: Die KI-Hilfe antwortet, es erscheint kein Fenster.
- [ ] Testnutzer ohne Rolle: Das Gateway lehnt ab (Exit 30), SelfX zeigt einen verständlichen Text.
- [ ] Ohne Administratorzustimmung (B4): Exit 31, und beim Nutzer erscheint ohne Klick kein Zustimmungsfenster.
- [ ] Gerät außerhalb der Bedingung für bedingten Zugriff: kein Token; bei Mehrfaktor-Pflicht zeigt SelfX
      "Anmelden", und es klappt nach dem Klick.
- [ ] In einem Test am Gateway hat das Token die erwarteten Werte `aud`, `tid`, `scp` und `roles` und den
      v2-Aussteller.

SelfX verbindet sich in dieser Version noch nicht mit dem Gateway; die Prüfliste lässt sich erst mit dem Client einer
späteren Version durchgehen.

## Quellen

- Microsoft Learn: Grant tenant-wide admin consent to an application; Manage users and groups assignment to an
  application; Add app roles to your application; Configure an application to expose a web API; Using MSAL.NET
  with Web Account Manager (WAM).
