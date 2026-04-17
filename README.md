# yc-mk8s

Скрипт для быстрого создания Kubernetes-кластера в Yandex Cloud через `yc` CLI.

## Что делает

`script.sh` последовательно:

1. Создает сервисный аккаунт `kube-infra`.
2. Назначает ему роль `editor` в папке `default`.
3. Создает managed Kubernetes-кластер `kube-infra`.
4. Создает node group `group-1` (preemptible, autoscale 1..2).
5. Получает `kubeconfig`.
6. Проверяет ноды через `kubectl get nodes`.

## Требования

- Установлен и настроен `yc` CLI.
- Установлен `kubectl`.
- Есть доступ к нужному cloud/folder в Yandex Cloud.
- Вы авторизованы: `yc init`.

## Быстрый старт

```bash
chmod +x script.sh
./script.sh
```

Если не хотите выполнять все сразу, запускайте команды из `script.sh` по шагам.

## Важно

- В скрипте кластер создается в зоне `ru-central1-b`, а подсеть указана `default-ru-central1-a`.
- Убедитесь, что подсеть соответствует зоне node group, иначе создание узлов может завершиться ошибкой.
- При необходимости поправьте:
  - `--zone`
  - `--network-interface=subnets=...`

## Проверка

После выполнения:

```bash
kubectl get nodes
```

Ожидаемый результат: нода в статусе `Ready`.
