# Лабораторная 3. Kubernetes

В Minikube запущены два Deployment, `postgres` и `nextcloud`. У каждого свой Service. Nextcloud обращается к базе по имени `postgres` внутри кластера. Интерфейс открывается на компьютере через `kubectl port-forward`.

## Манифесты

- [config.yaml](manifests/config.yaml) — отдельные ConfigMap и Secret для PostgreSQL и Nextcloud. Логин и пароль PostgreSQL вынесены в Secret. Nextcloud получает свой адрес базы, логин и пароль из собственных ресурсов. Оба Deployment подключают настройки через `envFrom`.
- [postgres.yaml](manifests/postgres.yaml) — PostgreSQL и его Service. Данные лежат в `emptyDir`, чтобы в опыте было видно, что происходит при удалении пода базы.
- [nextcloud.yaml](manifests/nextcloud.yaml) — Nextcloud и его Service. `livenessProbe` проверяет, слушает ли Apache порт. `readinessProbe` запрашивает `/index.php/login`, чтобы под принимал трафик, когда страница входа отвечает. `startupProbe` даёт время на первый запуск.

## Запуск

Команды выполняются из корня репозитория.

```sh
minikube start -p itmo-labs --driver=docker --cpus=3 --memory=2850
kubectl --context itmo-labs create namespace lab3
kubectl --context itmo-labs -n lab3 apply -f lab3/manifests
kubectl --context itmo-labs -n lab3 get pods,svc
kubectl --context itmo-labs -n lab3 port-forward svc/nextcloud 18093:80
```

Nextcloud открывается на `http://127.0.0.1:18093`. Данные для входа лежат в `nextcloud-secret` в `config.yaml`. Это учебные значения.

## Проверка запуска

Оба пода в состоянии `1/1 Running`. У Nextcloud и PostgreSQL свои Service, ConfigMap и Secret.

![Вывод kubectl get с подами и ресурсами](screenshots/resources.png)

В `kubectl describe` видны три пробы Nextcloud и подключение настроек через `envFrom`.

![Пробы и источники переменных Nextcloud](screenshots/probes.png)

![Вход в Nextcloud](screenshots/nextcloud-login.png)

![Файлы после входа](screenshots/nextcloud-files.png)

## Важен ли порядок применения манифестов?

В пустом namespace сначала был применён `nextcloud.yaml`. Kubernetes создал Deployment и под, но контейнер не запустился. У пода был статус `CreateContainerConfigError`, а в событиях появилась строка `configmap "nextcloud-config" not found`.

После применения остальных манифестов тот же под запустился. Deployment можно создать раньше ConfigMap и Secret, но контейнеру они нужны при старте. Удобный порядок для этой лабы — настройки, PostgreSQL, затем Nextcloud.

## Что будет, если изменить число реплик PostgreSQL с 1 на 0 и обратно?

```sh
kubectl --context itmo-labs -n lab3 scale deployment/postgres --replicas=0
kubectl --context itmo-labs -n lab3 scale deployment/postgres --replicas=1
```

| Состояние PostgreSQL | Что произошло |
|---|---|
| 1 реплика до опыта | В базе было 122 таблицы, страница входа отвечала `HTTP 200`. |
| 0 реплик | Под PostgreSQL удалился. Nextcloud остался `Running` без перезапусков, но готовых контейнеров стало `0/1`. Readiness получила `HTTP 500`, а запрос через `port-forward` закончился по таймауту. |
| Снова 1 реплика | Новый под PostgreSQL стал готов, но в базе было 0 таблиц. Nextcloud по-прежнему не проходил readiness, страница входа вернула `HTTP 500`. |

Опыт повторён в отдельном namespace с теми же манифестами. В выводе видно, как менялись поды и число таблиц до и после пересоздания PostgreSQL.

![Вывод kubectl и psql при масштабировании PostgreSQL](screenshots/postgres-scale.png)

Том `emptyDir` живёт столько же, сколько под. При уменьшении числа реплик до нуля Kubernetes удалил старый под вместе с его томом. Новый PostgreSQL начал с пустой базы. Nextcloud оставался запущен и пытался использовать настройки от предыдущей установки. Чтобы сохранить данные при замене пода, нужен постоянный том через PVC.

После перезапуска Deployment Nextcloud заново настроился на пустой базе. Оба пода снова стали готовы.
