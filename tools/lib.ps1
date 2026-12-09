# Helpers shared by the scripts in tools/. Dot-source it: . (Join-Path $PSScriptRoot 'lib.ps1')
# Works in Windows PowerShell 5.1 and pwsh. ASCII only (5.1 reads a file without BOM as ANSI).

$script:RepoRoot = Split-Path -Parent $PSScriptRoot

function Get-TreeHash([string]$Dir) {
    # One hash over relative paths and contents (line endings ignored), so a changed, added or removed file shows.
    $base = (Resolve-Path $Dir).Path.TrimEnd('\', '/')
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $files = Get-ChildItem -Path $base -Recurse -File | Sort-Object { $_.FullName.Substring($base.Length).Replace('\', '/') }
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($base.Length).Replace('\', '/')
        $text = [IO.File]::ReadAllText($file.FullName).Replace("`r`n", "`n")
        $bytes = [Text.Encoding]::UTF8.GetBytes("$relative`n$text`n")
        [void]$sha.TransformBlock($bytes, 0, $bytes.Length, $null, 0)
    }
    [void]$sha.TransformFinalBlock([byte[]]@(), 0, 0)
    return ([BitConverter]::ToString($sha.Hash)).Replace('-', '').ToLowerInvariant()
}

function Get-FeatureIssues([string]$ProjectDir) {
    # feature.cfg: [feature] issues=[15, 71, 189]
    $cfg = Join-Path $ProjectDir 'feature.cfg'
    if (-not (Test-Path $cfg)) { return @() }
    $text = [IO.File]::ReadAllText($cfg)
    $match = [regex]::Match($text, '(?m)^\s*issues\s*=\s*\[([^\]]*)\]')
    if (-not $match.Success) { return @() }
    return @($match.Groups[1].Value -split '[,\s]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ })
}

function Get-UnitTestProjects {
    $root = Join-Path $script:RepoRoot 'unit-test-projects'
    if (-not (Test-Path $root)) { return @() }
    return @(Get-ChildItem -Path $root -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'feature.cfg') })
}

function Get-GuideFolders {
    $root = Join-Path $script:RepoRoot 'minimal-test-projects'
    if (-not (Test-Path $root)) { return @() }
    return @(Get-ChildItem -Path $root -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'scenes') })
}

function Resolve-ConsoleExe([string]$Godot) {
    # On Windows the editor exe is a GUI program (no exit code, no wait): use the console wrapper next to it.
    if (-not (Test-Path $Godot)) { throw "Godot executable not found: $Godot" }
    if ($Godot -match '\.exe$' -and $Godot -notmatch '[._]console\.exe$') {
        $candidates = @(($Godot -replace '\.exe$', '.console.exe'), ($Godot -replace '\.exe$', '_console.exe'))
        $console = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
        if (-not $console) { throw "Console executable not found next to the editor: $($candidates -join ' or ')" }
        return $console
    }
    return $Godot
}
