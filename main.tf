##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  image = var.artifact.destroy ? null : try(regex("^(?P<repository>[a-z0-9][a-z0-9.:-]*/[a-z0-9][a-z0-9._/-]*)@(?P<digest>sha256:[a-f0-9]{64})$", var.artifact.image), null)
  helm_overrides = merge({
    for key, value in var.settings.values_overrides : key => value
    if local.image == null || !contains(["image.repository", "image.digest"], key)
  }, local.mount_overrides)
  namespace = var.settings.create_namespace ? kubernetes_namespace_v1.this[0].metadata[0].name : var.settings.namespace
}

resource "kubernetes_namespace_v1" "this" {
  count = var.settings.create_namespace ? 1 : 0

  metadata {
    name = var.settings.namespace
  }
  lifecycle {
    ignore_changes = [
      metadata[0].annotations,
      metadata[0].labels
    ]
  }
}

# Manage app-owned metadata without taking over the namespace's whole map.
resource "kubernetes_labels" "namespace" {
  count       = var.settings.create_namespace ? 1 : 0
  api_version = "v1"
  kind        = "Namespace"
  metadata {
    name = kubernetes_namespace_v1.this[count.index].metadata[0].name
  }
  labels = merge(local.workload_labels, var.settings.namespace_labels)
}

resource "kubernetes_annotations" "namespace" {
  count       = var.settings.create_namespace && length(var.settings.namespace_annotations) > 0 ? 1 : 0
  api_version = "v1"
  kind        = "Namespace"
  metadata {
    name = kubernetes_namespace_v1.this[count.index].metadata[0].name
  }
  annotations = var.settings.namespace_annotations
}

resource "helm_release" "this" {
  depends_on = [
    kubernetes_labels.namespace, kubernetes_annotations.namespace,
    kubernetes_config_map_v1.files, kubernetes_secret_v1.files, kubernetes_manifest.external_secret
  ]

  name       = var.release_name
  namespace  = local.namespace
  chart      = var.settings.chart
  repository = var.settings.chart_repository
  version    = var.settings.chart_version

  atomic          = true
  cleanup_on_fail = true
  timeout         = var.settings.wait_timeout
  wait_for_jobs   = true

  values = var.artifact.destroy ? [] : concat(
    [for p in var.settings.values_files : try(file(p), "")],
    var.settings.values,
    local.image == null ? [] : [yamlencode({ image = local.image })],
  )

  set = length(local.helm_overrides) == 0 ? null : [
    for key, value in local.helm_overrides : {
      name  = key
      value = replace(value, ",", "\\,")
      type  = "string"
    }
  ]

  lifecycle {
    precondition {
      condition     = !var.artifact.destroy
      error_message = "artifact.destroy is only valid for a Terraform destroy plan, not for normal changes."
    }
    precondition {
      condition     = var.artifact.destroy || local.image != null
      error_message = "artifact.image must be a fully-qualified OCI image reference by sha256 digest, not a tag."
    }
    precondition {
      condition     = var.artifact.destroy || alltrue([for p in var.settings.values_files : try(startswith(p, "/") && can(file(p)), false)])
      error_message = "Each settings.values_files entry must be an absolute path to an available staged Helm values file."
    }
  }
}
