<#
.SYNOPSIS
    Copies tools/shared/checks (the source of FeatureTest) to addons/truely_checks of every unit-test project.
.DESCRIPTION
    Every project owns a copy, so it opens alone and needs no symlink. run-checks.ps1 fails when a copy differs
    from the source (hash over paths and contents). Change tools/shared/checks, then run this script.
.EXAMPLE
    ./tools/sync-shared.ps1
.EXAMPLE
    ./tools/sync-shared.ps1 -Check
#>
param(
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')
$source = Join-Path $script:RepoRoot 'tools/shared/checks'
$sourceHash = Get-TreeHash $source
$drift = 0
foreach ($project in Get-UnitTestProjects) {
    $copy = Join-Path $project.FullName 'addons/truely_checks'
    $same = (Test-Path $copy) -and ((Get-TreeHash $copy) -eq $sourceHash)
    if ($same) { continue }
    if ($Check) {
        Write-Host "DRIFT $($project.Name): addons/truely_checks differs from tools/shared/checks" -ForegroundColor Red
        $drift++
        continue
    }
    if (Test-Path $copy) { Remove-Item -Recurse -Force $copy }
    New-Item -ItemType Directory -Force $copy | Out-Null
    Copy-Item -Path (Join-Path $source '*') -Destination $copy -Recurse
    Write-Host "synced $($project.Name)"
}
if ($drift -gt 0) { exit 1 }
