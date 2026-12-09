<#
.SYNOPSIS
    Creates the unit-test project and the guide stub of a feature from tools/templates/.
.DESCRIPTION
    The name is the wiki guide in kebab case: Audio-Bus-Settings -> audio-bus-settings.
    Creates unit-test-projects/<name>/ (project.godot, <Pascal>Tests.csproj, feature.cfg, scenes, scripts, addons/truely_checks)
    and minimal-test-projects/<name>/ (example scenes and scripts). Replaces __FEATURE_PASCAL__, __FEATURE_KEBAB__, __FEATURE_TITLE__,
    __FEATURE_WIKI__ and __ISSUES__ in the copied files.
.EXAMPLE
    ./tools/new-feature.ps1 -Name audio-bus-settings -Issues 16
.EXAMPLE
    powershell -File ./tools/new-feature.ps1 -Name csv -Issues 5,68,279
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-z][a-z0-9]*(-[a-z0-9]+)*$')]
    [string]$Name,
    [Parameter(Mandatory = $true)]
    [string[]]$Issues
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')
$root = $script:RepoRoot
# powershell -File passes "5,68,279" as one string: split it, accept a leading '#'
$Issues = @($Issues | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ } | ForEach-Object { [int]($_.TrimStart('#')) })
$unit = Join-Path $root "unit-test-projects/$Name"
$guide = Join-Path $root "minimal-test-projects/$Name"
if (Test-Path $unit) { throw "Folder already exists: $unit" }
if (Test-Path $guide) { throw "Folder already exists: $guide" }

$words = $Name -split '-' | ForEach-Object { $_.Substring(0, 1).ToUpper() + $_.Substring(1) }
$pascal = $words -join ''
$wiki = $words -join '-'
$title = $words -join ' '

function Copy-Template([string]$From, [string]$To) {
    Copy-Item -Path (Join-Path $root $From) -Destination $To -Recurse
    # UIDs must be unique per project: Godot creates new ones on import
    Get-ChildItem -Path $To -Recurse -File -Filter *.uid | Remove-Item
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    Get-ChildItem -Path $To -Recurse -File | Where-Object { $_.Extension -in '.gd', '.cs', '.tscn', '.godot', '.cfg' } | ForEach-Object {
        $text = [IO.File]::ReadAllText($_.FullName)
        $text = $text -replace ' uid="uid://[a-z0-9]+"', ''
        $text = $text.Replace('__FEATURE_PASCAL__', $pascal).Replace('__FEATURE_KEBAB__', $Name).Replace('__FEATURE_TITLE__', $title)
        $text = $text.Replace('__FEATURE_WIKI__', $wiki).Replace('__ISSUES__', ($Issues -join ', '))
        [IO.File]::WriteAllText($_.FullName, $text, $utf8NoBom)
    }
}

Copy-Template 'tools/templates/unit-test' $unit
Rename-Item (Join-Path $unit 'unit-test.csproj') "${pascal}Tests.csproj"
# the template carries a placeholder version: take the one of the guides project (tools/use-engine.ps1 keeps it current)
$sdkVersion = [regex]::Match([IO.File]::ReadAllText((Join-Path $root 'minimal-test-projects/GuidesProject.csproj')), 'Sdk="Godot\.NET\.Sdk/([^"]+)"').Groups[1].Value
$newCsproj = Join-Path $unit "${pascal}Tests.csproj"
[IO.File]::WriteAllText($newCsproj, [regex]::Replace([IO.File]::ReadAllText($newCsproj), 'Sdk="Godot\.NET\.Sdk/[^"]+"', "Sdk=`"Godot.NET.Sdk/$sdkVersion`""))
Copy-Template 'tools/templates/guide' $guide
& (Join-Path $PSScriptRoot 'sync-shared.ps1')

Write-Host "Created unit-test-projects/$Name (issues $($Issues -join ', ')) and minimal-test-projects/$Name (C# namespace TruelyInteractive.$pascal)" -ForegroundColor Green
Write-Host "Next: minimal-test-projects/$Name Example.gd/.cs from the wiki guide, unit-test-projects/$Name Test.gd/.cs for the full API, then tools/run-checks.ps1 -Godot <exe> -Feature $Name"
