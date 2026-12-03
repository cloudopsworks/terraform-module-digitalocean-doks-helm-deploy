# DigitalOcean Kubernetes Helm Deployment

## Blueprint deployment

Copy `inputs-KUBERNETES-ENV.yaml` into the environment's application configuration. The existing provider-specific Blueprint job selects this module and supplies `release_name`, `settings`, and the prepared `artifact`.

Pin the repository root, for example `git::https://github.com/cloudopsworks/terraform-module-digitalocean-doks-helm-deploy.git?ref=<approved-release>`. Use the existing target directory, backend key, release identity, and provider configuration when switching from the earlier application-deploy repository. This source move does not add a Terraform module nesting level or rename existing resources.

The caller must stage absolute application artifact paths, configure the backend and providers, and give the deployment identity only the needed permissions. Do not commit credentials or sensitive settings.

## Prerequisites and ownership

Set `settings.cluster_name` and `settings.namespace` for an existing cluster. The caller configures Helm and Kubernetes providers and ensures registry pull access in the namespace. Set `settings.chart` to an absolute staged directory or to a named chart with `settings.chart_repository` (HTTPS or OCI) and exact `settings.chart_version`. Optional `settings.values_files` takes absolute staged values paths; optional `settings.values` takes inline YAML strings.

The module writes `artifact.image` as `image.repository` and `image.digest` in the final Helm values layer. Use a chart that renders both. Enable `settings.create_namespace` only for a dedicated namespace: deletion removes all resources in it.

## Application configuration and secrets

Blueprint uses the same release and preview values directories as the other Kubernetes targets:
`.cloudopsworks/values/<environment>/` for releases and `.cloudopsworks/vars/preview/values/`
for previews. A standalone Terraform/Terragrunt caller must set `settings.values_root`
to the absolute staging path. File directories are relative to that root.
Only immediate files are used; `.empty` and `.placeholder` are ignored.

| Setting | Behavior |
| --- | --- |
| `config_map` | Creates an application ConfigMap from staged UTF-8 files and mounts it at `mount_point`. |
| `secret_files.existing_secret_name` | Mounts a pre-existing Secret in this namespace. Omit `files_path`. |
| `secret_files` with External Secrets Operator enabled | Renders staged UTF-8 files as ESO v2 Go templates, in the cluster, into a workload Secret. Use `data` to name resolved keys and `find` or `secrets_path_filter` to select groups of keys. |
| `secret_files` without a named Secret or enabled ESO | Creates an application Secret from staged files. Text and binary are copied byte for byte by default; a protected variable map explicitly enables Terraform text templates. |
| `secrets.existing_secret_name` | References an existing same-namespace Secret for environment variables. |
| `secrets.external_secrets` | With `inject_env: true` (default), syncs environment variables from the configured store. Disable `inject_env` for template-only syncing. |

The chart must support the CloudOps Works `injectedVolumes`,
`injectedVolumeMounts`, and `injectEnvFrom` values for the features enabled.
To render classic Terraform templates, pass a non-empty JSON map of strings as
`TF_VAR_secret_file_variables` through the protected Terraform/Terragrunt runner
environment. This is a sensitive module input, not a Blueprint setting; never
put it in checked-in YAML or pass literal values on the command line. UTF-8 files
can reference map keys using only simple Terraform-style syntax (for example, `${api_password}`).
Names must start with a letter or underscore and use only letters, digits, and underscores.
Terraform functions, directives, expressions, escaped markers, missing keys, and unresolved
Terraform/ESO markers fail the plan; the module never evaluates app files as Terraform code.
Use ESO for complex templates. Non-UTF-8 binary files are never rendered.
Only supply the variable map for trusted source, never for an untrusted pull request.

Raw and rendered file contents persist in Terraform/OpenTofu state and saved plans;
base64 is not encryption. Restrict access to the staging checkout, state and
plans. Do not add literal credentials to inputs or template files. For
provider-managed credentials or substitutions, prefer an existing Kubernetes
Secret or ESO with an authorized Store. ESO sends references and template
definitions to the cluster, not resolved secret bytes to Terraform.

The platform must install the ESO `external-secrets.io/v1` CRDs before running
a plan that uses ESO. Configure access narrowly for the workload, and let the
platform own shared stores and identities. `secrets_path_filter` adds
anchored ESO queries. Prefixes can contain letters, digits, underscores, hyphens, periods,
and slashes; periods are matched literally. Whether prefixes or tags match depends on the
store provider and its naming rules. ESO template bodies use ESO Go syntax; this is not the AWS
Secrets Manager Terraform templating implementation.

Namespace labels and annotations are applied only for a namespace explicitly
owned by this state (`create_namespace: true`). Existing shared namespaces are
not modified. Neither staged files nor a built image are needed to plan a
destroy. Set `artifact.destroy` only with a Terraform/OpenTofu destroy plan.

DOKS uses an existing `SecretStore` or `ClusterSecretStore`; the module does
not provision operators or store access. DigitalOcean Secrets Manager also
has a [native DOKS CSI integration](https://docs.digitalocean.com/products/secrets-manager/how-to/doks/).
Its driver and service access are platform-owned. Native CSI is configured
through the DOKS Blueprint chart values for an existing `SecretProviderClass`,
not through these ESO inputs.

DigitalOcean Functions, API gateway policies, and device testing are unsupported.

## Standalone Terragrunt

Blueprint consumers should not scaffold a second deployment. To generate a separate Terragrunt unit in an existing platform hierarchy, run:

```sh
terragrunt scaffold 'github.com/cloudopsworks/terraform-module-digitalocean-doks-helm-deploy?ref=<approved-release>'
```
