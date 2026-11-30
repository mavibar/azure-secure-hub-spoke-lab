[CmdletBinding()]
param(
    [string]$Proposal = "$PSScriptRoot/case/proposal.json",
    [string]$EvidenceDirectory = "$env:LOCALAPPDATA/CloudSecurityLab/day52-20261130",
    [switch]$AsObject
)
$ErrorActionPreference = 'Stop'
$p = Get-Content -LiteralPath $Proposal -Raw | ConvertFrom-Json
if ($p.caseId -ne 'CSL-MIG-052') { throw 'This checker supports only the prepared fictional case CSL-MIG-052.' }
$required = @('placementSubscription','governanceOwner','strategy','webTarget','databaseTarget',
    'authenticationMigration','dataScope','inboundAccess','databasePublicAccess','deploymentRole',
    'deploymentScope','requiredTests','requiredApprovals','decision')
foreach ($field in $required) {
    if ($field -notin $p.PSObject.Properties.Name -or $null -eq $p.$field) { throw "Missing proposal field: $field" }
}
function Finding([string]$Id, [bool]$Satisfied, [string]$Meaning) {
    [pscustomobject]@{ Check=$Id; Result=$(if($Satisfied){'PASS'}else{'REVIEW'}); Meaning=$Meaning }
}
$rows = @(
    Finding 'C1 Placement' ($p.placementSubscription -eq 'Workload' -and $p.governanceOwner -eq 'PlatformTeam') 'Workload placement preserves centrally owned governance.'
    Finding 'C2 Compatibility' ($p.strategy -eq 'Rehost' -and $p.webTarget -eq 'WindowsVM' -and $p.databaseTarget -eq 'SqlServerVM') 'For this no-redesign initial pilot, retain the Windows/SQL Server execution model.'
    Finding 'C3 Identity' ($p.authenticationMigration -eq 'ValidateExistingADPaths' -and 'EndToEndSignIn' -in $p.requiredTests -and 'DNS' -in $p.requiredTests) 'Identity and DNS must be validated; no automatic authentication conversion claim.'
    Finding 'C4 Data scope' (@(@('Database','Uploads','SqlAgentJobs') | Where-Object {$_ -notin $p.dataScope}).Count -eq 0 -and 'AppTransactions' -in $p.requiredTests) 'Include document storage and scheduled work, not just the database.'
    Finding 'C5 Exposure/access' ($p.inboundAccess -eq 'Private' -and $p.databasePublicAccess -is [bool] -and $p.databasePublicAccess -eq $false -and $p.deploymentRole -eq 'ScopedDeploymentRole' -and $p.deploymentScope -eq 'WorkloadRG') 'Plan private access and bounded deployment permissions; exact permissions still need review.'
    Finding 'C6 Acceptance' ($p.decision -eq 'HoldForPilot' -and @(@('DataReconciliation','Restore','Rollback') | Where-Object {$_ -notin $p.requiredTests}).Count -eq 0 -and @(@('ApplicationOwner','SecurityReviewer') | Where-Object {$_ -notin $p.requiredApprovals}).Count -eq 0) 'Require pilot evidence and named reviews before any cutover decision.'
)
New-Item -ItemType Directory -Path $EvidenceDirectory -Force | Out-Null
$stamp = [DateTimeOffset]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$record = [pscustomobject]@{
    CheckedUTC=[DateTimeOffset]::UtcNow.ToString('o'); Case='CSL-MIG-052'
    ProposalSHA256=(Get-FileHash -LiteralPath $Proposal -Algorithm SHA256).Hash
    Checks=$rows; Boundary='Local planning checks only. No Azure validation or deployment; no tests marked executed.'
}
$record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $EvidenceDirectory "$stamp-review.json")
if($AsObject){$rows}else{
    $rows | Format-Table -Wrap
    'PASS means the proposal contains this case-specific planning requirement. It is not permission to deploy or proof that Azure/app behavior is correct.'
}
