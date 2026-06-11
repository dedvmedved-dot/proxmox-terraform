# Terraform + Proxmox — Создание виртуальных машин

## Содержание

1. [Цель проекта](#1-цель-проекта)
2. [Архитектура решения](#2-архитектура-решения)
3. [Технологический стек](#3-технологический-стек)
4. [Настройка подключения к Proxmox](#4-настройка-подключения-к-proxmox)
5. [Скрипт для развёртывания ВМ](#5-скрипт-для-развёртывания-вм)
6. [Процесс создания ВМ](#6-процесс-создания-вм)
7. [Пройденные трудности](#7-пройденные-трудности)
8. [Проверка работы](#8-проверка-работы)
9. [Структура проекта и описание файлов](#9-структура-проекта-и-описание-файлов)

---

## 1. Цель проекта

Научиться писать Terraform-скрипты для автоматического развёртывания виртуальных машин в гипервизоре **Proxmox VE**.

**Задачи:**
- Настроить подключение Terraform к Proxmox API
- Написать скрипт для создания ВМ с заданными параметрами
- Указать параметры: имя, CPU, RAM, диск, сеть
- Запустить terraform apply и проверить создание ВМ

---

## 2. Архитектура решения

##Схема: Архитектура
![Архитектура](screenshots/Architecture.svg)

Система состоит из двух компонентов:

**Рабочая станция (Ubuntu):** На ней установлен Terraform с провайдером `bpg/proxmox`. Конфигурационные файлы (`main.tf`, `outputs.tf`) описывают желаемое состояние инфраструктуры.

**Proxmox VE 9.2 (192.168.0.200):** Гипервизор на базе Debian с KVM/QEMU. Предоставляет REST API на порту 8006. Имеет два хранилища: `local` (ISO-образы, шаблоны) и `local-lvm` (диски виртуальных машин).

Terraform отправляет HTTPS-запросы к Proxmox API для создания ВМ с заданными параметрами.

---

## 3. Технологический стек

##Схема: Технологический стек
![Технологический стек](screenshots/TechStack.svg)

| Технология | Версия | Роль |
|-----------|--------|------|
| Terraform | 1.10 | Infrastructure as Code |
| bpg/proxmox | 0.75.0 | Terraform-провайдер для Proxmox |
| Proxmox VE | 9.2 | Гипервизор |
| QEMU/KVM | - | Виртуализация |
| Ubuntu Server | 22.04.5 | ОС для ВМ |

---

## 4. Настройка подключения к Proxmox

**Провайдер bpg/proxmox** — это Terraform-плагин, который взаимодействует с Proxmox REST API.

**Установка провайдера (ручная):**
Из-за недоступности реестра Terraform провайдер был скачан вручную через браузер с VPN и помещён в:
```
~/.terraform.d/plugins/registry.terraform.io/bpg/proxmox/0.75.0/linux_amd64/
```

**Конфигурация подключения в main.tf:**
```hcl
provider "proxmox" {
  endpoint = "https://192.168.0.200:8006"
  insecure = true   # Пропускаем проверку SSL (самоподписанный сертификат)
  username = "root@pam"
  password = "!QAZxsw2123"
}
```

**Параметры:**
- `endpoint` — URL Proxmox API
- `insecure = true` — отключение проверки SSL (для самоподписанного сертификата Proxmox)
- `username = "root@pam"` — аутентификация через PAM (Linux-пользователь root)
- `password` — пароль root в Proxmox

---

## 5. Скрипт для развёртывания ВМ

**main.tf** описывает два ресурса:

### Ресурс 1: Скачивание ISO-образа
```hcl
resource "proxmox_virtual_environment_download_file" "ubuntu_iso" {
  content_type = "iso"
  datastore_id = "local"
  node_name    = "px"
  url          = "https://releases.ubuntu.com/22.04/ubuntu-22.04.5-live-server-amd64.iso"
  file_name    = "ubuntu-22.04.5-live-server-amd64.iso"
}
```
Скачивает Ubuntu 22.04 ISO в хранилище `local` ноды `px`.

### Ресурс 2: Виртуальная машина
```hcl
resource "proxmox_virtual_environment_vm" "ubuntu_vm" {
  name      = "terraform-vm"
  node_name = "px"
  vm_id     = 100
  on_boot   = true
  started   = true

  cpu    { cores = 2 }
  memory { dedicated = 2048 }

  disk {
    datastore_id = "local-lvm"
    file_format  = "raw"
    interface    = "scsi0"
    size         = 20
  }

  cdrom { file_id = proxmox_virtual_environment_download_file.ubuntu_iso.id }
  network_device { bridge = "vmbr0" }
}
```

**Параметры ВМ:**
| Параметр | Значение |
|----------|----------|
| Имя | terraform-vm |
| ID | 100 |
| CPU | 2 cores |
| RAM | 2048 MB (2 GB) |
| Диск | 20 GB, raw, local-lvm |
| Сеть | vmbr0 (DHCP) |
| ISO | Ubuntu 22.04.5 Live Server |

---

## 6. Процесс создания ВМ

##Схема: Процесс создания ВМ
![Процесс создания ВМ](screenshots/CreateFlow.svg)

1. **terraform init** — загружает провайдер `bpg/proxmox` из локального кэша
2. **terraform plan** — читает `main.tf`, показывает план: создание ISO и ВМ
3. **terraform apply** — отправляет POST-запрос к Proxmox API
4. **Proxmox** — выделяет ресурсы, создаёт диск на `local-lvm`, подключает ISO
5. **Готово** — ВМ создана, доступна в веб-интерфейсе и через API

---

## 7. Пройденные трудности

##Схема: Трудности и решения
![Трудности](screenshots/Challenges.svg)

| Проблема | Причина | Решение |
|----------|---------|---------|
| Провайдер недоступен | `registry.terraform.io` заблокирован | Ручная установка из GitHub Releases |
| `hostname lookup 'pve' failed` | Имя ноды не `pve` | Заменили на `px` |
| `snippets` не поддерживаются | `local` не поддерживает snippets | Перешли на ISO вместо cloud-init |
| `Invalid index` в outputs | IP ещё не назначен DHCP | Использовали `try()` с fallback |
| `null` провайдер не качается | Нет доступа к реестру | Убрали null_resource |

---

## 8. Проверка работы

```
$ terraform output
vm_id = 100
vm_name = "terraform-vm"
vm_ip = "ожидание DHCP..."
```

ВМ `terraform-vm` (ID 100) создана и доступна в веб-интерфейсе Proxmox:
```
https://192.168.0.200:8006
```

---

## 9. Структура проекта и описание файлов

```
proxmox-terraform/
├── main.tf              # Основной скрипт Terraform
├── outputs.tf           # Выходные параметры (имя, ID, IP)
├── .terraform.d/        # Локальный кэш провайдеров
│   └── plugins/
│       └── registry.terraform.io/
│           └── bpg/proxmox/0.75.0/linux_amd64/
├── screenshots/         # Схемы и скриншоты
└── README.md           # Документация
```

### Описание ключевых файлов

**`main.tf`** — основной конфигурационный файл. Содержит:
- Блок `terraform` с указанием версии провайдера
- Блок `provider` с параметрами подключения к Proxmox
- Ресурс `proxmox_virtual_environment_download_file` для скачивания ISO
- Ресурс `proxmox_virtual_environment_vm` с параметрами ВМ

**`outputs.tf`** — выводит ID, имя и IP-адрес созданной ВМ.

### Инструкция по запуску

```bash
# 1. Установить провайдер вручную (если реестр недоступен)
mkdir -p ~/.terraform.d/plugins/registry.terraform.io/bpg/proxmox/0.75.0/linux_amd64
unzip terraform-provider-proxmox_0.75.0_linux_amd64.zip -d ~/.terraform.d/plugins/...

# 2. Инициализация
terraform init

# 3. План
terraform plan

# 4. Создание ВМ
terraform apply -auto-approve

# 5. Проверка
terraform output
```

