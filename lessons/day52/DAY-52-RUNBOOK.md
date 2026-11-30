# Day 52 — Is this application ready to land in Azure?

**November 30, 2026 • Application migration and landing-zone readiness • PowerShell 7**

Today's task is to review an application migration before someone deploys the wrong design. You will uncover dependencies, challenge a plausible proposal, revise its acceptance requirements and distinguish a personal lab subscription from an enterprise landing zone. This is the next lesson in the saved plan. Agentic security begins after the migration and API/identity foundations; we have not dropped it.

**Timing:** 30-minute prelesson → 60-minute investigation → 20-minute quiz/review → 20-minute matching AZ-305 lecture → 10-minute notes/break. About 140 minutes. Stop the hands-on work at 60 minutes. A helper fault gets at most five minutes before you hand it back to the assistant.

**Environment:** local fictional application case plus read-only inspection of your personal Azure subscription. No Whizlabs, new deployment, AI model charge or subscription change. Today's case is not a real employer application or an Azure Migrate discovery export. No sensitive employer information is needed.

**Day 51 closeout:** your real backup, change, restore and file-integrity exercise passed. November 30 readback found only the Backup vault in its retained group; the snapshot and restore groups are gone. Three Terraform addresses remain: group, vault and policy. Soft-deleted backup items blocked policy deletion. Keep that as a separate cleanup follow-up, with December 11 as a review date—not a guarantee of automatic deletion. Do not weaken soft delete to finish today's lesson.

## What you will learn

Two main concepts: **platform versus workload responsibility**, and **migration choices driven by dependencies**. One small command pattern: read JSON into a PowerShell object, then select the fields you need. You will use a local checker, but you are responsible for interpreting its limits.

By the end, explain why a resource group is not a complete landing zone, why moving a database does not necessarily move the application, and why a passing checklist does not authorize cutover.

## Prelesson — 30 minutes

**0–8 minutes: What are we migrating?** Read [Assess your on-premises workloads](https://learn.microsoft.com/en-us/training/modules/design-migrations/4-assess-your-premises-workloads). Focus on discovery, dependencies and readiness—not memorizing tool names. A web page may depend on a database, uploaded files, background jobs, directory services, DNS and operational procedures. The application's boundary is larger than the web server. In today's case, “the home page loads” is a weak acceptance test.

**8–16 minutes: Where does it land?** Read the opening plus **Platform landing zone** and **Workload landing zone** sections of [What is an Azure landing zone?](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/). The platform supplies shared governance and services; workload teams own their applications and resources within those guardrails. An enterprise workload environment may span subscriptions and resource groups. A group called `production` does not by itself establish identity, connectivity, monitoring or compliance controls. Our single personal subscription illustrates selected controls; it is not an implementation of an enterprise landing zone.

**16–23 minutes: Choose a route from evidence.** Read [Evaluate migration with the Cloud Adoption Framework](https://learn.microsoft.com/en-us/training/modules/design-migrations/2-evaluate-migration-cloud-adoption-framework). Rehosting preserves much of the existing execution environment; replatforming changes the hosting model and requires compatibility work. Neither is automatically better. A deadline or prohibition on code changes can make a limited rehost pilot reasonable, while a later modernization can reduce operating effort. Today's answer is a pilot recommendation, not a production architecture approval.

**23–30 minutes: Two traps to recognize.** In Microsoft's [SQL feature comparison](https://learn.microsoft.com/en-us/azure/azure-sql/database/features-comparison?view=azuresql), find **SQL Server Agent**: Azure SQL Database does not provide SQL Server Agent; Managed Instance does, subject to documented differences. An existing job needs assessment or redesign. Then read the opening note in [App Service virtual network integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration): integration supplies an outbound network path; it does not itself make the application's inbound endpoint private or domain-join it. Network reachability, authentication and authorization are separate questions.

**Prediction:** before running anything, finish this sentence: “If I move only the database and web files, the application might still fail because ___.” List three dependencies.

## Lab 1 — Open the ticket and discover dependencies, minutes 0–12

**Purpose:** identify the actual application boundary before selecting Azure services.

**VS CODE:** File → Open Folder → enter `C:/git/azure-secure-hub-spoke-lab-d52` → Select Folder. Press Ctrl+P → type `lessons/day52/case/intake.json` → Enter. Read the whole short file. Then Ctrl+P → `lessons/day52/case/dependencies.csv` → Enter.

**Ticket:** the fictional ServiceDesk Portal has 120 internal users, IIS/ASP.NET Framework, Windows integrated authentication, SQL Server, a nightly SQL Server Agent job and a separate SMB upload share. No code or authentication redesign is approved for the first pilot. The requested outcome is a migration recommendation with evidence gates.

**NOW SWITCH TO POWERSHELL 7:** Windows Terminal → tab dropdown → PowerShell 7 profile. Paste:

```powershell
$Lab = 'C:/git/azure-secure-hub-spoke-lab-d52/lessons/day52'
$Case = "$env:LOCALAPPDATA/CloudSecurityLab/day52-20261130"
$intake = Get-Content (Join-Path $Lab 'case/intake.json') -Raw | ConvertFrom-Json
$intake | Select-Object application, authentication, scheduledWork, uploads, firstCutoverConstraint
$dependencies = Import-Csv (Join-Path $Lab 'case/dependencies.csv')
$dependencies | Where-Object Destination -eq 'FileTier' | Format-List
```

`-Raw` reads the JSON as one string. `ConvertFrom-Json` makes its fields addressable as an object. `Select-Object` chooses fields; it does not change the object. `Import-Csv` turns rows into objects. `Where-Object` filters them; `-eq` means equals. These patterns also help you inspect real inventory later.

**Expected:** the upload dependency appears separately from SQL. **Your investigation:** choose three evidence rows and state what would fail if each destination disappeared. Record evidence IDs, not just service names. **Stop:** missing files or unexpected case name. **Recovery:** nothing in Azure has changed; send the error to the assistant. **Next:** remain in PowerShell.

## Lab 2 — Challenge the proposed migration, minutes 12–25

**Purpose:** review a confident proposal against requirements before trusting its conclusion.

```powershell
$proposal = Get-Content (Join-Path $Lab 'case/proposal.json') -Raw | ConvertFrom-Json
$proposal | Format-List
```

**Do not run the checker yet.** Find at least four weaknesses. For each, write: proposal claim → conflicting evidence ID or intake requirement → consequence → missing proof. Treat this as a proposal that could have come from a person or an AI assistant; it has no authority merely because it is well formatted.

Then compare your findings with the prepared checklist:

```powershell
& "$Lab/Review-Migration.ps1" -Proposal "$Lab/case/proposal.json" -EvidenceDirectory $Case
```

`&` executes the script at the quoted path. The script reads the proposal and writes timestamped review evidence locally. It has no Azure client or deployment command. **Expected: six REVIEW findings.** These are intentional teaching defects, not broken lab infrastructure.

**What to notice:** the proposal places the app in a shared platform subscription; assumes hosting/authentication conversion; omits uploads and jobs; expands exposure and deployment permissions; and equates a home page with acceptance. A failed check does not explain the business consequence for you—that is your part of the review.

**Stop:** the flawed proposal returns all PASS or the script throws an exception. **Recovery:** preserve the output; do not spend the lesson repairing the checker. **Next:** Azure Portal.

## Lab 3 — Inspect the real Azure boundary, minutes 25–35

**Purpose:** connect the fictional architecture to the real hierarchy without pretending your personal account is an enterprise platform.

**AZURE PORTAL:** open the private START-HERE card and its Portal link. Click the Portal's top search box → type **Subscriptions** → select the **Subscriptions** service result → click **Vibar-Azure-Sub1**. In the subscription's left menu, click **Overview**. Confirm the subscription ID against the private card.

Next, in that subscription's left menu click **Access control (IAM)** → top **Role assignments** tab. Inspect the **Role** and **Scope** columns. Do not add or remove assignments. Explain why your personal administrative privileges are not a recommended permission set for an application's deployment identity.

**New hierarchy screen:** click the top search box → type **Management groups** → select the service result → on its overview, expand the chevron beside the root group, if visible. Look for the subscription's placement. Do not click Create, Move or Add subscription. If access is denied or the hierarchy is not visible, record **NOT VISIBLE WITH THIS IDENTITY**; that does not prove there are no inherited controls. Continue without escalating permissions.

**Navigation boundary:** these paths are documentation-based, not a fresh visual inspection of your Portal. For a resource's left-menu entry, use the menu search directly above that menu to find its exact label. Stop after two minutes if it is missing; record the screen title instead of hunting. No App Service or SQL deployment screen is required today.

**NOW RETURN TO POWERSHELL:** run the already tested inventory read:

```powershell
& "$Lab/Get-LabContext.ps1" -Case $Case
```

It verifies the saved personal tenant/subscription and writes raw inventory privately. Preparation saw eight resource entries across eight types, including the retained backup vault. Today's count may legitimately differ; explain changes rather than force the old result. Resource inventory cannot prove policy compliance, effective permissions, cost or application readiness.

**Learn the underlying Azure CLI pattern:** the helper uses this command. You can run it directly after loading the private context:

```powershell
$c = Import-Clixml (Join-Path $Case 'context.xml')
$env:AZURE_CONFIG_DIR = $c.CliConfig
az.cmd resource list --subscription $c.Subscription --query '[].{Name:name,Type:type,Group:resourceGroup}' --output table --only-show-errors
if ($LASTEXITCODE -ne 0) { throw 'Inventory failed; do not switch subscriptions by guesswork.' }
```

`--subscription` pins the scope. `--query` projects JSON fields using JMESPath; it is not KQL. `--output table` changes presentation. `$LASTEXITCODE` checks whether Azure CLI succeeded. Keep displayed names and raw output private.

**Evidence:** one observed scope fact and one fact you cannot establish from this inventory. **Stop:** incorrect account or failed read. You can finish the local case with the cloud-inspection step marked PARTIAL. **Recovery:** no cloud mutation or teardown is required. **Next:** VS Code.

## Lab 4 — Revise the recommendation, minutes 35–50

**Purpose:** produce a defensible pilot decision while retaining the need for real test evidence.

**VS CODE:** Ctrl+P → `lessons/day52/solutions/reviewed-proposal.json` → Enter. Open this only after your independent findings. This is one valid initial pilot route under the no-redesign constraint, not the only possible long-term Azure architecture. Managed Instance or a replatformed design could be candidates after additional compatibility, identity, cost and change approval work.

Read the differences: workload placement; a Windows/SQL Server rehost pilot; explicit identity/DNS validation; all data and job scope; private access; narrowly scoped deployment authority; and **HoldForPilot**. “ScopedDeploymentRole” is a planning requirement, not an Azure built-in role name. The actual Actions/DataActions and assignment scope must be designed and reviewed before any deployment.

**POWERSHELL:** make a private working copy. This preserves the source example and does not overwrite an existing learner review:

```powershell
$ReviewPath = Join-Path $Case 'my-reviewed-proposal.json'
if (Test-Path $ReviewPath) { throw 'Your review already exists. Open it rather than overwrite it.' }
Copy-Item (Join-Path $Lab 'solutions/reviewed-proposal.json') $ReviewPath
notepad $ReviewPath
```

Write your own explanation in OneNote, then run the local checks:

```powershell
& "$Lab/Review-Migration.ps1" -Proposal $ReviewPath -EvidenceDirectory $Case
```

**Expected: six PASS planning checks.** No authentication, migration, restore or rollback test has been executed. The checker recognizes this prepared case and selected route; it is not a general architecture evaluator, Azure Policy enforcement, an AI model evaluation, or a cutover approval.

**Challenge:** name a serious risk that could remain even with all six PASS results. Examples include an untested DNS path, undocumented service-account dependency, insufficient file permissions, missing performance capacity or an unsuccessful rollback rehearsal. Explain which team owns the next test.

**Stop:** unexpected output or the urge to deploy simply to turn every status green. **Recovery:** only local files changed. **Next:** remain in your notes for acceptance.

## Lab 5 — Close the review, minutes 50–60

**Purpose:** make a decision another engineer could act on.

Write five lines: **recommendation; supporting evidence; blockers; next pilot test and owner; rollback/acceptance requirement.** Use the format below. Your decision should be **hold production cutover, proceed only with a separately scoped pilot after its prerequisites are met**.

```text
Day 52: COMPLETE / PARTIAL / BLOCKED / FAILED EXPECTATION
Chosen pilot route and why it respects the initial constraint:
Three dependencies and their evidence IDs:
Observed Azure boundary; what remains unknown:
Four proposal defects and the resulting risks:
Pilot test, accountable owner and required evidence:
Cutover recommendation and rollback requirement:
Local checker: six REVIEW before / six PASS after, or explain deviation:
```

COMPLETE means you performed the review, explained the findings and produced an evidence-gated decision. PARTIAL means a required review/inspection remains. BLOCKED means a prerequisite prevented meaningful work. FAILED EXPECTATION records a result that contradicted the intended test. A source commit or assistant preparation does not complete your lesson.

There are no Day 52 Azure resources to clean up. Preserve the private review and inventory; do not commit raw account output or identifiers. The Day 51 retained vault/policy remains a separate operations item. Close the Portal and stop the hands-on timer.

## Eight original questions — 20 minutes including explanations

Answer without the key. These are original practice scenarios, not copied certification questions.

1. An application team receives a governed subscription with shared connectivity and monitoring standards. Who owns app-specific data migration and transaction testing? A: only Microsoft. B: the workload team, coordinating with platform owners. C: the platform team automatically. D: the backup vault identity.
2. A database migration completes, but users cannot open uploaded documents. Most relevant missing scope? A: the SMB data and permissions. B: management-group display name. C: portal theme. D: SQL service tier alone.
3. An application depends on SQL Server Agent. A proposal moves it unchanged to Azure SQL Database. Best response? A: approve because both use SQL. B: require a job compatibility/redesign decision or another target. C: assign Owner. D: increase database storage.
4. App Service VNet integration is enabled. Which claim is established by that setting alone? A: private inbound access. B: AD DS domain membership. C: an outbound integration path into a VNet. D: application authorization.
5. Code/authentication changes are not approved for the first pilot. Which is most defensible? A: silently rewrite the app. B: assess a compatible rehost pilot and preserve validation gates. C: deploy any PaaS service immediately. D: omit the identity dependency.
6. You cannot see the management-group hierarchy. What should the assessment say? A: no policies exist. B: tenant has no hierarchy. C: hierarchy not visible with this identity; obtain appropriate evidence from its owner. D: grant yourself broader rights.
7. A checklist reports six PASS results. What does that establish here? A: production authorization. B: all required tests succeeded. C: the proposal contains the selected case's planning requirements. D: an ATO.
8. Choose TWO acceptance requirements stronger than “home page loads.” A: representative transaction and data reconciliation. B: rehearsed rollback with an owner and trigger. C: a resource group named production. D: subscription-wide deployment Owner.

**Key and reasoning:** 1 B—ownership follows workload responsibility. 2 A—files and permissions are separate dependencies. 3 B—engine compatibility is not identical feature availability. 4 C—inbound access and authentication need separate controls. 5 B—the route must respect approved change constraints. 6 C—missing visibility is an evidence gap. 7 C—declarative requirements are not executed tests. 8 A+B—test the business outcome and a recoverable cutover. Target 6/8 with explanations; revisit only the missed concepts.

## AZ-305 connection and the next lesson

Spend 20 minutes on Alan Rodrigues' **migration assessment, landing zones or compute/data service selection** lecture. Choose by title; your course's lecture numbering has not been verified. Alternatively, continue the [Design migrations module](https://learn.microsoft.com/en-us/training/modules/design-migrations/), specifically **Select a migration tool**. Explain what you would assess before choosing a tool.

**Day 53** continues this application storyline with a small prepared pilot and deployment/recovery evidence. It is a separate hands-on session, so today's hour does not become two labs. Enterprise rehosting, a domain environment or SQL Managed Instance is not authorized or budgeted by this local case. The pilot's service choice, simplifications and cost will be explicit before setup.

**Then:** Day 54 combines JSON/REST, secretless SDK and scoped inventory foundations; Days 55–56 cover bounded agent identities/tools, recommendation-only behavior, hostile inputs and evaluation; Day 57 combines approvals, observability and cost; Days 58–59 handle integration, acceptance and the final review. These are a queue, not overdue calendar dates. Today's habit—check a proposal against evidence before granting action—will carry directly into agentic security.
