{{/* vim: set filetype=gotexttmpl: */}}

{{/* Chart name */}}
{{- define "skylogs.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/* Fully qualified release name */}}
{{- define "skylogs.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/* Chart label */}}
{{- define "skylogs.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Selector labels for one component.
Usage: {{ include "skylogs.selectorLabels" (dict "root" $ "component" "backend") }}
*/}}
{{- define "skylogs.selectorLabels" -}}
app.kubernetes.io/name: {{ include "skylogs.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end -}}

{{/*
Common labels for one component.
Usage: {{ include "skylogs.labels" (dict "root" $ "component" "backend") }}
*/}}
{{- define "skylogs.labels" -}}
helm.sh/chart: {{ include "skylogs.chart" .root }}
{{ include "skylogs.selectorLabels" . }}
{{- if .root.Chart.AppVersion }}
app.kubernetes.io/version: {{ .root.Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
app.kubernetes.io/part-of: skylogs
{{- end -}}

{{/* Name of the shared application env Secret */}}
{{- define "skylogs.envSecretName" -}}
{{- if .Values.secrets.existingSecret -}}
{{- .Values.secrets.existingSecret -}}
{{- else -}}
{{- printf "%s-env" (include "skylogs.fullname" .) -}}
{{- end -}}
{{- end -}}

{{/* MongoDB endpoint (bundled or external) */}}
{{- define "skylogs.mongodb.host" -}}
{{- if .Values.mongodb.enabled -}}
{{- printf "%s-mongodb" (include "skylogs.fullname" .) -}}
{{- else -}}
{{- required "externalMongodb.host is required when mongodb.enabled=false" .Values.externalMongodb.host -}}
{{- end -}}
{{- end -}}

{{- define "skylogs.mongodb.port" -}}
{{- if .Values.mongodb.enabled -}}27017{{- else -}}{{ .Values.externalMongodb.port }}{{- end -}}
{{- end -}}

{{/* Redis endpoint (bundled or external) */}}
{{- define "skylogs.redis.host" -}}
{{- if .Values.redis.enabled -}}
{{- printf "%s-redis" (include "skylogs.fullname" .) -}}
{{- else -}}
{{- required "externalRedis.host is required when redis.enabled=false" .Values.externalRedis.host -}}
{{- end -}}
{{- end -}}

{{- define "skylogs.redis.port" -}}
{{- if .Values.redis.enabled -}}6379{{- else -}}{{ .Values.externalRedis.port }}{{- end -}}
{{- end -}}

{{/* Backend image reference (shared by backend, horizon, crontab, migrations) */}}
{{- define "skylogs.backendImage" -}}
{{- printf "%s:%s" .Values.backend.image.repository .Values.backend.image.tag -}}
{{- end -}}

{{/* In-cluster base URL of the API for the frontend */}}
{{- define "skylogs.baseUrl" -}}
{{- if .Values.frontend.baseUrl -}}
{{- .Values.frontend.baseUrl -}}
{{- else -}}
{{- printf "http://%s-backend/api/v1/" (include "skylogs.fullname" .) -}}
{{- end -}}
{{- end -}}
