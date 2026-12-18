# Changelog

All notable changes to this chart. The chart follows [Semantic Versioning](https://semver.org/); `appVersion` tracks the default Snowstorm image.

## 2.0.0

First published release. A rewrite of an internal 1.x chart.

### Changed

- Elasticsearch runs as a StatefulSet instead of a Deployment, and its PVC is kept on `helm uninstall`.
- New values layout: `snowstorm`, `elasticsearch` and `browser` at the top level instead of under `services`.
- Storage uses the cluster's default StorageClass (was Longhorn), 30Gi by default.
- JVM heaps are derived from the memory limits.
- Default images: Snowstorm 11.0.0 with Elasticsearch 8.19.8.

### Added

- External Elasticsearch (for example ECK), with the password mounted from a Secret as a file.
- NetworkPolicies, an optional Ingress, a `helm test` hook, and `restricted` Pod Security for Snowstorm and Elasticsearch.
- `snowstorm.readOnly`, `snowstorm.contextPath`, `extraArgs` and `extraEnv`.

### Removed

- The CORS settings, which weren't Snowstorm or Spring Boot properties, and the unused browser nginx ConfigMap.

### Upgrading from 1.x

2.0.0 is a rewrite of the first version of this chart. The values layout changed: [`examples/values-from-1.x.yaml`](examples/values-from-1.x.yaml) shows a 1.x values file translated to it.

What was wrong in 1.x, and what replaced it:

| 1.x | Problem | 2.x |
|---|---|---|
| Elasticsearch as a Deployment on a `ReadWriteOnce` PVC | A rolling update starts the new pod before the old one stops. If it lands on another node, the volume is still attached to the old one, so the rollout hangs | StatefulSet with a `volumeClaimTemplate` |
| PVC name hard-coded as `snowstorm-terminology-server-pvc`; Services selected only on `app: snowstorm` | Two releases in one namespace share a PVC and route to each other's pods | Every name and selector includes the release |
| `values-dev.yaml` set `elasticsearch.enabled: false` and an `eck:` block | No template read either key, so rendering failed with a nil pointer on `elasticsearch.probes` | `elasticsearch.enabled` and `elasticsearch.external` are wired in |
| `values-dev.yaml` paired Snowstorm 10.4.2 with Elasticsearch 9.1.5 | Snowstorm before 12 can't talk to Elasticsearch 9 | Versions documented and set together |
| Elasticsearch heap `-Xms2g -Xmx4g` in a 4Gi limit (`values-dev.yaml`); Snowstorm `-Xmx4g` in a 4Gi limit | The heap can grow to the whole limit, leaving nothing for the JVM itself or Lucene's page cache, so the pod is OOM-killed | Heap derived from the limit, `Xms = Xmx` for Elasticsearch |
| 16Gi limit for a 4g Elasticsearch heap (`values-deploy-test.yaml`) | Reserved far more memory than the heap could use | 8Gi in `examples/values-from-1.x.yaml`, 4Gi by default |
| `command: java ... -cp @/app/jib-classpath-file` | Copied the image's internal entrypoint, which breaks when the image's layout changes | Image entrypoint kept; JVM flags in `JDK_JAVA_OPTIONS` |
| `SPRING_WEB_CORS_ALLOWED_ORIGIN_PATTERNS` and `cors.allowedOriginPatterns` | Not a Snowstorm or Spring Boot property, so it did nothing | Removed. The browser's nginx already handles CORS for `/fhir` |
| `readOnlyMode.enabled: true` | No template read it, so the server ran read-write | `snowstorm.readOnly` sets `--snowstorm.rest-api.readonly` |
| `browser-configmap.yaml` with `namespace: snowstorm` | Never mounted by the browser pod, and pinned to one namespace | Removed. The image renders its own nginx config from `API_HOST` |
| Browser `API_HOST` set to the public URL | Every browser API call left the cluster and came back through the ingress | Defaults to the in-cluster Service |
| `NOTES.txt` and the `browserApiHost` helper used Service names that didn't exist; `NOTES.txt` sat outside `templates/` | Helm never showed the notes, and the commands in them would have failed | Correct names, in `templates/` |
| No `securityContext` on Snowstorm, no probes on the browser | | `restricted` Pod Security for Snowstorm and Elasticsearch, probes on everything |

#### Moving the index

The 2.x StatefulSet creates a new PVC, `data-<release>-es-0`, so it doesn't pick up the 1.x volume. Two ways to move:

1. **Re-import (simplest).** Install 2.x, then load the same RF2 release(s) again. SNOMED CT content is reproducible from the release files, so nothing is lost.
2. **Keep the volume.** Before installing, set the old PersistentVolume's reclaim policy to `Retain`, delete the old PVC, clear the PV's `claimRef`, and create a PVC named `data-<release>-es-0` bound to that PV (`spec.volumeName`). The StatefulSet then adopts it.
