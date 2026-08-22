###############################################################################
# azurerm_mssql_job_target_group
#
#   A single keystone record named `this`, per this module suite's
#   standalone-module convention.
#
#   One rendering decision is load-bearing: `job_target` IS A SET IN THE
#   PROVIDER AND A KEYED MAP HERE. The dynamic block iterates the caller's map,
#   so adding or removing a target never re-indexes the others. The key is
#   never sent to Azure -- a target has no name of its own, only the server,
#   database or pool it points at.
#
#   The nested `type` attribute is COMPUTED and cannot be set: the provider
#   infers it from which of `database_name` and `elastic_pool_name` carries a
#   value, and neither means the whole server. This module resolves it the same
#   way and reports it, but writes nothing.
###############################################################################

resource "azurerm_mssql_job_target_group" "this" {
  name         = var.name
  job_agent_id = var.job_agent_id

  dynamic "job_target" {
    for_each = var.job_targets

    content {
      server_name = job_target.value.server_name

      # Mutually exclusive. Setting neither targets the WHOLE server.
      database_name     = try(job_target.value.database_name, null)
      elastic_pool_name = try(job_target.value.elastic_pool_name, null)

      # Used to ENUMERATE the target, not to run the job's T-SQL.
      job_credential_id = try(job_target.value.job_credential_id, null)

      membership_type = job_target.value.membership_type
    }
  }

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
