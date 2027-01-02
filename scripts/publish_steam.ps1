<#
.SYNOPSIS
    Civilization VI MP_QoL_Pack Windows publish / package / local install script.

.DESCRIPTION
    Validates MP_QoL_Pack against MP_QoL_Pack.modinfo, builds a clean staging folder
    under steam_publish/, and optionally:
      - Publishes/updates the mod on Steam Workshop via SteamCMD (default)
      - Packages an offline release .zip (use -PackageZip)
      - Installs directly to the local Civ 6 Mods folder (use -InstallLocal)

.EXAMPLE
    .\scripts\publish_steam.ps1 -SteamUser "your_steam_login" -ChangeNote "v1.3: Release update"

.EXAMPLE
    .\scripts\publish_steam.ps1 -SteamUser "your_steam_login" -WithPreview -ChangeNote "v1.3: Update cover image"

.EXAMPLE
    .\scripts\publish_steam.ps1 -DryRun

.EXAMPLE
    .\scripts\publish_steam.ps1 -SkipUpload -PackageZip -InstallLocal
#>

[CmdletBinding()]
param(
    [string]$SteamUser = "",
    [string]$PublishedFileId = "3863402268",
    [string]$ChangeNote = "",
    [string]$PreviewFile = "",
    [string]$Title = "",
    [string]$Description = "",
    [ValidateSet("", "0", "1", "2")]
    [string]$Visibility = "",
    [string]$SteamCmdPath = "",
    [switch]$SyncMetadata,
    [switch]$NoSyncMetadata,
    [switch]$WithPreview,
    [switch]$NoPreview,
    [switch]$PackageZip,
    [switch]$InstallLocal,
    [switch]$SkipUpload,
    [switch]$DryRun,
    [switch]$NoPause
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    [Console]::InputEncoding  = New-Object System.Text.UTF8Encoding($false)
} catch {
    # Ignore console encoding errors in non-interactive hosts
}

$AppId = "289070" # Sid Meier's Civilization VI
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ModDirName = "MP_QoL_Pack"
$ModSourceDir = Join-Path $RepoRoot $ModDirName
$ModInfoPath = Join-Path $ModSourceDir "MP_QoL_Pack.modinfo"
$PublishRoot = Join-Path $RepoRoot "steam_publish"
$WorkshopDescPath = Join-Path $RepoRoot "WORKSHOP_DESCRIPTION.md"
$DefaultPreviewFile = Join-Path $RepoRoot "assets\workshop_preview.jpg"
$StagingContentDir = Join-Path $PublishRoot "content"
$VdfPath = Join-Path $PublishRoot "workshop.vdf"
$ExcludedNames = @(".DS_Store", "Thumbs.db", "desktop.ini", ".git")
$ExcludedExtensions = @(".tmp", ".log")

function Write-Section([string]$Message) {
    Write-Host ""
    Write-Host "=== $Message ===" -ForegroundColor Cyan
}

function Convert-CivTextToPlain([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ""
    }
    $plain = $Text -replace '\[COLOR:[^\]]+\]', ''
    $plain = $plain -replace '\[ENDCOLOR\]', ''
    $plain = $plain -replace '\[NEWLINE\]', "`n"
    return $plain.Trim()
}

function Get-WorkshopDescription([string]$MarkdownPath) {
    if (-not (Test-Path -LiteralPath $MarkdownPath)) {
        return ""
    }
    $raw = [System.IO.File]::ReadAllText($MarkdownPath, [System.Text.Encoding]::UTF8)
    $match = [regex]::Match($raw, '(?s)```bbcode\r?\n(.*?)\r?\n```')
    if ($match.Success) {
        return $match.Groups[1].Value.Trim()
    }
    return ""
}

function Wait-BeforeExit {
    if ($NoPause -or $env:PUBLISH_STEAM_FROM_BAT -eq "1") {
        return
    }
    try {
        if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
            Write-Host ""
            Read-Host "按回车键关闭窗口" | Out-Null
        }
    } catch {
        # Ignore Read-Host errors in non-interactive hosts
    }
}

function Escape-VdfValue([string]$Value) {
    if ($null -eq $Value) {
        return ""
    }
    $escaped = $Value.Replace('\', '\\')
    $escaped = $escaped.Replace('"', '\"')
    $escaped = $escaped.Replace("`r`n", "`n").Replace("`r", "`n").Replace("`n", "\n")
    return $escaped
}

function Copy-CleanModTree([string]$SourceDir, [string]$DestDir) {
    if (Test-Path -LiteralPath $DestDir) {
        Remove-Item -LiteralPath $DestDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $DestDir -Force | Out-Null

    $sourceRootFull = (Resolve-Path -LiteralPath $SourceDir).Path.TrimEnd('\', '/')
    $copiedCount = 0

    Get-ChildItem -LiteralPath $sourceRootFull -Recurse -Force | ForEach-Object {
        $item = $_
        $relativePath = $item.FullName.Substring($sourceRootFull.Length).TrimStart('\', '/')
        $segments = $relativePath.Split([char[]]@('\', '/'))
        $shouldExclude = $false
        foreach ($seg in $segments) {
            if ($ExcludedNames -contains $seg -or $seg.StartsWith("._")) {
                $shouldExclude = $true
                break
            }
        }
        if ($shouldExclude) {
            return
        }
        if (-not $item.PSIsContainer -and ($ExcludedExtensions -contains $item.Extension.ToLowerInvariant())) {
            return
        }

        $targetPath = Join-Path $DestDir $relativePath

        if ($item.PSIsContainer) {
            if (-not (Test-Path -LiteralPath $targetPath)) {
                New-Item -ItemType Directory -Path $targetPath -Force | Out-Null
            }
        } else {
            $parentDir = Split-Path -Parent $targetPath
            if (-not (Test-Path -LiteralPath $parentDir)) {
                New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
            }
            Copy-Item -LiteralPath $item.FullName -Destination $targetPath -Force
            $copiedCount++
        }
    }

    return $copiedCount
}

function Resolve-SteamCmd([string]$CustomPath, [string]$PublishDir) {
    if (-not [string]::IsNullOrWhiteSpace($CustomPath)) {
        if (Test-Path -LiteralPath $CustomPath) {
            return (Resolve-Path -LiteralPath $CustomPath).Path
        }
        throw "Specified SteamCmdPath not found: $CustomPath"
    }

    $cmdInPath = Get-Command "steamcmd.exe" -ErrorAction SilentlyContinue
    if ($null -ne $cmdInPath) {
        return $cmdInPath.Source
    }

    $candidates = @(
        (Join-Path $PublishDir "steamcmd\steamcmd.exe"),
        "C:\steamcmd\steamcmd.exe",
        "D:\steamcmd\steamcmd.exe",
        (Join-Path $env:LOCALAPPDATA "steamcmd\steamcmd.exe")
    )

    foreach ($candidate in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($candidate) -and (Test-Path -LiteralPath $candidate)) {
            return $candidate
        }
    }

    Write-Host "未在系统中找到 steamcmd.exe。" -ForegroundColor Yellow
    $answer = Read-Host "是否自动从 Valve 官方下载 SteamCMD 到 steam_publish\steamcmd\ ？[Y/n]"
    if (-not [string]::IsNullOrWhiteSpace($answer) -and $answer.Trim().ToLowerInvariant() -notin @("y", "yes")) {
        throw "未找到 steamcmd.exe，已取消上传。请先安装 SteamCMD 或通过 -SteamCmdPath 指定路径。"
    }

    $steamCmdDir = Join-Path $PublishDir "steamcmd"
    $steamCmdZip = Join-Path $PublishDir "steamcmd.zip"
    New-Item -ItemType Directory -Path $steamCmdDir -Force | Out-Null

    Write-Host "正在下载 Valve 官方 SteamCMD..." -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri "https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip" -OutFile $steamCmdZip -UseBasicParsing
    Expand-Archive -LiteralPath $steamCmdZip -DestinationPath $steamCmdDir -Force
    Remove-Item -LiteralPath $steamCmdZip -Force -ErrorAction SilentlyContinue

    $downloadedExe = Join-Path $steamCmdDir "steamcmd.exe"
    if (-not (Test-Path -LiteralPath $downloadedExe)) {
        throw "SteamCMD 解压后未找到 steamcmd.exe: $downloadedExe"
    }
    Write-Host "SteamCMD 已就绪: $downloadedExe" -ForegroundColor Green
    return $downloadedExe
}

function Invoke-Publish {
# 1. Validate mod folder and parse MP_QoL_Pack.modinfo
Write-Section "1. 校验整合包文件与元数据"

if (-not (Test-Path -LiteralPath $ModInfoPath)) {
    throw "未找到 modinfo 文件: $ModInfoPath"
}

$modInfoRaw = [System.IO.File]::ReadAllText($ModInfoPath, [System.Text.Encoding]::UTF8)
[xml]$modXml = $modInfoRaw

$modUuid = [string]$modXml.Mod.id
$modVersion = [string]$modXml.Mod.version
if ([string]::IsNullOrWhiteSpace($modVersion)) {
    $modVersion = "1.0"
}

$locTitle = ""
$locDesc = ""
foreach ($textNode in $modXml.Mod.LocalizedText.Text) {
    if ($textNode.id -eq "LOC_MPPACK_NAME") {
        $locTitle = Convert-CivTextToPlain ([string]$textNode.zh_Hans_CN)
    } elseif ($textNode.id -eq "LOC_MPPACK_DESCRIPTION") {
        $locDesc = Convert-CivTextToPlain ([string]$textNode.zh_Hans_CN)
    }
}

$workshopDesc = Get-WorkshopDescription -MarkdownPath $WorkshopDescPath
$defaultDesc = if (-not [string]::IsNullOrWhiteSpace($workshopDesc)) { $workshopDesc } else { $locDesc }
$defaultDescSource = if (-not [string]::IsNullOrWhiteSpace($workshopDesc)) { "WORKSHOP_DESCRIPTION.md" } else { "MP_QoL_Pack.modinfo (回退)" }

$declaredFiles = @()
if ($null -ne $modXml.Mod.Files -and $null -ne $modXml.Mod.Files.File) {
    $declaredFiles = @($modXml.Mod.Files.File)
}

$missingFiles = New-Object System.Collections.Generic.List[string]
foreach ($relFileObj in $declaredFiles) {
    $relFile = if ($relFileObj -is [System.Xml.XmlElement]) { $relFileObj.InnerText.Trim() } else { ([string]$relFileObj).Trim() }
    if ([string]::IsNullOrWhiteSpace($relFile)) {
        continue
    }
    $relNormalized = $relFile.Replace('/', '\')
    $fullFile = Join-Path $ModSourceDir $relNormalized
    if (-not (Test-Path -LiteralPath $fullFile)) {
        $missingFiles.Add($relFile)
    }
}

if ($missingFiles.Count -gt 0) {
    Write-Host "发现 MP_QoL_Pack.modinfo 中声明但缺失的文件:" -ForegroundColor Red
    foreach ($mf in $missingFiles) {
        Write-Host "  - $mf" -ForegroundColor Red
    }
    throw "整合包文件完整性校验失败（缺失 $($missingFiles.Count) 个文件），已中止发布。"
}

Write-Host "Mod 名称  : $locTitle"
Write-Host "Mod UUID  : $modUuid"
Write-Host "Mod 版本  : v$modVersion"
Write-Host "校验文件  : $($declaredFiles.Count) 个（全部存在）" -ForegroundColor Green

# 2. Prepare clean staging directory
Write-Section "2. 准备干净的发布暂存目录"
New-Item -ItemType Directory -Path $PublishRoot -Force | Out-Null
$copiedFiles = Copy-CleanModTree -SourceDir $ModSourceDir -DestDir $StagingContentDir
Write-Host "已复制 $copiedFiles 个文件到: $StagingContentDir" -ForegroundColor Green

# Optional: Offline ZIP packaging
if ($PackageZip) {
    Write-Section "离线分发 ZIP 打包"
    $zipStageRoot = Join-Path $PublishRoot "zip_stage"
    $zipModDir = Join-Path $zipStageRoot $ModDirName
    if (Test-Path -LiteralPath $zipStageRoot) {
        Remove-Item -LiteralPath $zipStageRoot -Recurse -Force
    }
    Copy-CleanModTree -SourceDir $StagingContentDir -DestDir $zipModDir | Out-Null

    $zipPath = Join-Path $PublishRoot ("{0}_v{1}.zip" -f $ModDirName, $modVersion)
    if (Test-Path -LiteralPath $zipPath) {
        Remove-Item -LiteralPath $zipPath -Force
    }
    Compress-Archive -Path $zipModDir -DestinationPath $zipPath -CompressionLevel Optimal
    Remove-Item -LiteralPath $zipStageRoot -Recurse -Force
    Write-Host "已生成离线分发包: $zipPath" -ForegroundColor Green
    Write-Host "队友解压后直接放入: Documents\My Games\Sid Meier's Civilization VI\Mods\" -ForegroundColor DarkGray
}

# Optional: Local Windows Civ 6 Mods install
if ($InstallLocal) {
    Write-Section "安装到本地文明 6 Mods 目录"
    $documentsDir = [Environment]::GetFolderPath("MyDocuments")
    $civModsRoot = Join-Path $documentsDir "My Games\Sid Meier's Civilization VI\Mods"
    $localModDir = Join-Path $civModsRoot $ModDirName
    New-Item -ItemType Directory -Path $civModsRoot -Force | Out-Null
    $installedCount = Copy-CleanModTree -SourceDir $StagingContentDir -DestDir $localModDir
    Write-Host "已安装 $installedCount 个文件到: $localModDir" -ForegroundColor Green
}

if ($SkipUpload -and -not $DryRun) {
    Write-Host ""
    Write-Host "已按要求跳过 Steam Workshop 上传（-SkipUpload）。" -ForegroundColor Yellow
    Write-Host "[成功] 本地操作已完成。" -ForegroundColor Green
    return 0
}

# 3. Validate optional PreviewFile and build workshop.vdf
Write-Section "3. 生成 Steam Workshop VDF 配置"

$resolvedPreview = ""
if (-not $NoPreview) {
    $previewCandidate = $PreviewFile
    if ([string]::IsNullOrWhiteSpace($previewCandidate) -and $WithPreview) {
        $previewCandidate = $DefaultPreviewFile
    }
    if (-not [string]::IsNullOrWhiteSpace($previewCandidate)) {
        if (-not (Test-Path -LiteralPath $previewCandidate)) {
            throw "封面图文件不存在: $previewCandidate"
        }
        $previewItem = Get-Item -LiteralPath $previewCandidate
        $ext = $previewItem.Extension.ToLowerInvariant()
        if ($ext -notin @(".png", ".jpg", ".jpeg", ".gif")) {
            throw "Steam 创意工坊封面图仅支持 .png / .jpg / .jpeg / .gif，当前为: $ext"
        }
        if ($previewItem.Length -gt 1048576) {
            $sizeMB = [Math]::Round($previewItem.Length / 1048576.0, 2)
            throw "Steam 创意工坊封面图必须小于 1 MB（当前 ${sizeMB} MB），否则会触发 LegacyCloud/Limit Exceeded 报错。"
        }
        $resolvedPreview = $previewItem.FullName
    }
}

$isNewItem = ([string]::IsNullOrWhiteSpace($PublishedFileId) -or $PublishedFileId.Trim() -eq "0")
$effectivePublishedId = if ($isNewItem) { "0" } else { $PublishedFileId.Trim() }

if ([string]::IsNullOrWhiteSpace($ChangeNote)) {
    $defaultNote = "Release v$modVersion ($(Get-Date -Format 'yyyy-MM-dd'))"
    if ($DryRun) {
        $ChangeNote = $defaultNote
    } else {
        $inputNote = Read-Host "请输入本次更新日志 ChangeNote（直接回车默认: $defaultNote）"
        $ChangeNote = if ([string]::IsNullOrWhiteSpace($inputNote)) { $defaultNote } else { $inputNote.Trim() }
    }
}

$vdfLines = New-Object System.Collections.Generic.List[string]
$vdfLines.Add('"workshopitem"')
$vdfLines.Add('{')
$vdfLines.Add("`t`"appid`"`t`t`"$AppId`"")
$vdfLines.Add("`t`"publishedfileid`"`t`t`"$(Escape-VdfValue $effectivePublishedId)`"")
$vdfLines.Add("`t`"contentfolder`"`t`t`"$(Escape-VdfValue ($StagingContentDir.TrimEnd('\')))`"")

if (-not [string]::IsNullOrWhiteSpace($resolvedPreview)) {
    $vdfLines.Add("`t`"previewfile`"`t`t`"$(Escape-VdfValue $resolvedPreview)`"")
}

$effectiveVisibility = $Visibility
if ($isNewItem -and [string]::IsNullOrWhiteSpace($effectiveVisibility)) {
    $effectiveVisibility = "0"
}
if (-not [string]::IsNullOrWhiteSpace($effectiveVisibility)) {
    $vdfLines.Add("`t`"visibility`"`t`t`"$(Escape-VdfValue $effectiveVisibility)`"")
}

$shouldSyncMetadata = ($isNewItem -or (-not $NoSyncMetadata) -or $SyncMetadata)

$effectiveTitle = if (-not [string]::IsNullOrWhiteSpace($Title)) {
    $Title
} elseif ($shouldSyncMetadata) {
    $locTitle
} else {
    ""
}

$effectiveDesc = if (-not [string]::IsNullOrWhiteSpace($Description)) {
    $Description
} elseif ($shouldSyncMetadata) {
    $defaultDesc
} else {
    ""
}

if (-not [string]::IsNullOrWhiteSpace($effectiveTitle)) {
    $vdfLines.Add("`t`"title`"`t`t`"$(Escape-VdfValue $effectiveTitle)`"")
}
if (-not [string]::IsNullOrWhiteSpace($effectiveDesc)) {
    $vdfLines.Add("`t`"description`"`t`t`"$(Escape-VdfValue $effectiveDesc)`"")
}

$vdfLines.Add("`t`"changenote`"`t`t`"$(Escape-VdfValue $ChangeNote)`"")
$vdfLines.Add('}')

$vdfContent = ($vdfLines -join "`r`n") + "`r`n"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($VdfPath, $vdfContent, $utf8NoBom)

Write-Host "VDF 文件已生成: $VdfPath" -ForegroundColor Green
if ($isNewItem) {
    Write-Host "发布模式  : 创建全新创意工坊条目"
} else {
    Write-Host "发布模式  : 更新已有创意工坊条目 (PublishedFileID = $effectivePublishedId)"
}
if ([string]::IsNullOrWhiteSpace($resolvedPreview)) {
    Write-Host "封面图    : 跳过（默认不上传，保留创意工坊现有封面；如需上传请加 -WithPreview 或 -PreviewFile）" -ForegroundColor DarkGray
} else {
    Write-Host "封面图    : $resolvedPreview"
}
if ([string]::IsNullOrWhiteSpace($effectiveDesc)) {
    Write-Host "说明更新  : 跳过（-NoSyncMetadata）" -ForegroundColor DarkGray
} elseif (-not [string]::IsNullOrWhiteSpace($Description)) {
    Write-Host "说明更新  : 已启用（手动指定 -Description，$($effectiveDesc.Length) 字符）" -ForegroundColor Green
} else {
    Write-Host "说明更新  : 已启用（$defaultDescSource，$($effectiveDesc.Length) 字符）" -ForegroundColor Green
}

if ($DryRun) {
    Write-Section "DryRun 预览（未实际上传）"
    Write-Host $vdfContent
    Write-Host "[成功] DryRun 预览完成（未实际上传）。" -ForegroundColor Green
    return 0
}

# 4. Run SteamCMD
Write-Section "4. 调用 SteamCMD 上传到 Steam 创意工坊"

$resolvedSteamCmd = Resolve-SteamCmd -CustomPath $SteamCmdPath -PublishDir $PublishRoot

if ([string]::IsNullOrWhiteSpace($SteamUser)) {
    $SteamUser = Read-Host "请输入 Steam 登录账号名（不是昵称）"
    if ([string]::IsNullOrWhiteSpace($SteamUser)) {
        throw "Steam 登录账号不能为空。"
    }
}

Write-Host "即将启动 SteamCMD（如需输入密码或 Steam Guard 令牌，请按提示完成）：" -ForegroundColor Cyan
Write-Host "  SteamCMD : $resolvedSteamCmd"
Write-Host "  账号     : $SteamUser"
Write-Host "  VDF      : $VdfPath"
Write-Host ""

& $resolvedSteamCmd "+login" $SteamUser "+workshop_build_item" $VdfPath "+quit"
$exitCode = $LASTEXITCODE

if ($exitCode -ne 0) {
    Write-Section "发布失败"
    Write-Host "[失败] SteamCMD 返回非零退出码 ($exitCode)，发布失败！常见排查项：" -ForegroundColor Red
    Write-Host "  1. 首次发布或更新需先同意 Steam 创意工坊法律协议：" -ForegroundColor Yellow
    Write-Host "     https://steamcommunity.com/sharedfiles/workshoplegalagreement" -ForegroundColor Yellow
    Write-Host "  2. 若使用了 -WithPreview / -PreviewFile 且报 LegacyCloud / Preview 错误：请去掉封面参数跳过上传，再在创意工坊网页端手动上传 assets\workshop_preview.jpg。" -ForegroundColor Yellow
    Write-Host "  3. 若报 Access Denied / Limit Exceeded：请确认当前 Steam 账号拥有《文明 6》且是 PublishedFileID ($effectivePublishedId) 的作者。" -ForegroundColor Yellow
    Write-Host "  4. 若需创建全新条目，请加参数：-PublishedFileId 0" -ForegroundColor Yellow
    return $exitCode
}

# Read back publishedfileid in case a new item was created
$finalId = $effectivePublishedId
$updatedVdf = [System.IO.File]::ReadAllText($VdfPath, [System.Text.Encoding]::UTF8)
if ($updatedVdf -match '"publishedfileid"\s+"(\d+)"') {
    $finalId = $Matches[1]
}

Write-Section "发布完成"
Write-Host "[成功] 发布成功！" -ForegroundColor Green
Write-Host "PublishedFileID : $finalId" -ForegroundColor Green
Write-Host "创意工坊页面    : https://steamcommunity.com/sharedfiles/filedetails/?id=$finalId" -ForegroundColor Green
if ($isNewItem -and $finalId -ne "0") {
    Write-Host "提示：这是新创建的条目，请记下 PublishedFileID ($finalId) 并在 scripts\publish_steam.ps1 中更新默认值。" -ForegroundColor Yellow
}
return 0
}

$finalExitCode = 1
try {
    $finalExitCode = Invoke-Publish
} catch {
    Write-Section "发布失败"
    Write-Host "[失败] $($_.Exception.Message)" -ForegroundColor Red
    $finalExitCode = 1
} finally {
    Wait-BeforeExit
}
exit $finalExitCode
