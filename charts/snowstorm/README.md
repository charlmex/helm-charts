# snowstorm

![Version: 1.0.0](https://img.shields.io/badge/Version-1.0.0-informational?style=flat-square) ![AppVersion: 12.0.1](https://img.shields.io/badge/AppVersion-12.0.1-informational?style=flat-square)

A Helm chart for [Snowstorm](https://github.com/IHTSDO/snowstorm), the open-source SNOMED CT terminology server from SNOMED International, with its Elasticsearch datastore and the optional [SNOMED CT browser](https://github.com/IHTSDO/sct-browser-frontend).

SNOMED International publishes Docker images for Snowstorm but no Helm chart. This chart is an unofficial, community-maintained one.

## TL;DR

```bash
helm repo add charlmex https://charlmex.github.io/helm-charts
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace
```

Or straight from the OCI registry:

```bash
helm install snowstorm oci://ghcr.io/charlmex/charts/snowstorm --version 1.0.0 -n terminology --create-namespace
```

## Introduction

This chart deploys:

- **Snowstorm**, serving the SNOMED CT REST API and a FHIR R4 terminology service.
- **Elasticsearch**, a single node in a StatefulSet with its own PersistentVolumeClaim. You can also point Snowstorm at an Elasticsearch you already run, for example with the ECK operator.
- **The SNOMED CT browser** (optional), a web UI in front of Snowstorm.
- NetworkPolicies, an optional Ingress, and a `helm test` hook.

The chart doesn't include SNOMED CT content, which is licensed. A new server is empty until you import an RF2 release. See [Loading SNOMED CT](#loading-snomed-ct).

For how Snowstorm works, its API and its configuration properties, see the [Snowstorm documentation](https://github.com/IHTSDO/snowstorm/tree/master/docs). For the reasoning behind this chart's design, see [Snowstorm-Terminology-Server](https://github.com/charlmex/Snowstorm-Terminology-Server#design-decisions).

## Prerequisites

- Kubernetes 1.25+
- Helm 3.8+
- A StorageClass that provides `ReadWriteOnce` volumes. The cluster default is used unless you set one.
- About 10 GiB of allocatable memory for the default sizing.

## Installing the chart

```bash
helm install my-snowstorm charlmex/snowstorm -n terminology --create-namespace
```

The first start takes 3 to 5 minutes. To check the release:

```bash
helm test my-snowstorm -n terminology --logs
```

## Uninstalling the chart

```bash
helm uninstall my-snowstorm -n terminology
```

The Elasticsearch PVC (`data-<release>-es-0`) is **kept**, so the index survives a reinstall. Delete it yourself to remove the data:

```bash
kubectl -n terminology delete pvc data-my-snowstorm-es-0
```

## Parameters

### Global

| Name | Description | Default |
|---|---|---|
| `nameOverride` | Replaces the chart name in resource names | `""` |
| `fullnameOverride` | Replaces the full resource name prefix | `""` |
| `commonLabels` | Labels added to every resource | `{}` |
| `imagePullSecrets` | Pull secrets for every pod | `[]` |

### Snowstorm

| Name | Description | Default |
|---|---|---|
| `snowstorm.image.repository` | Image repository | `snomedinternational/snowstorm` |
| `snowstorm.image.tag` | Image tag. Must match the Elasticsearch major, see [Versions](#snowstorm-and-elasticsearch-versions) | `12.0.1` |
| `snowstorm.image.digest` | Image digest. Overrides the tag when set | `""` |
| `snowstorm.replicas` | Replicas. Keep at 1 unless `readOnly` is true | `1` |
| `snowstorm.contextPath` | Servlet context path, e.g. `/snowstorm/snomed-ct` | `""` |
| `snowstorm.readOnly` | Sets `snowstorm.rest-api.readonly`. Blocks imports and edits | `false` |
| `snowstorm.jvm.maxRAMPercentage` | Heap as a percentage of the memory limit | `75` |
| `snowstorm.jvm.extraOpts` | Extra JVM options | `""` |
| `snowstorm.extraArgs` | Extra Snowstorm arguments, e.g. `--codesystem.config.SNOMEDCT-XX=...` | `[]` |
| `snowstorm.extraEnv` | Extra environment variables | `[]` |
| `snowstorm.resources` | Resources. The heap follows the memory limit | `requests: {cpu: 500m, memory: 6Gi}`, `limits: {memory: 6Gi}` |
| `snowstorm.tmpSizeLimit` | Size of `/tmp`, where RF2 imports are unpacked | `8Gi` |
| `snowstorm.service.type` | Service type | `ClusterIP` |
| `snowstorm.service.port` | Service port | `8080` |
| `snowstorm.service.nodePort` | Node port when `type` is `NodePort` | `""` |
| `snowstorm.waitForElasticsearch.enabled` | Init container that waits for Elasticsearch | `true` |
| `snowstorm.podSecurityContext` | Pod security context | non-root, `RuntimeDefault` seccomp |
| `snowstorm.securityContext` | Container security context | read-only root, no capabilities |
| `snowstorm.startupProbe` / `readinessProbe` / `livenessProbe` | Probe timings | see `values.yaml` |
| `snowstorm.nodeSelector` / `tolerations` / `affinity` / `podAnnotations` | Scheduling and metadata | `{}` / `[]` / `{}` / `{}` |

### Elasticsearch

| Name | Description | Default |
|---|---|---|
| `elasticsearch.enabled` | Deploy the bundled Elasticsearch. Set `false` to use `external` | `true` |
| `elasticsearch.external.url` | URL of an existing cluster | `""` |
| `elasticsearch.external.username` | Username for a secured cluster | `""` |
| `elasticsearch.external.existingSecret` | Secret holding the password | `""` |
| `elasticsearch.external.existingSecretPasswordKey` | Key in that Secret | `""` |
| `elasticsearch.image.repository` | Image repository | `docker.elastic.co/elasticsearch/elasticsearch` |
| `elasticsearch.image.tag` | Image tag | `9.5.5` |
| `elasticsearch.heapSize` | JVM heap. Keep it at about half the memory limit | `2g` |
| `elasticsearch.resources` | Resources | `requests: {cpu: 500m, memory: 4Gi}`, `limits: {memory: 4Gi}` |
| `elasticsearch.persistence.size` | Volume size | `30Gi` |
| `elasticsearch.persistence.storageClassName` | StorageClass. `""` uses the cluster default, `"-"` disables dynamic provisioning | `""` |
| `elasticsearch.persistence.accessModes` | Access modes | `["ReadWriteOnce"]` |
| `elasticsearch.persistence.annotations` | PVC annotations | `{}` |
| `elasticsearch.extraEnv` | Extra environment variables (Elasticsearch settings) | `[]` |
| `elasticsearch.nodeSelector` / `tolerations` / `affinity` / `podAnnotations` | Scheduling and metadata | `{}` / `[]` / `{}` / `{}` |

### Browser

| Name | Description | Default |
|---|---|---|
| `browser.enabled` | Deploy the SNOMED CT browser | `false` |
| `browser.image.tag` | Image tag. Upstream publishes only `latest` and `develop` | `latest` |
| `browser.image.digest` | Pin the image by digest | `""` |
| `browser.apiHost` | Where the browser proxies API calls. Empty uses the in-cluster Snowstorm Service | `""` |
| `browser.licenseCookieSecret.existingSecret` | Secret that signs the licence-acceptance cookie | `""` |
| `browser.resources` | Resources | `requests: {cpu: 50m, memory: 64Mi}`, `limits: {memory: 256Mi}` |
| `browser.service.type` / `port` / `nodePort` | Service | `ClusterIP` / `80` / `""` |

### Network and Ingress

| Name | Description | Default |
|---|---|---|
| `networkPolicy.enabled` | Create NetworkPolicies | `true` |
| `networkPolicy.ingressControllerNamespace` | Namespace of your ingress controller, allowed to reach the API and browser | `""` |
| `networkPolicy.extraApiIngressFrom` | More peers allowed to reach the API | `[]` |
| `ingress.enabled` | Create an Ingress. Routes to the browser when it's enabled, otherwise to the API | `false` |
| `ingress.className` | IngressClass | `""` |
| `ingress.annotations` | Annotations | `{}` |
| `ingress.host` | Hostname | `snowstorm.example.com` |
| `ingress.path` / `pathType` | Path | `/` / `Prefix` |
| `ingress.tls` | TLS configuration | `[]` |

## Configuration and installation details

### Snowstorm and Elasticsearch versions

Set the two image tags together. Snowstorm only works with one Elasticsearch major:

| Snowstorm | Elasticsearch | Chart values |
|---|---|---|
| 12.x (default) | 9.5.5 or later | defaults |
| 10.1 to 11.x | 8.11.1 or later 8.x | `snowstorm.image.tag=11.0.0`, `elasticsearch.image.tag=8.19.8` |

New installs should use the defaults. If you already have an index on Elasticsearch 8, stay on Snowstorm 11 until you have upgraded the cluster: Elasticsearch 9 can't read some indices that Elasticsearch 8 can, and the upgrade is one-way. Follow the upstream [Elasticsearch 9 upgrade guide](https://github.com/IHTSDO/snowstorm/blob/master/docs/elasticsearch9-upgrade.md), and see the [Snowstorm changelog](https://github.com/IHTSDO/snowstorm/blob/master/CHANGELOG.md) before you upgrade across a major.

### Storage

The chart uses your cluster's default StorageClass. Set `elasticsearch.persistence.storageClassName` to use a different one:

```yaml
elasticsearch:
  persistence:
    storageClassName: gp3     # or local-path, standard-rwo, managed-csi, longhorn, ...
    size: 50Gi
```

Elasticsearch needs fast `ReadWriteOnce` block storage and handles durability itself, through snapshots. Avoid NFS and other network filesystems for its data path. The International Edition plus one national extension takes about 10 to 15 GiB once indexed, and every imported release adds to it.

### Sizing

Memory requests equal limits, and the Snowstorm heap is a percentage of its memory limit, so `resources.limits.memory` is the only setting to change. For a small test cluster:

```yaml
snowstorm:
  resources:
    requests: {cpu: 250m, memory: 1536Mi}
    limits: {memory: 1536Mi}
elasticsearch:
  heapSize: 768m
  resources:
    requests: {cpu: 250m, memory: 1536Mi}
    limits: {memory: 1536Mi}
  persistence:
    size: 5Gi
```

That's enough to start and to answer queries, but not to import the International Edition.

### Using an existing Elasticsearch (ECK)

```yaml
elasticsearch:
  enabled: false
  external:
    url: http://snowstorm-es-http:9200
    username: elastic
    existingSecret: snowstorm-es-elastic-user
    existingSecretPasswordKey: elastic
```

The password is mounted as a file, not passed as an environment variable. A full example with the matching ECK resource is in [`examples/values-eck.yaml`](examples/values-eck.yaml).

### Browser and Ingress

```yaml
browser:
  enabled: true
ingress:
  enabled: true
  className: nginx
  host: snowstorm.example.com
  tls:
    - secretName: snowstorm-tls
      hosts: [snowstorm.example.com]
networkPolicy:
  ingressControllerNamespace: ingress-nginx
```

The browser image runs nginx as root on port 80. A namespace with the browser needs at least the `baseline` Pod Security Standard. Snowstorm and Elasticsearch run under `restricted`.

### Loading SNOMED CT

Get an RF2 release from [MLDS](https://mlds.ihtsdotools.org/) or your national release centre, then import it through the API. Port-forward the Service and follow [Loading SNOMED CT](https://github.com/IHTSDO/snowstorm/blob/master/docs/loading-snomed.md) in the Snowstorm docs. `snowstorm.readOnly` must be `false` while you import.

## Upgrading

Changes and upgrade notes for each version are in the [CHANGELOG](CHANGELOG.md).

## Source and support

- Chart source: [charlmex/helm-charts](https://github.com/charlmex/helm-charts/tree/main/charts/snowstorm)
- Snowstorm: [IHTSDO/snowstorm](https://github.com/IHTSDO/snowstorm)
- SNOMED CT browser: [IHTSDO/sct-browser-frontend](https://github.com/IHTSDO/sct-browser-frontend)

Open chart issues on the chart repository. Open issues about Snowstorm itself upstream.
