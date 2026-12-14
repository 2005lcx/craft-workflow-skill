<#
.SYNOPSIS
    将 craft-workflow 技能及“工作前必读前哨规则”无损部署到主流 AI 编程平台。
.DESCRIPTION
    支持五大主流 AI Agent 平台（全局部署或单项目部署）：
    - OpenAI Codex (~/.codex)
    - Google Antigravity (~/.gemini/config)
    - DeepSeek Harness (~/.dsh 或 $env:DSH_HOME，以及通用 ~/.agents)
    - Claude Code (~/.claude)
    - OpenCode (~/.config/opencode)

    采用带起止标记块（Managed Marker Block）的幂等注入机制，100% 保留用户原有的 AGENTS.md / CLAUDE.md 内容，并支持一键干净卸载。
#>
[CmdletBinding()]
param(
    [string[]]$Platforms = @("all"),
    [string]$ProjectPath = "",
    [string]$HomeDir = $HOME,
    [switch]$Uninstall,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$SkillSourceDir = Join-Path $RepoRoot "skills\craft-workflow"
$SnippetPath = Join-Path $RepoRoot "rules\AGENTS.snippet.md"
$AgyRuleSourcePath = Join-Path $RepoRoot "rules\antigravity-craft-workflow-guard.md"

$MarkerBegin = "<!-- BEGIN CRAFT-WORKFLOW-GUARD -->"
$MarkerEnd = "<!-- END CRAFT-WORKFLOW-GUARD -->"

$SnippetContent = [System.IO.File]::ReadAllText($SnippetPath, $Utf8NoBom).Trim()

<#
.SYNOPSIS
    以 UTF-8 无 BOM 编码安全读取文本文件。
#>
function Read-Utf8File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        return ""
    }
    return [System.IO.File]::ReadAllText($Path, $Utf8NoBom)
}

<#
.SYNOPSIS
    以 UTF-8 无 BOM 编码安全写入文本文件，自动创建父级目录。
#>
function Write-Utf8File {
    param(
        [string]$Path,
        [string]$Content
    )
    if ($DryRun) {
        Write-Host "[DryRun] 写入文件: $Path" -ForegroundColor Cyan
        return
    }
    $ParentDir = Split-Path -Parent $Path
    if ($ParentDir -and -not (Test-Path -LiteralPath $ParentDir)) {
        New-Item -ItemType Directory -Path $ParentDir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

<#
.SYNOPSIS
    同步或卸载目标平台的 craft-workflow 技能目录。
#>
function Sync-SkillDirectory {
    param(
        [string]$TargetSkillDir,
        [string]$Label
    )
    if ($Uninstall) {
        if (Test-Path -LiteralPath $TargetSkillDir) {
            if ($DryRun) {
                Write-Host "[DryRun] [$Label] 移除技能目录: $TargetSkillDir" -ForegroundColor Yellow
            } else {
                Remove-Item -LiteralPath $TargetSkillDir -Recurse -Force
                Write-Host "[$Label] 已移除技能目录: $TargetSkillDir" -ForegroundColor Green
            }
        }
        return
    }

    if ($DryRun) {
        Write-Host "[DryRun] [$Label] 同步技能目录 -> $TargetSkillDir" -ForegroundColor Cyan
        return
    }

    if (Test-Path -LiteralPath $TargetSkillDir) {
        Remove-Item -LiteralPath $TargetSkillDir -Recurse -Force
    }
    $ParentSkillsDir = Split-Path -Parent $TargetSkillDir
    if (-not (Test-Path -LiteralPath $ParentSkillsDir)) {
        New-Item -ItemType Directory -Path $ParentSkillsDir -Force | Out-Null
    }
    Copy-Item -LiteralPath $SkillSourceDir -Destination $TargetSkillDir -Recurse -Force
    Write-Host "[$Label] 已安装技能: $TargetSkillDir" -ForegroundColor Green
}

<#
.SYNOPSIS
    向目标 AGENTS.md 或 CLAUDE.md 无损幂等注入（或卸载剥离）工作前必读标记块。
#>
function Update-ManagedRuleBlock {
    param(
        [string]$RuleFilePath,
        [string]$Label
    )
    $Existing = Read-Utf8File -Path $RuleFilePath
    $Pattern = "(?s)\r?\n?$([regex]::Escape($MarkerBegin)).*?$([regex]::Escape($MarkerEnd))\r?\n?"

    if ($Uninstall) {
        if (-not (Test-Path -LiteralPath $RuleFilePath)) {
            return
        }
        if ($Existing -match $Pattern) {
            $Cleaned = ([regex]::Replace($Existing, $Pattern, "`n")).Trim()
            if ([string]::IsNullOrWhiteSpace($Cleaned)) {
                if ($DryRun) {
                    Write-Host "[DryRun] [$Label] 规则文件清空后删除: $RuleFilePath" -ForegroundColor Yellow
                } else {
                    Remove-Item -LiteralPath $RuleFilePath -Force
                    Write-Host "[$Label] 已移除空规则文件: $RuleFilePath" -ForegroundColor Green
                }
            } else {
                Write-Utf8File -Path $RuleFilePath -Content ($Cleaned + "`n")
                if (-not $DryRun) {
                    Write-Host "[$Label] 已无损剥离规则块（保留原有内容）: $RuleFilePath" -ForegroundColor Green
                }
            }
        }
        return
    }

    # 安装或幂等更新标记块
    if ([string]::IsNullOrWhiteSpace($Existing)) {
        $NewContent = $SnippetContent + "`n"
    } elseif ($Existing -match $Pattern) {
        $Replaced = [regex]::Replace($Existing, $Pattern, "`n`n$SnippetContent`n")
        $NewContent = $Replaced.Trim() + "`n"
    } else {
        $NewContent = $Existing.TrimEnd() + "`n`n" + $SnippetContent + "`n"
    }

    Write-Utf8File -Path $RuleFilePath -Content $NewContent
    if (-not $DryRun) {
        Write-Host "[$Label] 已更新工作前必读规则: $RuleFilePath" -ForegroundColor Green
    }
}

# 1. 单项目级部署模式（跨平台一份即通）
if (-not [string]::IsNullOrWhiteSpace($ProjectPath)) {
    $ResolvedProject = [System.IO.Path]::GetFullPath($ProjectPath)
    Write-Host "=== 项目级部署模式: $ResolvedProject ===" -ForegroundColor Magenta

    # .agents/skills/craft-workflow 被 Antigravity, Codex, DeepSeek Harness, OpenCode 原生支持
    Sync-SkillDirectory -TargetSkillDir (Join-Path $ResolvedProject ".agents\skills\craft-workflow") -Label "Project (.agents)"
    # .claude/skills/craft-workflow 供 Claude Code 项目级原生扫描
    Sync-SkillDirectory -TargetSkillDir (Join-Path $ResolvedProject ".claude\skills\craft-workflow") -Label "Project (.claude)"

    # 注入项目根目录 AGENTS.md 与 CLAUDE.md
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $ResolvedProject "AGENTS.md") -Label "Project AGENTS.md"
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $ResolvedProject "CLAUDE.md") -Label "Project CLAUDE.md"
    return
}

# 2. 全局级部署模式（按需选择或默认五大平台全装）
$Normalized = @()
foreach ($item in $Platforms) {
    foreach ($part in ($item -split ",")) {
        $trimmed = $part.Trim().ToLowerInvariant()
        if ($trimmed) { $Normalized += $trimmed }
    }
}

$InstallAll = ($Normalized -contains "all")
Write-Host "=== 全局部署模式 (Home: $HomeDir) ===" -ForegroundColor Magenta

# 跨平台共享技能池 ~/.agents/skills/craft-workflow
if ($InstallAll -or ($Normalized -contains "shared") -or ($Normalized -contains "deepseek") -or ($Normalized -contains "codex") -or ($Normalized -contains "opencode")) {
    Sync-SkillDirectory -TargetSkillDir (Join-Path $HomeDir ".agents\skills\craft-workflow") -Label "Shared (~/.agents)"
}

# [1] Google Antigravity
if ($InstallAll -or ($Normalized -contains "antigravity")) {
    Sync-SkillDirectory -TargetSkillDir (Join-Path $HomeDir ".gemini\config\skills\craft-workflow") -Label "Google Antigravity"
    $AgyRuleTarget = Join-Path $HomeDir ".gemini\config\rules\craft-workflow-guard.md"
    if ($Uninstall) {
        if (Test-Path -LiteralPath $AgyRuleTarget) {
            if ($DryRun) {
                Write-Host "[DryRun] [Google Antigravity] 移除常驻规则: $AgyRuleTarget" -ForegroundColor Yellow
            } else {
                Remove-Item -LiteralPath $AgyRuleTarget -Force
                Write-Host "[Google Antigravity] 已移除常驻规则: $AgyRuleTarget" -ForegroundColor Green
            }
        }
    } else {
        $AgyContent = [System.IO.File]::ReadAllText($AgyRuleSourcePath, $Utf8NoBom)
        Write-Utf8File -Path $AgyRuleTarget -Content $AgyContent
        if (-not $DryRun) {
            Write-Host "[Google Antigravity] 已安装 always_on 常驻规则: $AgyRuleTarget" -ForegroundColor Green
        }
    }
}

# [2] OpenAI Codex
if ($InstallAll -or ($Normalized -contains "codex")) {
    Sync-SkillDirectory -TargetSkillDir (Join-Path $HomeDir ".codex\skills\craft-workflow") -Label "OpenAI Codex"
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $HomeDir ".codex\AGENTS.md") -Label "OpenAI Codex"
}

# [3] DeepSeek Harness (dsh)
if ($InstallAll -or ($Normalized -contains "deepseek") -or ($Normalized -contains "dsh")) {
    $DshRoot = if ($env:DSH_HOME -and ($HomeDir -eq $HOME)) { $env:DSH_HOME } else { Join-Path $HomeDir ".dsh" }
    Sync-SkillDirectory -TargetSkillDir (Join-Path $DshRoot "skills\craft-workflow") -Label "DeepSeek Harness"
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $DshRoot "AGENTS.md") -Label "DeepSeek Harness"
}

# [4] Claude Code
if ($InstallAll -or ($Normalized -contains "claude")) {
    Sync-SkillDirectory -TargetSkillDir (Join-Path $HomeDir ".claude\skills\craft-workflow") -Label "Claude Code"
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $HomeDir ".claude\CLAUDE.md") -Label "Claude Code"
}

# [5] OpenCode
if ($InstallAll -or ($Normalized -contains "opencode")) {
    Sync-SkillDirectory -TargetSkillDir (Join-Path $HomeDir ".config\opencode\skills\craft-workflow") -Label "OpenCode"
    Update-ManagedRuleBlock -RuleFilePath (Join-Path $HomeDir ".config\opencode\AGENTS.md") -Label "OpenCode"
}

Write-Host "=== 执行完成（新开 AI 会话即可自动生效） ===" -ForegroundColor Magenta
