]633;E;{ head -n 1 README.md\x3b echo\x0aecho '[![build-sign-attest](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/build.yml/badge.svg)](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/build.yml) [![policy-test](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/policy-test.yml/badge.svg)](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/policy-test.yml)'\x0atail -n +2 README.md\x3b } > README.tmp && mv README.tmp README.md;9639a99d-76d4-4e16-a7aa-be778a33d25f]633;C# supply-chain-demo

[![build-sign-attest](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/build.yml/badge.svg)](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/build.yml) [![policy-test](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/policy-test.yml/badge.svg)](https://github.com/k0t1K228/supply-chain-demo/actions/workflows/policy-test.yml)

Защита цепочки поставок контейнерного образа: от сборки до запуска в Kubernetes.

```
push в main
  └─ GitHub Actions
       ├─ сборка образа
       ├─ Trivy: падаем на HIGH/CRITICAL с доступным исправлением
       ├─ push в GHCR (по digest)
       ├─ SBOM (Syft, SPDX)
       └─ Cosign keyless: подпись + аттестация SBOM (OIDC, без ключей)
kind + Kyverno
  └─ ImageValidatingPolicy: в namespace с меткой supply-chain/verify=true
     запускаются только образы, подписанные workflow build.yml из main
```

## Стек

Syft, Trivy, Cosign (Sigstore), Kyverno, GitHub Actions, GHCR, kind, Helm.

## Локально (подпись ключом)

```bash
docker run -d --name registry -p 127.0.0.1:5000:5000 registry:2
cosign generate-key-pair          # cosign.key в .gitignore
./scripts/local-sign.sh 1.0.0     # сборка, Trivy, SBOM, подпись, проверка
```

## Проверка подписи из CI

```bash
cosign verify ghcr.io/k0t1k228/supply-chain-demo:latest \
  --certificate-identity "https://github.com/k0t1K228/supply-chain-demo/.github/workflows/build.yml@refs/heads/main" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## Политика в кластере

```bash
kind create cluster --name supply-chain
helm repo add kyverno https://kyverno.github.io/kyverno/
helm install kyverno kyverno/kyverno -n kyverno --create-namespace --version 3.10.0
kubectl apply -f policies/require-signed-images.yaml
./scripts/policy-test.sh          # неподписанный отклонён, подписанный запущен
```

## Ограничения

- Политика действует только в namespace с меткой `supply-chain/verify=true`.
- Доверие привязано к workflow `build.yml` на ветке `main`: кто может менять
  этот файл и пушить в `main`, тот может выпустить доверенный образ.
- Kyverno стоит в одной реплике, без HA.
