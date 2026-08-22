# ☁️ Azure **SQL Elastic Job Target Group** Terraform Module

> The set of databases an Elastic Job runs against — where the scope is inferred from what you leave out — targeting `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Resources](https://img.shields.io/badge/resources-1-2E7D32)](#)
[![Blast radius](https://img.shields.io/badge/blast%20radius-scope%20inferred%20from%20omission-B45309)](#)

---

## 🧩 Overview

- 🎯 Creates one target group — the set of databases, pools or servers an Elastic Job is allowed to touch.
- 🔴 **The target type is inferred, not declared.** A `database_name` targets that database; an
  `elastic_pool_name` targets that pool; **neither targets the WHOLE SERVER** — every database on it, now
  and in future. The nested `type` attribute is computed and cannot be set.
- 🔴 **That last case is silent.** No error, no empty target — just a much wider scope than a reader of the
  configuration might assume. This module resolves the type the same way the provider does and emits it.
- 🔴 **`database_name` and `elastic_pool_name` are mutually exclusive**, enforced by the provider at *plan*
  and by this module at *validate*.
- ⚠️ **`membership_type = "Exclude"` only narrows a broader Include** — on its own it excludes from nothing.
- ⚠️ **The credential on a target enumerates it**; the credential that runs the job's T-SQL is named on the
  job step.
- ⚠️ **An empty target group is legal** and runs nothing.
- 🏷️ No `tags` and no `location`; the job agent is the only taggable resource in this family.

> 💡 **Why it matters:** this is the resource that decides how far a job reaches, and the widest setting is
> the one you get by leaving two fields out.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it helps other people find it.
- 💼 **Connect on LinkedIn** — [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee** — [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  AGENT["terraform-azurerm-mssql-job-agent"]
  CRED["terraform-azurerm-mssql-job-credential"]
  THIS["terraform-azurerm-mssql-job-target-group"]
  STEP["mssql_job_step, no module yet, consumes this group"]
  DB["a single database, if you name one"]
  POOL["an elastic pool, if you name one"]
  SRV["THE WHOLE SERVER, if you name NEITHER"]

  AGENT -->|"job_agent_id, force-new"| THIS
  CRED -->|"job_credential_id, ENUMERATES the target"| THIS
  THIS -->|"job_target_group_id"| STEP
  THIS -->|"database_name set"| DB
  THIS -->|"elastic_pool_name set"| POOL
  THIS -.->|"neither set, every database now and later"| SRV

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class SRV target
  class AGENT,CRED,STEP,DB,POOL sib
```

The agent is the parent and the credential is referenced by ID. The three edges leaving this module are the
point: which one a target takes is decided by which fields you filled in, and the dotted one — the whole
server — is what you get by filling in neither.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  AID["job_agent_id, force-new"]
  NM["name, force-new, only checked for emptiness"]
  TGT["job_targets map, keyed by you, MAY BE EMPTY"]
  SN["server_name, required on every target"]
  DBN["database_name, optional"]
  EPN["elastic_pool_name, optional, mutually exclusive with database_name"]
  MT["membership_type, Include by default, or Exclude"]
  THIS["azurerm_mssql_job_target_group.this"]
  OTYPE["the_target_type_is_inferred_not_declared"]
  OSRV["a_target_with_no_database_or_pool_covers_the_whole_server"]
  OLIST["job_targets_covering_a_whole_server"]
  OMAP["target_types_by_key"]

  AID --> THIS
  NM --> THIS
  TGT --> THIS
  SN --> TGT
  DBN --> TGT
  EPN --> TGT
  MT --> TGT
  DBN -.->|"mutually exclusive, refused at plan"| EPN
  THIS --> OTYPE
  THIS --> OSRV
  THIS --> OLIST
  THIS --> OMAP

  classDef me fill:#0078D4,stroke:#004578,stroke-width:2px,color:#ffffff
  classDef target fill:#004578,stroke:#00243d,stroke-width:2px,color:#ffffff
  classDef sib fill:#eef3f8,stroke:#9db4c9,color:#1a2733

  class THIS me
  class OSRV target
  class AID,NM,TGT,SN,DBN,EPN,MT,OTYPE,OLIST,OMAP sib
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_mssql_job_target_group` | 1 (`this`) | one group; targets are a keyed map here, a set in the provider |

> ℹ️ The Resource ID is `/subscriptions/…/jobAgents/<agent>/targetGroups/<name>` — a job step consumes it as
> `job_target_group_id`.

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures the provider, its authentication, and the mandatory `features {}` block |
| Resources created | 1 |

**Schema notes that bite**

- 🔴 **The target type is computed from which fields carry values**, and `type` cannot be set.
- 🔴 **Neither name means `SqlServer`** — the whole server.
- 🔴 **The two names are mutually exclusive**, enforced in a CustomizeDiff (at plan).
- ⚠️ **`membership_type` defaults to `Include`**; `Include`/`Exclude`, case-sensitive.
- ⚠️ **`job_credential_id` enumerates the target**; the job step names the credential that runs the T-SQL.
- ⚠️ **The target set is Optional** — an empty group applies cleanly.
- ⚠️ **A target names its server by NAME**, so targets can live on other servers entirely, and nothing
  orders those servers before this group.
- ✅ **Force-new: `name`, `job_agent_id`.** Targets update in place.
- ✅ **A requires-import guard is present.**
- ⚠️ **Timeouts are 30/5/30/30**, unlike the agent and credential (60).
- **No `tags`, no `location`.**

---

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Contributor` on the Azure SQL server hosting the agent**, or a custom role with
  `Microsoft.Sql/servers/jobAgents/targetGroups/*`.
- 🔴 **Editing this resource widens or narrows what every job using it can touch.** One whole-server target
  extends those jobs to every database on that server.
- ⚠️ **Targets may live on other servers**, named by string — a role scoped to the agent's server does not
  constrain what this group points at.

---

## Azure Prerequisites

- An existing **Elastic Job agent**.
- The **servers, databases and pools** the targets name, reachable by the agent.
- 🔴 **A job credential valid on each target's server**, for server and pool targets, so Azure can enumerate
  the databases.
- The caller configures the provider, its authentication, and `features {}`.

---

## 📁 Module Structure

```text
terraform-azurerm-mssql-job-target-group/
├── providers.tf   # required_version + the pinned azurerm; no provider block
├── variables.tf   # 4 inputs, 6 validations, the type-inference trap documented
├── main.tf        # the keystone `this`; a dynamic job_target block over a keyed map
├── outputs.tf     # the id first, then the RESOLVED TYPE of every target
├── README.md      # this file
├── SCOPE.md       # the cross-module contract
├── LICENSE        # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "targets" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-target-group.git?ref=v1.0.0"

  name         = "prod-databases"
  job_agent_id = module.job_agent.id

  job_targets = {
    appdb = {
      server_name   = "sqlsrv-prod"
      database_name = "appdb"
    }
  }
}
```

> ⚠️ **The caller configures the provider**, its authentication and the mandatory `features {}` block.
> 🔴 **Naming the database is what makes this one database.** Omit `database_name` and this becomes every
> database on `sqlsrv-prod` — see example 2.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `job_agent_id` | `string` | `terraform-azurerm-mssql-job-agent` — its `id` |
| `job_targets[*].job_credential_id` | `string` | `terraform-azurerm-mssql-job-credential` — its `id` |
| `job_targets[*].server_name` | `string` | a server **name**, not a Resource ID |

**Emits**

| Output | Description |
|---|---|
| `id` | Resource ID — a job step's `job_target_group_id`, first |
| `target_types_by_key` | **Computed** — the resolved type per key; read this before applying |
| `job_targets_covering_a_whole_server` | **Computed** — the scope-review list |
| `job_targets_without_a_credential` | **Computed** |
| `a_target_with_no_database_or_pool_covers_the_whole_server` | Constant `true` |

---

## 📚 Example Library

<details><summary><strong>1 · A single database</strong></summary>

```hcl
job_targets = {
  appdb = {
    server_name   = "sqlsrv-prod"
    database_name = "appdb"
  }
}
```

> ℹ️ **This resolves to `SqlDatabase`** — the narrowest kind of target.
> 💡 **`target_types_by_key` reports it**, which is the only place the resolved type appears before an
> apply.

</details>

<details><summary><strong>2 · 🔴 The whole server, by omission</strong></summary>

```hcl
# This targets EVERY DATABASE on sqlsrv-prod -- now and in future.
job_targets = {
  everything = {
    server_name = "sqlsrv-prod"
  }
}
```

```hcl
output "check_before_applying" {
  value = module.targets.job_targets_covering_a_whole_server # ["everything"]
}
```

> 🔴 **There is no error and no empty target.** Omitting both `database_name` and `elastic_pool_name`
> produces a `SqlServer` target covering the entire server, including databases created later.
> 🔴 **It is a legitimate feature**, which is why this module reports it rather than refusing it — but a
> configuration that meant one database and forgot the name reads identically to one that meant this.
> 💡 **`job_targets_covering_a_whole_server` is the review output**, and it is why the module computes the
> type at all.

</details>

<details><summary><strong>3 · An elastic pool</strong></summary>

```hcl
job_targets = {
  pool = {
    server_name       = "sqlsrv-prod"
    elastic_pool_name = "pool-prod"
    job_credential_id = module.job_credential.id
  }
}
```

> ℹ️ **This resolves to `SqlElasticPool`** — every database in the pool.
> ⚠️ **A pool target usually needs a credential**, because Azure must enumerate the pool's databases before
> it can run anything. `job_targets_without_a_credential` names the ones that lack it.

</details>

<details><summary><strong>4 · 🔴 The two names cannot both be set</strong></summary>

```hcl
# REFUSED at `terraform plan`, offline and without credentials
job_targets = {
  bad = {
    server_name       = "sqlsrv-prod"
    database_name     = "appdb"
    elastic_pool_name = "pool-prod"
  }
}
```

> 🔴 **The provider refuses this too — but from a CustomizeDiff, which fires at PLAN.** This module refuses
> it at plan, where it costs nothing and needs no credentials.
> ℹ️ **Setting neither is legal**, and means the whole server.

</details>

<details><summary><strong>5 · The whole server, except some databases</strong></summary>

```hcl
job_targets = {
  all_of_it = {
    server_name = "sqlsrv-prod"
  }
  not_this_one = {
    server_name     = "sqlsrv-prod"
    database_name   = "sensitive"
    membership_type = "Exclude"
  }
}
```

> 💡 **This is what `Exclude` is for** — narrowing a broad Include target.
> 🔴 **An Exclude entry with no broader Include excludes from nothing** and changes no behaviour. Check
> `job_targets_included` is not empty before relying on an exclusion.
> ⚠️ **`membership_type` is case-sensitive.** `"exclude"` is refused.

</details>

<details><summary><strong>6 · The two different credentials</strong></summary>

```hcl
job_targets = {
  server = {
    server_name       = "sqlsrv-prod"
    job_credential_id = var.enumeration_credential_id # ENUMERATES the server
  }
}

# ...and, on the job STEP (no module yet), a different one:
resource "azurerm_mssql_job_step" "nightly" {
  name                = "rebuild"
  job_id              = azurerm_mssql_job.nightly.id
  job_target_group_id = module.targets.id
  job_credential_id   = var.execution_credential_id # RUNS the T-SQL
  job_step_index      = 1
  sql_script          = "EXEC sp_rebuild_indexes"
}
```

> ⚠️ **These are different roles and can be different principals.** The one here lists the databases a
> server or pool target covers; the one on the step is what the T-SQL executes as.
> 💡 **They are often the same credential in practice**, which is exactly why the distinction is easy to
> miss when it matters.

</details>

<details><summary><strong>7 · Targets on another server</strong></summary>

```hcl
job_targets = {
  local  = { server_name = "sqlsrv-prod", database_name = "appdb" }
  remote = { server_name = "sqlsrv-reporting", database_name = "warehouse" }
}
```

> ⚠️ **A target names its server by NAME, not by Resource ID**, so a group can reach servers other than the
> agent's — and nothing in Terraform orders those servers before this resource or checks they exist.
> 🔴 **`server_id` on this module is the AGENT's server**, which is not necessarily any target's server.
> ⚠️ **The credential must exist on those servers too.**

</details>

<details><summary><strong>8 · An empty group</strong></summary>

```hcl
module "targets" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-target-group.git?ref=v1.0.0"

  name         = "not-yet-populated"
  job_agent_id = module.job_agent.id
}
```

> ℹ️ **This is legal and applies cleanly.** The provider marks the target set Optional.
> ⚠️ **Any job pointed at it does nothing**, silently. `target_count` reports zero, which is a reasonable
> intermediate state and a poor permanent one.

</details>

<details><summary><strong>9 · Reviewing scope before an apply</strong></summary>

```hcl
output "scope_review" {
  value = {
    types          = module.targets.target_types_by_key
    whole_servers  = module.targets.job_targets_covering_a_whole_server
    pools          = module.targets.job_targets_covering_an_elastic_pool
    databases      = module.targets.job_targets_covering_a_single_database
    excluded       = module.targets.job_targets_excluded
    missing_credential = module.targets.job_targets_without_a_credential
    count          = module.targets.target_count
  }
}
```

> 🔴 **This is the output block worth wiring permanently.** The plan shows a set of blocks; none of it says
> which of them means "one database" and which means "the whole server".
> 💡 **`missing_credential` matters most for the whole-server and pool entries** — those are the ones Azure
> must enumerate.

</details>

<details><summary><strong>10 · What the module refuses</strong></summary>

```hcl
# Each of these fails at `terraform validate`, before any Azure call:

job_agent_id = var.control_database_id                 # the agent's CONTROL DATABASE id
name         = "  "                                 # empty

job_targets = { a = { server_name = "  " } }        # empty server_name
job_targets = { a = { server_name = "s", database_name = "d", elastic_pool_name = "p" } }
                                                    # mutually exclusive
job_targets = { a = { server_name = "s", membership_type = "include" } }
                                                    # case-sensitive
job_targets = { a = { server_name = "s", job_credential_id = module.job_agent.id } }
                                                    # an AGENT id, not a credential id
```

> ✅ **A target with neither name is ACCEPTED** — it is the whole-server case, and refusing it would reject
> a legitimate configuration. It is reported instead.
> ✅ **An empty `job_targets` map is accepted.**

</details>

<details><summary><strong>11 · Several groups on one agent</strong></summary>

```hcl
locals {
  groups = {
    production = { server_name = "sqlsrv-prod", database_name = "appdb" }
    reporting  = { server_name = "sqlsrv-reporting", database_name = "warehouse" }
  }
}

module "target_groups" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-target-group.git?ref=v1.0.0"
  for_each = local.groups

  name         = each.key
  job_agent_id = module.job_agent.id

  job_targets = {
    only = each.value
  }
}
```

> ✅ **Key by group name**, so adding one never re-indexes the others — and `name` is force-new, so a
> re-index would destroy and recreate groups.
> 💡 **Different jobs usually want different groups.** The group is where scope is expressed, so sharing one
> across jobs with different reach is how a job ends up touching more than intended.

</details>

<details><summary><strong>12 · 🏗️ End-to-end composition</strong></summary>

```hcl
module "job_agent" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-agent.git?ref=v1.0.0"

  name        = "jobs"
  database_id = var.control_database_id
  location    = "eastus"
}

module "job_credential" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-credential.git?ref=v1.0.0"

  name                = "jobuser"
  job_agent_id        = module.job_agent.id
  username            = "jobuser"
  password_wo         = var.job_password
  password_wo_version = 1
}

module "targets" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job-target-group.git?ref=v1.0.0"

  name         = "prod-databases"
  job_agent_id = module.job_agent.id

  job_targets = {
    # Deliberately narrow: one named database.
    appdb = {
      server_name       = module.job_agent.server_name
      database_name     = "appdb"
      job_credential_id = module.job_credential.id
    }
  }
}

module "nightly" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-mssql-job.git?ref=v1.0.0"

  name         = "nightly-maintenance"
  job_agent_id = module.job_agent.id
  description  = "Rebuild indexes on appdb"
}

output "scope" {
  value = {
    types         = module.targets.target_types_by_key
    whole_servers = module.targets.job_targets_covering_a_whole_server
  }
}
```

> 🔴 **The target is deliberately narrow, and the output proves it** — `whole_servers` is empty.
> 🔴 **The job still runs nothing.** A job step is needed to supply the T-SQL and to point at this group;
> that resource has no module yet.
> ℹ️ **`module.job_agent.server_name` is emitted for exactly this** — a target names its server by name.

</details>

---

## 📥 Inputs

**Required** — `job_agent_id`, `name`.

**Optional** — `job_targets`, `timeouts`.

<details><summary><strong>Full input schemas</strong></summary>

```hcl
variable "job_agent_id" {
  type = string # .../Microsoft.Sql/servers/<server>/jobAgents/<agent>
}               # Force-new. NOT the agent's control-database id.

variable "name" {
  type = string # force-new; the provider checks only emptiness
}

variable "job_targets" {
  type = map(object({
    server_name       = string           # required; a NAME, not a Resource ID
    database_name     = optional(string) # -> SqlDatabase
    elastic_pool_name = optional(string) # -> SqlElasticPool; exclusive with the above
    job_credential_id = optional(string) # ENUMERATES the target
    membership_type   = optional(string, "Include") # or "Exclude"
  }))
  default = {} # empty is legal -- and NEITHER name means the WHOLE SERVER
}

variable "timeouts" {
  type = object({
    create = optional(string) # 30m -- not the 60m the agent and credential use
    read   = optional(string) # 5m
    update = optional(string) # 30m
    delete = optional(string) # 30m
  })
  default = null
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Resource ID | first; a job step's `job_target_group_id` |
| `name` | As configured | |
| `job_agent_id` | As configured | |
| `job_agent_name` | **Computed** | |
| `server_id` | **Computed** — the **agent's** server | RBAC scope |
| `server_name` | **Computed** | |
| `resource_group_name` | **Computed** | |
| `job_targets` | Azure's own set, with resolved `type` | drift review |
| `target_types_by_key` | **Computed** — per caller key | **read before applying** |
| `target_count` | **Computed** | |
| `the_target_type_is_inferred_not_declared` | Constant `true` | **read this first** |
| `a_target_with_no_database_or_pool_covers_the_whole_server` | Constant `true` | **scope review** |
| `job_targets_covering_a_whole_server` | **Computed** | **scope review** |
| `job_targets_covering_a_single_database` | **Computed** | scope review |
| `job_targets_covering_an_elastic_pool` | **Computed** | scope review |
| `the_two_names_are_mutually_exclusive` | Constant `true` | design rationale |
| `exclude_targets_only_narrow_an_include` | Constant `true` | **design review** |
| `job_targets_excluded` | **Computed** | design review |
| `job_targets_included` | **Computed** | design review |
| `the_credential_here_enumerates_targets_it_does_not_run_the_job` | Constant `true` | **composition** |
| `job_targets_without_a_credential` | **Computed** | **troubleshooting** |
| `an_empty_target_group_is_legal_and_runs_nothing` | Constant `true` | design review |
| `the_targets_may_live_on_other_servers` | Constant `true` | **blast radius** |
| `force_new_fields` | Two | change planning |
| `fields_that_can_change_after_creation` | One | change planning |
| `create_refuses_an_existing_target_group` | Constant `true` by default | adoption |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant `true` | blast radius |
| `timeouts_here_are_thirty_minutes_not_sixty` | Constant `true` | |
| `fields_azure_returns_on_read` | Where drift is detectable | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant `true` | tagging policy |

> ℹ️ No output here is sensitive. What this resource carries is scope.

---

## 🧠 Architecture Notes

**Scope is expressed by omission, which is the wrong way round for review.** The provider decides what a
target means by looking at which fields carry values: a database name makes it that database, an elastic
pool name makes it that pool, and neither makes it the whole server. There is no argument that states the
intent, and the nested `type` attribute is computed and unsettable. So a configuration that meant one
database and forgot to name it is textually indistinguishable from one that deliberately targeted every
database on the server — and Terraform's plan shows the same block either way. This module resolves the type
with the same rule the provider uses and emits it per key, which is the only place the answer appears before
an apply.

**The widest setting is refused by nothing.** A whole-server target is a legitimate, documented Azure
feature, so this module reports it rather than rejecting it — inventing a constraint here would break valid
configurations. `job_targets_covering_a_whole_server` exists to make the choice deliberate rather than
accidental.

**Two credentials, two jobs to do.** The credential on a target is what Azure uses to *enumerate* it — to
list the databases on a server or in a pool. The credential the T-SQL actually runs as is named on the job
step. They are often the same principal, which is exactly why the distinction goes unnoticed until a
server-scoped target fails to enumerate. `job_targets_without_a_credential` flags the entries where it
matters.

**Exclusions only subtract from something.** `membership_type = "Exclude"` narrows a broader Include target
— typically a whole-server or pool one. An Exclude entry in a group with no broader Include has nothing to
subtract from and changes no behaviour, which is easy to write and hard to notice.

**Targets are not in the dependency graph.** A target names its server by string, so nothing orders those
servers or databases before this resource, nothing verifies they exist, and a group can reach servers other
than the agent's. `server_id` on this module is the agent's server and should not be read as the targets'.

**`for_each` key stability.** Targets are a set in the provider and a keyed map here, so adding or removing
one never re-indexes the rest. The key is local — a target has no name of its own in Azure.

---

## 🧱 Design Principles

| Concern | This module's default (empty call) | Opt-out |
|---|---|---|
| Targets | **none** — an empty group, which runs nothing | add them |
| Target type | **inferred**, and always reported per key | — it cannot be declared |
| A whole-server target | **reported, not refused** | — it is a legitimate feature |
| The two names together | **refused offline** | — the provider refuses them too, at plan |
| `membership_type` | **`Include`** — the provider's own default | `"Exclude"`, which narrows an Include |
| Credentials | **none required** | supply one; server and pool targets need it |
| `server_name` rules | **not invented** — only emptiness is refused | — the provider applies its own check |
| Secrets | **none accepted, none emitted** | — a credential is referenced by ID |

> 🔴 **Secure-by-default here means making scope visible, not narrow.** The module cannot choose how far a
> job should reach — but it can refuse to let the widest setting be the one you get by accident without
> anything saying so.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module with `?ref=v1.0.0` — never a branch.
- **Plan-only.** A human applies from CI.
- 🔴 **Read `job_targets_covering_a_whole_server` before every apply.** It is the only place an accidental
  server-wide scope shows up.
- ⚠️ **Check `job_targets_without_a_credential`** when a server or pool target is present.
- ⚠️ **Confirm an Exclude entry has something to exclude from.**

---

## 🧪 Testing

`terraform validate` covers the configuration; the scope questions are answered by the outputs, not by a
check:

| Checked offline by `validate` | Answered by an output, or only at apply |
|---|---|
| `job_agent_id` is an agent ID, anchored | Which targets cover a whole server (`target_types_by_key`) |
| `name` and every `server_name` are non-empty | Whether those servers and databases exist |
| The two names are not both set | Whether the credential can enumerate the target |
| `membership_type` is Include or Exclude, case-sensitively | Whether an Exclude has anything to narrow |
| `job_credential_id` is a credential Resource ID | Whether the group is reachable from the agent |

> ℹ️ **The right-hand column is deliberate.** Scope is a judgement, not a syntax rule, so the module reports
> it rather than deciding it.

---

## 💬 Example Output

```text
id                  = "/subscriptions/.../servers/sqlsrv01/jobAgents/jobs/targetGroups/prod-databases"
name                = "prod-databases"
job_agent_name      = "jobs"
server_name         = "sqlsrv01"
target_count        = 3
target_types_by_key = {
  "appdb"      = "SqlDatabase"
  "pool"       = "SqlElasticPool"
  "everything" = "SqlServer"
}
job_targets_covering_a_whole_server    = ["everything"]
job_targets_covering_a_single_database = ["appdb"]
job_targets_covering_an_elastic_pool   = ["pool"]
job_targets_without_a_credential       = ["appdb"]
job_targets_excluded                   = []
force_new_fields                       = ["name", "job_agent_id"]
a_target_with_no_database_or_pool_covers_the_whole_server = true
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| A job touched far more databases than expected | A target named neither a database nor a pool | It resolved to `SqlServer` — check `job_targets_covering_a_whole_server` |
| `a job_target sets BOTH database_name and elastic_pool_name` | The two are mutually exclusive | Name one, or neither for the whole server |
| A server or pool target enumerates nothing | No `job_credential_id` on that target | Supply one — check `job_targets_without_a_credential` |
| An Exclude entry changed nothing | There is no broader Include for it to narrow | Add the Include target — example 5 |
| `a job_target's membership_type is not "Include" or "Exclude"` | The check is case-sensitive | Use the exact PascalCase form |
| The job runs nothing at all | The group has no targets | `target_count` is zero — example 8 |
| `job_agent_id must be an Elastic Job agent Resource ID` | The agent's control-database ID was passed | Pass the agent module's `id` |
| A target's server does not exist | Servers are named by string and never verified | Nothing in Terraform checks this; confirm the name |
| `A resource with the ID ... already exists` | The requires-import guard fired | Import the group rather than creating it |

---

## 🔗 Related Docs

- [`azurerm_mssql_job_target_group`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/mssql_job_target_group) — provider documentation
- [Elastic jobs: target groups](https://learn.microsoft.com/azure/azure-sql/database/elastic-jobs-overview) — target types and membership
- [Create and manage elastic jobs](https://learn.microsoft.com/azure/azure-sql/database/elastic-jobs-tsql-create-manage) — including target enumeration
- Sibling modules: `terraform-azurerm-mssql-job-agent`, `terraform-azurerm-mssql-job-credential`,
  `terraform-azurerm-mssql-job`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
