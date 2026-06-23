#!/bin/bash

set -euo pipefail

# ===== КОНФИГУРАЦИЯ =====
CLUSTER_NAME="${CLUSTER_NAME:-kube-infra}"
ACCOUNT_NAME="${ACCOUNT_NAME:-kube-infra}"
ZONE="${ZONE:-ru-central1-a}"
VERSION="${VERSION:-1.36}"
CORES="${CORES:-2}"
MEMORY="${MEMORY:-4G}"
FOLDER="${FOLDER:-default}"
DRY_RUN="${DRY_RUN:-false}"

# Цвета
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ===== ФУНКЦИИ =====
log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

log_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

log_error() {
    echo -e "${RED}✗ $1${NC}" >&2
}

log_warn() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Проверка зависимостей
check_deps() {
    log_info "Проверка зависимостей..."
    for cmd in yc kubectl; do
        if ! command -v "$cmd" &> /dev/null; then
            log_error "$cmd не установлен!"
            exit 1
        fi
    done
    log_success "Все зависимости доступны"
}

# Выполнение команды с логированием
run_cmd() {
    local cmd="$@"
    log_info "Выполняю: $cmd"
    
    if [[ "$DRY_RUN" == "true" ]]; then
        log_warn "[DRY RUN] Пропуск выполнения"
        return 0
    fi
    
    if eval "$cmd"; then
        log_success "Команда успешна"
    else
        log_error "Команда не удалась!"
        return 1
    fi
}

# Проверка существования ресурса
resource_exists() {
    local type="$1"
    local name="$2"
    yc "$type" list --format=json 2>/dev/null | grep -q "\"name\": \"$name\"" && return 0 || return 1
}

# ===== ОСНОВНОЙ КОД =====

# Trap для очистки при ошибке
trap 'log_error "Скрипт прерван!"; exit 1' ERR

log_info "========================================="
log_info "  Создание Kubernetes кластера в YC"
log_info "========================================="
log_info "Параметры:"
log_info "  Кластер: $CLUSTER_NAME"
log_info "  Версия K8s: $VERSION"
log_info "  Зона: $ZONE"
echo

check_deps

# Создание сервисного аккаунта
if resource_exists "iam service-account" "$ACCOUNT_NAME"; then
    log_warn "Сервисный аккаунт '$ACCOUNT_NAME' уже существует"
else
    log_info "Создаю сервисный аккаунт..."
    run_cmd "yc iam service-account create $ACCOUNT_NAME"
fi

# Выдача прав
log_info "Назначаю роль 'editor'..."
run_cmd "yc resource-manager folder add-access-binding \
  --name=$FOLDER \
  --service-account-name=$ACCOUNT_NAME \
  --role=editor"

# Создание кластера
if resource_exists "managed-kubernetes cluster" "$CLUSTER_NAME"; then
    log_warn "Кластер '$CLUSTER_NAME' уже существует"
else
    log_info "Создаю Kubernetes кластер..."
    run_cmd "yc managed-kubernetes cluster create \
      --name=$CLUSTER_NAME \
      --public-ip \
      --network-name=$FOLDER \
      --service-account-name=$ACCOUNT_NAME \
      --node-service-account-name=$ACCOUNT_NAME \
      --release-channel=rapid \
      --zone=$ZONE \
      --version=$VERSION \
      --folder-name=$FOLDER"
fi

# Создание рабочей группы
log_info "Создаю рабочую группу узлов..."
run_cmd "yc managed-kubernetes node-group create \
  --name=group-1 \
  --cluster-name=$CLUSTER_NAME \
  --cores=$CORES \
  --memory=$MEMORY \
  --preemptible \
  --auto-scale=initial=1,min=1,max=2 \
  --network-interface=subnets=$FOLDER-$ZONE,ipv4-address=nat \
  --folder-name=$FOLDER"

# Получение кубконфига
log_info "Получаю kubeconfig..."
run_cmd "yc managed-kubernetes cluster get-credentials --name=$CLUSTER_NAME --external"

# Проверка доступа
log_info "Проверяю доступ к кластеру..."
sleep 5  # Ждем инициализации
if kubectl get nodes; then
    log_success "Кластер готов к работе!"
    echo
    log_info "Информация о кластере:"
    kubectl cluster-info
else
    log_warn "Узлы еще не готовы, проверьте статус позже: kubectl get nodes"
fi

log_info "========================================="
log_success "Установка завершена!"
log_info "========================================="