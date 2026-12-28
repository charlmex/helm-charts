# Changelog

All notable changes to this chart. The chart follows [Semantic Versioning](https://semver.org/); `appVersion` tracks the default Snowstorm image.

## 1.3.1

Docs only; templates are unchanged.

- The README's version badge and OCI install command still said 1.2.1. They, and the Argo CD `targetRevision`, now say 1.3.1.
- CI checks that every chart version in a chart's README (the badge, `--version`, `targetRevision`) matches its `Chart.yaml`, so they can't fall behind again.

## 1.3.0

- Optional login for people, `auth.enabled`, off by default. The chart runs [oauth2-proxy](https://github.com/oauth2-proxy/oauth2-proxy) against your Keycloak realm (or any OIDC provider) and wires it in: a ForwardAuth Middleware on the Traefik main route, or `auth-url` / `auth-signin` annotations on the ingress-nginx Ingress. You give the issuer URL, client ID and the name of a Secret you create; the chart never stores the secret. `/mcp` never gets the login. New NetworkPolicy for the login pod.
- New `mcp.ingress.annotations`. On ingress-nginx, `/mcp` now has its own Ingress (`<release>-mcp`), so an IP allow list on it doesn't touch the rest of the host. The login's `/oauth2` path also has its own Ingress.
- Examples: four complete production files replace the layered ones: `values-traefik-openwebui-in-cluster.yaml`, `values-traefik-openwebui-vm.yaml`, `values-nginx-openwebui-in-cluster.yaml` and `values-nginx-openwebui-vm.yaml`. Each deploys everything on its own.
- `values-original-chart.yaml` is renamed `values-elasticsearch-8.yaml` and presented as the option for the older Snowstorm 10.4 / Elasticsearch 8.19 pair.
- Comments no longer assume a distribution: find your ingress controller's namespace with `kubectl get pods -A`, and on RKE2 (no default StorageClass) name your StorageClass.

Upgrading from 1.2.x: with ingress-nginx and `mcp.ingress.enabled`, `/mcp` moves from the main Ingress to `<release>-mcp`; nothing else changes unless you set `auth.enabled`.

## 1.2.1

Docs and examples only; templates are unchanged.

- New README section, "Connecting an LLM (Open WebUI)".
- The Traefik README section now explains IngressRoute, Middleware and auth proxy roles, where the host is set, and what has to run in the cluster.
- New README section, "Open WebUI outside the cluster". It compares publishing `/mcp` through the chart with running the MCP server on the VM, and covers both.
- New optional third layer, `values-layered-mcp-public.yaml`. It publishes `/mcp` on the Traefik host for one VM, with an IP allow list and a rate limit.
- Both layered overlays keep `/mcp` private (`mcp.ingress.enabled: false`) and let an `open-webui` namespace reach it through `networkPolicy.extraMcpIngressFrom`. Publishing `/mcp` with bearer auth is shown in the README.

## 1.2.0

- Traefik IngressRoute, `ingressRoute.enabled`, as an alternative to the Ingress (the chart refuses both at once). `/mcp` gets its own route and `ingressRoute.mcpMiddlewares`, so agents can use bearer tokens while people log in through the browser.
- `ingressRoute.middlewareDefinitions` lets the chart create the Traefik Middlewares, or reference ones you already run.
- `mcp.ingress.enabled` now routes `/mcp` on whichever of the Ingress or IngressRoute is on.
- Layered examples: `values-layered-base.yaml` with `values-layered-nginx.yaml` or `values-layered-traefik.yaml`, plus an Argo CD Application in the README. CI lints and schema-checks each combination, CRDs included.

Nothing changes for existing installs.

## 1.1.0

- Optional MCP server, `mcp.enabled`, off by default. It runs SNOMED International's [snowstorm-mcp-server](https://github.com/IHTSDO/snowstorm-mcp-server) against this release's Snowstorm so LLM clients and agents can look up, search, validate and navigate SNOMED CT. It comes with its own Service, NetworkPolicy, `helm test` and an optional `/mcp` path on the Ingress, and runs under `restricted` Pod Security.
- New `networkPolicy.extraMcpIngressFrom`.

Nothing changes for existing installs unless `mcp.enabled` is set.

## 1.0.0

First release.

- Snowstorm 12.0.1 with Elasticsearch 9.5.5 as a single-node StatefulSet, or an external cluster such as ECK, with the password mounted from a Secret as a file.
- Optional SNOMED CT browser, Ingress and NodePort Services.
- Storage on the cluster's default StorageClass, 30Gi by default, with class, size and access modes configurable.
- JVM heaps derived from the memory limits.
- NetworkPolicies, a `helm test` hook, and `restricted` Pod Security for Snowstorm and Elasticsearch.

## Coming from the original internal chart

This chart grew out of an earlier chart I built for internal use, which was never published. If you ran that one, its values file needs translating to this layout: [`examples/values-elasticsearch-8.yaml`](examples/values-elasticsearch-8.yaml) shows the same setup (Elasticsearch 8, NodePorts, read-only) in this layout.

What was wrong in the original chart, and what replaced it:

| Original chart | Problem | This chart |
|---|---|---|
| Elasticsearch as a Deployment on a `ReadWriteOnce` PVC | A rolling update starts the new pod before the old one stops. If it lands on another node, the volume is still attached to the old one, so the rollout hangs | StatefulSet with a `volumeClaimTemplate` |
| PVC name hard-coded as `snowstorm-terminology-server-pvc`; Services selected only on `app: snowstorm` | Two releases in one namespace share a PVC and route to each other's pods | Every name and selector includes the release |
| `values-dev.yaml` set `elasticsearch.enabled: false` and an `eck:` block | No template read either key, so rendering failed with a nil pointer on `elasticsearch.probes` | `elasticsearch.enabled` and `elasticsearch.external` are wired in |
| `values-dev.yaml` paired Snowstorm 10.4.2 with Elasticsearch 9.1.5 | Snowstorm before 12 can't talk to Elasticsearch 9 | Versions documented and set together |
| Elasticsearch heap `-Xms2g -Xmx4g` in a 4Gi limit (`values-dev.yaml`); Snowstorm `-Xmx4g` in a 4Gi limit | The heap can grow to the whole limit, leaving nothing for the JVM itself or Lucene's page cache, so the pod is OOM-killed | Heap derived from the limit, `Xms = Xmx` for Elasticsearch |
| 16Gi limit for a 4g Elasticsearch heap (`values-deploy-test.yaml`) | Reserved far more memory than the heap could use | 8Gi in `examples/values-elasticsearch-8.yaml`, 4Gi by default |
| `command: java ... -cp @/app/jib-classpath-file` | Copied the image's internal entrypoint, which breaks when the image's layout changes | Image entrypoint kept; JVM flags in `JDK_JAVA_OPTIONS` |
| `SPRING_WEB_CORS_ALLOWED_ORIGIN_PATTERNS` and `cors.allowedOriginPatterns` | Not a Snowstorm or Spring Boot property, so it did nothing | Removed. The browser's nginx already handles CORS for `/fhir` |
| `readOnlyMode.enabled: true` | No template read it, so the server ran read-write | `snowstorm.readOnly` sets `--snowstorm.rest-api.readonly` |
| `browser-configmap.yaml` with `namespace: snowstorm` | Never mounted by the browser pod, and pinned to one namespace | Removed. The image renders its own nginx config from `API_HOST` |
| Browser `API_HOST` set to the public URL | Every browser API call left the cluster and came back through the ingress | Defaults to the in-cluster Service |
| `NOTES.txt` and the `browserApiHost` helper used Service names that didn't exist; `NOTES.txt` sat outside `templates/` | Helm never showed the notes, and the commands in them would have failed | Correct names, in `templates/` |
| No `securityContext` on Snowstorm, no probes on the browser | | `restricted` Pod Security for Snowstorm and Elasticsearch, probes on everything |

### Moving an existing index

This chart's StatefulSet creates a new PVC, `data-<release>-es-0`, so it doesn't pick up the original chart's volume. Two ways to move:

1. **Re-import (simplest).** Install this chart, then load the same RF2 release(s) again. SNOMED CT content is reproducible from the release files, so nothing is lost.
2. **Keep the volume.** Before installing, set the old PersistentVolume's reclaim policy to `Retain`, delete the old PVC, clear the PV's `claimRef`, and create a PVC named `data-<release>-es-0` bound to that PV (`spec.volumeName`). The StatefulSet then adopts it.
