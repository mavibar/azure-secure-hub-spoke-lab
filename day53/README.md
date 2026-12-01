# Day53 — CourseDesk support lesson

Prepared December 1, 2026. Complete OneNote/Markdown lesson with source and a narrowly scoped operational helper. Readiness is **BLOCKED**, not READY: Azure App Service plan creation returned a quota error and Azure SQL returned ProvisioningDisabled in East US. A read-only East US 2 capabilities check also reported SQL restricted. No web app or database was deployed. The only Terraform-managed resource created was the dedicated empty resource group, removed through the exact destroy plan during closeout.

## Validation actually performed

- Official portable .NET SDK10.0.404 downloaded and SHA512 verified; original system SDK/course source left unchanged.
- CourseDesk built/published successfully with Microsoft.Data.SqlClient8.0.0 from nuget.org; package lock retained. This establishes compilation, not database connectivity or scan clearance.
- Terraform1.16.2 / AzureRM5.4.0 initialized and validated. Reviewed plan contained five creates, no updates/deletes. Apply was blocked as above.
- Existing subscription budget readback:20 USD monthly. Current-month cost query returned no rows; billing acceptance remains unverified.
- Live CRUD, SQL permission checks, anti-forgery behavior, platform authentication, fault/recovery, logging and restart persistence are **NOT TESTED**. No learner completion or security assurance claim.
- Operational helper syntax is checked during packaging; live actions remain unvalidated because prerequisites are absent.

## Files and boundaries

`app/`: small new course-list application using the same teaching concept as Alan's example, not a verbatim migration. .NET10, server-rendered HTML, parameterized SQL, form anti-forgery checks, encoded output, temporary Basic browser login, least-privilege SQL user bootstrap. This is a limited dummy-data lab, not production authentication. Source contains no runtime credentials.

`terraform/`: dedicated RG, Linux B1 plan, web app, SQL logical server and Basic database. Initial firewall is closed. After deployment, the remaining preparation must record and allow exact app outbound IPs and a temporary bootstrap address, initialize SQL once, remove the bootstrap address, deploy the published ZIP through Entra CLI, enable logs, and execute real acceptance tests. No Azure-wide firewall rule. Terraform state/private variables/ZIP/logs are outside Git.

`Invoke-AppLesson.ps1`: checks recorded account/ownership, provides status, one database-name fault, exact restore, restart, logs and five-resource cleanup. Do not use its normal cleanup on the already-removed one-resource failed deployment. It correctly reports the RG absent.

## Resume without rework

Private context and evidence: `%LOCALAPPDATA%/CloudSecurityLab/day53-20261201`. Check the private card first. Do not blindly apply old state, invent new resource names, or broaden permissions. Resolve service availability through a supported, evidenced path before any new deployment; refresh the readiness card only after actual end-to-end tests. This is assistant preparation, not an extra learner troubleshooting assignment.

Keep the planned learning objective: working web/database baseline → dependency finding → safe patch/regression → targeted SAST/DAST → scoped AI assistant. Historical Terraform and Day51 retained backup resources are unchanged.
