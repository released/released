# Check direct links in the profile tool table against the current GitHub names.
function Get-ProfileToolRepositories([string]$Readme) {
    $section = [regex]::Match($Readme, '(?ms)^## [^\r\n]*\bPC Software Tools[ \t]*\r?\n(.*?)(?=^## |\z)')
    if (!$section.Success) { throw 'PC Software Tools section is missing.' }
    $rows = @($section.Groups[1].Value -split '\r?\n' | Where-Object { $_ -match '^\s*\|' })
    if ($rows.Count -lt 3 -or $rows[0] -notmatch '^\|\s*Project\s*\|\s*Description\s*\|\s*$' -or
        $rows[1] -notmatch '^\|\s*-{3,}\s*\|\s*-{3,}\s*\|\s*$') {
        throw 'Expected a two-column PC Software Tools table.'
    }
    $seen = @{}
    foreach ($row in $rows | Select-Object -Skip 2) {
        if ($row -cnotmatch '^\|\s*\[[^\]\|]+\]\(https://github\.com/(released/[A-Za-z0-9_.-]+)\)\s*\|\s*[^|]+\|\s*$') {
            throw 'A PC Software Tools row has an invalid repository link or table structure.'
        }
        $key = $Matches[1]
        if ($seen.ContainsKey($key)) { throw "Duplicate PC Software Tools repository: $key" }
        $seen[$key] = $true
        $key
    }
}

function Assert-ProfileToolLinks([string]$Readme, [scriptblock]$Lookup = { param($key) Get-PcGitHubMetadata $key }) {
    $repositories = @(Get-ProfileToolRepositories $Readme)
    foreach ($key in $repositories) {
        try { $repo = & $Lookup $key }
        catch { throw "Tool link could not be verified: $key. $($_.Exception.Message)" }
        if (!$repo -or !$repo.PSObject.Properties['full_name'] -or !$repo.PSObject.Properties['visibility'] -or
            !$repo.PSObject.Properties['archived'] -or $repo.archived -isnot [bool]) {
            throw "Incomplete GitHub repository metadata: $key"
        }
        if ($repo.full_name -cne $key) { throw "Tool link does not match the current GitHub name: $key -> $($repo.full_name)" }
        if ($repo.visibility -cne 'public') { throw "Tool link is not public: $key" }
        if ($repo.archived) { throw "Tool link points to an archived repository: $key" }
    }
    Write-Host "PUBLIC TOOL LINKS VERIFIED: $($repositories.Count)"
}
