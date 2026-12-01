[CmdletBinding()]
param(
 [Parameter(Mandatory)][ValidateSet('Status','Break','Restore','Restart','Logs','Cleanup')][string]$Action,
 [string]$ContextPath = "$env:LOCALAPPDATA/CloudSecurityLab/day53-20261201/context.xml"
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$c=Import-Clixml -LiteralPath $ContextPath
$env:AZURE_CONFIG_DIR=$c.CliConfig
function Invoke-AzChecked([string[]]$Arguments) {
 $result=& az.cmd @Arguments --subscription $c.Subscription --only-show-errors
 if($LASTEXITCODE -ne 0){throw "Azure command failed: $($Arguments[0..1] -join ' ')"}
 return $result
}
function Save-Intent([string]$Text) {
 $c.LastIntent=[DateTime]::UtcNow.ToString('o')+' '+$Text
 $c|Export-Clixml -LiteralPath $ContextPath
}
$account=& az.cmd account show -o json --only-show-errors | ConvertFrom-Json
if($LASTEXITCODE -ne 0 -or $account.id -ne $c.Subscription -or $account.tenantId -ne $c.Tenant){throw 'Wrong Azure context. Stop; do not change subscription by guess.'}
$exists=Invoke-AzChecked @('group','exists','--name',$c.RG,'-o','tsv')
if($exists -eq 'false'){
 if($Action -eq 'Cleanup'){Write-Output 'CLEANUP_PASS: exact lesson resource group absent.'; return}
 throw 'Lesson resources absent. Do not recreate them by rerunning old state.'
}
$owner=Invoke-AzChecked @('group','show','--name',$c.RG,'--query','tags.labRun','-o','tsv')
if($owner -ne $c.Run){throw 'Resource group ownership mismatch.'}
$cred=[pscredential]::new('lab',(ConvertTo-SecureString $c.WebPassword -AsPlainText -Force))
$url="https://$($c.Web).azurewebsites.net"
switch($Action){
 'Status' {
  foreach($path in @('/health/live','/health/db')){
   $r=Invoke-WebRequest "$url$path" -Authentication Basic -Credential $cred -SkipHttpErrorCheck -TimeoutSec 30
   [pscustomobject]@{Path=$path;HTTP=[int]$r.StatusCode;Healthy=$r.StatusCode -eq 200}
  }
 }
 {$_ -in 'Break','Restore'} {
  $current=Invoke-AzChecked @('webapp','config','appsettings','list','-g',$c.RG,'-n',$c.Web,'--query',"[?name=='Sql__Database'].value | [0]",'-o','tsv')
  $desired=if($Action -eq 'Break'){$c.BadDatabase}else{$c.Database}
  if($current -notin @($c.Database,$c.BadDatabase)){throw 'Unexpected current database name. Investigate before changing it.'}
  Save-Intent "Set only Sql__Database from $current to $desired"
  Invoke-AzChecked @('webapp','config','appsettings','set','-g',$c.RG,'-n',$c.Web,'--settings',"Sql__Database=$desired",'-o','none')|Out-Null
  Write-Output "$Action setting saved. Allow up to two minutes for restart; then run Status."
 }
 'Restart' {
  Save-Intent 'Restart exact lesson web app; retain database'
  Invoke-AzChecked @('webapp','restart','-g',$c.RG,'-n',$c.Web,'-o','none')|Out-Null
  Write-Output 'Web app restart requested. Database unchanged.'
 }
 'Logs' {
  Write-Output 'Press Ctrl+C to finish viewing the log stream.'
  & az.cmd webapp log tail -g $c.RG -n $c.Web --subscription $c.Subscription
  if($LASTEXITCODE -ne 0){Write-Warning 'Log stream ended; use the Portal Log stream if needed.'}
 }
 'Cleanup' {
  $tf='C:/Tools/Terraform/terraform.exe'
  Save-Intent 'Destroy exact five-resource Day53 Terraform state; SQL data will be deleted'
  & $tf "-chdir=$($c.Folder)/terraform" plan -destroy '-out=cleanup.tfplan' -no-color *> "$($c.Folder)/terraform/cleanup-plan.log"
  if($LASTEXITCODE){throw 'Cleanup plan failed; no apply attempted.'}
  $plan=& $tf "-chdir=$($c.Folder)/terraform" show -json cleanup.tfplan|ConvertFrom-Json
  if($LASTEXITCODE){throw 'Could not inspect cleanup plan.'}
  $changes=@($plan.resource_changes|Where-Object {$_.change.actions -notcontains 'no-op'})
  if($changes.Count -ne 5){throw 'Expected exactly five lesson resources; inspect private cleanup plan.'}
  foreach($change in $changes){
   $resourceId=[string]$change.change.before.id
   $inScope=($resourceId -eq $c.RGId) -or $resourceId.StartsWith($c.RGId+'/',[StringComparison]::OrdinalIgnoreCase)
   if($change.change.actions.Count -ne 1 -or $change.change.actions[0] -ne 'delete' -or -not $inScope){throw 'Cleanup scope differs from recorded lesson.'}
  }
  & $tf "-chdir=$($c.Folder)/terraform" apply -no-color cleanup.tfplan *> "$($c.Folder)/terraform/cleanup-apply.log"
  if($LASTEXITCODE){throw 'Cleanup incomplete. Preserve private state and ask for recovery; do not delete another RG.'}
  $remaining=Invoke-AzChecked @('group','exists','--name',$c.RG,'-o','tsv')
  if($remaining -ne 'false'){throw 'Cleanup not yet verified.'}
  $c.Stage='CLEANUP VERIFIED'; $c|Export-Clixml $ContextPath
  Write-Output 'CLEANUP_PASS: exact lesson resource group absent. App Service plan and database removed.'
 }
}
