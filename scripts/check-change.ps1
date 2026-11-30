param(
    [Parameter(Mandatory = $true)]
    [string]$ChangeId,

    [ValidateSet('propose', 'design', 'apply', 'verification', 'change-review', 'code-review', 'context-sync', 'archive')]
    [string]$NextGate = 'apply',

    [string]$ProjectRoot = (Get-Location).Path,

    [string]$OpenSpecRoot
)

$ErrorActionPreference = "Stop"
$ProjectRoot = (Resolve-Path $ProjectRoot).Path
$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Add-Error([string]$Message) { $errors.Add($Message) | Out-Null }
function Add-Warning([string]$Message) { $warnings.Add($Message) | Out-Null }

function Get-AgentEnvValue([string]$Root, [string]$Name) {
    $envFile = Join-Path $Root ".agent-env.md"
    if (-not (Test-Path -LiteralPath $envFile)) { return $null }
    foreach ($line in Get-Content -LiteralPath $envFile -Encoding UTF8) {
        if ($line -match "^$Name=(.+)$") { return $Matches[1].Trim() }
    }
    return $null
}

function Resolve-ProjectPath([string]$Base, [string]$Path) {
    if ([System.IO.Path]::IsPathRooted($Path)) { return $Path }
    return Join-Path $Base $Path
}

function Test-File([string]$Path, [string]$Label, [bool]$Required = $true) {
    if (Test-Path -LiteralPath $Path) { return $true }
    if ($Required) { Add-Error "Missing ${Label}: $Path" } else { Add-Warning "Missing optional ${Label}: $Path" }
    return $false
}

function Test-Contains([string]$Path, [string[]]$Needles, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $content = Get-Content -LiteralPath $Path -Encoding UTF8 -Raw
    foreach ($needle in $Needles) {
        if ($content -notmatch [regex]::Escape($needle)) {
            Add-Error "${Label} missing required text: $needle"
        }
    }
}

function Test-Conclusion([string]$Path, [string]$Label, [string[]]$Allowed, [string[]]$Blocked) {
    if (-not (Test-Path -LiteralPath $Path)) { return }

    $lines = Get-Content -LiteralPath $Path -Encoding UTF8
    $explicitStatuses = New-Object System.Collections.Generic.List[string]

    foreach ($line in $lines) {
        $normalized = $line.Trim().Trim('`').Trim()
        if (-not $normalized) { continue }
        if ($normalized.Contains('|')) { continue }

        foreach ($status in @($Allowed + $Blocked)) {
            if ($normalized -eq $status) {
                $explicitStatuses.Add($status) | Out-Null
            }
        }
    }

    foreach ($bad in $Blocked) {
        if ($explicitStatuses -contains $bad) {
            Add-Error "${Label} conclusion blocks next gate: $bad"
        }
    }

    $hasAllowed = $false
    foreach ($ok in $Allowed) {
        if ($explicitStatuses -contains $ok) { $hasAllowed = $true }
    }

    if (-not $hasAllowed) {
        Add-Error "${Label} has no explicit allowed conclusion line (write one allowed value alone on its own line, without '|'): $($Allowed -join ', ')"
    }
}

function Test-TasksCompletion([string]$Path, [string]$Label) {
    if (-not (Test-Path -LiteralPath $Path)) { return }

    $lines = Get-Content -LiteralPath $Path -Encoding UTF8
    $unchecked = New-Object System.Collections.Generic.List[string]
    $total = 0

    foreach ($line in $lines) {
        if ($line -match '^\s*[-*]\s*\[(.)\]\s*(.*)$') {
            $total++
            $mark = $Matches[1]
            $text = $Matches[2].Trim()
            if ($mark -eq '~') { continue }
            if ($mark -ne 'x' -and $mark -ne 'X') { $unchecked.Add($text) | Out-Null }
        }
    }

    if ($total -eq 0) {
        Add-Warning "${Label} has no checkbox task items"
        return
    }

    if ($unchecked.Count -gt 0) {
        $preview = ($unchecked | Select-Object -First 5) -join '; '
        Add-Error "${Label} has $($unchecked.Count)/$total unfinished task(s) (use '- [~] reason' to exempt): $preview"
    }
}

function Test-RulesReadLog([string]$AnalysisPath, [string]$RulesRoot) {
    if (-not (Test-Path -LiteralPath $AnalysisPath)) { return }

    $content = Get-Content -LiteralPath $AnalysisPath -Encoding UTF8 -Raw
    if ($content -match 'rules[/\\]\*\.md') {
        Add-Error "00-change-analysis.md still contains the rules wildcard; list every rule file name individually in 已读上下文"
        return
    }

    if (-not (Test-Path -LiteralPath $RulesRoot)) {
        Add-Warning "rules directory not found: $RulesRoot"
        return
    }

    $expected = @(Get-ChildItem -LiteralPath $RulesRoot -Filter '*.md' -File | Sort-Object Name)
    if ($expected.Count -eq 0) { return }

    # 只认 "- 文件" 形式的列表行，避免正文引用被误判为已登记
    $lines = @(Get-Content -LiteralPath $AnalysisPath -Encoding UTF8)
    $missing = New-Object System.Collections.Generic.List[string]
    $blank = New-Object System.Collections.Generic.List[string]
    foreach ($file in $expected) {
        $name = [regex]::Escape($file.Name)
        $listed = @($lines | Where-Object { $_ -match ('^\s*-\s.*' + $name) })
        if ($listed.Count -eq 0) {
            $missing.Add($file.Name) | Out-Null
            continue
        }
        # 任一行在文件名冒号后写了状态即算已登记，空冒号视为未填
        if (@($listed | Where-Object { $_ -match '[:：]\s*\S' }).Count -eq 0) {
            $blank.Add($file.Name) | Out-Null
        }
    }

    if ($missing.Count -gt 0) {
        Add-Error "00-change-analysis.md missing $($missing.Count)/$($expected.Count) rule file name(s) in 已读上下文: $($missing -join ', ')"
    }
    if ($blank.Count -gt 0) {
        Add-Error "00-change-analysis.md rule line(s) without status, write 已读 or 不适用 + reason after the colon: $($blank -join ', ')"
    }
}

function Invoke-OpenSpecValidate([string]$Root, [string]$Label) {
    $validateArgs = @('validate', '--all', '--strict')
    $output = $null
    $exitCode = 0
    $validated = $false
    $prevEap = $ErrorActionPreference
    $prevConsoleEncoding = $null

    Push-Location $Root
    try {
        # stderr 携带校验失败明细，不能让 NativeCommandError 中断采集
        $ErrorActionPreference = 'Continue'
        # node 输出 UTF-8，默认 OEM 代码页会让中文需求名变成乱码
        try {
            $prevConsoleEncoding = [Console]::OutputEncoding
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        } catch {
            $prevConsoleEncoding = $null
        }

        $cmd = Get-Command openspec -ErrorAction SilentlyContinue
        if ($cmd) {
            try {
                $output = & $cmd.Source @validateArgs 2>&1
                $exitCode = $LASTEXITCODE
                $validated = $true
            } catch {
                $validated = $false
            }
        }

        if (-not $validated) {
            $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
            $npmCmd = Get-Command npm -ErrorAction SilentlyContinue
            $npmRoot = $null
            if ($npmCmd) {
                try { $npmRoot = (& $npmCmd.Source root -g 2>$null | Select-Object -First 1) } catch { $npmRoot = $null }
            }
            if (-not $npmRoot -and $nodeCmd) {
                $npmRoot = Join-Path (Split-Path $nodeCmd.Source -Parent) 'node_modules'
            }
            if ($npmRoot) {
                $cli = Join-Path $npmRoot '@fission-ai/openspec/bin/openspec.js'
                if (Test-Path -LiteralPath $cli) {
                    try {
                        $output = & node $cli @validateArgs 2>&1
                        $exitCode = $LASTEXITCODE
                        $validated = $true
                    } catch {
                        $validated = $false
                    }
                }
            }
        }
    } finally {
        if ($null -ne $prevConsoleEncoding) {
            try { [Console]::OutputEncoding = $prevConsoleEncoding } catch { }
        }
        Pop-Location
        $ErrorActionPreference = $prevEap
    }

    if (-not $validated) {
        Add-Warning "${Label}: openspec CLI unavailable, spec validation skipped (run 'openspec validate --all --strict' manually)"
        return
    }

    if ($exitCode -ne 0) {
        Add-Error "${Label}: openspec validate --all --strict reported failures"
        foreach ($line in @($output)) {
            if ("$line".Trim()) { Write-Host "$line" -ForegroundColor DarkYellow }
        }
    }
}

if (-not $OpenSpecRoot) {
    $envOpenSpecRoot = Get-AgentEnvValue $ProjectRoot "OPEN_SPEC_ROOT"
    if ($envOpenSpecRoot) { $OpenSpecRoot = Resolve-ProjectPath $ProjectRoot $envOpenSpecRoot }
}
if (-not $OpenSpecRoot) { $OpenSpecRoot = Join-Path $ProjectRoot "openspec" }
$OpenSpecRoot = (Resolve-Path $OpenSpecRoot).Path
$changeRoot = Join-Path $OpenSpecRoot "changes/$ChangeId"

Test-File $changeRoot "change directory" | Out-Null

$analysis = Join-Path $changeRoot "00-change-analysis.md"
$proposal = Join-Path $changeRoot "proposal.md"
$design = Join-Path $changeRoot "design.md"
$tasks = Join-Path $changeRoot "tasks.md"
$designReview = Join-Path $changeRoot "design-review.md"
$verification = Join-Path $changeRoot "verification-report.md"
$changeReview = Join-Path $changeRoot "change-review.md"
$codeReview = Join-Path $changeRoot "code-review.md"
$contextSync = Join-Path $changeRoot "context-sync-report.md"
$diffSummary = Join-Path $changeRoot "diff-summary.md"
$specsDir = Join-Path $changeRoot "specs"

if ($NextGate -in @('propose', 'design', 'apply', 'verification', 'change-review', 'code-review', 'context-sync', 'archive')) {
    Test-File $analysis "00-change-analysis.md" | Out-Null
    Test-Contains $analysis @("已确认事实", "合理推断", "待确认问题", "Gate") "00-change-analysis.md"
    Test-RulesReadLog $analysis (Join-Path $OpenSpecRoot "rules")
}

if ($NextGate -in @('design', 'apply', 'verification', 'change-review', 'code-review', 'context-sync', 'archive')) {
    Test-File $proposal "proposal.md" | Out-Null
    if (-not (Test-Path -LiteralPath $specsDir)) { Add-Warning "Missing specs directory: $specsDir" }
}

if ($NextGate -in @('apply', 'verification', 'change-review', 'code-review', 'context-sync', 'archive')) {
    Test-File $design "design.md" | Out-Null
    Test-File $tasks "tasks.md" | Out-Null
    Test-File $designReview "design-review.md" | Out-Null
    Test-Conclusion $designReview "design-review" @('PASS', 'PASS_WITH_NON_BLOCKING_COMMENTS') @('BLOCKED', 'FAIL')
}

if ($NextGate -in @('change-review', 'code-review', 'context-sync', 'archive')) {
    Test-File $verification "verification-report.md" | Out-Null
    Test-Conclusion $verification "verification" @('PASS', 'PASS_WITH_MANUAL_CHECKS') @('FAIL', 'BLOCKED')
    Test-TasksCompletion $tasks "tasks.md"
}

if ($NextGate -in @('context-sync', 'archive')) {
    Test-File $changeReview "change-review.md" | Out-Null
    Test-File $diffSummary "diff-summary.md" $false | Out-Null
    Test-Conclusion $changeReview "change-review" @('PASS', 'PASS_WITH_NON_BLOCKING_COMMENTS') @('BLOCKED', 'FAIL')
    Test-File $codeReview "code-review.md" | Out-Null
    Test-Conclusion $codeReview "code-review" @('PASS', 'PASS_WITH_NON_BLOCKING_COMMENTS') @('BLOCKED', 'FAIL')
}

if ($NextGate -in @('design', 'apply', 'archive')) {
    $specProjectRoot = Split-Path $OpenSpecRoot -Parent
    Invoke-OpenSpecValidate $specProjectRoot "spec"
}

if ($NextGate -eq 'archive') {
    Test-File $contextSync "context-sync-report.md" | Out-Null
    Test-Conclusion $contextSync "context-sync" @('PASS', 'PASS_WITH_MANUAL_CHECKS') @('BLOCKED', 'FAIL')
}

Write-Host "Change gate check: $ChangeId -> $NextGate"
if ($warnings.Count -gt 0) {
    Write-Host "WARNINGS:" -ForegroundColor Yellow
    $warnings | ForEach-Object { Write-Host "- $_" -ForegroundColor Yellow }
}
if ($errors.Count -gt 0) {
    Write-Host "FAILED:" -ForegroundColor Red
    $errors | ForEach-Object { Write-Host "- $_" -ForegroundColor Red }
    exit 1
}

Write-Host "PASS" -ForegroundColor Green
