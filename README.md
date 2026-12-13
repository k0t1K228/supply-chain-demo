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

## Проверка подписи образов (supply chain)

Образ [supply-chain-demo](https://github.com/k0t1K228/supply-chain-demo) собирается, сканируется (Trivy) и подписывается без ключей (Cosign, OIDC) в GitHub Actions. В кластере Kyverno пропускает в namespace `supply-chain` только образы, подписанные этим workflow.

argocd/kyverno.yaml Kyverno (чарт 3.10.0, Server-Side Apply)
argocd/supply-chain-policy.yaml политика берётся из репозитория supply-chain-demo (policies/)
argocd/supply-chain-demo.yaml приложение в apps/supply-chain-demo, образ закреплён по digest


Политика действует только в namespace с меткой `supply-chain/verify=true`, остальные приложения она не затрагивает.

Проверка: в `apps/supply-chain-demo/deployment.yaml` заменить образ на неподписанный (например `nginx:1.29`), закоммитить и отправить. Kyverno отклонит обновление, Argo CD покажет `OutOfSync`, прежний pod продолжит работать. Откат: `git revert`.

Если Kyverno недоступен, создать pod в защищённом namespace нельзя (webhook работает в режиме fail-closed). Радиус действия ограничен меткой namespace.

## Деплой через Argo CD

Kyverno, политика и само приложение развёрнуты в репозитории [k8s-demo](https://github.com/k0t1K228/k8s-demo) как Argo CD Applications. Политика подтягивается отсюда, из каталога `policies/`, так что у неё один источник правды.

Сквозная проверка: коммит в k8s-demo с неподписанным образом отклоняется Kyverno на admission, рабочий pod остаётся, откат делается `git revert`.

## Доверие к политике

Кто может писать в `main` этого репозитория, тот может изменить политику, которую Argo CD применит в кластере. Поэтому для ветки `main` стоило бы включить защиту (обязательные проверки и ревью) и закрыть правку `build.yml` и `policies/` через CODEOWNERS.

## Второй образ: ci-demo

Та же схема применена к [ci-demo](https://github.com/k0t1K228/ci-demo): сборка, Trivy, SBOM и keyless-подпись в его workflow, бот записывает `tag@digest` в `k8s-demo`. В namespace `demo` политика `require-signed-ci-demo-images` работает в режиме Deny и принимает образы, подписанные `ci.yml` на тегах `v*`. Compose-стек на хосте обновляет скрипт с проверкой подписи вместо Watchtower.

## Доверие и ограничения

- Доверие привязано к идентичности workflow: кто может менять `build.yml` и писать в `main` (для `ci-demo` ещё и пушить теги `v*`), тот может выпустить доверенный образ. Для `main` стоит включить защиту ветки и CODEOWNERS на `build.yml` и `policies/`.
- Политика `require-signed-ci-demo-images` проверяет только образы по имени `ci-demo*`.
- `failurePolicy: Ignore` у политики для `demo` означает fail-open при недоступности Kyverno; у политики для `supply-chain` режим fail-closed.
- Kyverno стоит в одной реплике, без HA.
