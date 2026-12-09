<#
.SYNOPSIS
    Checks the SelfX language files for completeness and errors.

.DESCRIPTION
    Compares every file in Sources\Languages (or only the files given with -Culture) with the English
    reference en.xml and the action catalogue Issues_List.xml and reports:
      - files that are not valid XML or have a wrong root element / Culture attribute
      - missing or unknown texts in the UI and SystemInfo sections
      - missing or unknown categories, shared messages and actions of the catalogue
      - placeholders ({0}, {1:D2} ...) that differ from the English text
      - a different number of "|" separators in SystemInfo_Export_Filter
      - the same content in every language for Reboot_Alert (B37: a restart every day, as in de.xml) and one form of address per language
        (B38: the rule of each language is in $Address_Rules; docs: Configuration.md, section Languages (Form of address))
      - the plain-language texts (Catalog/Plain/Group) and search words (Catalog/Search/Entry/Keyword): missing groups, entries and fields,
        other placeholders than en.xml, a different Loses/Nothing meaning, invalid or duplicate search words, a wrong number of search words
        (6 to 40 per entry; valid = Get-SelfXPlainKeywordProblem of Localization.ps1, the function that SelfX uses), and in en.xml and de.xml a
        sentence of more than 14 words

    The Copilot prompts (Copilot_Prompt_User / Copilot_Prompt_Admin) exist in en and de only. Every other language uses the English
    prompt on purpose: it tells Copilot to answer in the language of the problem description (Test-CopilotFacts.ps1 checks the files).
    Missing texts are warnings (SelfX shows the English text instead); in en.xml and de.xml missing search words are errors. Missing
    plain-language texts (Catalog/Plain/Group) and UI texts Plain_* are errors in every language (B65: the confirmation before an action). With -RequireComplete every missing text of every file is an error (use it after the translation). Wrong placeholders, unknown
    Ids and invalid files are errors. The script only reads files; it changes nothing.

    Text overrides: every file Texts\<culture>.xml (next to the Sources folder content, in the package Config\Texts) is checked with the
    same functions that SelfX uses at start (Localization.ps1: Read-SelfXTextOverride). Errors: a file name that is no culture
    name, a file that is a link, too large, not valid XML (a DTD is refused), has another root element or Culture, and a text that
    SelfX would reject (empty, longer than 1500 characters, markup, control characters, other placeholders than the bundled text).
    Warnings: a text id that no bundled file knows (SelfX ignores it and writes it to the log) and a file without a bundled
    language file of the same name (it is never used).

.PARAMETER SourcesFolder
    Sources folder of the package. Default: the Sources folder next to this script.

.PARAMETER TextsFolder
    Folder with the text overrides. Default: the folder Texts next to the Languages folder. A missing folder is not an error.

.PARAMETER Culture
    Optional list of cultures to check, for example de, fr. Default: all files (language files and text overrides).

.PARAMETER RequireComplete
    Treat every missing text (UI, SystemInfo, catalogue, plain-language texts, search words) as an error. Use it when all 24 languages are translated.

.EXAMPLE
    .\Test-LanguageFiles.ps1
    .\Test-LanguageFiles.ps1 -Culture de, it
    .\Test-LanguageFiles.ps1 -RequireComplete

.NOTES
    Name    : Test-LanguageFiles.ps1
    Package : SelfX Service
    Context : Packaging tool (run by the administrator before building the package; not installed)
    Version : 3.1.3
    Exit code: 0 = no errors, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Checks the text overrides Texts\<culture>.xml with the functions of Localization.ps1 (TextsFolder)
    3.1.0    2026-11-29  fubu2k               Checks Catalog/Plain and Catalog/Search (plain-language texts, search words); new switch -RequireComplete
    3.1.0    2026-11-30  fubu2k               Optional field Yes of a text group (confirmation button): no < or >, at most 40 characters in en and de; a group with only Yes gives one warning
    3.1.1    2026-12-03  fubu2k               B37/B38: Reboot_Alert asks for a daily restart in every language; one form of address per language (word list per language)
    3.1.1    2026-12-03  fubu2k               B38 review: suffix -mu without hyphen, self-test of the patterns, Japanese marked as not checked
    3.1.1    2026-12-03  fubu2k               de: Mail_Cut_Text is in the Sie form (it stands in the e-mail to the support) and is left out of the form-of-address check ($Address_Exempt)
    3.1.2    2026-12-03  fubu2k               B65: missing plain-language texts (Catalog/Plain/Group) and UI texts Plain_* are errors in every language
    3.1.3    2026-12-09  fubu2k               it: a confirmation button ("Sì, ...") with the informal imperative (apri, avvia, raccogli ...) is an error; self-test cases
#>
param(
	[string]$SourcesFolder = (Join-Path $PSScriptRoot 'Sources'),
	[string]$TextsFolder = (Join-Path $SourcesFolder 'Texts'),
	[string[]]$Culture,
	[switch]$RequireComplete
)

$LanguageFolder = Join-Path $SourcesFolder 'Languages'
# The same functions as SelfX uses at start (Test-SelfXLanguageName, Read-SelfXTextOverride): this check cannot differ from the loader.
. (Join-Path $SourcesFolder 'Localization.ps1')

Function Read-Xml([string]$Path)
{
	$Document = New-Object System.Xml.XmlDocument
	$Document.Load($Path)
	return $Document
}

Function Get-Placeholders([string]$Text)
{
	# Sorted list of {n} / {n:format} placeholders, used to compare a translation with the English text
	return (([regex]::Matches("$Text", '\{\d+(:[^}]*)?\}') | ForEach-Object { $_.Value } | Sort-Object) -join ' ')
}

Function Get-Section([System.Xml.XmlDocument]$Document, [string]$XPath)
{
	# Element name -> text of all child elements of a section
	$Table = @{}
	$Node = $Document.SelectSingleNode($XPath)
	If($Node -ne $null)
		{
			foreach($Child in $Node.ChildNodes)
				{
					If($Child.NodeType -eq 'Element') { $Table[$Child.LocalName] = $Child.InnerText }
				}
		}
	return $Table
}

Function Get-IdTable([System.Xml.XmlDocument]$Document, [string]$XPath)
{
	# Id attribute -> element, for categories, messages and actions
	$Table = @{}
	foreach($Node in $Document.SelectNodes($XPath)) { $Table[$Node.GetAttribute('Id')] = $Node }
	return $Table
}

Function Get-LongSentence([string]$Text, [int]$MaxWords)
{
	# Sentences of more than $MaxWords words (split at . ! ? followed by a space); used for en and de only
	$Long = @()
	foreach($Sentence in ([regex]::Split("$Text".Trim(), '(?<=[.!?])\s+')))
		{
			If(@($Sentence -split '\s+' | Where-Object { $_ }).Count -gt $MaxWords) { $Long += $Sentence }
		}
	return $Long
}

# B37: Reboot_Alert says the same in every language (de.xml is the source: restart the device every day). Word list: how "every day" is
# written in each language. A language that is not in the list gets a warning (an added language needs its own word).
$Reboot_Daily = @{
	'ar' = 'يوميا|يوميًا|كل يوم'
	'bn' = 'প্রতিদিন|প্রতি দিন|রোজ'
	'de' = 'täglich'
	'en' = 'every day|daily'
	'es' = 'todos los días|cada día|a diario'
	'fa' = 'هر روز|روزانه'
	'fr' = 'tous les jours|chaque jour|quotidien'
	'hi' = 'हर दिन|प्रतिदिन|रोज़|रोज'
	'id' = 'setiap hari|tiap hari'
	'it' = 'ogni giorno|tutti i giorni'
	'ja' = '毎日'
	'ko' = '매일'
	'nl' = 'elke dag|dagelijks'
	'pl' = 'codziennie|każdego dnia'
	'pt' = 'todos os dias|diariamente'
	'ru' = 'каждый день|ежедневно'
	'sw' = 'kila siku'
	'th' = 'ทุกวัน'
	'tr' = 'her gün'
	'uk' = 'щодня|кожного дня'
	'ur' = 'ہر روز|روزانہ'
	'vi' = 'mỗi ngày|hằng ngày|hàng ngày'
	'zh-Hans' = '每天|每日'
	'zh-Hant' = '每天|每日'
}

# B38: one form of address per language. Words = the forms the language must NOT use (a simple word list: pronouns, possessives and the
# verb forms that were found in the files; it does not understand grammar). Boundary = match whole words only (not for Chinese, Japanese,
# Thai, Korean). "(?-i:ti)" = this word only in lower case ("TI" is the abbreviation for IT in es, it, pt). Extra = a pattern that is used as written (elision, suffix). Rule: de = Du (the source language), the others with a
# difference between the forms = polite (vous, usted, Lei, u, Sie-like), pl = the informal form (Polish business software uses it, and
# the files use it throughout), en, ja, th, ar, sw = no difference in the pronoun, nothing to check.
# Italian: the confirmation buttons start with "Sì, " and an imperative; the informal one (apri, avvia ...) is the same word as the third person
# of many verbs in other texts ("Windows aggiorna ..."), so the Extra pattern checks it only right after "Sì, ".
# Indonesian: the possessive -mu is a suffix (perangkatmu, TI-mu), so the Extra pattern takes a whole word that ends in -mu with or without a hyphen.
# Real words that end in "mu" are excluded by name: temu, ilmu, jamu, tamu (common words; id.xml holds none of them in a text today; add a word
# here when the test reports a word that is no possessive). These lists can also report a text that is correct (de: "Ihre" or "Sie können" at the start
# of a sentence can be the plural "ihre" or "sie können", the check is case sensitive; fr: "ton" can be the noun). Then the text is reworded;
# the lists are not loosened.
# Texts that stand in an e-mail to the support and have their own form of address; the check of the form of address skips them (ReportMail test checks them).
$Address_Exempt = @{ 'de' = @('Mail_Cut_Text') }
$Address_Rules = @{
	'ar' = @{ Rule = 'no distinction'; Words = $null }
	'bn' = @{ Rule = 'polite (আপনি)'; Boundary = $true; Words = 'তুমি|তোমার|তোমাকে|তোমরা|তোমাদের|তুই|তোর|তোকে' }
	'de' = @{ Rule = 'Du'; Boundary = $true; CaseSensitive = $true; Words = 'Ihnen|Ihr|Ihre|Ihren|Ihrem|Ihrer|Ihres|Sie (können|möchten|sollten|müssen|dürfen|bitte)' }
	'en' = @{ Rule = 'no distinction'; Words = $null }
	'es' = @{ Rule = 'polite (usted)'; Boundary = $true; Words = 'tú|tu|tus|(?-i:ti)|te|contigo|tuyo|tuya|vos' }
	'fa' = @{ Rule = 'polite (شما)'; Boundary = $true; Words = 'تو|توست' }
	'fr' = @{ Rule = 'polite (vous)'; Boundary = $true; Words = 'tu|toi|ton|ta|tes|te'; Extra = '(?<![\p{L}\p{M}])t[''\u2019](?=\p{L})' }
	'hi' = @{ Rule = 'polite (आप)'; Boundary = $true; Words = 'तुम|तुम्हारा|तुम्हारे|तुम्हारी|तुम्हें|तू|तेरा|तेरे|तेरी|तुझे|तुझको' }
	'id' = @{ Rule = 'polite (Anda, saya)'; Boundary = $true; Words = 'kamu|kau|engkau|aku'; Extra = '(?<![\p{L}\p{M}])(?!(?:temu|ilmu|jamu|tamu)(?![\p{L}\p{M}]))\p{L}+?-?mu(?![\p{L}\p{M}])' }
	'it' = @{ Rule = 'polite (Lei)'; Boundary = $true; Words = 'tu|tuo|tua|tuoi|tue|(?-i:ti)'; Extra = '(?<![\p{L}\p{M}])Sì, (?:apri|raccogli|avvia|riavvia|aggiorna|svuota|sincronizza|riprova|ripristina|riporta|rimuovi|ricostruisci|pianifica|libera|elimina|cancella|attiva|esegui|chiudi|scegli|controlla|verifica|prova)(?![\p{L}\p{M}])' }
	'ja' = @{ Rule = 'polite (です/ます), not checked'; Words = $null }
	'ko' = @{ Rule = 'polite (-ㅂ니다, -세요; not -해요, -게요)'; Boundary = $false; Words = '(?:게요|이에요|예요|해요|돼요|아요|어요)(?![가-힣])' }
	'nl' = @{ Rule = 'polite (u)'; Boundary = $true; Words = 'je|jij|jouw|jou|jezelf|jullie' }
	'pl' = @{ Rule = 'informal (ty), no Pan or Pani'; Boundary = $true; CaseSensitive = $true; Words = 'Pan|Pani|Panu|Panią|Państwo|Państwa' }
	'pt' = @{ Rule = 'polite (o senhor, third person)'; Boundary = $true; Words = 'tu|teu|tua|teus|tuas|te|(?-i:ti)|contigo' }
	'ru' = @{ Rule = 'polite (вы)'; Boundary = $true; Words = 'ты|тебя|тебе|тобой|тобою|твой|твоя|твоё|твое|твои|твоих|твоего|твоей|твоим|твоему|твоими|твою' }
	'sw' = @{ Rule = 'no distinction'; Words = $null }
	'th' = @{ Rule = 'no distinction'; Words = $null }
	'tr' = @{ Rule = 'polite (siz)'; Boundary = $true; Words = 'sen|senin|sana|seni|sende|senden|kendin|kendine' }
	'uk' = @{ Rule = 'polite (ви)'; Boundary = $true; Words = 'ти|тебе|тобі|тобою|твій|твоя|твоє|твої|твого|твоєї|твоїх|твоєму|твоїм|твою|твоїми' }
	'ur' = @{ Rule = 'polite (آپ)'; Boundary = $true; Words = 'تم|تمہارا|تمہارے|تمہاری|تمہیں|تیرا|تیرے|تیری|تجھے' }
	'vi' = @{ Rule = 'bạn for the user, tôi for SelfX (not mình)'; Boundary = $true; Words = 'mình' }
	'zh-Hans' = @{ Rule = 'polite (您)'; Boundary = $false; Words = '你' }
	'zh-Hant' = @{ Rule = 'polite (您)'; Boundary = $false; Words = '你' }
}
$Address_MaxReported = 10

Function Get-TextName([System.Xml.XmlNode]$Node)
{
	# Name of a text for messages: Id of the surrounding action, message or group plus the element name
	$Name = $Node.LocalName
	$Parent = $Node.ParentNode
	While(($Parent -ne $null) -and ($Parent.NodeType -eq 'Element'))
		{
			If($Parent.GetAttribute('Id')) { return "$($Parent.GetAttribute('Id'))/$Name" }
			$Parent = $Parent.ParentNode
		}
	return $Name
}

Function Get-AddressPattern($Rule)
{
	# One regular expression of a rule: the word list (whole words unless Boundary is false) and the extra pattern
	$Parts = @()
	If($Rule.Words)
		{
			If($Rule.Boundary) { $Parts += "(?<![\p{L}\p{M}\p{N}])(?:$($Rule.Words))(?![\p{L}\p{M}\p{N}])" }
			Else { $Parts += "(?:$($Rule.Words))" }
		}
	If($Rule.Extra) { $Parts += $Rule.Extra }
	return ($Parts -join '|')
}

# B38 review: self-test of the patterns. Each case is a short text and what the rule of its language must say about it
# (Error = the check of the files reports it, Clean = it does not). It uses the same function and options as the check of the files.
$Address_SelfTest = @(
	@{ Culture = 'id'; Expect = 'Error'; Text = 'Mulai ulang perangkatmu.' }
	@{ Culture = 'id'; Expect = 'Error'; Text = 'Tanyakan ke TI-mu.' }
	@{ Culture = 'id'; Expect = 'Clean'; Text = 'Mulai ulang perangkat Anda.' }
	@{ Culture = 'id'; Expect = 'Clean'; Text = 'Hasilnya temu kangen dan ilmu baru.' }
	@{ Culture = 'fr'; Expect = 'Error'; Text = 'Je peux t''aider.' }
	@{ Culture = 'fr'; Expect = 'Error'; Text = ('Je peux t' + [char]0x2019 + 'aider.') }
	@{ Culture = 'fr'; Expect = 'Error'; Text = 'Ouvre ton appareil.' }
	@{ Culture = 'fr'; Expect = 'Clean'; Text = 'Ouvrez l''appareil.' }
	@{ Culture = 'es'; Expect = 'Error'; Text = 'Abre tu archivo.' }
	@{ Culture = 'es'; Expect = 'Clean'; Text = 'Llame a TI si necesita ayuda.' }
	@{ Culture = 'de'; Expect = 'Error'; Text = 'Öffnen Sie Ihre Datei.' }
	@{ Culture = 'de'; Expect = 'Clean'; Text = 'Öffne deine Datei.' }
	@{ Culture = 'pl'; Expect = 'Error'; Text = 'Pan może otworzyć plik.' }
	@{ Culture = 'pl'; Expect = 'Clean'; Text = 'Otwórz plik.' }
	@{ Culture = 'it'; Expect = 'Error'; Text = 'Sì, apri la pagina' }
	@{ Culture = 'it'; Expect = 'Error'; Text = 'Sì, raccogli i log' }
	@{ Culture = 'it'; Expect = 'Clean'; Text = 'Sì, apra la pagina' }
	@{ Culture = 'it'; Expect = 'Clean'; Text = 'Windows aggiorna il sistema.' }
)
$SelfTest_Failed = 0
foreach($Case in $Address_SelfTest)
	{
		$Case_Rule = $Address_Rules[$Case.Culture]
		If($Case_Rule.CaseSensitive) { $Case_Options = 'None' } Else { $Case_Options = 'IgnoreCase' }
		$Case_Hit = [regex]::IsMatch($Case.Text, (Get-AddressPattern $Case_Rule), $Case_Options)
		If($Case_Hit -ne ($Case.Expect -eq 'Error'))
			{
				Write-Host "[self-test] ERROR $($Case.Culture): '$($Case.Text)' must be $($Case.Expect)"
				$SelfTest_Failed++
			}
	}
Write-Host "Self-test of the address patterns: $($Address_SelfTest.Count) cases, $SelfTest_Failed failed"

$Reference = Read-Xml (Join-Path $LanguageFolder 'en.xml')
$Catalog = Read-Xml (Join-Path $SourcesFolder 'Issues_List.xml')

$Reference_UI = Get-Section $Reference '/SelfX_Language/UI'
$Reference_SystemInfo = Get-Section $Reference '/SelfX_Language/SystemInfo'
$Reference_Categories = Get-IdTable $Reference '/SelfX_Language/Catalog/Categories/Category'
$Catalog_Messages = Get-IdTable $Catalog '/Actions/Messages/Message'
$Catalog_Actions = Get-IdTable $Catalog '/Actions/*/Action'
$Reference_Groups = Get-IdTable $Reference '/SelfX_Language/Catalog/Plain/Group'
$Reference_Search = Get-IdTable $Reference '/SelfX_Language/Catalog/Search/Entry'
$Plain_Fields = 'What', 'Why', 'Keeps', 'Loses', 'Duration', 'Running', 'Success', 'Failure'
$Plain_OptionalFields = 'What_TerminalServer', 'Finding', 'NotNeeded', 'Yes'

$Files = Get-ChildItem -LiteralPath $LanguageFolder -Filter '*.xml' | Sort-Object Name
If($Culture) { $Files = $Files | Where-Object { $Culture -contains $_.BaseName } }

$Total_Errors = $SelfTest_Failed
$Results = foreach($File in $Files)
	{
		$Errors = New-Object System.Collections.Generic.List[string]
		$Warnings = New-Object System.Collections.Generic.List[string]
		Try
			{
				$Document = Read-Xml $File.FullName
			}
		Catch
			{
				$Errors.Add("Invalid XML: $($_.Exception.Message)")
				$Document = $null
			}

		If($Document -ne $null)
			{
				$Root = $Document.DocumentElement
				If($Root.LocalName -ne 'SelfX_Language') { $Errors.Add("Root element must be SelfX_Language") }
				If($Root.GetAttribute('Culture') -ne $File.BaseName) { $Errors.Add("Culture attribute '$($Root.GetAttribute('Culture'))' does not match the file name") }
				If(@('LeftToRight', 'RightToLeft') -notcontains $Root.GetAttribute('FlowDirection')) { $Errors.Add("FlowDirection must be LeftToRight or RightToLeft") }
				Try { [void][System.Globalization.CultureInfo]::GetCultureInfo($File.BaseName) } Catch { $Errors.Add("'$($File.BaseName)' is not a known culture name") }

				# UI and SystemInfo texts: same element names and placeholders as en.xml
				foreach($Pair in @(@('/SelfX_Language/UI', $Reference_UI), @('/SelfX_Language/SystemInfo', $Reference_SystemInfo)))
					{
						$Texts = Get-Section $Document $Pair[0]
						foreach($Key in $Pair[1].Keys)
							{
								If($Key -like 'Copilot_Prompt_*' -and $File.BaseName -ne 'de') { continue }
								If((-not $Texts.ContainsKey($Key)) -or [string]::IsNullOrWhiteSpace($Texts[$Key]))
									{
										# B65: the texts of the confirmation (Plain_*) must exist in every language; English in a confirmation is not informed consent.
										If($Key -like 'Plain_*') { $Errors.Add("Missing text $($Pair[0])/$Key (B65: every language needs the texts of the confirmation)") }
										Else { $Warnings.Add("Missing text $($Pair[0])/$Key") }
										continue
									}
								If((Get-Placeholders $Texts[$Key]) -ne (Get-Placeholders $Pair[1][$Key])) { $Errors.Add("Placeholders differ in $Key") }
							}
						foreach($Key in $Texts.Keys) { If(-not $Pair[1].ContainsKey($Key)) { $Errors.Add("Unknown text $($Pair[0])/$Key") } }
					}
				$Filter = $Document.SelectSingleNode('/SelfX_Language/UI/SystemInfo_Export_Filter')
				If(($Filter -ne $null) -and (($Filter.InnerText.Split('|').Count) -ne ($Reference_UI['SystemInfo_Export_Filter'].Split('|').Count)))
					{
						$Errors.Add("SystemInfo_Export_Filter must keep the same number of '|' separators")
					}

				# Catalogue: categories, shared messages and actions
				$Categories = Get-IdTable $Document '/SelfX_Language/Catalog/Categories/Category'
				foreach($Id in $Reference_Categories.Keys) { If(-not $Categories.ContainsKey($Id)) { $Warnings.Add("Missing category $Id") } }
				foreach($Id in $Categories.Keys) { If(-not $Reference_Categories.ContainsKey($Id)) { $Errors.Add("Unknown category $Id") } }

				If($File.BaseName -ne 'en')
					{
						$Messages = Get-IdTable $Document '/SelfX_Language/Catalog/Messages/Message'
						foreach($Id in $Catalog_Messages.Keys) { If(-not $Messages.ContainsKey($Id)) { $Warnings.Add("Missing message $Id") } }
						foreach($Id in $Messages.Keys) { If(-not $Catalog_Messages.ContainsKey($Id)) { $Errors.Add("Unknown message $Id") } }

						$Actions = Get-IdTable $Document '/SelfX_Language/Catalog/Actions/Action'
						foreach($Id in $Catalog_Actions.Keys)
							{
								If(-not $Actions.ContainsKey($Id)) { $Warnings.Add("Missing action $Id"); continue }
								foreach($Field in 'Name', 'Explanation', 'Alerte_MSG')
									{
										# Fields that use a shared message (Ref) need no own translation
										$Base = $Catalog_Actions[$Id].SelectSingleNode($Field)
										If(($Base -eq $null) -or $Base.GetAttribute('Ref')) { continue }
										$Node = $Actions[$Id].SelectSingleNode($Field)
										If(($Node -eq $null) -or [string]::IsNullOrWhiteSpace($Node.InnerText)) { $Warnings.Add("Missing $Field of action $Id") }
									}
							}
						foreach($Id in $Actions.Keys) { If(-not $Catalog_Actions.ContainsKey($Id)) { $Errors.Add("Unknown action $Id") } }
					}

				# Plain-language texts and search words. en and de must be complete; the other languages fall back to English for search words.
				$Strict = ($File.BaseName -eq 'en') -or ($File.BaseName -eq 'de') -or $RequireComplete
				If($Strict) { $Gap = $Errors } Else { $Gap = $Warnings }
				# B65: the plain-language texts are what the confirmation says before an action starts; they must be complete in every language.
				$PlainGap = $Errors
				$Groups = Get-IdTable $Document '/SelfX_Language/Catalog/Plain/Group'
				foreach($Id in $Reference_Groups.Keys)
					{
						If(-not $Groups.ContainsKey($Id)) { $PlainGap.Add("Missing plain text group $Id"); continue }
						# A group that holds only the confirmation text (Yes) is not translated yet: one message instead of one per field
						$Partial = ($Groups[$Id].SelectSingleNode('What') -eq $null)
						If($Partial) { $PlainGap.Add("Missing texts of plain text group $Id (only Yes is translated, the rest falls back to English)") }
						foreach($Field in ($Plain_Fields + $Plain_OptionalFields))
							{
								$Base = $Reference_Groups[$Id].SelectSingleNode($Field)
								If($Base -eq $null) { continue }
								$Node = $Groups[$Id].SelectSingleNode($Field)
								If($Node -eq $null) { If((-not $Partial) -or ($Field -eq 'Yes')) { $PlainGap.Add("Missing $Field of plain text group $Id") }; continue }
								If(($Base.GetAttribute('Nothing') -eq 'true') -ne ($Node.GetAttribute('Nothing') -eq 'true')) { $Errors.Add("Nothing differs from en.xml in $Field of plain text group $Id"); continue }
								If($Base.GetAttribute('Nothing') -eq 'true') { continue }
								If([string]::IsNullOrWhiteSpace($Node.InnerText)) { $PlainGap.Add("Empty $Field of plain text group $Id"); continue }
								If((Get-Placeholders $Node.InnerText) -ne (Get-Placeholders $Base.InnerText)) { $Errors.Add("Placeholders differ in $Field of plain text group $Id") }
								If(($Field -eq 'Yes') -and ($Node.InnerText -match '[<>]')) { $Errors.Add("Yes of plain text group $Id contains < or >") }
								If(($Field -eq 'Yes') -and ($Node.InnerText.Length -gt 40) -and (($File.BaseName -eq 'en') -or ($File.BaseName -eq 'de'))) { $Errors.Add("Yes of plain text group $Id has more than 40 characters") }
								If(($File.BaseName -eq 'en') -or ($File.BaseName -eq 'de'))
									{
										foreach($Long in (Get-LongSentence $Node.InnerText 14)) { $Errors.Add("Sentence of more than 14 words in $Field of plain text group ${Id}: $Long") }
									}
							}
						foreach($Child in $Groups[$Id].ChildNodes)
							{
								If(($Child.NodeType -eq 'Element') -and (($Plain_Fields + $Plain_OptionalFields) -notcontains $Child.LocalName)) { $Errors.Add("Unknown field $($Child.LocalName) in plain text group $Id") }
							}
					}
				foreach($Id in $Groups.Keys) { If(-not $Reference_Groups.ContainsKey($Id)) { $Errors.Add("Unknown plain text group $Id") } }

				$Entries = Get-IdTable $Document '/SelfX_Language/Catalog/Search/Entry'
				foreach($Id in $Reference_Search.Keys) { If(-not $Entries.ContainsKey($Id)) { $Gap.Add("Missing search words $Id") } }
				foreach($Id in $Entries.Keys)
					{
						If(-not $Reference_Search.ContainsKey($Id)) { $Errors.Add("Unknown search word entry $Id"); continue }
						$Seen = @{}
						$Count = 0
						foreach($Node in $Entries[$Id].SelectNodes('Keyword'))
							{
								$Count++
								$Problem = Get-SelfXPlainKeywordProblem -Text $Node.InnerText
								If($Problem) { $Errors.Add("Search word of ${Id} is not valid ($Problem): '$($Node.InnerText)'") }
								$Key = $Node.InnerText.ToLowerInvariant()
								If($Seen.ContainsKey($Key)) { $Errors.Add("Search word of ${Id} twice: '$($Node.InnerText)'") }
								$Seen[$Key] = $true
							}
						If(($Count -lt 6) -or ($Count -gt 40)) { $Errors.Add("Search words of ${Id}: $Count found, 6 to 40 expected") }
					}

				# B37: Reboot_Alert asks for a restart every day in every language (word list per language)
				$UiTexts = Get-Section $Document '/SelfX_Language/UI'
				If($UiTexts.ContainsKey('Reboot_Alert'))
					{
						If($Reboot_Daily.ContainsKey($File.BaseName))
							{
								If(-not [regex]::IsMatch($UiTexts['Reboot_Alert'], $Reboot_Daily[$File.BaseName], 'IgnoreCase'))
									{
										$Errors.Add("Reboot_Alert must ask for a restart every day like de.xml (expected one of: $($Reboot_Daily[$File.BaseName]))")
									}
							}
						Else { $Warnings.Add("No word for 'every day' of this language in Test-LanguageFiles.ps1: Reboot_Alert is not compared with de.xml") }
					}

				# B38: one form of address per language (word list of $Address_Rules; search words are single words and are not checked)
				If($Address_Rules.ContainsKey($File.BaseName))
					{
						$Rule = $Address_Rules[$File.BaseName]
						$Pattern = Get-AddressPattern $Rule
						If($Pattern)
							{
								If($Rule.CaseSensitive) { $Options = 'None' } Else { $Options = 'IgnoreCase' }
								$Found = New-Object System.Collections.Generic.List[string]
								foreach($Node in $Document.SelectNodes('/SelfX_Language//*[not(*)]'))
									{
										If($Node.LocalName -eq 'Keyword') { continue }
										If($Address_Exempt.ContainsKey($File.BaseName) -and ($Address_Exempt[$File.BaseName] -contains $Node.LocalName)) { continue }
										$Match = [regex]::Match($Node.InnerText, $Pattern, $Options)
										If($Match.Success) { $Found.Add("Form of address (rule: $($Rule.Rule)): '$($Match.Value)' in $(Get-TextName $Node)") }
									}
								foreach($Message in ($Found | Select-Object -First $Address_MaxReported)) { $Errors.Add($Message) }
								If($Found.Count -gt $Address_MaxReported) { $Errors.Add("Form of address (rule: $($Rule.Rule)): $($Found.Count - $Address_MaxReported) more texts") }
							}
					}
				Else { $Warnings.Add("No rule for the form of address of this language in Test-LanguageFiles.ps1") }
			}

		If($RequireComplete)
			{
				foreach($Message in @($Warnings | Where-Object { $_ -like 'Missing*' })) { $Errors.Add($Message); [void]$Warnings.Remove($Message) }
			}
		$Total_Errors += $Errors.Count
		foreach($Message in $Errors) { Write-Host "[$($File.BaseName)] ERROR   $Message" -ForegroundColor Red }
		foreach($Message in $Warnings) { Write-Host "[$($File.BaseName)] WARNING $Message" -ForegroundColor Yellow }

		[pscustomobject]@{
			Culture    = $File.BaseName
			NativeName = $(If($Document -ne $null) { $Document.DocumentElement.GetAttribute('NativeName') })
			Direction  = $(If($Document -ne $null) { $Document.DocumentElement.GetAttribute('FlowDirection') })
			Errors     = $Errors.Count
			Warnings   = $Warnings.Count
		}
	}

$Results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host

# Text overrides: Texts\<culture>.xml
If(Test-Path -LiteralPath $TextsFolder -PathType Container)
	{
		$English = Read-SelfXLanguageFile -Path (Join-Path $LanguageFolder 'en.xml')
		$German = Read-SelfXLanguageFile -Path (Join-Path $LanguageFolder 'de.xml')
		$TextFiles = @(Get-ChildItem -LiteralPath $TextsFolder -File -Force | Sort-Object Name)
		If($Culture) { $TextFiles = @($TextFiles | Where-Object { $Culture -contains $_.BaseName }) }
		$TextResults = foreach($File in $TextFiles)
			{
				$Errors = New-Object System.Collections.Generic.List[string]
				$Warnings = New-Object System.Collections.Generic.List[string]
				$Applied = 0
				If(($File.Extension -cne '.xml') -or -not (Test-SelfXLanguageName $File.BaseName))
					{
						$Errors.Add("'$($File.Name)' is not a text override: the file name must be <culture>.xml, for example de.xml (the package build refuses the file)")
					}
				Else
					{
						$Bundled = Read-SelfXLanguageFile -Path (Join-Path $LanguageFolder "$($File.BaseName).xml")
						If($Bundled -eq $null) { $Warnings.Add("There is no bundled language file '$($File.BaseName).xml': the override is never used") }
						$Reference = Get-SelfXTextReference -Document @($Bundled, $English, $German)
						$Override = Read-SelfXTextOverride -Path $File.FullName -Culture $File.BaseName -Reference $Reference
						$Applied = $Override.Texts.Count
						foreach($Problem in $Override.Problems)
							{
								$Where = $(If($Problem.Key) { " $($Problem.Key):" } Else { '' })
								If($Problem.Kind -eq 'Unknown') { $Warnings.Add("$Where $($Problem.Message)".Trim()) }
								Else { $Errors.Add("$Where $($Problem.Message)".Trim()) }
							}
					}
				$Total_Errors += $Errors.Count
				foreach($Message in $Errors) { Write-Host "[Texts\$($File.BaseName)] ERROR   $Message" -ForegroundColor Red }
				foreach($Message in $Warnings) { Write-Host "[Texts\$($File.BaseName)] WARNING $Message" -ForegroundColor Yellow }
				[pscustomobject]@{ TextOverride = $File.Name; Accepted = $Applied; Errors = $Errors.Count; Warnings = $Warnings.Count }
			}
		If(@($TextResults).Count -gt 0) { $TextResults | Format-Table -AutoSize | Out-String -Width 200 | Write-Host }
	}
If($Total_Errors -gt 0) { exit 1 }
exit 0
