# Contributing

**English** | [Deutsch](CONTRIBUTING.md)

Thank you for helping with SelfX Service. It starts scripts with SYSTEM rights, so every change is looked at from
the security side first.

The detailed rules, also for AI coding tools, are in [AGENTS.md](AGENTS.md).

## Before you start

- Found a vulnerability? Do not open an issue. Follow the [security policy](SECURITY.en.md).
- For a larger change, open an issue first and describe what you want to change and why.
- Reporting a bug: use the issue form *Bug report*. SelfX never creates an issue and never opens a GitHub address.
  A user sends the report from SelfX (file `SelfX-Problembericht.md`) to the internal support by e-mail or ticket;
  the support or an administrator copies the fields into the form. The privacy filter of SelfX is not complete: read
  the text before you paste it and remove everything that does not belong in a public issue.

## Branch and pull request

1. Create a branch from the current `main` with a clear name, for example `fix/log-path-permissions`,
   `feature/new-action`, `security/harden-pipe` or `docs/installation`.
2. Keep the change small and focused on one topic.
3. Open a pull request into `main`. Describe: purpose, affected part (package, tools, docs), technical change,
   security effect, rights context (user, administrator, SYSTEM), tests, risks and how to roll back.

## Rules for the code

- Users must never be able to pass a path, code or arguments to the service. System actions are only those listed
  in the installed catalogue.
- No secrets, real company data, host names or personal data in code, tests, screenshots or texts. Use the sample
  company *Contoso* and `example.com` / `example.org`.
- Use SIDs, not account or group names (names differ on localized Windows).
- Scripts that `Install.ps1`, `Uninstall.ps1` and `Detection.ps1` use must also run in Windows PowerShell 5.1.
- A changed script gets a new version and a history line in its header.

## Tests

- Run the tests of the package (`SelfX Service\Test-*.ps1`) and of the tools (`tools\Test-*.ps1`) in PowerShell 7.
  They mock every command that changes the device.
- Run PSScriptAnalyzer with `.github\PSScriptAnalyzerSettings.psd1`; it must report no findings.
- Add a test for new logic, and a negative test for every new check.
- Say in the pull request what you did **not** try on a real device.

## Documentation

All texts exist in English and German; English leads. Change both files of a pair in the same pull request. Write
short, plain sentences. The German documentation addresses the reader with "du".
