###############################################################################
# Inputs -- azurerm_mssql_job_target_group
#
#   A target group names the databases an Elastic Job runs against. Four facts
#   read from the pinned provider source govern this file:
#
#   1. THE TARGET TYPE IS INFERRED FROM WHICH FIELDS YOU SET, and there is no
#      way to state it. A target with a database name targets that database; a
#      target with an elastic pool name targets that pool; a target with
#      NEITHER targets the WHOLE SERVER -- every database on it. That last case
#      is silent, and it is the reason this module reports the resolved type.
#
#   2. `database_name` AND `elastic_pool_name` ARE MUTUALLY EXCLUSIVE, which
#      the provider enforces in a CustomizeDiff -- at PLAN. That check is
#      lifted to validate here -- genuinely so, because the condition reads
#      only `job_targets`, and `terraform validate` fires a single-variable
#      check on a calling configuration. Measured, not assumed.
#
#   3. `membership_type` DECIDES INCLUDE OR EXCLUDE, defaulting to Include. An
#      Exclude entry carves a database out of a broader Include entry, which is
#      how a whole-server target is narrowed.
#
#   4. THE TARGET SET MAY BE EMPTY. A target group with no targets is legal and
#      runs nothing, which is a reasonable intermediate state and a poor
#      permanent one.
###############################################################################

variable "job_agent_id" {
  description = <<-EOT
    Resource ID of the Elastic Job agent this target group belongs to. REQUIRED and FORCE-NEW.

    IT COMES FROM THE JOB AGENT MODULE, which emits it as `id`. Wiring the reference is what orders the
    agent before the target group.

    CHANGING IT REPLACES THE GROUP, and any job step referencing it must be updated in the same apply.
  EOT
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Sql/servers/[^/]+/jobAgents/[^/]+$", var.job_agent_id))
    error_message = "job_agent_id must be an Elastic Job agent Resource ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Sql/servers/<server>/jobAgents/<agent>. The check is anchored, so the agent's control-database ID -- which is what the agent module is CONFIGURED with -- is refused here. Pass the agent module's `id` output."
  }
}

variable "name" {
  description = <<-EOT
    Name of the target group. REQUIRED and FORCE-NEW.

    THE PROVIDER CHECKS ONLY THAT IT IS NOT EMPTY, so nothing further is invented here.

    IT IS HOW A JOB STEP FINDS THIS GROUP, indirectly through its Resource ID, so changing it replaces the
    group and breaks every step referencing the old one.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or whitespace. This mirrors the provider's own check, which is the only one it makes on this argument."
  }
}

variable "job_targets" {
  description = <<-EOT
    The databases, pools or servers this group covers, keyed by a stable identifier used for `for_each`.
    OPTIONAL, defaulting to an empty map -- a target group with no targets is legal and runs nothing.

      job_targets = {
        "<your key>" = {
          server_name       = the Azure SQL server hosting the target (required)
          database_name     = optional; naming it targets THAT DATABASE
          elastic_pool_name = optional; naming it targets THAT POOL
          job_credential_id = optional; the credential used to enumerate this target
          membership_type   = optional "Include" (default) or "Exclude"
        }
      }

    THE TYPE IS INFERRED, NOT DECLARED, and this is the trap. The provider decides what a target means from
    which fields carry values: a database name makes it a single database, an elastic pool name makes it a
    pool, and NEITHER makes it the WHOLE SERVER -- every database on that server, including ones created
    later. There is no argument that says which you meant, and no error if you meant something narrower.
    This module resolves the type the same way the provider does and emits it, so an accidental whole-server
    target is visible before the apply rather than after.

    THE TWO NAMES ARE MUTUALLY EXCLUSIVE. Setting both is refused -- by the provider at plan, and by this
    module at plan.

    `membership_type` IS HOW A BROAD TARGET IS NARROWED. An `Exclude` entry removes a database from what a
    broader `Include` entry covers, which is the intended way to say "the whole server except these". An
    Exclude entry on its own excludes from nothing.

    `job_credential_id` IS FOR ENUMERATING THE TARGET, not for running the job's T-SQL -- a job step names
    its own credential. It matters on server and pool targets, where Azure must list the databases.

    THE KEY IS YOURS AND IS NEVER SENT TO AZURE. It exists so adding or removing a target does not disturb
    the others.
  EOT
  type = map(object({
    server_name       = string
    database_name     = optional(string)
    elastic_pool_name = optional(string)
    job_credential_id = optional(string)
    membership_type   = optional(string, "Include")
  }))
  default = {}

  validation {
    condition     = alltrue([for k, t in var.job_targets : length(trimspace(t.server_name)) > 0])
    error_message = "a job_target has an empty server_name. Every target names the server hosting it, whatever its type -- the provider applies its own name check on top of this one."
  }

  validation {
    # GENUINELY LIFTED FROM PLAN TO VALIDATE, and it is worth saying why it
    # works here when it does not always. The provider raises this from a
    # CustomizeDiff, which fires at PLAN. This condition reads only
    # `job_targets` -- both fields live inside the one object -- and
    # `terraform validate` fires a single-variable check on a calling
    # configuration. A condition reading a SECOND variable would be skipped
    # there, which is what happens to the sibling step module's retry-interval
    # check. Measured, not assumed.
    condition = alltrue([
      for k, t in var.job_targets :
      !(try(length(trimspace(t.database_name)), 0) > 0 && try(length(trimspace(t.elastic_pool_name)), 0) > 0)
    ])
    error_message = "a job_target sets BOTH database_name and elastic_pool_name, which the provider treats as mutually exclusive. Name one or the other -- or neither, which targets the whole server. The provider makes this same check at PLAN, from a CustomizeDiff; this check makes it at `terraform validate`, before any plan and without credentials, because it reads only this one argument."
  }

  validation {
    condition = alltrue([
      for k, t in var.job_targets : contains(["Include", "Exclude"], t.membership_type)
    ])
    error_message = "a job_target's membership_type is not \"Include\" or \"Exclude\". The check is CASE-SENSITIVE. Include adds the target to the group; Exclude carves it out of what a broader Include target covers."
  }

  validation {
    condition = alltrue([
      for k, t in var.job_targets :
      alltrue([
        for c in compact([t.job_credential_id]) :
        can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]Sql/servers/[^/]+/jobAgents/[^/]+/credentials/[^/]+$", c))
      ])
    ])
    error_message = "a job_target's job_credential_id is not a job credential Resource ID: /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Sql/servers/<server>/jobAgents/<agent>/credentials/<name>. The check is anchored. Pass the credential module's `id` output; the agent's ID is the usual mistake."
  }
}

###############################################################################
# Universal tail
#   azurerm_mssql_job_target_group exposes NO `tags` argument and no
#   `location` -- confirmed field by field against the pinned schema. The job
#   agent is the only resource in this family that takes tags.
###############################################################################

variable "timeouts" {
  description = <<-EOT
    Operation deadlines. OPTIONAL; the provider's own defaults here are 30 minutes to create, 5 minutes to
    read, 30 minutes to update and 30 minutes to delete.

    THIRTY, UNLIKE THE AGENT AND THE CREDENTIAL, which both default to sixty. A target group is a record
    rather than provisioned infrastructure, so it is quick.

    ALL FOUR ARE REAL. Each of the provider's four functions declares its own deadline.

    AN UNDECLARED KEY IS SILENTLY DISCARDED. Terraform's object-type conversion drops attributes this type
    does not declare, without any error, so a misspelled key simply does nothing.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
