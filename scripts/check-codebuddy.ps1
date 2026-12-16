[CmdletBinding()]
param(
    [switch]$SelfTest,
    [string]$HelpFile,
    [string]$VersionFile
)

Set-StrictMode -Version 1
$ErrorActionPreference = 'Stop'

function New-CheckResult {
    return [pscustomobject]@{
        Pass       = $true
        Incomplete = $false
        Errors     = @()
        Warns      = @()
        Infos      = @()
    }
}

function Add-ErrorItem {
    param($Result, [string]$Message)
    $Result.Pass = $false
    $Result.Errors = @($Result.Errors) + $Message
}

function Set-Incomplete {
    param($Result, [string]$Message)
    $Result.Incomplete = $true
    $Result.Pass = $false
    $Result.Errors = @($Result.Errors) + $Message
}

function Add-WarnItem {
    param($Result, [string]$Message)
    $Result.Warns = @($Result.Warns) + $Message
}

function Add-InfoItem {
    param($Result, [string]$Message)
    $Result.Infos = @($Result.Infos) + $Message
}

function Get-ValidatedVersion {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $m = [regex]::Match($Text.Trim(), '^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.]+)?$')
    if (-not $m.Success) { return $null }
    return $m.Value
}

function Get-HelpOptionDeclarations {
    param([string]$Text)
    $declared = @()
    foreach ($line in ($Text -split "`n")) {
        $m = [regex]::Match($line, '^\s+(-{1,2}[A-Za-z][A-Za-z0-9-]*)')
        if (-not $m.Success) { continue }
        $declared += $m.Groups[1].Value
        $rest = $line.Substring($m.Groups[0].Length)
        $m2 = [regex]::Match($rest, '^\s*,\s*(-{1,2}[A-Za-z][A-Za-z0-9-]*)')
        if ($m2.Success) { $declared += $m2.Groups[1].Value }
    }
    return ($declared | Select-Object -Unique)
}

function Get-HelpDefinitions {
    param([string]$Text)
    $defs = @()
    $current = $null
    foreach ($line in ($Text -split "`n")) {
        $m = [regex]::Match($line, '^\s+(-{1,2}[A-Za-z][A-Za-z0-9-]*)')
        if ($m.Success) {
            if ($null -ne $current) { $defs += $current }
            $current = [pscustomobject]@{
                Option      = $m.Groups[1].Value
                Description = $line.Substring($m.Groups[0].Length)
            }
        }
        elseif ($null -ne $current -and $line -match '^\s{4,}\S') {
            $current.Description += ' ' + $line.Trim()
        }
    }
    if ($null -ne $current) { $defs += $current }
    return $defs
}

function Get-OptionDescription {
    param($Definitions, [string]$Option)
    foreach ($d in $Definitions) {
        if ($d.Option -eq $Option) { return $d.Description }
    }
    return $null
}

function Get-ModelListFromHelp {
    param([string]$Text)
    $line = @($Text -split "`n" | Where-Object { $_ -match '^\s+--model\s' } | Select-Object -First 1)
    if ($line.Count -eq 0) { return $null }
    $m = [regex]::Match($line[0], 'Currently\s+supported:\s*\(([^)]*)\)')
    if (-not $m.Success) { return $null }
    return @($m.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
}

function Split-CommandLine {
    param([string]$Line)
    $tokens = @()
    $current = ''
    $inQuote = $false
    for ($i = 0; $i -lt $Line.Length; $i++) {
        $ch = $Line[$i]
        if ($ch -eq '"') { $inQuote = -not $inQuote; continue }
        if ($ch -eq ' ' -and -not $inQuote) {
            if ($current -ne '') { $tokens += $current; $current = '' }
            continue
        }
        $current += $ch
    }
    if ($current -ne '') { $tokens += $current }
    return $tokens
}

function Get-OptionValue {
    param([string[]]$Tokens, [string[]]$Names)
    for ($i = 0; $i -lt $Tokens.Count; $i++) {
        if ($Names -contains $Tokens[$i]) {
            if ($i + 1 -ge $Tokens.Count) { return $null }
            $v = $Tokens[$i + 1]
            if ($v -like '-*') { return $null }
            return $v
        }
    }
    return $null
}

function Get-ToolSet {
    param([string]$Value)
    $set = @($Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' } | Sort-Object)
    return ($set -join ',')
}

function Get-ExpectedRole {
    param([string]$Line, [string]$Context)
    if ($Line -match '<wrapup UUID>') { return 'wrapup' }
    if ($Line -match '<Explorer UUID>') { return 'db-explorer' }
    if ($Line -match '<Reviewer UUID>') { return 'reviewer' }
    if ($Line -match '<File Explorer UUID>') { return 'file-explorer' }
    if ($Context -match 'Max turns exceeded|wrap-up|wrapup') { return 'wrapup' }
    if ($Context -match 'Explorer') { return 'db-explorer' }
    if ($Context -match 'Reviewer') { return 'reviewer' }
    return 'unknown'
}

function Test-DuplicateOptions {
    param([string[]]$Tokens, [int]$Index, $Result)
    $groups = @(
        @('--tools'),
        @('--mcp-config'),
        @('--max-turns'),
        @('--model'),
        @('--session-id'),
        @('-r', '--resume'),
        @('-p', '--print')
    )
    foreach ($g in $groups) {
        $count = @($Tokens | Where-Object { $g -contains $_ }).Count
        if ($count -gt 1) {
            Add-ErrorItem $Result ("Example " + $Index + " declares " + ($g -join '/') + " more than once.")
        }
    }
}

function Test-RequiredOptions {
    param([string[]]$Tokens, [string[]]$Required, $Result)
    foreach ($opt in $Required) {
        if ($Tokens -notcontains $opt) {
            Add-ErrorItem $Result ("Required CLI option missing: " + $opt)
        }
    }
}

function Test-Models {
    param([string]$HelpText, [string]$ModelsText, $Result)
    if (-not $ModelsText.Contains('deepseek-v4.1-flash') -or -not $ModelsText.Contains('hy4flash-free')) {
        Add-ErrorItem $Result 'Model table must list both deepseek-v4.1-flash and hy4flash-free.'
    }
    $list = Get-ModelListFromHelp $HelpText
    if ($null -eq $list) {
        Add-WarnItem $Result 'Help does not show an explicit model list; account availability stays unknown.'
        return
    }
    if ($list -notcontains 'deepseek-v4.1-flash') {
        Add-ErrorItem $Result 'Default model deepseek-v4.1-flash is not in the explicit help model list.'
    }
    if ($list -notcontains 'hy4flash-free') {
        Add-WarnItem $Result 'hy4flash-free is not in the help model list; treat availability as unknown, not incompatible.'
    }
}

function Test-OneExample {
    param([string[]]$Tokens, [string[]]$Declared, [int]$Index, $Result, [string]$Context, [string]$Line)

    $used = @($Tokens | Where-Object { $_ -like '-*' -and $_ -ne '-' })
    foreach ($opt in $used) {
        if ($Declared -notcontains $opt) {
            Add-ErrorItem $Result ("Example " + $Index + " uses undeclared option: " + $opt)
        }
    }
    Test-DuplicateOptions $Tokens $Index $Result

    $newCount = @($Tokens | Where-Object { $_ -eq '--session-id' }).Count
    $resumeCount = @($Tokens | Where-Object { $_ -eq '-r' -or $_ -eq '--resume' }).Count
    if (($newCount + $resumeCount) -ne 1) {
        Add-ErrorItem $Result ("Example " + $Index + " must have exactly one of --session-id or -r/--resume.")
    }
    else {
        if ($newCount -eq 1) {
            $sid = Get-OptionValue $Tokens @('--session-id')
            if ($null -eq $sid) { Add-ErrorItem $Result ("Example " + $Index + " --session-id has no value.") }
        }
        else {
            $rid = Get-OptionValue $Tokens @('-r', '--resume')
            if ($null -eq $rid) { Add-ErrorItem $Result ("Example " + $Index + " -r/--resume has no value.") }
        }
    }

    $promptIndex = -1
    for ($i = 0; $i -lt $Tokens.Count; $i++) {
        if ($Tokens[$i] -eq '-p' -or $Tokens[$i] -eq '--print') { $promptIndex = $i; break }
    }
    if ($promptIndex -lt 0) {
        Add-ErrorItem $Result ("Example " + $Index + " has no -p/--print prompt token.")
    }
    else {
        if ($promptIndex + 1 -ge $Tokens.Count -or $Tokens[$promptIndex + 1] -like '-*') {
            Add-ErrorItem $Result ("Example " + $Index + " -p/--print has no prompt text.")
        }
        for ($i = $promptIndex + 2; $i -lt $Tokens.Count; $i++) {
            if ($Tokens[$i] -like '-*') {
                Add-ErrorItem $Result ("Example " + $Index + " places a CLI option after -p/--print.")
                break
            }
        }
    }

    $role = Get-ExpectedRole -Line $Line -Context $Context
    if ($role -eq 'unknown') {
        Add-ErrorItem $Result ("Example " + $Index + " role cannot be confirmed from context or placeholders.")
        return
    }

    $toolValue = Get-OptionValue $Tokens @('--tools')
    if ($null -eq $toolValue) {
        Add-ErrorItem $Result ("Example " + $Index + " --tools has no value.")
        return
    }
    $toolSet = Get-ToolSet $toolValue
    $hasStrict = $Tokens -contains '--strict-mcp-config'
    $hasMcpConfig = $Tokens -contains '--mcp-config'
    $mcpValue = Get-OptionValue $Tokens @('--mcp-config')

    $expectedToolSet = 'Glob,Grep,Read'
    if ($role -eq 'db-explorer') { $expectedToolSet = 'DeferExecuteTool,Read,ToolSearch' }
    elseif ($role -eq 'wrapup') { $expectedToolSet = 'Read' }
    if ($toolSet -ne $expectedToolSet) {
        Add-ErrorItem $Result ("Example " + $Index + " expected role " + $role + " requires tools " + $expectedToolSet + " but found " + $toolSet + ".")
    }

    if ($role -eq 'reviewer' -or $role -eq 'file-explorer') {
        if (-not $hasStrict) { Add-ErrorItem $Result ("Example " + $Index + " " + $role + " lacks --strict-mcp-config.") }
        if ($hasMcpConfig) { Add-ErrorItem $Result ("Example " + $Index + " " + $role + " must not load --mcp-config.") }
    }
    elseif ($role -eq 'db-explorer') {
        if (-not $hasStrict) { Add-ErrorItem $Result ("Example " + $Index + " DB Explorer lacks --strict-mcp-config.") }
        if (-not $hasMcpConfig) { Add-ErrorItem $Result ("Example " + $Index + " DB Explorer lacks --mcp-config.") }
        if ($hasMcpConfig -and $null -eq $mcpValue) { Add-ErrorItem $Result ("Example " + $Index + " --mcp-config has no value.") }
    }
    else {
        if (-not $hasStrict) { Add-ErrorItem $Result ("Example " + $Index + " wrap-up lacks --strict-mcp-config.") }
        if ($hasMcpConfig) { Add-ErrorItem $Result ("Example " + $Index + " wrap-up must not load --mcp-config.") }
        if ($resumeCount -ne 1 -or $newCount -ne 0) {
            Add-ErrorItem $Result ("Example " + $Index + " wrap-up must resume with -r/--resume.")
        }
        $turns = Get-OptionValue $Tokens @('--max-turns')
        if ($turns -ne '3') { Add-ErrorItem $Result ("Example " + $Index + " wrap-up must use --max-turns 3.") }
    }
}

function Test-Examples {
    param([string]$DocsText, [string[]]$Declared, $Result)
    $allLines = @($DocsText -split "`n")
    $indexes = @()
    for ($i = 0; $i -lt $allLines.Count; $i++) {
        if ($allLines[$i] -match '^\s*codebuddy\s+-') { $indexes += $i }
    }
    if ($indexes.Count -eq 0) {
        Add-ErrorItem $Result 'No formal codebuddy command example found in repository docs.'
        return
    }
    for ($n = 0; $n -lt $indexes.Count; $n++) {
        $idx = $indexes[$n]
        $contextParts = @()
        $start = $idx - 1
        $taken = 0
        while ($start -ge 0 -and $taken -lt 3) {
            $prev = $allLines[$start]
            if ($prev -match '^\s*codebuddy\s+-') { break }
            $t = $prev.Trim()
            if ($t -ne '' -and $t -notmatch '^```') { $contextParts = @($t) + $contextParts; $taken++ }
            $start--
        }
        $context = $contextParts -join ' '
        $tokens = @(Split-CommandLine $allLines[$idx])
        Test-OneExample $tokens $Declared ($n + 1) $Result $context $allLines[$idx]
    }
    Add-InfoItem $Result ("Formal command examples checked: " + $indexes.Count)
}

function Test-OptionalCapabilities {
    param([string[]]$Tokens, [string]$HelpText, $Result)
    $defs = @(Get-HelpDefinitions $HelpText)

    if ($Tokens -notcontains '--permission-mode') {
        Add-WarnItem $Result 'Optional candidate capability not confirmed: --permission-mode'
    }
    else {
        $desc = Get-OptionDescription $defs '--permission-mode'
        if ($null -eq $desc -or -not $desc.Contains('dontAsk')) {
            Add-WarnItem $Result 'Optional candidate capability dontAsk not confirmed in --permission-mode description.'
        }
    }

    if ($Tokens -notcontains '--verbose') {
        Add-WarnItem $Result 'Optional cost capability not confirmed: --verbose'
    }
    if ($Tokens -notcontains '--output-format') {
        Add-WarnItem $Result 'Optional cost capability not confirmed: --output-format'
    }
    else {
        $desc = Get-OptionDescription $defs '--output-format'
        if ($null -eq $desc -or -not $desc.Contains('stream-json')) {
            Add-WarnItem $Result 'Optional cost capability stream-json not confirmed in --output-format description.'
        }
    }

    if ($Tokens -notcontains '--context-window') {
        Add-WarnItem $Result 'Optional window capability not confirmed: --context-window'
    }
}

function Invoke-Check {
    param([string]$HelpText, [string]$VersionText, [string]$DelegateText, [string]$ModelsText, [string]$DocsText,
          [int]$CliHelpExit = 0, [int]$CliVersionExit = 0)
    $result = New-CheckResult
    if ($CliHelpExit -ne 0 -or $CliVersionExit -ne 0) {
        Set-Incomplete $result 'CLI call failed; compatibility check cannot complete.'
        return $result
    }
    if ([string]::IsNullOrWhiteSpace($HelpText)) {
        Set-Incomplete $result 'Help text is empty; compatibility check cannot complete.'
        return $result
    }
    $version = Get-ValidatedVersion $VersionText
    if ($null -eq $version) {
        Set-Incomplete $result 'Version text is empty or not a recognized version format; check cannot complete.'
        return $result
    }
    $declared = @(Get-HelpOptionDeclarations $HelpText)
    $required = @('--model', '--effort', '--autocompact', '--max-turns', '--tools',
                  '--allowedTools', '--disallowedTools', '--strict-mcp-config', '--mcp-config',
                  '--session-id', '-r', '--resume', '-p', '--print', '--append-system-prompt', '-y')
    Test-RequiredOptions $declared $required $result
    Test-Models $HelpText $ModelsText $result
    Test-Examples $DocsText $declared $result
    if (-not $DelegateText.Contains('--allowedTools') -or -not $DelegateText.Contains('--disallowedTools')) {
        Add-ErrorItem $result 'Role/permission example missing --allowedTools or --disallowedTools.'
    }
    Test-OptionalCapabilities $declared $HelpText $result
    Add-InfoItem $result ('CodeBuddy version ' + $version)
    return $result
}

function Format-Report {
    param($Result, [string]$Mode)
    [Console]::Out.WriteLine("MODE " + $Mode)
    foreach ($i in $Result.Infos) { [Console]::Out.WriteLine("INFO " + $i) }
    foreach ($w in $Result.Warns) { [Console]::Out.WriteLine("WARN " + $w) }
    foreach ($e in $Result.Errors) { [Console]::Out.WriteLine("ERROR " + $e) }
    if ($Result.Incomplete) { [Console]::Out.WriteLine('RESULT check could not complete') }
    elseif ($Result.Pass) { [Console]::Out.WriteLine('RESULT required checks passed') }
    else { [Console]::Out.WriteLine('RESULT required checks failed') }
}

function Get-SampleHelp {
    return @'
  --model <model> Currently supported: (default-model, deepseek-v4.1-flash, hy4flash-free)
  --effort <level> Reasoning effort level
  --autocompact <auto|tokens> Auto-compact window size
  --max-turns <number> Limit the number of agentic turns
  --tools <value> Restrict which built-in tools CodeBuddy can use
  --allowedTools <tools...> Tool names to allow
  --disallowedTools <tools...> Tool names to deny
  --strict-mcp-config Use just the MCP servers given by the config
  --mcp-config <fileOrString> Load MCP servers from a JSON file or string
  --session-id <uuid> Use a specific session ID for the conversation
  -r, --resume [sessionId] Resume a conversation
  -p, --print Print response and exit
  -y, --dangerously-skip-permissions Bypass permission prompts
  --append-system-prompt <prompt> Append additional content to the system prompt
  --permission-mode <mode> Default permission mode for this process.
      Choices: acceptEdits, bypassPermissions, default, plan, dontAsk, auto.
  --verbose Override verbose mode setting from config
  --context-window <auto|default|max|tokens> Context window budget
  --input-format <format> Input format, used only with --print.
      Choices: text or stream-json for streaming input.
  --output-format <format> Output format for --print.
      Choices: text, json or stream-json.
'@
}

function Get-SampleDocs {
    return @'
codebuddy --session-id "<Reviewer UUID>" --model deepseek-v4.1-flash --effort medium --tools "Read,Glob,Grep" --strict-mcp-config -y -p "review"
codebuddy -r "<Reviewer UUID>" --model deepseek-v4.1-flash --tools "Read,Glob,Grep" --strict-mcp-config -y -p "recheck"
codebuddy --session-id "<Explorer UUID>" --model deepseek-v4.1-flash --tools "Read,ToolSearch,DeferExecuteTool" --strict-mcp-config --mcp-config "<cfg>" -y -p "query"
codebuddy -r "<wrapup UUID>" --model deepseek-v4.1-flash --effort low --max-turns 3 --tools "Read" --strict-mcp-config -y -p "finish"
'@
}

function Get-SampleModels {
    return 'deepseek-v4.1-flash and hy4flash-free are listed.'
}

function Test-WarningContains {
    param($Result, [string]$Needle)
    foreach ($w in $Result.Warns) { if ($w.Contains($Needle)) { return $true } }
    return $false
}

function Invoke-SelfTest {
    $help = Get-SampleHelp
    $docs = Get-SampleDocs
    $models = Get-SampleModels
    $delegate = @'
--tools "Read,Glob,Grep"
--tools "Read,ToolSearch,DeferExecuteTool"
--strict-mcp-config
--allowedTools
--disallowedTools
'@
    $ok = $true

    $r1 = Invoke-Check $help '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST normal expected=pass actual=" + $(if ($r1.Pass -and -not $r1.Incomplete) { 'pass' } else { 'fail' }))
    if (-not $r1.Pass -or $r1.Incomplete) { $ok = $false }

    $missingRequired = $help.Replace('--max-turns <number> Limit the number of agentic turns', '')
    $r2 = Invoke-Check $missingRequired '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST missing-required expected=fail actual=" + $(if (-not $r2.Pass -and -not $r2.Incomplete) { 'fail' } else { 'pass' }))
    if ($r2.Pass -or $r2.Incomplete) { $ok = $false }

    $missingOptional = $help.Replace('  --verbose Override verbose mode setting from config', '').Replace('  --context-window <auto|default|max|tokens> Context window budget', '').Replace('text, json or stream-json', 'text or json')
    $r3 = Invoke-Check $missingOptional '2.191.3' $delegate $models $docs
    $r3ok = ($r3.Pass -and (Test-WarningContains $r3 'Optional cost capability not confirmed: --verbose'))
    [Console]::Out.WriteLine("SELFTEST missing-optional expected=pass-with-target-warning actual=" + $(if ($r3ok) { 'pass' } else { 'fail' }))
    if (-not $r3ok) { $ok = $false }

    $badModel = $help.Replace('deepseek-v4.1-flash', 'other-model')
    $r4 = Invoke-Check $badModel '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST model-not-listed expected=fail actual=" + $(if (-not $r4.Pass) { 'fail' } else { 'pass' }))
    if ($r4.Pass) { $ok = $false }

    $noList = $help.Replace('Currently supported: (default-model, deepseek-v4.1-flash, hy4flash-free)', 'Please provide the model ID')
    $r5 = Invoke-Check $noList '2.191.3' $delegate $models $docs
    $r5ok = ($r5.Pass -and (Test-WarningContains $r5 'Help does not show an explicit model list'))
    [Console]::Out.WriteLine("SELFTEST no-model-list expected=pass-with-target-warning actual=" + $(if ($r5ok) { 'pass' } else { 'fail' }))
    if (-not $r5ok) { $ok = $false }

    $extraOnly = $help.Replace('  --tools <value> Restrict which built-in tools CodeBuddy can use', '  --tools-extra <value> Not the tools option')
    $r6 = Invoke-Check $extraOnly '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST tools-extra-not-tools expected=fail actual=" + $(if (-not $r6.Pass) { 'fail' } else { 'pass' }))
    if ($r6.Pass) { $ok = $false }

    $bothIds = $docs.Replace('--session-id "<Reviewer UUID>" --model', '--session-id "<Reviewer UUID>" -r "<old>" --model')
    $r7 = Invoke-Check $help '2.191.3' $delegate $models $bothIds
    [Console]::Out.WriteLine("SELFTEST both-resume-and-session-id expected=fail actual=" + $(if (-not $r7.Pass) { 'fail' } else { 'pass' }))
    if ($r7.Pass) { $ok = $false }

    $mcpDescriptionOnly = $help.Replace('  --mcp-config <fileOrString> Load MCP servers from a JSON file or string', '  See --mcp-config in the configuration notes')
    $r8 = Invoke-Check $mcpDescriptionOnly '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST mcp-config-description-only expected=fail actual=" + $(if (-not $r8.Pass) { 'fail' } else { 'pass' }))
    if ($r8.Pass) { $ok = $false }

    $openTools = $docs.Replace('--tools "Read,Glob,Grep" --strict-mcp-config -y -p "review"', '--tools "Bash,Write" --strict-mcp-config -y -p "review"')
    $r9 = Invoke-Check $help '2.191.3' $delegate $models $openTools
    [Console]::Out.WriteLine("SELFTEST reviewer-open-tools expected=fail actual=" + $(if (-not $r9.Pass) { 'fail' } else { 'pass' }))
    if ($r9.Pass) { $ok = $false }

    $noStrict = $docs.Replace('--tools "Read,Glob,Grep" --strict-mcp-config -y -p "review"', '--tools "Read,Glob,Grep" -y -p "review"')
    $r9b = Invoke-Check $help '2.191.3' $delegate $models $noStrict
    [Console]::Out.WriteLine("SELFTEST reviewer-missing-strict expected=fail actual=" + $(if (-not $r9b.Pass) { 'fail' } else { 'pass' }))
    if ($r9b.Pass) { $ok = $false }

    $noSession = $docs.Replace('--session-id "<Reviewer UUID>" --model', '--model')
    $r10 = Invoke-Check $help '2.191.3' $delegate $models $noSession
    [Console]::Out.WriteLine("SELFTEST no-session-mode expected=fail actual=" + $(if (-not $r10.Pass) { 'fail' } else { 'pass' }))
    if ($r10.Pass) { $ok = $false }

    $r11 = Invoke-Check $help '' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST empty-version expected=incomplete actual=" + $(if ($r11.Incomplete) { 'incomplete' } else { 'pass' }))
    if (-not $r11.Incomplete) { $ok = $false }

    $r12 = Invoke-Check '' '2.191.3' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST empty-help expected=incomplete actual=" + $(if ($r12.Incomplete) { 'incomplete' } else { 'pass' }))
    if (-not $r12.Incomplete) { $ok = $false }

    $r13 = Invoke-Check $help 'not-a-version' $delegate $models $docs
    [Console]::Out.WriteLine("SELFTEST invalid-version expected=incomplete actual=" + $(if ($r13.Incomplete) { 'incomplete' } else { 'pass' }))
    if (-not $r13.Incomplete) { $ok = $false }

    $r14 = Invoke-Check $help '2.191.3 SENSITIVE_SAMPLE_DO_NOT_ECHO' $delegate $models $docs
    $captured = @()
    $captured += ('version=' + (Get-ValidatedVersion '2.191.3 SENSITIVE_SAMPLE_DO_NOT_ECHO'))
    $leak = ($captured -join ' ').Contains('SENSITIVE_SAMPLE_DO_NOT_ECHO')
    [Console]::Out.WriteLine("SELFTEST sensitive-version expected=incomplete-and-sanitized actual=" + $(if ($r14.Incomplete -and -not $leak) { 'incomplete-and-sanitized' } else { 'fail' }))
    if (-not $r14.Incomplete -or $leak) { $ok = $false }

    $r15 = Invoke-Check $help '2.191.3' $delegate $models $docs 1 0
    [Console]::Out.WriteLine("SELFTEST cli-help-failure expected=incomplete actual=" + $(if ($r15.Incomplete) { 'incomplete' } else { 'pass' }))
    if (-not $r15.Incomplete) { $ok = $false }

    $reviewerAsDb = $docs.Replace('--tools "Read,Glob,Grep" --strict-mcp-config -y -p "review"', '--tools "Read,ToolSearch,DeferExecuteTool" --strict-mcp-config --mcp-config "<test>" -y -p "review"')
    $r16 = Invoke-Check $help '2.191.3' $delegate $models $reviewerAsDb
    [Console]::Out.WriteLine("SELFTEST reviewer-with-db-tools expected=fail actual=" + $(if (-not $r16.Pass) { 'fail' } else { 'pass' }))
    if ($r16.Pass) { $ok = $false }

    $wrapupWithSearch = $docs.Replace('--max-turns 3 --tools "Read" --strict-mcp-config', '--max-turns 3 --tools "Read,Glob,Grep" --strict-mcp-config')
    $r17 = Invoke-Check $help '2.191.3' $delegate $models $wrapupWithSearch
    [Console]::Out.WriteLine("SELFTEST wrapup-with-search-tools expected=fail actual=" + $(if (-not $r17.Pass) { 'fail' } else { 'pass' }))
    if ($r17.Pass) { $ok = $false }

    $duplicateTools = $docs.Replace('--tools "Read,Glob,Grep" --strict-mcp-config -y -p "review"', '--tools "Read,Glob,Grep" --tools "Bash,Write" --strict-mcp-config -y -p "review"')
    $r18 = Invoke-Check $help '2.191.3' $delegate $models $duplicateTools
    [Console]::Out.WriteLine("SELFTEST duplicate-tools expected=fail actual=" + $(if (-not $r18.Pass) { 'fail' } else { 'pass' }))
    if ($r18.Pass) { $ok = $false }

    $noOutputFormat = @($help -split "`n" | Where-Object { $_ -notmatch '^\s*--output-format\s' -and $_ -notmatch '^\s+Choices: text, json or stream-json\.' }) -join "`n"
    $r19 = Invoke-Check $noOutputFormat '2.191.3' $delegate $models $docs
    $r19ok = ($r19.Pass -and (Test-WarningContains $r19 'Optional cost capability not confirmed: --output-format'))
    [Console]::Out.WriteLine("SELFTEST output-format-missing expected=pass-with-target-warning actual=" + $(if ($r19ok) { 'pass' } else { 'fail' }))
    if (-not $r19ok) { $ok = $false }

    $inputOnlyStream = $help.Replace('      Choices: text, json or stream-json.', '      Choices: text or json.')
    $r20 = Invoke-Check $inputOnlyStream '2.191.3' $delegate $models $docs
    $r20ok = ($r20.Pass -and (Test-WarningContains $r20 'Optional cost capability stream-json not confirmed in --output-format description.'))
    [Console]::Out.WriteLine("SELFTEST input-only-stream-json expected=pass-with-target-warning actual=" + $(if ($r20ok) { 'pass' } else { 'fail' }))
    if (-not $r20ok) { $ok = $false }

    $noDontAsk = $help.Replace(', dontAsk', '')
    $r21 = Invoke-Check $noDontAsk '2.191.3' $delegate $models $docs
    $r21ok = ($r21.Pass -and (Test-WarningContains $r21 'Optional candidate capability dontAsk not confirmed in --permission-mode description.'))
    [Console]::Out.WriteLine("SELFTEST missing-dontask expected=pass-with-target-warning actual=" + $(if ($r21ok) { 'pass' } else { 'fail' }))
    if (-not $r21ok) { $ok = $false }

    $noOptionalParams = $help.Replace('  --context-window <auto|default|max|tokens> Context window budget', '').Replace('  --verbose Override verbose mode setting from config', '')
    $r22 = Invoke-Check $noOptionalParams '2.191.3' $delegate $models $docs
    $r22ok = ($r22.Pass -and (Test-WarningContains $r22 'Optional window capability not confirmed: --context-window') -and (Test-WarningContains $r22 'Optional cost capability not confirmed: --verbose'))
    [Console]::Out.WriteLine("SELFTEST missing-optional-params expected=pass-with-target-warnings actual=" + $(if ($r22ok) { 'pass' } else { 'fail' }))
    if (-not $r22ok) { $ok = $false }

    if ($ok) {
        [Console]::Out.WriteLine('SELFTEST all scenarios passed')
        return 0
    }
    [Console]::Out.WriteLine('SELFTEST one or more scenarios failed')
    return 1
}

try {
    $code = 0
    if ($SelfTest) {
        $code = Invoke-SelfTest
        exit $code
    }

    if (($HelpFile -and -not $VersionFile) -or (-not $HelpFile -and $VersionFile)) {
        [Console]::Out.WriteLine('ERROR -HelpFile and -VersionFile must be provided together.')
        exit 2
    }

    if ($HelpFile) {
        if (-not (Test-Path -LiteralPath $HelpFile -PathType Leaf) -or -not (Test-Path -LiteralPath $VersionFile -PathType Leaf)) {
            [Console]::Out.WriteLine('ERROR offline sample file not found.')
            exit 2
        }
        $helpText = Get-Content -LiteralPath $HelpFile -Raw -Encoding utf8
        $versionText = Get-Content -LiteralPath $VersionFile -Raw -Encoding utf8
        $mode = 'offline-samples'
        $helpExit = 0
        $versionExit = 0
    }
    else {
        $helpOutput = & codebuddy --help 2>$null
        $helpExit = $LASTEXITCODE
        $helpText = $helpOutput | Out-String
        $versionOutput = & codebuddy --version 2>$null
        $versionExit = $LASTEXITCODE
        $versionText = $versionOutput | Out-String
        $mode = 'local-cli'
    }

    $root = Split-Path -Parent $PSScriptRoot
    $delegatePath = Join-Path $root 'skills/codebuddy-delegate/SKILL.md'
    $modelsPath = Join-Path $root 'skills/codebuddy-delegate/references/models.md'
    $docsPaths = @(
        (Join-Path $root 'skills/codebuddy-delegate/SKILL.md'),
        (Join-Path $root 'skills/SD/SKILL.md'),
        (Join-Path $root 'skills/PLE/SKILL.md')
    )
    if (-not (Test-Path -LiteralPath $delegatePath -PathType Leaf) -or -not (Test-Path -LiteralPath $modelsPath -PathType Leaf)) {
        [Console]::Out.WriteLine('ERROR repository example or model table not found.')
        exit 2
    }
    $delegateText = Get-Content -LiteralPath $delegatePath -Raw -Encoding utf8
    $modelsText = Get-Content -LiteralPath $modelsPath -Raw -Encoding utf8
    $docsText = ''
    foreach ($path in $docsPaths) {
        if (Test-Path -LiteralPath $path -PathType Leaf) { $docsText += (Get-Content -LiteralPath $path -Raw -Encoding utf8) + "`n" }
    }

    $result = Invoke-Check $helpText $versionText $delegateText $modelsText $docsText $helpExit $versionExit
    Format-Report $result $mode
    if ($result.Incomplete) { exit 2 }
    if ($result.Pass) { exit 0 }
    exit 1
}
catch {
    [Console]::Out.WriteLine('ERROR check could not complete: ' + $_.Exception.GetType().Name)
    exit 2
}
