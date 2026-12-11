{{- define "hub.image" -}}
{{- $reg := .root.Values.image.registry -}}
{{- if $reg }}{{ $reg }}/{{ end }}jvm-offer-stream-hub/{{ .name }}:{{ .root.Values.image.tag }}
{{- end -}}
{{- define "hub.labels" -}}
app.kubernetes.io/part-of: jvm-offer-stream-hub
project: jvm-offer-stream-hub
{{- end -}}
