# Day 53 — Support a real web application

**December 1, 2026 • About 150 minutes • Personal Azure account • PowerShell 7**

**READINESS: BLOCKED as of preparation on December 1.** The application builds and Terraform validates, but Azure rejected App Service creation for quota and SQL creation for regional provisioning restrictions. A read-only check of East US 2 also reported SQL provisioning restricted. No alternate deployment was attempted. No web app or database is available for the practical. The empty dedicated resource group was removed and its absence verified; no Day53 cloud resources remain. Read the prelesson, lectures and source-review sections now if useful; **do not run the practical commands until a new readiness check explicitly confirms the environment is ready.** Do not mark Day53 complete from reading alone. These are the full prepared lesson materials, not a claim of successful live testing.

Today you will use CourseDesk, a small website backed by Azure SQL, investigate one database connection failure, recover it, and explain the evidence. This is a prepared teaching application using the course-list idea from Alan's sample. His original files are unchanged. That original copy targeted .NET 6 and read CSV; this app targets .NET 10 and actually reads and writes SQL.

**Start with the private START-HERE.html card supplied with this lesson. Its readiness status is authoritative.** Do not begin the fault exercise unless both health checks pass. Source being built or committed does not establish live readiness. The card contains the private URL, login, resource names and cleanup deadline. Keep it out of Git and shared screenshots.

## Today's rhythm

| Time | Activity |
|---|---|
| 0–5 | Read the ticket and open the private card |
| 5–25 | Read the short lesson below; predict the failure evidence |
| 25–85 | Complete the 60-minute practical, including cleanup |
| 85–95 | Break |
| 95–115 | Alan's two selected lectures and comparison |
| 115–135 | Review the prepared source and write acceptance criteria |
| 135–150 | Six questions, answers, and a spoken stand-up |

The hands-on timer starts after the prepared environment is ready. Allow a maximum of ten minutes for unexpected setup trouble. If blocked, preserve the error, clean up the dedicated resources, and ask for a repair. Do not spend the afternoon debugging a helper. Cleanup takes priority over finishing every question.

## The ticket

“Our pilot course website is ready for a support check. Please prove that a user can add and change a course. Then investigate a connection problem without widening access or changing database permissions. Show that the saved data is still there after recovery.”

Your deliverable is a short evidence-backed update, not a production change approval or an ATO. No employer data, scans against employer systems, or real student information.

## Twenty-minute lesson: what you are supporting

**Follow one request.** Your browser sends an HTTPS request to App Service. The .NET application validates the submitted form and opens an encrypted SQL connection. SQL checks the network rule and database login, performs a parameterized query, and returns rows. The application turns those rows into HTML. App Service supplies hosting; it does not automatically prove that your database connection works. [App Service .NET quickstart](https://learn.microsoft.com/en-us/azure/app-service/quickstart-dotnetcore).

**Separate the layers.** `/health/live` proves this application process can respond. `/health/db` opens a real connection and reads the course table. A 200 from the first and a 503 from the second narrows the investigation to the dependency path. It does not by itself prove whether the problem is a wrong database name, credential, firewall rule, DNS or an unavailable database. The deliberately changed setting and the log evidence complete today's diagnosis.

**Three access decisions exist.** The browser has a temporary shared lab login. The SQL firewall admits only recorded web-app outbound addresses, plus a temporary setup address removed after initialization. Inside SQL, the application's contained user has SELECT, INSERT and UPDATE on one table. An Azure subscription role is not the same thing as that database user's permissions. A firewall rule is not a login, and neither is a substitute for the other.

**What is deliberately simplified?** The lab uses a random shared browser password and a limited SQL password in App Service settings. That is enough for this short-lived dummy-data exercise, but it is not individual Entra authentication, managed-identity database authentication, a Key Vault integration or a private endpoint. App Service administrators who can read settings can access the secret. App Service outbound IP rules are not proof that only our tenant can reach SQL. Later lessons can improve these controls one at a time. We do not enable the SQL “Allow Azure services” rule, which admits a much broader Azure source population. [SQL network controls](https://learn.microsoft.com/en-us/azure/azure-sql/database/network-access-controls-overview?view=azuresql).

**Know what survives a restart.** The application process and database are separate resources. Restarting the web app should not delete SQL rows. Successfully reading the same row after a restart proves persistence across that restart. It is not a backup restore test, a regional disaster recovery test, or a measured RPO/RTO. Day 51's backup work remains separate.

**What you review.** I prepare deployment, application code and recovery automation. You inspect the actual permissions/settings, reproduce the bounded symptom, compare evidence, and decide whether the application meets its acceptance criteria. You do not need to write C# from scratch today.

Before continuing, say what you expect from the two health URLs when the database name is wrong. Write your prediction before using the fault command.

## Practical — 60 minutes

### 1. Open the correct tools and verify the baseline — 8 minutes

**Where:** PowerShell 7 on your host. Start menu → type **PowerShell 7** → open it. Then run:

```powershell
$Case = Join-Path $env:LOCALAPPDATA 'CloudSecurityLab/day53-20261201'
$c = Import-Clixml (Join-Path $Case 'context.xml')
$env:AZURE_CONFIG_DIR = $c.CliConfig
$Lab = 'C:/git/azure-secure-hub-spoke-lab-d53/day53'
Set-Location $Lab
$PSVersionTable.PSVersion
./Invoke-AppLesson.ps1 -Action Status
```

`Join-Path` builds a path safely; `Import-Clixml` reads the private prepared context. `$env:AZURE_CONFIG_DIR` selects the lab's existing Azure login cache. `-Action` selects one narrowly defined helper operation. You do not type subscription IDs, secrets, or resource names into the lesson.

**Expected:** PowerShell 7; `/health/live` HTTP 200 and `/health/db` HTTP 200. If the deployment is restarting, wait up to two minutes and check once more. If either still fails, stop the exercise and preserve that evidence. Do not inject another fault.

**Switch to your browser:** open the application link from the private card. Enter its lab username and password in the browser sign-in prompt. Add a course named **Day53 baseline** with rating **3**. Change it to **Day53 reviewed**, rating **5**. Refresh the page. Confirm the edited row remains. Use only dummy data. Record the result without capturing credentials.

### 2. See the real configuration — 10 minutes

**Switch to Azure Portal**, using the private card's exact resource-group link. In the resource group's left menu, choose **Overview** → click the resource whose type is **App Service**. Distinguish this from **App Service plan**, which supplies the billable compute capacity.

In the web app's left menu, expand **Settings** → select **Environment variables** → **App settings** tab. Find `Sql__Database` and reveal only that value. It should be `courses`. Do not reveal or screenshot `Sql__Password` or `Lab__Password`. The double underscore maps to a nested configuration name in .NET; this is the database-name setting, not a SQL command.

Return to the resource group through its breadcrumb → select the **SQL server** → left menu **Security** → **Networking** → **Public access** tab → inspect **Firewall rules**. The recorded web-app addresses should be present. **Allow Azure services and resources to access this server** must be unchecked. The temporary setup rule must be absent. Do not add your IP merely to use the portal's query editor. [Firewall behavior](https://learn.microsoft.com/en-us/azure/azure-sql/database/network-access-controls-overview?view=azuresql).

These menu paths follow the current documented portal layout; they were not all visually inspected in your browser. If a section is collapsed, expand it first. If a label differs, use the **search box in that resource's left menu**, entering `Environment variables`, `Networking`, or `Log stream`. Stop searching after two minutes and use the exact CLI readback below; capture the UI mismatch for me to fix.

**Switch back to PowerShell**, keeping the portal tab open:

```powershell
az webapp config appsettings list -g $c.RG -n $c.Web `
  --subscription $c.Subscription `
  --query "[?name=='Sql__Database'].{Setting:name,Value:value}" -o table
if ($LASTEXITCODE -ne 0) { throw 'Setting readback failed' }

az sql server firewall-rule list -g $c.RG -s $c.SqlServer `
  --subscription $c.Subscription `
  --query '[].{Rule:name,Start:startIpAddress,End:endIpAddress}' -o table
if ($LASTEXITCODE -ne 0) { throw 'Firewall readback failed' }
```

`-g` means resource group, `-n` web-app name, and `-s` SQL-server name for this command. `--query` filters the returned fields; `-o table` makes them readable. `$LASTEXITCODE` checks the native CLI result immediately. Keep this output private because it contains runtime identifiers and addresses.

### 3. Investigate the prepared incident — 15 minutes

**Stay in PowerShell.** This is the only fault you will introduce:

```powershell
./Invoke-AppLesson.ps1 -Action Break
```

It records the original/desired database name in private recovery context and changes only `Sql__Database` to the saved nonexistent drill database. App Service restarts after the setting changes. No database, role assignment, firewall or password is modified.

**Switch to the application browser tab.** Wait up to two minutes, then refresh. Expected: a friendly failure page with a request reference. Note that reference privately. Do not try repeatedly submitting the form.

**Switch back to PowerShell:**

```powershell
./Invoke-AppLesson.ps1 -Action Status
```

Expected: live HTTP 200, database HTTP 503. If both are unavailable, allow startup to finish once before diagnosing. If the database still returns 200, the fault has not taken effect; do not claim success.

**Switch to Azure Portal:** resource group **Overview** → the **App Service** → left menu **Monitoring** → **Log stream**. Keep that page open, refresh the application page once, and look for `DB_QUERY_FAILED`, `SqlNumber`, and `Trace`. The application deliberately logs a SQL error number and request reference rather than a connection string or secret. If the stream is delayed, use the alternative below, refresh the page, then press **Ctrl+C** after capturing the event:

```powershell
./Invoke-AppLesson.ps1 -Action Logs
```

**Switch to VS Code now**, not GitHub. Open the existing Day53 folder and select `app` → `Program.cs`. Use **Ctrl+F** to find `DependencyFailure`, then `Connection`, then `Sql:Database`. You are tracing the configuration value into the connection string. You do not need to read the entire file or change source today.

Answer these concrete questions: What still works? Which request fails? What setting did we change? What observation supports that explanation, and what other causes would still be plausible if we did not know the change history?

### 4. Recover and prove persistence — 10 minutes

**Switch back to PowerShell:**

```powershell
./Invoke-AppLesson.ps1 -Action Restore
```

After the restart settles:

```powershell
./Invoke-AppLesson.ps1 -Action Status
```

Expected: both HTTP 200. **Switch to the application:** refresh and confirm **Day53 reviewed**, rating **5**, is still present. Add **Recovery verified**, rating **4**; refresh and verify that new write too. This checks read and write recovery, not just a green health page.

**Switch to PowerShell:**

```powershell
./Invoke-AppLesson.ps1 -Action Restart
```

After startup, refresh the application and verify both rows again. Record persistence across the web-app restart. If restore fails after two minutes, do not weaken TLS, open SQL broadly, grant more rights, or rotate credentials by guess. Preserve the error and proceed to exact-scope cleanup.

### 5. Record evidence and remove today's resources — 17 minutes

Copy this compact record to your private notes before deleting the database:

```text
Day53 learner status: COMPLETE / PARTIAL / BLOCKED / FAILED EXPECTATION
Baseline add/edit/read:
Fault: live HTTP __; database HTTP __
Private request reference and matching log observation:
Changed setting and diagnosis:
Recovery read AND new write:
Rows persisted after web-app restart:
Cleanup exact-RG absence verified:
Unresolved issue / next action:
```

**COMPLETE** requires the baseline, observed fault, supported explanation, restored read/write, restart persistence and verified cleanup. **PARTIAL** means some expected evidence is missing. **BLOCKED** means prerequisites prevent the exercise. **FAILED EXPECTATION** means an observed result contradicts an acceptance criterion; describe it rather than hiding it.

**Stay in PowerShell.** This permanently removes only today's dedicated app, plan, SQL server/database and resource group, including the synthetic rows. The helper validates ownership and a five-resource destroy plan against the saved scope before applying it:

```powershell
./Invoke-AppLesson.ps1 -Action Cleanup
```

Expected: `CLEANUP_PASS` and the exact lesson resource group absent. Azure deletion can take several minutes. If it fails, keep the private Terraform state and logs; send me the error for exact recovery. Do not run an old lesson's destroy command. If resources remain, report cleanup as incomplete.

**GUI confirmation:** Azure Portal top search → **Resource groups** → search for the exact Day53 group from the private card → click **Refresh**. It should be absent. Historical hub/spoke, logging and Day51 retained backup resources are not today's cleanup targets.

**Cost:** the existing monthly budget is $20. We reserve up to $1 for this short session; this is an estimate, not a spending cap or automatic shutdown. Budget alerts do not stop resources. Stopping the web app does not remove the billable App Service plan. Finish by the private card's cleanup deadline; delete the dedicated resources rather than leaving them overnight. Current-month Cost Management returned no rows during preparation, which is not proof of a final $0 bill. Check delayed billing separately. [App Service pricing](https://azure.microsoft.com/en-us/pricing/details/app-service/linux/).

## Reinforce the lesson after cleanup

**Required external study — 20 minutes maximum:** in your Alan Rodrigues AZ-305 course, watch lecture **13, Connecting an app to the cloud** (9 minutes) and **16, Publishing an Azure Web App** (5 minutes), using the supplied course listing. Use the remaining six minutes to explain which application setting connects our website to SQL and how App Service differs from its plan. If numbering changes, locate the titles rather than watching the whole section.

**20-minute source review:** open VS Code → Day53 folder → `terraform/main.tf`. Find the web app, service plan, SQL server and database resource blocks. Identify the two password variables marked `sensitive`. That marking suppresses routine Terraform display; it does not remove secrets from state. Our state and variable file stay private. Then open `app/Program.cs`; find `cmd.Parameters.Add`, `ValidateRequestAsync` and `HtmlEncode`. These cover parameterized SQL, anti-forgery validation and HTML encoding. They reduce specific risks; they are not proof that the app has passed SAST or DAST.

Write three acceptance criteria for a future SQL-driver update: (1) the intended component/version is deployed and the relevant finding is resolved, (2) add/edit/read and expected denials still work, (3) database connectivity, logging and a tested recovery path remain valid. A successful build alone is insufficient.

**Optional replacement on another day:** Whizlabs AZ-104 **Create an Azure Web App Using CLI**, 30 minutes, from your supplied catalog. Use its sandbox and its assigned account for that independent exercise. It replaces a practice block; it is not additional mandatory work tonight.

## Six-question check — answer before reading the key

1. After a release, `/health/live` returns 200 and `/health/db` returns 503. What is the best first action? A: Scale out. B: Review the recent configuration change and a matching dependency error. C: Restore the entire subscription. D: Grant SQL administrator access.
2. A teammate proposes “Allow Azure services” to resolve a failed SQL connection. Why should you question it? A: It grants SQL db_owner. B: It admits a broader Azure network source population and may not fix the actual cause. C: It disables TLS. D: It limits access to our managed identity.
3. You restart App Service and the course row remains. What have you proved? A: A usable point-in-time backup. B: Regional failover. C: Persistence across this web-app restart. D: Zero data loss under every failure.
4. A SQL-client upgrade builds successfully and clears a dependency alert, but saving a course fails. Should it pass acceptance? A: Yes, the scanner is clear. B: Yes, the build is green. C: No; investigate compatibility and restore service before acceptance. D: Yes, provided the home page returns 200.
5. You must stop today's hosting charge. Which action meets that need? A: Close the browser. B: Stop the web app only. C: Delete the dedicated billable plan and SQL resources through the scoped cleanup. D: Lower the budget alert threshold.
6. You confirm a genuine library vulnerability next lesson. What is the appropriate next step for job preparation? A: Automatically mark it as an accepted risk. B: Draft an engineering item with affected version, evidence, owner/acceptance criteria; follow the team's rules for POA&M/eMASS linkage. C: Claim ATO approval because a patch exists. D: Put raw credentials into the ticket so others can reproduce it.

**Answers:** 1 **B** — the dependency evidence and change history guide a scoped diagnosis; scaling and privilege changes do not address a known wrong setting. 2 **B** — network access is separate from SQL authorization and TLS. 3 **C** — no backup or regional recovery was performed. 4 **C** — security and functional regression tests must both pass. 5 **C** — budget notifications and browser/app stopping are not removal of allocated billable services. 6 **B** — engineering work and formal risk records are related but different; team authority determines entry, acceptance and closure.

Finish with this spoken update, filled with your actual results: “The web process stayed available, but database requests failed after the configuration change. I matched the symptom to the changed database setting, restored it, and verified an existing row and a new write. The data survived an app restart. Today's dedicated resources are [removed / still awaiting cleanup].”

## What comes next

Day54 inventories direct and transitive dependencies and validates one real finding or clearly labeled training defect. Day55 applies a small fix and checks regressions. Targeted SAST/DAST and the restricted AI-assistant work follow on this same application concept. Today's source is preserved; today's billable deployment is disposable. No automatic redeployment or overnight hosting is implied.
