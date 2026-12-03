mock_provider "helm" {}
mock_provider "kubernetes" {}

variables {
  release_name = "test-app"
  settings = {
    cluster_name = "test-doks"
    namespace    = "test-app"
    chart        = abspath("tests/fixtures/chart")
    values       = ["replicaCount: 3"]
  }
  artifact = {
    image = "registry.digitalocean.com/test-registry/test-app@sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
  }
}

run "existing_namespace_and_pinned_image" {
  command = plan
  assert {
    condition = (
      length(kubernetes_namespace_v1.this) == 0 &&
      helm_release.this.namespace == "test-app" &&
      helm_release.this.atomic &&
      helm_release.this.wait_for_jobs
    )
    error_message = "An existing namespace must not be managed by default; the Helm install must wait and roll back a failed release."
  }

  assert {
    condition = (
      yamldecode(helm_release.this.values[0]).replicaCount == 3 &&
      yamldecode(helm_release.this.values[1]).image.repository == split("@", var.artifact.image)[0] &&
      yamldecode(helm_release.this.values[1]).image.digest == split("@", var.artifact.image)[1]
    )
    error_message = "The exact image repository and digest must be the final values layer."
  }
}

run "owns_explicit_opt_in_namespace" {
  command = plan

  variables {
    settings = {
      cluster_name     = "test-doks"
      namespace        = "test-app"
      create_namespace = true
      chart            = abspath("tests/fixtures/chart")
    }
  }

  assert {
    condition     = kubernetes_namespace_v1.this[0].metadata[0].name == helm_release.this.namespace
    error_message = "An opted-in namespace must be explicitly managed and be the Helm target."
  }
}

run "reject_builtin_namespace_ownership" {
  command = plan

  variables {
    settings = {
      cluster_name     = "test-doks"
      namespace        = "kube-system"
      create_namespace = true
      chart            = abspath("tests/fixtures/chart")
    }
  }
  expect_failures = [var.settings]
}

run "reject_missing_image" {
  command = plan

  variables {
    artifact = {}
  }
  expect_failures = [helm_release.this]
}
