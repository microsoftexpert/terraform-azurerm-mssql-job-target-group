###############################################################################
# Outputs
#
#   The Resource ID first, then the identity, then -- most importantly -- the
#   RESOLVED TYPE of every target, because the provider infers it and nothing
#   in the plan states it.
#
#   There is no secret on this resource. What it carries is scope: which
#   databases a job is allowed to run against.
###############################################################################

locals {
  agent_parts = split("/", trimspace(var.job_agent_id))

  # Anchored by validation to
  # /subscriptions/<s>/resourceGroups/<rg>/providers/Microsoft.Sql/servers/<srv>/jobAgents/<agent>
  resource_group_name = local.agent_parts[4]
  server_name         = local.agent_parts[8]
  job_agent_name      = local.agent_parts[10]

  server_id = join("/", slice(local.agent_parts, 0, 9))

  # Resolved EXACTLY as the provider resolves it: a database name wins, then an
  # elastic pool name, and neither means the whole server.
  target_types = {
    for k, t in var.job_targets : k => (
      try(length(trimspace(t.database_name)), 0) > 0 ? "SqlDatabase" :
      try(length(trimspace(t.elastic_pool_name)), 0) > 0 ? "SqlElasticPool" :
      "SqlServer"
    )
  }

  whole_server_target_keys = sort([for k, v in local.target_types : k if v == "SqlServer"])
  database_target_keys     = sort([for k, v in local.target_types : k if v == "SqlDatabase"])
  elastic_pool_target_keys = sort([for k, v in local.target_types : k if v == "SqlElasticPool"])

  exclude_target_keys = sort([for k, t in var.job_targets : k if t.membership_type == "Exclude"])
  include_target_keys = sort([for k, t in var.job_targets : k if t.membership_type == "Include"])

  targets_without_credential = sort([
    for k, t in var.job_targets : k
    if try(length(trimspace(t.job_credential_id)), 0) == 0
  ])
}

output "id" {
  description = "Resource ID of the target group. A job step consumes it as its `job_target_group_id`."
  value       = azurerm_mssql_job_target_group.this.id
}

output "name" {
  description = "Name of the target group, as configured."
  value       = azurerm_mssql_job_target_group.this.name
}

output "job_agent_id" {
  description = "Resource ID of the Elastic Job agent this group belongs to, as configured."
  value       = azurerm_mssql_job_target_group.this.job_agent_id
}

output "job_agent_name" {
  description = "Name of the job agent, parsed from its Resource ID."
  value       = local.job_agent_name
}

output "server_id" {
  description = "Resource ID of the Azure SQL server the agent belongs to, derived from the agent's ID. Emitted because it is the scope at which the permission to manage this group is granted -- note it is the AGENT's server, which is not necessarily a server any target points at."
  value       = local.server_id
}

output "server_name" {
  description = "Name of the agent's Azure SQL server, parsed from the Resource ID."
  value       = local.server_name
}

output "resource_group_name" {
  description = "Resource group of the agent's server, parsed from the Resource ID."
  value       = local.resource_group_name
}

output "job_targets" {
  description = "The targets as Azure returned them, including the `type` the service resolved for each. This is the provider's own set, so it is not keyed by the map keys this module was given -- see `target_types_by_key` for that."
  value       = azurerm_mssql_job_target_group.this.job_target
}

output "target_types_by_key" {
  description = "The resolved target type for each of the caller's own keys -- SqlDatabase, SqlElasticPool or SqlServer -- computed the same way the provider computes it. This is the output to read before applying: the type is inferred from which fields carry values and is stated nowhere in the configuration."
  value       = local.target_types
}

output "target_count" {
  description = "Number of targets in the group. Zero is legal and means the group runs nothing."
  value       = length(var.job_targets)
}

###############################################################################
# Posture: facts that are consequential, invisible in state, and inferable
# from nothing else in the plan.
###############################################################################

output "the_target_type_is_inferred_not_declared" {
  description = "Constant true, and the first thing to understand about this resource. There is no argument that says what a target means. The provider decides from which fields carry values: a `database_name` makes it that single database, an `elastic_pool_name` makes it that pool, and NEITHER makes it the entire server. The nested `type` attribute is computed and cannot be set, so a configuration cannot state its intent -- which is why this module resolves the type the same way and emits it."
  value       = true
}

output "a_target_with_no_database_or_pool_covers_the_whole_server" {
  description = "Constant true, and it is the silent one. Omitting both names does not produce an error or an empty target -- it produces a SqlServer target covering every database on that server, including databases created later. That is a legitimate Azure feature and sometimes exactly what is wanted, so this module reports it rather than refusing it; `job_targets_covering_a_whole_server` names the entries."
  value       = true
}

output "job_targets_covering_a_whole_server" {
  description = "Keys of the targets that resolve to SqlServer -- every database on the named server, now and in future. Read this list before an apply: an entry here that was meant to be a single database is a job running far more widely than intended, and nothing else in the plan says so."
  value       = local.whole_server_target_keys
}

output "job_targets_covering_a_single_database" {
  description = "Keys of the targets that resolve to SqlDatabase, the narrowest kind."
  value       = local.database_target_keys
}

output "job_targets_covering_an_elastic_pool" {
  description = "Keys of the targets that resolve to SqlElasticPool -- every database in the named pool."
  value       = local.elastic_pool_target_keys
}

output "the_two_names_are_mutually_exclusive" {
  description = "Constant true. Setting both `database_name` and `elastic_pool_name` on one target is refused. The provider makes that check in a CustomizeDiff, which means it fires at PLAN; this module refuses the combination at plan, where it costs nothing and needs no credentials."
  value       = true
}

output "exclude_targets_only_narrow_an_include" {
  description = "Constant true, and worth knowing before relying on one. `membership_type = \"Exclude\"` carves a database out of what a broader Include target covers -- typically a whole-server or elastic-pool target. An Exclude entry in a group with no broader Include entry excludes from nothing and changes no behaviour."
  value       = true
}

output "job_targets_excluded" {
  description = "Keys of the targets marked Exclude. Each should be narrowing a broader Include entry in the same group; if `job_targets_covering_a_whole_server` and `job_targets_covering_an_elastic_pool` are both empty, these exclusions have nothing to act on."
  value       = local.exclude_target_keys
}

output "job_targets_included" {
  description = "Keys of the targets marked Include -- the default. These are what the group actually covers, before any exclusions."
  value       = local.include_target_keys
}

output "the_credential_here_enumerates_targets_it_does_not_run_the_job" {
  description = "Constant true, and the two credentials are easy to confuse. `job_credential_id` on a target is what Azure uses to ENUMERATE that target -- to list the databases on a server or in a pool. The credential the job's T-SQL actually runs as is named on the job STEP. A server or pool target usually needs this one; a single-database target usually does not."
  value       = true
}

output "job_targets_without_a_credential" {
  description = "Keys of the targets with no `job_credential_id`. That is fine for a single-database target and usually a problem for a server or pool target, where Azure must enumerate the databases before it can run anything."
  value       = local.targets_without_credential
}

output "an_empty_target_group_is_legal_and_runs_nothing" {
  description = "Constant true. The provider marks the target set Optional, so a group with no targets applies cleanly -- and any job pointed at it does nothing. That is a reasonable intermediate state while a configuration is being assembled and a poor permanent one, so the count is emitted rather than assumed."
  value       = true
}

output "the_targets_may_live_on_other_servers" {
  description = "Constant true, and it widens the blast radius beyond the agent's own server. A target names its server by NAME rather than by Resource ID, and nothing requires that server to be the one hosting the job agent. So a target group can reach databases on servers this module's `server_id` does not describe -- and the credential must exist on those servers too."
  value       = true
}

output "force_new_fields" {
  description = "Arguments whose change REPLACES the target group. Replacing it breaks every job step referencing it, which must be updated in the same apply."
  value       = ["name", "job_agent_id"]
}

output "fields_that_can_change_after_creation" {
  description = "Arguments the provider updates in place. Targets can be added, removed and edited without replacing the group."
  value       = ["job_target"]
}

output "create_refuses_an_existing_target_group" {
  description = "Constant true by default. The create checks for an existing group of this name on this agent and returns a requires-import error rather than adopting it."
  value       = true
}

output "the_import_guard_can_be_disabled_by_a_provider_feature" {
  description = "Constant true. That guard is wrapped in a provider feature flag the CALLER configures in its own features block, and a module cannot see or override it."
  value       = true
}

output "timeouts_here_are_thirty_minutes_not_sixty" {
  description = "Constant true, and it differs from the two resources above it in this family. The job agent and the job credential both default to 60 minutes for create, update and delete; a target group is a record rather than provisioned infrastructure, so its defaults are 30/5/30/30."
  value       = true
}

output "fields_azure_returns_on_read" {
  description = "Fields the provider reads back from the service, and therefore where drift is detectable. The returned targets carry the resolved `type`, which is how a whole-server target becomes visible after the fact."
  value       = ["name", "job_agent_id", "job_target"]
}

output "this_resource_supports_no_azure_resource_tags" {
  description = "Constant true. The target group exposes no `tags` argument and no `location`. The job agent above it is the only resource in the Elastic Jobs family that takes tags."
  value       = true
}
