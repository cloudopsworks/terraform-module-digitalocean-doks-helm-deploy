##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

variable "release_name" {
  description = "(Required) Unique Blueprint release ID within the deployment state and target scope."
  type        = string
  nullable    = false

  validation {
    condition     = length(var.release_name) <= 53 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.release_name))
    error_message = "release_name must be a lowercase name of at most 53 characters, start with a letter, and use only letters, digits or single hyphens."
  }
}

variable "artifact" {
  description = "(Optional for destroy/unlock) Normalized staged artifact supplied by Blueprint. Apply requires an OCI image by digest."
  type = object({
    image        = optional(string)
    package_path = optional(string)
    static_dir   = optional(string)
    openapi_path = optional(string)
    version      = optional(string)
    destroy      = optional(bool, false)
  })
  default  = {}
  nullable = false
}

# settings:
#   cluster_name: app-dev # (Required) Cluster name for identification; providers are configured by the caller.
#   namespace: app-dev # (Required) Kubernetes namespace to deploy in.
#   create_namespace: false # (Optional) Own the namespace and its teardown. Default: false.
#   chart: /staging/helm/charts # (Required) Absolute bundled chart path or remote chart name.
#   chart_version: null # (Optional) Required for a remote chart, omitted for a bundled chart.
#   chart_repository: null # (Optional) HTTPS or OCI repository URL. Default: local chart.
#   values_files: [] # (Optional) Absolute paths to staged Helm values files. Default: [].
#   values: [] # (Optional) Inline Helm values documents, overlaid after files. Default: [].
#   wait_timeout: 600 # (Optional) Helm wait timeout in seconds. Default: 600.
#   values_overrides: {} # (Optional) String overrides in Helm set-path syntax. Default: {}.
#   namespace_labels: {} # (Optional) Labels for an app-owned namespace. Default: {}.
#   namespace_annotations: {} # (Optional) Annotations for an app-owned namespace. Default: {}.
#   values_root: null # (Optional) Absolute staging directory for ConfigMap and Secret files. Default: null.
#   config_map: # (Optional) Mount staged UTF-8 files via a workload ConfigMap. Default: disabled.
#     enabled: false # (Optional) Enable ConfigMap injection. Default: false.
#     files_path: config # (Optional) Relative subdirectory under values_root. Default: root.
#     mount_point: /etc/example/config # (Required when enabled) Absolute container mount path.
#   secret_files: # (Optional) Mount an existing Secret, ESO templates, or raw files. Default: disabled.
#     enabled: false # (Optional) Enable Secret file injection. Default: false.
#     files_path: secret-files # (Optional) Relative directory for files/templates; do not use with an existing Secret. Default: root.
#     mount_point: /etc/example/secrets # (Required when enabled) Absolute container mount path.
#     existing_secret_name: null # (Optional) Existing same-namespace Kubernetes Secret. Default: null.
#   secrets: # (Optional) Reference Kubernetes/ESO secrets without inline credentials. Default: {}.
#     existing_secret_name: null # (Optional) Existing Secret for envFrom; mutually exclusive with ESO env injection. Default: null.
#     secrets_path_filter: [] # (Optional) Literal key prefixes for ESO find. Default: [].
#     external_secrets: # (Optional) Resolve remote references using the installed External Secrets Operator. Default: disabled.
#       enabled: false # (Optional) Enable ESO integration. Default: false.
#       inject_env: true # (Optional) Inject the synced Secret as environment variables. Default: true.
#       store_name: null # (Required for existing stores) Name of the installed ESO store.
#       store_kind: SecretStore # (Optional) SecretStore or ClusterSecretStore. Default: SecretStore.
#       refresh_interval: 1h # (Optional) Refresh interval when on_change is false. Default: 1h.
#       on_change: false # (Optional) Refresh on metadata/spec changes only. Default: false.
#       data: [{ secret_key: password, remote_key: app-password, property: null }] # (Optional) Explicit remote key references. Default: [].
#       find: [{ name_regexp: "^app-", tags: {} }] # (Optional) Store-dependent key/tag queries. Default: [].
variable "settings" {
  description = "(Required) Chart/values and ownership settings for a workload on an existing DOKS cluster."
  type = object({
    cluster_name          = string
    namespace             = string
    create_namespace      = optional(bool, false)
    chart                 = string
    chart_version         = optional(string)
    chart_repository      = optional(string)
    values_files          = optional(list(string), [])
    values                = optional(list(string), [])
    wait_timeout          = optional(number, 600)
    values_overrides      = optional(map(string), {})
    namespace_annotations = optional(map(string), {})
    namespace_labels      = optional(map(string), {})
    values_root           = optional(string)
    config_map = optional(object({
      enabled     = optional(bool, false)
      files_path  = optional(string, "")
      mount_point = optional(string)
    }), {})
    secret_files = optional(object({
      enabled              = optional(bool, false)
      files_path           = optional(string, "")
      mount_point          = optional(string)
      existing_secret_name = optional(string)
    }), {})
    secrets = optional(object({
      existing_secret_name = optional(string)
      secrets_path_filter  = optional(list(string), [])
      external_secrets = optional(object({
        enabled          = optional(bool, false)
        store_name       = optional(string)
        store_kind       = optional(string, "SecretStore")
        inject_env       = optional(bool, true)
        refresh_interval = optional(string, "1h")
        on_change        = optional(bool, false)
        data = optional(list(object({
          secret_key = string
          remote_key = string
          property   = optional(string)
        })), [])
        find = optional(list(object({
          name_regexp = optional(string)
          tags        = optional(map(string), {})
        })), [])

      }), {})
    }), {})
  })
  nullable = false

  validation {
    condition = (
      try(length(trimspace(var.settings.cluster_name)) > 0 && length(var.settings.namespace) <= 63 &&
      can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.settings.namespace)), false) &&
      (!var.settings.create_namespace || !contains(["default", "kube-system", "kube-public", "kube-node-lease"], coalesce(var.settings.namespace, "~"))) &&
      var.settings.wait_timeout >= 1 && floor(var.settings.wait_timeout) == var.settings.wait_timeout
    )
    error_message = "Set the cluster name and a valid namespace; create_namespace cannot own built-in namespaces. wait_timeout must be a positive integer."
  }

  validation {
    condition = (
      var.settings.chart_repository == null ?
      try(startswith(var.settings.chart, "/"), false) :
      can(regex("^(https|oci)://[^[:space:]]+$", var.settings.chart_repository)) &&
      can(regex("^[0-9]+[.][0-9]+[.][0-9]+([-+][A-Za-z0-9.+-]+)?$", var.settings.chart_version))
    )
    error_message = "Use an absolute bundled chart path or configure a remote HTTPS/OCI chart repository with an exact chart version."
  }

  validation {
    condition = alltrue([
      for dir in [var.settings.config_map.files_path, var.settings.secret_files.files_path] :
      dir == "" || (can(regex("^[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)*$", dir)) &&
      alltrue([for part in split("/", dir) : !contains([".", ".."], part)]))
    ])
    error_message = "ConfigMap and secret template directories must be relative to settings.values_root without '.' or '..' segments."
  }

  validation {
    condition = (
      (var.settings.config_map.enabled || var.settings.secret_files.enabled ?
        alltrue([
          for mount in concat(
            var.settings.config_map.enabled ? [var.settings.config_map.mount_point] : [],
            var.settings.secret_files.enabled ? [var.settings.secret_files.mount_point] : []
          ) : can(regex("^/[^[:space:],]+$", mount))
      ]) : true) &&
      !(var.settings.config_map.enabled && var.settings.secret_files.enabled &&
      var.settings.config_map.mount_point == var.settings.secret_files.mount_point)
    )
    error_message = "Enabled ConfigMap and secret file injection require distinct absolute mount points without commas or whitespace."
  }

  validation {
    condition = (
      !var.settings.secret_files.enabled || var.settings.secret_files.existing_secret_name == null ||
      var.settings.secret_files.files_path == ""
    )
    error_message = "Omit secret_files.files_path when mounting an existing Kubernetes Secret."
  }

  validation {
    condition = (
      contains(["SecretStore", "ClusterSecretStore"], var.settings.secrets.external_secrets.store_kind) &&
      alltrue([for prefix in var.settings.secrets.secrets_path_filter : can(regex("^[A-Za-z0-9_./-]+$", prefix))]) &&
      alltrue([for query in var.settings.secrets.external_secrets.find : (
        (query.name_regexp != null || length(query.tags) > 0) &&
        (query.name_regexp == null || can(regexall(query.name_regexp, "")))
      )]) &&
      alltrue([for entry in var.settings.secrets.external_secrets.data :
        can(regex("^[A-Za-z0-9_.-]+$", entry.secret_key)) && try(trimspace(entry.remote_key) != "", false)
      ]) &&
      length(distinct([for entry in var.settings.secrets.external_secrets.data : entry.secret_key])) == length(var.settings.secrets.external_secrets.data)
    )
    error_message = "Use a SecretStore or ClusterSecretStore, unique valid secret keys, nonempty remote keys, valid find regex/tags, and literal alphanumeric, hyphen or underscore prefixes."
  }

  validation {
    condition = (
      var.settings.secrets.external_secrets.enabled ? (
        (var.settings.secrets.external_secrets.inject_env ||
        (var.settings.secret_files.enabled && var.settings.secret_files.existing_secret_name == null)) &&
        (length(var.settings.secrets.external_secrets.data) + length(var.settings.secrets.external_secrets.find) + length(var.settings.secrets.secrets_path_filter) > 0) &&
        (!var.settings.secrets.external_secrets.inject_env || var.settings.secrets.existing_secret_name == null) &&
        try(length(trimspace(var.settings.secrets.external_secrets.store_name)) > 0, false)
      ) : length(var.settings.secrets.secrets_path_filter) == 0
    )
    error_message = "External secrets need a store, at least one remote key or find query, and an environment or file consumer. Do not also configure an existing environment Secret for ESO environment injection."
  }
}

variable "secret_file_variables" {
  description = "Optional substitutions for non-ESO Terraform secret-file templates; pass as protected TF_VAR_secret_file_variables, not in settings. Rendered contents persist in state and plans."
  type        = map(string)
  default     = {}
  sensitive   = true
  nullable    = false
}
