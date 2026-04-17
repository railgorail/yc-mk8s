# Для начала создайте сервисный аккаунт для кластера Kubernetes
yc iam service-account create kube-infra

# Назначьте сервисному аккаунту роль editor и выше
# От его имени будут создаваться ресурсы, необходимые кластеру Kubernetes
yc resource-manager folder add-access-binding \
  --name=default \
  --service-account-name=kube-infra \
  --role=editor

# Создайте публичный зональный кластер в зоне ru-central1-a.
yc managed-kubernetes cluster create \
  --name=kube-infra \
  --public-ip \
  --network-name=default \
  --service-account-name=kube-infra \
  --node-service-account-name=kube-infra \
  --release-channel=rapid \
  --zone=ru-central1-b \
  --version 1.29 \
  --folder-name default

# Создайте рабочую группу из одного узла:
yc managed-kubernetes node-group create \
  --name=group-1 \
  --cluster-name=kube-infra \
  --cores=2 \
  --memory=4G \
  --preemptible \
  --auto-scale=initial=1,min=1,max=2 \
  --network-interface=subnets=default-ru-central1-a,ipv4-address=nat \
  --folder-name default

# Получите кубконфиг
yc managed-kubernetes cluster get-credentials --name=kube-infra --external

# Проверьте, что доступ есть и нода создалась
kubectl get nodes
# Пример корректного вывода команды
# NAME                        STATUS   ROLES    AGE   VERSION
# cl1a9gl68r543b4673a6-ibef   Ready    <none>   1m    v1.21.5