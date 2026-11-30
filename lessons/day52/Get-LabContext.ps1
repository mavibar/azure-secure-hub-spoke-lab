[CmdletBinding()]
param([string]$Case = "$env:LOCALAPPDATA/CloudSecurityLab/day52-20261130")
$ErrorActionPreference = 'Stop'
$c = Import-Clixml (Join-Path $Case 'context.xml')
$env:AZURE_CONFIG_DIR = $c.CliConfig
$raw = & az.cmd account show --only-show-errors --output json
if($LASTEXITCODE){throw 'Azure sign-in unavailable. Ask the assistant; do not switch subscriptions by guesswork.'}
$account = $raw | ConvertFrom-Json
if($account.id -ne $c.Subscription -or $account.tenantId -ne $c.Tenant){throw 'Personal subscription/tenant mismatch'}
$raw = & az.cmd resource list --subscription $c.Subscription --only-show-errors --output json
if($LASTEXITCODE){throw 'Inventory read failed'}
$inventory = @($raw | ConvertFrom-Json)
$stamp = [DateTimeOffset]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$folder = Join-Path $Case $stamp
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$raw | Set-Content (Join-Path $folder 'azure-inventory.json')
$inventory | Select-Object name,type,resourceGroup,location | Export-Csv (Join-Path $folder 'azure-inventory-summary.csv') -NoTypeInformation
$inventory | Group-Object type | Select-Object Name,Count | Format-Table -AutoSize
"Checked personal subscription: $($account.name). Capture: $folder"
'Inventory is not a landing-zone, policy-compliance, access, cost or application-readiness assessment.'
