# Set up Entra ID for the AI help

**English** | [Deutsch](de/Assist-Entra-Einrichtung.md)

This guide is only for organisations that sign in to their own AI gateway with Microsoft Entra ID (setting
`Assist_Auth` with `EntraId`, see [Configuration](Configuration.md#on-premises-ai-interface)). You do it **once per
tenant, by hand**. Nothing has to be set up on the devices: the three values you get at the end travel with the
Intune package. There is no setup script on purpose.

All IDs in this guide are examples made of zeros and ones. Use your own.

**Not tested on a device.** The steps and names follow Microsoft Learn (checked November 2026). The Entra admin
center changes its labels from time to time; if a name differs, look for the closest one. Run the checklist in
part E before the pilot.

## What you need

- A Microsoft Entra tenant and an account that can create app registrations and grant admin consent for the whole
  tenant. At least the role *Cloud Application Administrator* is needed for the consent in B4 and for the
  assignment in A5. (Microsoft Learn names *Privileged Role Administrator*, *Cloud Application Administrator* and
  *Application Administrator* for tenant-wide consent to an API; the consent works for your own API.)
- To assign a **group** to an application you need Microsoft Entra ID P1 or P2. Without it, assign single users.
- The address of your AI gateway and the name of the person who runs it. You give that person the values from
  part D.

You create two app registrations: one for the gateway (the API) and one for SelfX (the program on the devices).

## A. App registration "SelfX Assist Gateway" (the API)

1. Open the Microsoft Entra admin center. Go to **Entra ID** > **App registrations** > **New registration**.
2. Name: `SelfX Assist Gateway`. Supported account types: **Accounts in this organizational directory only**
   (single tenant). No redirect URI. Select **Register**.
3. Write down the **Application (client) ID** (for example `11111111-1111-1111-1111-111111111111`) and the
   **Directory (tenant) ID** (for example `00000000-0000-0000-0000-000000000000`).
4. Open **Expose an API**. Next to **Application ID URI** select **Add** and keep `api://<Application ID>`; select
   **Save**. Select **Add a scope**: name `Assist.Use`, who can consent **Admins only**, give the two admin consent
   texts (for example "Use the AI help of the IT" / "Allows SelfX to send a request to the AI service of the IT on
   behalf of the signed-in user"), state **Enabled**. Select **Add scope**.
5. Open **App roles** > **Create app role**: display name `Assist user`, allowed member types **Users/Groups**, value
   `Assist.User`, a description, enabled. Select **Apply**.
6. Open **Manifest**. In the part `api` set `requestedAccessTokenVersion` to `2` (older manifest layout:
   `accessTokenAcceptedVersion`). Save. Now the gateway can check the same token issuer for every token (v2).
7. Go to **Entra ID** > **Enterprise apps**, open `SelfX Assist Gateway`. Under **Properties** set **Assignment
   required?** to **Yes** and save.
8. Under **Users and groups** select **Add user/group**, pick the group (or the users) who may use the AI help,
   pick the role `Assist user` and select **Assign**. Without this step the gateway refuses everybody (Exit 30).

## B. App registration "SelfX Client" (the program on the devices)

1. **App registrations** > **New registration**. Name: `SelfX Client`. Account types: this directory only. No
   redirect URI yet. Select **Register**. Write down the **Application (client) ID** of this app
   (for example `22222222-2222-2222-2222-222222222222`).
2. Open **Authentication** > **Add a platform** > **Mobile and desktop applications**. Under custom redirect URIs
   enter `ms-appx-web://Microsoft.AAD.BrokerPlugin/<client ID of SelfX Client>` (with your own client ID) and
   select **Configure**. Under **Advanced settings** set **Allow public client flows** to **Yes**; save. Do not
   create a client secret and no certificate: SelfX is a public client.
3. Open **API permissions** > **Add a permission** > **My APIs** > `SelfX Assist Gateway` > **Delegated
   permissions**: tick `Assist.Use`. Select **Add permissions**. (If the gateway app is not in the list, make
   yourself owner of both apps first: **Owners** > **Add owners**.)
4. Select **Grant admin consent for <your tenant>** and confirm. Do this once. Without it the devices cannot get a
   token without a window (Exit 31).

## C. Optional: Conditional Access

You can add a Conditional Access policy for the app `SelfX Assist Gateway`, for example "only compliant or
hybrid-joined devices" or "multi-factor authentication". Consequences: a device that does not meet the condition
gets no token. If multi-factor authentication is required, SelfX shows a button "Sign in" (setting
`Assist_EntraInteractive` = `True`); the sign-in window opens only after the user clicks it.

## D. Enter the values

| Value | Where it comes from | Goes to |
|---|---|---|
| Tenant ID | A3 (Directory ID) | `Assist_EntraTenantId`; gateway |
| Client ID | B1 (app `SelfX Client`) | `Assist_EntraClientId` |
| Scope | `api://<Application ID of the gateway app>/Assist.Use` (A3, A4) | `Assist_EntraScope` |
| Audience | Application ID or Application ID URI of the gateway app | gateway |
| Role | `Assist.User` | gateway |

With the example IDs the scope is `api://11111111-1111-1111-1111-111111111111/Assist.Use`.

In the package wizard, enter the three values on the page "AI help (on-premises)". Without the wizard, put them
into `Assist_Config.xml` (`Assist_Auth` = `EntraId,Kerberos` or `EntraId`). The gateway operator needs the tenant
ID, the audience and the role name.

## E. Checklist before the pilot

- [ ] A test user with the role: the AI help answers and no window appears.
- [ ] A test user without the role: the gateway refuses (Exit 30), SelfX shows a clear text.
- [ ] Without admin consent (B4): Exit 31, and no consent window appears for the user without a click.
- [ ] A device outside the Conditional Access condition: no token; with multi-factor authentication SelfX shows
      "Sign in" and it works after the click.
- [ ] In a test at the gateway the token has the expected `aud`, `tid`, `scp` and `roles`, and the v2 issuer.

SelfX does not connect to the gateway yet in this version, so the checklist can only be run when the client of a
later version is installed.

## Sources

- Microsoft Learn: Grant tenant-wide admin consent to an application; Manage users and groups assignment to an
  application; Add app roles to your application; Configure an application to expose a web API; Using MSAL.NET
  with Web Account Manager (WAM).
