# snowstorm

![Version: 1.2.0](https://img.shields.io/badge/Version-1.2.0-informational?style=flat-square) ![AppVersion: 12.0.1](https://img.shields.io/badge/AppVersion-12.0.1-informational?style=flat-square)

A Helm chart for [Snowstorm](https://github.com/IHTSDO/snowstorm), the open-source SNOMED CT terminology server from SNOMED International, with its Elasticsearch datastore, the optional [SNOMED CT browser](https://github.com/IHTSDO/sct-browser-frontend) and an optional [MCP server](https://github.com/IHTSDO/snowstorm-mcp-server) for LLM clients.

SNOMED International publishes Docker images for Snowstorm but no Helm chart. This chart is an unofficial, community-maintained one.

## TL;DR

```bash
helm repo add charlmex https://charlmex.github.io/helm-charts
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace
```

Or straight from the OCI registry:

```bash
helm install snowstorm oci://ghcr.io/charlmex/charts/snowstorm --version 1.2.0 -n terminology --create-namespace
```

## Introduction

This chart deploys:

- **Snowstorm**, serving the SNOMED CT REST API and a FHIR R4 terminology service.
- **Elasticsearch**, a single node in a StatefulSet with its own PersistentVolumeClaim. You can also point Snowstorm at an Elasticsearch you already run, for example with the ECK operator.
- **The SNOMED CT browser** (optional), a web UI in front of Snowstorm.
- **An MCP server** (optional), SNOMED International's [snowstorm-mcp-server](https://github.com/IHTSDO/snowstorm-mcp-server), so LLM clients and agents can look up, search, validate and navigate SNOMED CT through this Snowstorm.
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

### MCP server

| Name | Description | Default |
|---|---|---|
| `mcp.enabled` | Deploy the MCP server | `false` |
| `mcp.image.repository` | Image. A rebuild of the upstream server, see [MCP server for LLMs](#mcp-server-for-llms) | `ghcr.io/charlmex/snowstorm-mcp-server` |
| `mcp.image.tag` / `digest` | Tag (`<upstream version>-<upstream commit>`) or digest | `1.0.0-494377c` / `""` |
| `mcp.replicas` | Replicas. The server is stateless; guards apply per replica | `1` |
| `mcp.snowstormUrl` | Snowstorm base URL. Empty uses this release's API Service and context path | `""` |
| `mcp.timeoutSeconds` | Timeout for each call to Snowstorm | `20` |
| `mcp.defaultTerminology` | Code system used when a tool call names none | `snomedct` |
| `mcp.guards` | Rate limits and result-size guards, in the server's own keys | `{}` (server defaults) |
| `mcp.responseLimits` | Caps on results per tool call | `{}` (server defaults) |
| `mcp.corsAllowOrigins` | Browser origins allowed to call `/mcp`. Empty keeps the server's default (claude.ai, claude.com) | `[]` |
| `mcp.allowedHosts` | Host names to accept; turns on Host-header validation | `[]` |
| `mcp.logLevel` | `DEBUG`, `INFO`, `WARNING` or `ERROR` | `INFO` |
| `mcp.extraEnv` | Extra environment variables | `[]` |
| `mcp.resources` | Resources | `requests: {cpu: 50m, memory: 128Mi}`, `limits: {memory: 512Mi}` |
| `mcp.service.type` / `port` / `nodePort` | Service | `ClusterIP` / `8000` / `""` |
| `mcp.ingress.enabled` | Add `mcp.ingress.path` to the chart's Ingress, routed to the MCP server | `false` |
| `mcp.ingress.path` / `pathType` | Path | `/mcp` / `Prefix` |

### Network and Ingress

| Name | Description | Default |
|---|---|---|
| `networkPolicy.enabled` | Create NetworkPolicies | `true` |
| `networkPolicy.ingressControllerNamespace` | Namespace of your ingress controller, allowed to reach the API and browser | `""` |
| `networkPolicy.extraApiIngressFrom` | More peers allowed to reach the API | `[]` |
| `networkPolicy.extraMcpIngressFrom` | More peers allowed to reach the MCP server | `[]` |
| `ingress.enabled` | Create an Ingress. Routes to the browser when it's enabled, otherwise to the API | `false` |
| `ingress.className` | IngressClass | `""` |
| `ingress.annotations` | Annotations | `{}` |
| `ingress.host` | Hostname | `snowstorm.example.com` |
| `ingress.path` / `pathType` | Path | `/` / `Prefix` |
| `ingress.tls` | TLS configuration | `[]` |
| `ingressRoute.enabled` | Create a Traefik IngressRoute instead of the Ingress | `false` |
| `ingressRoute.host` | Hostname | `snowstorm.example.com` |
| `ingressRoute.entryPoints` | Traefik entry points | `[websecure]` |
| `ingressRoute.middlewares` | Middlewares on the main route (browser, API, FHIR) | `[]` |
| `ingressRoute.mcpMiddlewares` | Middlewares on the `/mcp` route | `[]` |
| `ingressRoute.middlewareDefinitions` | Middlewares for the chart to create, `name: <Traefik Middleware spec>` | `{}` |
| `ingressRoute.tls` | Traefik TLS block, `secretName` or `certResolver` | `{}` |
| `ingressRoute.annotations` | Annotations | `{}` |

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

### MCP server for LLMs

`mcp.enabled: true` adds [snowstorm-mcp-server](https://github.com/IHTSDO/snowstorm-mcp-server), SNOMED International's [Model Context Protocol](https://modelcontextprotocol.io) server. It gives an LLM client or agent tools to look up concepts, search, validate codes, test subsumption, walk the hierarchy and expand ECL value sets, all against this release's Snowstorm. It only reads; it can't import or edit content.

```yaml
mcp:
  enabled: true
  guards:
    rate_limit_calls: 60
    max_concurrent_requests: 6
```

It listens on `http://<release>-mcp.<namespace>.svc:8000/mcp` (Streamable HTTP, POST only). An agent in the cluster can use that URL directly; one in another namespace needs `networkPolicy.extraMcpIngressFrom`. From a laptop, port-forward the Service and add `http://localhost:8000/mcp` to your MCP client.

To publish it, turn on the Ingress or the Traefik IngressRoute, and `mcp.ingress.enabled`, which routes `/mcp` on that host to the server. **The server has no authentication of its own.** Put auth in front of it (an auth proxy, or your ingress controller's auth annotations) before exposing it outside a trusted network, and remember that SNOMED CT content is licensed by country. If you set `mcp.allowedHosts`, list every name clients use, the in-cluster Service name included, or those requests get HTTP 421 (and `helm test` fails).

**Image.** SNOMED International's own image of the server is private, so `ghcr.io/charlmex/snowstorm-mcp-server` is rebuilt, unchanged, from a pinned upstream commit by [Snowstorm-Terminology-Server/mcp](https://github.com/charlmex/Snowstorm-Terminology-Server/tree/main/mcp). Its tag is `<upstream version>-<upstream commit>`. To run your own build, set `mcp.image.repository` and `tag`.

`helm test` checks that the server answers an MCP `tools/list` request. It runs under the `restricted` Pod Security Standard, with a read-only root filesystem.

### Traefik IngressRoute

On Traefik (the default on k3s), `ingressRoute.enabled: true` creates a native IngressRoute instead of an Ingress. It has two routes: `/mcp` to the MCP server when `mcp.ingress.enabled` is on, and everything else to the browser (or the API when the browser is off). Each route has its own middlewares. That matters for auth: people can log in through a browser redirect, but an agent can't follow one, so `/mcp` usually checks a bearer token instead.

The chart can create the Middlewares too, from `ingressRoute.middlewareDefinitions`, or you can reference ones you already run. Keep them in the release's namespace: Traefik ignores Middlewares from other namespaces unless it runs with `allowCrossNamespace=true`.

```yaml
ingressRoute:
  enabled: true
  host: snowstorm.example.com
  tls:
    secretName: snowstorm-tls
  middlewares:
    - name: keycloak-forward-auth      # people: Keycloak login
  mcpMiddlewares:
    - name: mcp-ratelimit
    - name: mcp-bearer-auth            # agents: Keycloak bearer token
  middlewareDefinitions:
    keycloak-forward-auth:
      forwardAuth:
        address: http://traefik-forward-auth.auth.svc.cluster.local:4181
        trustForwardHeader: true
        authResponseHeaders: [X-Forwarded-User]
    mcp-bearer-auth:
      forwardAuth:
        address: http://oauth2-proxy.auth.svc.cluster.local:4180/oauth2/auth
        authResponseHeaders: [X-Auth-Request-User, X-Auth-Request-Email]
    mcp-ratelimit:
      rateLimit: {average: 30, burst: 60, period: 1m}
networkPolicy:
  ingressControllerNamespace: traefik  # kube-system on k3s
mcp:
  ingress:
    enabled: true
```

`mcp-bearer-auth` assumes oauth2-proxy runs with `--skip-jwt-bearer-tokens` against your Keycloak realm, so it answers a valid token with 202 and anything else with 401, never a redirect. Agents get a token through the client-credentials grant. The chart needs Traefik's CRDs (`traefik.io/v1alpha1`) installed.

### Layered values and Argo CD

The examples include a layered setup that deploys everything (Snowstorm, Elasticsearch, the browser and the MCP server): one shared base and one overlay per environment that holds only what differs. Pass the base first, since the last file wins.

| File | Holds |
|---|---|
| [`values-layered-base.yaml`](examples/values-layered-base.yaml) | Shared by every environment: sizing, the browser, the MCP server and its guards |
| [`values-layered-nginx.yaml`](examples/values-layered-nginx.yaml) | Production behind ingress-nginx, with cert-manager and oauth2-proxy |
| [`values-layered-traefik.yaml`](examples/values-layered-traefik.yaml) | Production behind Traefik: IngressRoute, Keycloak login for people, bearer tokens and a rate limit for `/mcp` |

```bash
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace \
  -f values-layered-base.yaml -f values-layered-traefik.yaml
```

With Argo CD, keep the values files in git and let one Application combine them with the chart (multiple sources):

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: snowstorm-prod
  namespace: argocd
spec:
  project: default
  destination:
    server: https://kubernetes.default.svc
    namespace: terminology
  sources:
    - repoURL: https://charlmex.github.io/helm-charts
      chart: snowstorm
      targetRevision: 1.2.0
      helm:
        valueFiles:
          - $values/deploy/snowstorm/values-layered-base.yaml
          - $values/deploy/snowstorm/values-layered-traefik.yaml   # last file wins
    - repoURL: https://github.com/<you>/<your-config-repo>
      targetRevision: main
      ref: values
  syncPolicy:
    automated: {prune: true, selfHeal: true}
    syncOptions: [CreateNamespace=true]
```

A staging environment is one more small overlay and a second Application. Load SNOMED CT before an overlay sets `snowstorm.readOnly: true`, because read-only mode blocks imports.

### Loading SNOMED CT

Get an RF2 release from [MLDS](https://mlds.ihtsdotools.org/) or your national release centre, then import it through the API. Port-forward the Service and follow [Loading SNOMED CT](https://github.com/IHTSDO/snowstorm/blob/master/docs/loading-snomed.md) in the Snowstorm docs. `snowstorm.readOnly` must be `false` while you import.

## Upgrading

Changes and upgrade notes for each version are in the [CHANGELOG](CHANGELOG.md).

## Source and support

- Chart source: [charlmex/helm-charts](https://github.com/charlmex/helm-charts/tree/main/charts/snowstorm)
- Snowstorm: [IHTSDO/snowstorm](https://github.com/IHTSDO/snowstorm)
- SNOMED CT browser: [IHTSDO/sct-browser-frontend](https://github.com/IHTSDO/sct-browser-frontend)
- MCP server: [IHTSDO/snowstorm-mcp-server](https://github.com/IHTSDO/snowstorm-mcp-server)

Open chart issues on the chart repository. Open issues about Snowstorm itself upstream.
