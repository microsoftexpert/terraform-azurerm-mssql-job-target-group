# SCOPE — terraform-azurerm-mssql-job-target-group

## Design intent

Creates the **set of databases an Azure SQL Elastic Job runs against**, as the keystone
`azurerm_mssql_job_target_group` named `this`.

The module exists to state four things. **The target type is inferred, not declared** — the provider decides
what a target means from which fields carry values, and the nested `type` attribute is computed and cannot
be set. **A target naming neither a database nor an elastic pool covers the WHOLE SERVER**, silently, every
database on it now and in future. **The two names are mutually exclusive**, a rule the provider enforces at
plan and this module lifts to validate. And **the credential on a target enumerates it rather than running
the job's T-SQL**, which is a different credential from the one a job step names.

## In scope

- `azurerm_mssql_job_target_group` — keystone `this` (single), carrying a keyed map of targets.

## Out of scope / consumed by id

- **The Elastic Job agent**, consumed by Resource ID and owned by `terraform-azurerm-mssql-job-agent`.
- **The job credential**, consumed by Resource ID and owned by `terraform-azurerm-mssql-job-credential`.
- 🔴 **The target databases, pools and servers themselves.** A target names its server by NAME, not by
  Resource ID, so nothing here creates or even references those resources — and nothing orders them before
  this group.
- **The job step** that consumes this group, and the credential it runs the T-SQL as.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `job_agent_id` | `string` | `terraform-azurerm-mssql-job-agent` — its `id` |
| `job_targets[*].job_credential_id` | `string` | `terraform-azurerm-mssql-job-credential` — its `id` |
| `job_targets[*].server_name` | `string` | a server NAME, not a Resource ID |

## 🔑 Required Azure RBAC Roles / Permissions

Least-privilege, at the smallest scope that works:

- **`Contributor` on the Azure SQL server hosting the agent**, or a custom role carrying
  `Microsoft.Sql/servers/jobAgents/targetGroups/*`.
- 🔴 **This resource decides scope, so the permission to edit it is the permission to widen what a job
  touches.** Adding one whole-server target silently extends every job using this group to every database on
  that server.
- ⚠️ **The targets may live on OTHER servers**, named by string. A role scoped to the agent's server does
  not constrain what this group can point at.
- 🔓 **This module handles no credential** and emits none; it references one by ID.

## Azure Prerequisites

- An existing **Elastic Job agent**.
- The **servers, databases and elastic pools** named by the targets, existing and reachable by the agent.
- 🔴 **A job credential valid on each target's server**, for server and pool targets, so Azure can enumerate
  the databases.
- The caller configures the `provider "azurerm" { features {} }` block, authentication, and the
  subscription.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID | **job step** |
| `name` | As configured | review |
| `job_agent_id` | As configured | review |
| `job_agent_name` | **Computed** | review |
| `server_id` | **Computed** — the AGENT's server | **RBAC scoping** |
| `server_name` | **Computed** | review |
| `resource_group_name` | **Computed** | review |
| `job_targets` | As Azure returned them, with the resolved `type` | drift review |
| `target_types_by_key` | **Computed** — the resolved type per caller key | **read before applying** |
| `target_count` | **Computed** | design review |
| `the_target_type_is_inferred_not_declared` | Constant true | **read this first** |
| `a_target_with_no_database_or_pool_covers_the_whole_server` | Constant true | **scope review** |
| `job_targets_covering_a_whole_server` | **Computed** | **scope review** |
| `job_targets_covering_a_single_database` | **Computed** | scope review |
| `job_targets_covering_an_elastic_pool` | **Computed** | scope review |
| `the_two_names_are_mutually_exclusive` | Constant true | design rationale |
| `exclude_targets_only_narrow_an_include` | Constant true | **design review** |
| `job_targets_excluded` | **Computed** | design review |
| `job_targets_included` | **Computed** | design review |
| `the_credential_here_enumerates_targets_it_does_not_run_the_job` | Constant true | **composition** |
| `job_targets_without_a_credential` | **Computed** | **troubleshooting** |
| `an_empty_target_group_is_legal_and_runs_nothing` | Constant true | design review |
| `the_targets_may_live_on_other_servers` | Constant true | **blast radius** |
| `force_new_fields` | Two | change planning |
| `fields_that_can_change_after_creation` | One | change planning |
| `create_refuses_an_existing_target_group` | Constant true by default | adoption review |
| `the_import_guard_can_be_disabled_by_a_provider_feature` | Constant true | blast radius |
| `timeouts_here_are_thirty_minutes_not_sixty` | Constant true | review |
| `fields_azure_returns_on_read` | Where drift is detectable | drift review |
| `this_resource_supports_no_azure_resource_tags` | Constant true | tagging policy |

> There is no secret on this resource. What it carries is SCOPE.

## Provider gotchas

- 🔴 **The target type is computed from which fields carry values** — `database_name` → `SqlDatabase`,
  `elastic_pool_name` → `SqlElasticPool`, neither → `SqlServer`. The nested `type` attribute is Computed and
  cannot be set, so a configuration cannot state its intent.
- 🔴 **Neither name means the whole server**, silently and without error.
- 🔴 **`database_name` and `elastic_pool_name` are mutually exclusive**, enforced in a CustomizeDiff — at
  plan. This module refuses the combination at plan.
- ⚠️ **`membership_type` defaults to `Include`** and accepts `Include` or `Exclude`, case-sensitively. An
  Exclude entry narrows a broader Include entry and does nothing on its own.
- ⚠️ **`job_credential_id` on a target is for ENUMERATING it**, not for running the job's T-SQL — that
  credential is named on the job step.
- ⚠️ **The target set is Optional**, so a group with no targets applies cleanly and runs nothing.
- ⚠️ **A target names its server by NAME**, so targets may live on servers other than the agent's, and
  nothing orders those servers before this group.
- ✅ **Force-new: `name`, `job_agent_id`.** Targets update in place.
- ✅ **A requires-import guard is present.**
- ⚠️ **Timeouts are 30/5/30/30**, unlike the agent and credential above it, which use 60.
- **No `tags` and no `location`.**

## Design decisions

- Per this module suite's standalone-module convention, the single keystone resource is named `this` and the
  Resource ID is emitted first.
- 🔴 **The resolved target type is COMPUTED AND EMITTED**, using the same rule the provider uses. This is the
  module's central decision: the provider infers scope from absence, and a configuration that meant one
  database but omitted the name reads identically to one that meant the whole server. `target_types_by_key`
  and `job_targets_covering_a_whole_server` make the difference visible before an apply.
- 🔴 **A whole-server target is REPORTED, not refused.** It is a legitimate, documented Azure feature and
  sometimes exactly what is wanted, so refusing it would reject valid configurations. The standard's rule
  applies directly: report a scope decision, do not invent a constraint.
- 🔴 **The provider's mutual-exclusion check is lifted from plan to validate**, because it is a property of
  the configuration alone — and specifically of ONE argument, which is what makes the lift real. `terraform
  validate` fires a single-variable check on a calling configuration but skips one that reads a second
  variable, so a cross-argument rule could not have been lifted this way.
- **Targets are a keyed map here and a set in the provider**, so adding or removing one never re-indexes the
  others. The key is never sent to Azure — a target has no name of its own.
- **`job_targets_without_a_credential` is emitted** because the credential's necessity depends on the target
  type: a single-database target usually needs none, and a server or pool target usually does.
- **`server_name` is validated only for emptiness.** The provider applies its own name check, and inventing
  a stricter one here would risk rejecting a server that exists.
- ⚠️ **This resource decides which databases a job may touch.** Whether a given scope is appropriate is a
  question for whoever owns those databases; the module makes the resolved scope visible and decides
  nothing.
- All argument, default, force-new, timeout and validation facts are confirmed against the live provider
  schema and this resource's source at the pinned 4.x line — including the type-inference helper and the
  CustomizeDiff, neither of which appears in the binary schema.
