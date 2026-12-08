#!/usr/bin/env bash
set -euo pipefail

context=${1:-itmo-labs}
namespace=lab4-check-$$
lab_dir=$(cd -- "$(dirname -- "$0")" && pwd)

kube() {
  kubectl --context "$context" -n "$namespace" "$@"
}

show() {
  printf '\n$ kubectl -n %s' "$namespace"
  printf ' %q' "$@"
  printf '\n'
  kube "$@"
}

kubectl --context "$context" create namespace "$namespace"
trap 'kubectl --context "$context" delete namespace "$namespace" --timeout=60s' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

kube create secret generic bot-telegram --from-literal=BOT_TOKEN=99999:lab4_test
kube create configmap bot-check --from-file=lab_verify.py="$lab_dir/../lab1/verify.py"
kube apply --dry-run=server -f "$lab_dir/k8s"
kube apply -f "$lab_dir/k8s/config.yaml" -f "$lab_dir/k8s/postgres.yaml"

patch=$(cat <<'YAML'
spec:
  template:
    spec:
      containers:
        - name: bot
          command: ["sh", "-ec"]
          args:
            - python /app/lab_verify.py write && touch /tmp/verified && exec sleep infinity
          readinessProbe:
            exec:
              command: ["test", "-f", "/tmp/verified"]
            periodSeconds: 2
          volumeMounts:
            - name: bot-check
              mountPath: /app/lab_verify.py
              subPath: lab_verify.py
      volumes:
        - name: bot-check
          configMap:
            name: bot-check
YAML
)
kube patch --local -f "$lab_dir/k8s/bot.yaml" --patch "$patch" -o yaml | kube apply -f -

if ! kube rollout status deployment/postgres --timeout=120s ||
   ! kube rollout status deployment/bot --timeout=120s; then
  kube get pods
  kube logs deployment/postgres || true
  kube logs deployment/bot -c init || true
  kube logs deployment/bot -c bot || true
  exit 1
fi

printf '\n=== Ресурсы ===\n'
show get deployments,pods -l app.kubernetes.io/part-of=neurovisya -L app.kubernetes.io/component

printf '\n=== Сеть ===\n'
show get service postgres
show get endpointslice -l kubernetes.io/service-name=postgres

printf '\n=== Настройки ===\n'
show get configmaps postgres-config bot-config
show get secrets postgres-secret bot-database bot-telegram

printf '\n=== Readiness PostgreSQL ===\n'
show get deployment postgres -o 'custom-columns=READINESS:.spec.template.spec.containers[0].readinessProbe.exec.command[2]'
show exec deployment/postgres -- sh -ec 'pg_isready -h 127.0.0.1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'

printf '\n=== Init-контейнер ===\n'
show logs deployment/bot -c init
show get pod -l app=bot -o 'custom-columns=INIT:.status.initContainerStatuses[0].name,STATUS:.status.initContainerStatuses[0].state.terminated.reason,EXIT:.status.initContainerStatuses[0].state.terminated.exitCode'

printf '\n=== Ответ бота ===\n'
show logs deployment/bot -c bot

printf '\n=== Сохранение данных ===\n'
show get pvc postgres-data
old_pod=$(kube get pod -l app=postgres -o name)
old_volume=$(kube get pvc postgres-data -o jsonpath='{.spec.volumeName}')
show delete "$old_pod" --timeout=90s
kube rollout status deployment/postgres --timeout=120s
show wait --for=condition=Ready pod -l app=postgres --timeout=90s
show get pod -l app=postgres
show get pvc postgres-data
test "$old_pod" != "$(kube get pod -l app=postgres -o name)"
test "$old_volume" = "$(kube get pvc postgres-data -o jsonpath='{.spec.volumeName}')"
show exec deployment/bot -c bot -- python /app/lab_verify.py read
