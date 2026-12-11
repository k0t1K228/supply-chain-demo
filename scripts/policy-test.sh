#!/usr/bin/env bash
set -u
NS=secure
IMG=ghcr.io/k0t1k228/supply-chain-demo:latest
rc=0

kubectl get ns $NS >/dev/null 2>&1 || {
  kubectl create namespace $NS
  kubectl label namespace $NS supply-chain/verify=true
}
kubectl -n $NS delete pod nginx scd --ignore-not-found >/dev/null

if kubectl run nginx --image=nginx:1.29 -n $NS 2>&1 | grep -q "denied the request"; then
  echo "PASS: неподписанный образ отклонён"
else
  echo "FAIL: неподписанный образ запустился"; rc=1
fi

if kubectl run scd --image=$IMG -n $NS >/dev/null \
   && kubectl -n $NS wait --for=condition=Ready pod/scd --timeout=90s >/dev/null; then
  echo "PASS: подписанный образ запущен"
else
  echo "FAIL: подписанный образ не запустился"; rc=1
fi

kubectl -n $NS delete pod nginx scd --ignore-not-found >/dev/null
exit $rc
