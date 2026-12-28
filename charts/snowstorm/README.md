# snowstorm

![Version: 1.2.1](https://img.shields.io/badge/Version-1.2.1-informational?style=flat-square) ![AppVersion: 12.0.1](https://img.shields.io/badge/AppVersion-12.0.1-informational?style=flat-square)

A Helm chart for [Snowstorm](https://github.com/IHTSDO/snowstorm), the open-source SNOMED CT terminology server from SNOMED International, with its Elasticsearch datastore, the optional [SNOMED CT browser](https://github.com/IHTSDO/sct-browser-frontend) and an optional [MCP server](https://github.com/IHTSDO/snowstorm-mcp-server) for LLM clients.

SNOMED International publishes Docker images for Snowstorm but no Helm chart. This chart is an unofficial, community-maintained one.

## TL;DR

```bash
helm repo add charlmex https://charlmex.github.io/helm-charts
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace
```

Or straight from the OCI registry:

```bash
helm install snowstorm oci://ghcr.io/charlmex/charts/snowstorm --version 1.2.1 -n terminology --create-namespace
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
| `mcp.ingress.enabled` | Publish `mcp.ingress.path` on the public host: a separate Ingress, or a route on the IngressRoute | `false` |
| `mcp.ingress.path` / `pathType` | Path | `/mcp` / `Prefix` |
| `mcp.ingress.annotations` | nginx: annotations for the separate `/mcp` Ingress, e.g. an IP allow list. On Traefik use `ingressRoute.mcpMiddlewares` | `{}` |

### Login (Keycloak / OIDC)

| Name | Description | Default |
|---|---|---|
| `auth.enabled` | Put a login (oauth2-proxy) in front of the browser, API and FHIR. Never on `/mcp` | `false` |
| `auth.oidc.provider` | oauth2-proxy provider. `keycloak-oidc` for Keycloak, `oidc` for any other OIDC provider | `keycloak-oidc` |
| `auth.oidc.issuerURL` | Issuer URL, e.g. `https://keycloak.example.com/realms/<realm>` | `""` (required) |
| `auth.oidc.clientID` | Client ID | `""` (required) |
| `auth.oidc.existingSecret` | Name of a Secret you create with the client secret and the cookie secret. The chart never stores them | `""` (required) |
| `auth.oidc.clientSecretKey` / `cookieSecretKey` | Keys in that Secret | `client-secret` / `cookie-secret` |
| `auth.oidc.scopes` | Scopes requested | `openid email profile` |
| `auth.allowedEmailDomains` | Email domains allowed to log in | `["*"]` |
| `auth.allowedRoles` | Keycloak roles allowed (`<realm role>` or `<client>:<client role>`). Empty allows every user | `[]` |
| `auth.allowedGroups` | Groups allowed (needs a groups claim) | `[]` |
| `auth.redirectURL` | Callback URL. Empty uses `https://<host>/oauth2/callback` | `""` |
| `auth.nginxIngressAnnotations` | Add the ingress-nginx `auth-url` / `auth-signin` annotations to the main Ingress | `true` |
| `auth.image.repository` / `tag` / `digest` | oauth2-proxy image | `quay.io/oauth2-proxy/oauth2-proxy` / `v7.15.6` / `""` |
| `auth.replicas` | Replicas | `1` |
| `auth.extraArgs` / `extraEnv` | More oauth2-proxy flags or environment variables | `[]` |
| `auth.resources` | Resources | `requests: {cpu: 20m, memory: 32Mi}`, `limits: {memory: 128Mi}` |

### Network and Ingress

| Name | Description | Default |
|---|---|---|
| `networkPolicy.enabled` | Create NetworkPolicies | `true` |
| `networkPolicy.ingressControllerNamespace` | Namespace YOUR ingress controller runs in (names differ per team; find it with `kubectl get pods -A -l app.kubernetes.io/name=traefik`). Allowed to reach the API, browser, login and published `/mcp` | `""` |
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

### Connecting an LLM (Open WebUI)

Snowstorm has no chat or LLM of its own. It's a terminology API, and the SNOMED CT browser is a search UI. The conversation happens in your chat front end. When the model needs SNOMED CT, it calls the MCP server's tools (search, lookup, validate, subsumption, hierarchy, ECL), and those query Snowstorm.

```
user ⇄ Open WebUI ⇄ LLM
           │ tool calls (MCP, Streamable HTTP)
           ▼
     snowstorm-mcp ──▶ Snowstorm API ──▶ Elasticsearch
```

[Open WebUI](https://docs.openwebui.com/features/extensibility/mcp) (v0.6.31 or later) speaks MCP over Streamable HTTP natively, and its backend makes the calls, so with both in one cluster no Ingress is needed:

1. Install the chart with `mcp.enabled: true`, and let Open WebUI's namespace reach the server:
   ```yaml
   networkPolicy:
     extraMcpIngressFrom:
       - namespaceSelector:
           matchLabels:
             kubernetes.io/metadata.name: open-webui
   ```
2. In Open WebUI, go to **Admin Settings → Integrations** and add a server:
   - **Type**: MCP (Streamable HTTP)
   - **URL**: `http://<release>-mcp.<namespace>.svc.cluster.local:8000/mcp`, e.g. `http://snowstorm-mcp.terminology.svc.cluster.local:8000/mcp`
   - **Auth**: None. The NetworkPolicy is the boundary.
3. In a chat, enable the Snowstorm tools under **+ → Integrations → Tools**, or attach them to a model as default tools. Use a model that supports tool calling.
4. Ask something like *"What's the SNOMED CT code for type 2 diabetes, and is it a kind of diabetes mellitus?"*. The model should call `snowstorm_search_concepts` and `snomed_subsumes` rather than answer from memory.

Other MCP clients (Claude Desktop, IDE agents, custom agents) connect the same way, to the same URL.

### Open WebUI outside the cluster

Many teams run Open WebUI, and often their other MCP servers too, in Docker on a VM rather than in Kubernetes. There are two ways to connect it. Neither changes how Snowstorm itself is deployed.

| | A. The chart publishes `/mcp` | B. The MCP server runs on the VM |
|---|---|---|
| Where the MCP server runs | In the cluster, next to Snowstorm (`mcp.enabled: true`) | In Docker on the VM, next to your other MCPs (`mcp.enabled: false`) |
| What crosses the network | Open WebUI → `https://<host>/mcp` | MCP server → Snowstorm's API |
| What the cluster must expose | `/mcp` on the existing host, locked to the VM | Snowstorm's API to the VM, without an interactive login |
| Upgrades | With the chart | You update the container |
| Suits | Teams that want one chart to own everything | Teams that manage all MCPs in one place |

**A. Publish `/mcp` through the chart.** There's no separate host name: the MCP server shares Snowstorm's host under `/mcp`. With `ingressRoute.host: snowstorm.example.com` (or `ingress.host` on nginx) the URL is `https://snowstorm.example.com/mcp`. Start from [`values-traefik-openwebui-vm.yaml`](examples/values-traefik-openwebui-vm.yaml) or [`values-nginx-openwebui-vm.yaml`](examples/values-nginx-openwebui-vm.yaml). They turn on `mcp.ingress.enabled` and put an IP allow list for the VM and a rate limit on `/mcp` only. People still get the Keycloak login on everything else.

```bash
helm upgrade --install snowstorm charlmex/snowstorm -n terminology \
  -f values-traefik-openwebui-vm.yaml
```

In Open WebUI: **Admin Settings → Integrations → Add**, Type **MCP (Streamable HTTP)**, URL `https://snowstorm.example.com/mcp`, Auth **None** (the allow list is the check).

Why an IP allow list and not a Keycloak token? Open WebUI's **Bearer** auth sends one fixed key, while Keycloak access tokens expire within minutes. A bearer check (see [Traefik IngressRoute](#traefik-ingressroute)) fits clients that fetch fresh tokens themselves, such as your own agents. For a fixed VM, allowing its address is simpler and doesn't expire. Traefik has to see the VM's real address: behind a cloud load balancer, set `externalTrafficPolicy: Local` on Traefik's Service or use the PROXY protocol. On nginx, the chart puts `/mcp` in its own Ingress, so `mcp.ingress.annotations` (for example `nginx.ingress.kubernetes.io/whitelist-source-range`) apply to `/mcp` only and the login stays on everything else.

**B. Run the MCP server on the VM.** Leave `mcp.enabled: false` and run the same image next to Open WebUI, pointed at Snowstorm's API:

```yaml
# /opt/snowstorm-mcp/config.yaml
server_mode: snowstorm
default_terminology: snomedct
targets:
  snowstorm:
    base_url: https://snowstorm-api.internal.example.com   # see below
    mode: snowstorm
    fhir_path: /fhir
    timeout_seconds: 20
    auth:
      mode: none
```

```bash
docker run -d --name snowstorm-mcp --restart unless-stopped --memory 512m \
  --network <open-webui's docker network> \
  -v /opt/snowstorm-mcp/config.yaml:/app/config.yaml:ro \
  ghcr.io/charlmex/snowstorm-mcp-server:1.0.0-494377c
```

In Open WebUI, add `http://snowstorm-mcp:8000/mcp` with Auth **None**. It's reachable only on that Docker network.

The catch is `base_url`. The MCP server calls Snowstorm's REST and FHIR API with no person present, so it can't pass the browser login on the public host. Give the VM its own path to the API: for example an internal load balancer (`snowstorm.service.type: LoadBalancer` with your cloud's internal annotation), or a second host on your ingress controller that only the VM's address may use. If the API needs credentials, the server's `auth` block also supports `basic`, `bearer` and fixed `headers`.


### Traefik IngressRoute

On Traefik, `ingressRoute.enabled: true` creates a Traefik IngressRoute instead of a Kubernetes Ingress. Three parts work together:

- **IngressRoute**: matches requests for `ingressRoute.host` and sends them to a Service. The host is the only place a host name is set: the chart turns it into the rule ``Host(`snowstorm.example.com`)``.
- **Middleware**: a step Traefik runs before passing a request on, such as an auth check or a rate limit. A Middleware has no host of its own. It applies to whichever route lists it: `ingressRoute.middlewares` for the main route, `ingressRoute.mcpMiddlewares` for `/mcp`.
- **The auth proxy** a ForwardAuth Middleware calls. Traefik sends it each request's headers. A 2xx lets the request through; anything else is returned to the caller. With `auth.enabled` the chart runs this proxy and creates its Middleware for you (see [Login with Keycloak](#login-with-keycloak)).

The chart creates the Middlewares listed in `ingressRoute.middlewareDefinitions`, in the release's namespace, or you can reference ones you already run. Traefik ignores Middlewares from other namespaces unless it runs with `allowCrossNamespace=true`.

**People.** Set `auth.enabled` and the chart adds the Keycloak login to the main route. To use an auth proxy you already run instead, leave `auth` off and list its ForwardAuth Middleware in `ingressRoute.middlewares`.

**`/mcp` is private by default.** An LLM front end in the cluster, such as Open WebUI, calls the MCP server's Service directly, so `mcp.ingress.enabled` stays `false` and `networkPolicy.extraMcpIngressFrom` lets only that front end's namespace in. Publish `/mcp` only when a client outside the cluster needs it. That client is a program and can't follow a login redirect, so `/mcp` gets its own Middlewares, checking a bearer token instead:

```yaml
ingressRoute:
  mcpMiddlewares:
    - name: mcp-ratelimit
    - name: mcp-bearer-auth
  middlewareDefinitions:
    mcp-bearer-auth:
      forwardAuth:
        # oauth2-proxy run with --skip-jwt-bearer-tokens against your Keycloak
        # realm: 202 for a valid token, 401 otherwise, never a redirect.
        address: http://oauth2-proxy.auth.svc.cluster.local:4180/oauth2/auth
        authResponseHeaders: [X-Auth-Request-User, X-Auth-Request-Email]
    mcp-ratelimit:
      rateLimit: {average: 30, burst: 60, period: 1m}
mcp:
  ingress:
    enabled: true          # https://snowstorm.example.com/mcp
```

Clients then get a token from Keycloak with the client-credentials grant and refresh it before it expires. For a client with a fixed key, such as Open WebUI, see [Open WebUI outside the cluster](#open-webui-outside-the-cluster). The `/mcp` rule is longer than the host-only rule, so Traefik matches it first. The chart needs Traefik's CRDs (`traefik.io/v1alpha1`) installed.

### Login with Keycloak

Snowstorm has no login of its own. With `auth.enabled: true` the chart runs [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) next to it and wires it into Traefik (a ForwardAuth Middleware on the main route) or ingress-nginx (`auth-url` / `auth-signin` annotations). People opening the browser, API or FHIR are sent to Keycloak's login page and back to `https://<host>/oauth2/callback`. `/mcp` never gets the login, because MCP clients are programs and can't follow a redirect: keep it private, or protect it by IP or bearer token as shown above.

Keycloak can run anywhere, for example on its own VM, as long as browsers and the cluster can reach its issuer URL. Only oauth2-proxy runs in the cluster.

1. In Keycloak, in your realm, create a client: OpenID Connect, Client ID `snowstorm`, Client authentication **On**, Standard flow only. Set the valid redirect URI to `https://snowstorm.example.com/oauth2/callback`.
2. Under **Client scopes → snowstorm-dedicated → Add mapper → Audience**, set Included Client Audience to `snowstorm` and add it to the ID and access token.
3. Create the Secret with the client secret (Credentials tab) and a random cookie secret:
   ```bash
   kubectl -n terminology create secret generic snowstorm-oidc \
     --from-literal=client-secret=<from Keycloak> \
     --from-literal=cookie-secret=$(openssl rand -base64 32 | tr -- '+/' '-_')
   ```
4. Set the values:
   ```yaml
   auth:
     enabled: true
     oidc:
       issuerURL: https://keycloak.example.com/realms/<your-realm>
       clientID: snowstorm
       existingSecret: snowstorm-oidc
     allowedRoles: []    # e.g. [snowstorm-users]; empty = every user of the realm
   ```

The chart reads the Secret by name and never stores it, which keeps the client secret out of values files and Git. The login needs `ingressRoute.enabled` or `ingress.enabled`.

### Production examples and Argo CD

Four complete values files, each usable on its own, deploy everything: Snowstorm, Elasticsearch, the browser, the MCP server and the Keycloak login. Pick the one for your ingress controller and for where Open WebUI runs.

| | Open WebUI in the same cluster | Open WebUI outside (Docker on a VM) |
|---|---|---|
| **Traefik** | [`values-traefik-openwebui-in-cluster.yaml`](examples/values-traefik-openwebui-in-cluster.yaml) | [`values-traefik-openwebui-vm.yaml`](examples/values-traefik-openwebui-vm.yaml) |
| **ingress-nginx** | [`values-nginx-openwebui-in-cluster.yaml`](examples/values-nginx-openwebui-in-cluster.yaml) | [`values-nginx-openwebui-vm.yaml`](examples/values-nginx-openwebui-vm.yaml) |

In the same cluster, `/mcp` is never published: Open WebUI calls `http://snowstorm-mcp.<namespace>.svc.cluster.local:8000/mcp` and only its namespace is let in. Outside, `/mcp` is published on the same host, allowed only from the VM's IP and rate limited.

Two more files cover other setups: [`values-eck.yaml`](examples/values-eck.yaml) uses an Elasticsearch you already run (ECK), and [`values-elasticsearch-8.yaml`](examples/values-elasticsearch-8.yaml) runs the older Snowstorm 10.4 / Elasticsearch 8.19 pair for clusters that aren't ready for Elasticsearch 9.

```bash
helm install snowstorm charlmex/snowstorm -n terminology --create-namespace \
  -f values-traefik-openwebui-in-cluster.yaml
```

With Argo CD, keep your copy of the values file in git and let one Application combine it with the chart (multiple sources):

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
      targetRevision: 1.3.0
      helm:
        valueFiles:
          - $values/deploy/snowstorm/values.yaml
    - repoURL: https://github.com/<you>/<your-config-repo>
      targetRevision: main
      ref: values
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
```

Load SNOMED CT before you set `snowstorm.readOnly: true`, because read-only mode blocks imports.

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
