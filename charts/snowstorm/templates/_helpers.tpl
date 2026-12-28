{{/*
Chart name, truncated to the 63-character DNS label limit.
*/}}
{{- define "snowstorm.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Fully qualified release name. If the release name already contains the chart
name it is used as is.
*/}}
{{- define "snowstorm.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "snowstorm.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Resource names, one per component. Everything is prefixed with the release so
two releases can share a namespace without their Services or PVCs colliding.
*/}}
{{- define "snowstorm.api.fullname" -}}
{{- printf "%s-api" (include "snowstorm.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- define "snowstorm.elasticsearch.fullname" -}}
{{- printf "%s-es" (include "snowstorm.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- define "snowstorm.browser.fullname" -}}
{{- printf "%s-browser" (include "snowstorm.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- define "snowstorm.auth.fullname" -}}
{{- printf "%s-auth" (include "snowstorm.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- define "snowstorm.mcp.fullname" -}}
{{- printf "%s-mcp" (include "snowstorm.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Selector labels for one component. Call with (dict "ctx" $ "component" "api").
They include the release so selectors never match another release's pods.
*/}}
{{- define "snowstorm.selectorLabels" -}}
app.kubernetes.io/name: {{ include "snowstorm.name" .ctx }}
app.kubernetes.io/instance: {{ .ctx.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Full label set for one component. Same call shape as selectorLabels.
*/}}
{{- define "snowstorm.labels" -}}
helm.sh/chart: {{ include "snowstorm.chart" .ctx }}
{{ include "snowstorm.selectorLabels" . }}
app.kubernetes.io/part-of: snowstorm
app.kubernetes.io/managed-by: {{ .ctx.Release.Service }}
{{- with .ctx.Values.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Container image reference. A digest, when set, pins the image and wins over
the tag.
*/}}
{{- define "snowstorm.image" -}}
{{- if .digest -}}
{{ .repository }}@{{ .digest }}
{{- else -}}
{{ .repository }}:{{ .tag }}
{{- end -}}
{{- end }}

{{/*
Elasticsearch URL Snowstorm connects to: the bundled StatefulSet's Service, or
an external cluster (for example one run by the ECK operator).
*/}}
{{- define "snowstorm.elasticsearch.url" -}}
{{- if .Values.elasticsearch.enabled -}}
http://{{ include "snowstorm.elasticsearch.fullname" . }}:{{ .Values.elasticsearch.service.port }}
{{- else -}}
{{- required "elasticsearch.external.url is required when elasticsearch.enabled is false" .Values.elasticsearch.external.url -}}
{{- end -}}
{{- end }}

{{/*
Snowstorm's servlet context path, normalised to "" (root) or "/a/b" with no
trailing slash.
*/}}
{{- define "snowstorm.contextPath" -}}
{{- $p := trimSuffix "/" (default "" .Values.snowstorm.contextPath) -}}
{{- if and $p (not (hasPrefix "/" $p)) -}}{{- $p = printf "/%s" $p -}}{{- end -}}
{{- $p -}}
{{- end }}

{{/*
API_HOST for the SNOMED CT browser. The browser image's nginx has
"location /snowstorm/snomed-ct/ { proxy_pass ${API_HOST}; }", and nginx
replaces the matched location prefix with the URI part of API_HOST. Ending
API_HOST with "<contextPath>/" therefore works whatever context path
Snowstorm runs under, root included.
*/}}
{{- define "snowstorm.browser.apiHost" -}}
{{- if .Values.browser.apiHost -}}
{{ .Values.browser.apiHost }}
{{- else -}}
http://{{ include "snowstorm.api.fullname" . }}:{{ .Values.snowstorm.service.port }}{{ include "snowstorm.contextPath" . }}/
{{- end -}}
{{- end }}

{{/*
Snowstorm base URL for the MCP server: mcp.snowstormUrl, or this release's
in-cluster API Service under its context path. The server appends /fhir for
FHIR calls and uses the base for Snowstorm's native API.
*/}}
{{- define "snowstorm.mcp.snowstormUrl" -}}
{{- if .Values.mcp.snowstormUrl -}}
{{ trimSuffix "/" .Values.mcp.snowstormUrl }}
{{- else -}}
http://{{ include "snowstorm.api.fullname" . }}:{{ .Values.snowstorm.service.port }}{{ include "snowstorm.contextPath" . }}
{{- end -}}
{{- end }}

{{/*
The MCP server's config file. Keys are the server's own (snake_case).
*/}}
{{- define "snowstorm.mcp.config" -}}
{{- $m := .Values.mcp -}}
server_mode: snowstorm
default_terminology: {{ $m.defaultTerminology | quote }}
{{- with $m.guards }}
guards:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with $m.responseLimits }}
response_limits:
  {{- toYaml . | nindent 2 }}
{{- end }}
targets:
  snowstorm:
    base_url: {{ include "snowstorm.mcp.snowstormUrl" . | quote }}
    mode: snowstorm
    fhir_path: /fhir
    timeout_seconds: {{ $m.timeoutSeconds }}
    auth:
      mode: none
{{- end }}

{{/*
Public host and scheme for the login redirect, from the IngressRoute or the
Ingress, whichever is on.
*/}}
{{- define "snowstorm.publicHost" -}}
{{- if .Values.ingressRoute.enabled -}}{{ .Values.ingressRoute.host }}{{- else -}}{{ .Values.ingress.host }}{{- end -}}
{{- end }}
{{- define "snowstorm.publicScheme" -}}
{{- if or (and .Values.ingressRoute.enabled .Values.ingressRoute.tls) (and (not .Values.ingressRoute.enabled) .Values.ingress.tls) -}}https{{- else -}}http{{- end -}}
{{- end }}
{{- define "snowstorm.auth.redirectURL" -}}
{{- default (printf "%s://%s/oauth2/callback" (include "snowstorm.publicScheme" .) (include "snowstorm.publicHost" .)) .Values.auth.redirectURL -}}
{{- end }}
{{/*
In-cluster address of oauth2-proxy, used by the IngressRoute's ForwardAuth
and by ingress-nginx's auth-url.
*/}}
{{- define "snowstorm.auth.internalURL" -}}
http://{{ include "snowstorm.auth.fullname" . }}.{{ .Release.Namespace }}.svc.cluster.local:{{ .Values.auth.service.port }}
{{- end }}
