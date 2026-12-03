##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

output "namespace" {
  description = "Namespace in the caller-selected DOKS cluster."
  value       = local.namespace
}

output "helm_release_id" {
  description = "Helm release ID in the deployment namespace."
  value       = helm_release.this.id
}
