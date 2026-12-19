# Helm charts

[![lint-test](https://github.com/charlmex/helm-charts/actions/workflows/lint-test.yaml/badge.svg)](https://github.com/charlmex/helm-charts/actions/workflows/lint-test.yaml)
[![release](https://github.com/charlmex/helm-charts/actions/workflows/release.yaml/badge.svg)](https://github.com/charlmex/helm-charts/actions/workflows/release.yaml)

Helm charts for open-source services that don't ship one of their own. Each chart installs on any conformant Kubernetes cluster, and everything platform-specific (storage class, ingress, sizing, scheduling) is a value.

## Charts

| Chart | Application | Description |
|---|---|---|
| [snowstorm](charts/snowstorm) | [Snowstorm](https://github.com/IHTSDO/snowstorm) | SNOMED CT terminology server (REST and FHIR R4) with Elasticsearch, the optional SNOMED CT browser and an optional MCP server for LLM clients |

## Usage

Add the repository:

```bash
helm repo add charlmex https://charlmex.github.io/helm-charts
helm repo update
helm search repo charlmex
```

Install a chart:

```bash
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace
```

Or pull it from the OCI registry, without adding a repository:

```bash
helm install snowstorm oci://ghcr.io/charlmex/charts/snowstorm -n terminology --create-namespace
```

See values and options with `helm show values charlmex/snowstorm`, or read each chart's README.

## How charts are tested and released

Every push and pull request runs [`lint-test`](.github/workflows/lint-test.yaml):

1. [chart-testing](https://github.com/helm/chart-testing) `ct lint`: yamllint, Chart.yaml schema, and `helm lint` with every `ci/*-values.yaml`. On pull requests it also fails if a changed chart's version wasn't bumped.
2. `helm lint --strict` with the defaults and every file in `examples/`.
3. [kubeconform](https://github.com/yannh/kubeconform) checks the rendered manifests against the Kubernetes schemas.
4. [kube-linter](https://github.com/stackrox/kube-linter) runs every built-in check on the rendered defaults. The few exclusions in [`.kube-linter.yaml`](.kube-linter.yaml) each have a written reason.
5. The chart is installed on a throwaway kind cluster into a namespace enforcing the `restricted` Pod Security Standard, then `helm test` runs and the NetworkPolicies are checked both ways.

When a chart's version changes on `main`, [`release`](.github/workflows/release.yaml) packages it, creates a GitHub Release, updates the repository index on GitHub Pages with [chart-releaser](https://github.com/helm/chart-releaser), and pushes it to GHCR as an OCI artifact.

## Contributing

1. Change the chart under `charts/<name>`.
2. Bump `version` in its `Chart.yaml` (SemVer: a major for breaking values changes) and add an entry to its `CHANGELOG.md`.
3. Open a pull request. `lint-test` must pass before merging.

Issues about a chart belong here. Issues about the application itself belong in its upstream repository, linked from the chart's README.
