[CmdletBinding()]
param([switch]$DryRun,[switch]$Yes,[string]$TaskScopeFile,[string]$Message='Update profile repository links')
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'pc_tool_publish.ps1')
. (Join-Path $PSScriptRoot 'profile_links.ps1')
$root=Split-Path -Parent $PSScriptRoot
$target=@{Name='released';Path=$root;Branch='main';Remote='https://github.com/released/released.git';Visibility='PUBLIC';IdentityFiles=@('README.md');ReadmeTitle="Hi! I'm Released";DeliveryFiles=@()}
try {
    if($Yes -and !$TaskScopeFile){throw '-Yes requires a reviewed -TaskScopeFile.'}
    if($TaskScopeFile){
        $target.TaskScope=Read-PcTaskScope $target $TaskScopeFile
    } else {
        Assert-PcRepository $target
        $readmePath=Assert-PcPath $root 'README.md'
        $target.TaskScope=@{
            BaseHead=(Invoke-PcGit $root @('rev-parse','HEAD')).Text
            Entries=@{'README.md'=(Get-FileHash -LiteralPath $readmePath -Algorithm SHA256).Hash.ToLowerInvariant()}
        }
    }
    $plan=New-PcPublishPlan $target
    Assert-PcRemoteState $target
    Write-Host ('Repository: '+$target.Name+' -> '+$target.Remote+' ['+$target.Branch+']')
    Write-Host ('Paths selected for this publication: '+$plan.Snapshot.Pending.Count)
    foreach($path in $plan.Snapshot.Pending){Write-Host ('  '+$path)}
    if(!$plan.Snapshot.Pending.Count){Write-Host 'No changes in the selected scope.';exit 0}
    [void](Invoke-PcGit $root (@('diff','--check','HEAD','--')+$plan.Snapshot.Pending))
    if(!$DryRun -and !$Yes){
        $pendingDiff=Invoke-PcGit $root (@('diff','--stat','HEAD','--')+$plan.Snapshot.Pending)
        Write-Host $pendingDiff.Text
        if(!$TaskScopeFile){
            $readmeDiff=Invoke-PcGit $root @('diff','--no-ext-diff','--no-textconv','HEAD','--','README.md')
            Write-Host $readmeDiff.Text
        }
        if((Read-Host 'Type PUSH to commit and publish this repository') -cne 'PUSH'){Write-Host 'Canceled; no Git changes.';exit 0}
    }
    if($plan.Snapshot.Pending -contains 'README.md'){
        Assert-PcTaskFiles $target
        Assert-ProfileToolLinks ([IO.File]::ReadAllText((Assert-PcPath $root 'README.md')))
        Assert-PcTaskFiles $target
    }
    if($DryRun){Write-Host 'DRY RUN PASS; no fetch, index, commit or remote changes.';exit 0}
    Invoke-PcPublication @($plan) $Message
} catch {Write-Error -ErrorRecord $_ -ErrorAction Continue;exit 1}
