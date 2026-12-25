# 🏗️ Дипломный проект: Инфраструктура мониторинга и сбора логов в Yandex Cloud

**Студент:** Захарян Николай Артурович  
**Дата:** 23.12.2026  

---

## 📋 Содержание

1. [Описание задачи](#1-описание-задачи)
2. [Архитектура инфраструктуры](#2-архитектура-инфраструктуры)
3. [Список ресурсов и доступы](#3-список-ресурсов-и-доступы)
4. [Подтверждение работы компонентов](#4-подтверждение-работы-компонентов)
5. [Решения и компромиссы](#5-решения-и-компромиссы)
6. [Структура репозитория](#6-структура-репозитория)
7. [Инструкция по развёртыванию](#7-инструкция-по-развёртыванию)
8. [Скриншоты](#8-скриншоты)
9. [Соответствие требованиям задачи](#9-соответствие-требованиям-задачи)
10.  [Структура terraform](#10-terraform)
11.  [Структура ansible](#11-ansible)
12. [Заключение](#12-заключение)

---

## 1. Описание задачи

Реализовать инфраструктуру в Yandex Cloud, включающую:
- ✅ Веб-серверы с балансировкой нагрузки (Nginx)
- ✅ Систему мониторинга метрик (Zabbix)
- ✅ Систему сбора и анализа логов (OpenSearch + Fluent Bit)
- ✅ Автоматизацию развёртывания (Ansible)
- ✅ Безопасную сетевую архитектуру (Bastion host, private subnets, Security Groups)

---

## 2. Архитектура инфраструктуры

┌─────────────────────────────────────────────────────────────┐
│ Yandex Cloud (resolute) │
├─────────────────────────────────────────────────────────────┤
│ │
│ ┌─ Bastion Host (81.26.189.67) ──────────────────────┐ │
│ │ Роль: точка входа SSH, прокси к private-узлам │ │
│ └────────────────────────────────────────────────────┘ │
│ │
│ ┌─ Private Subnet 10.99.0.0/16 ───────────────────────┐ │
│ │ │ │
│ │ web1 (10.99.2.22) → Nginx + Fluent Bit │ │
│ │ web2 (10.99.3.16) → Nginx + Fluent Bit │ │
│ │ zabbix (10.99.1.22) → Zabbix Server + PHP-FPM │ │
│ │ elasticsearch (10.99.2.34) → OpenSearch │ │
│ │ kibana (153.51.189.20) → OpenSearch Dashboards │ │
│ └──────────────────────────────────────────────────────┘ │
│ │
│ ┌─ compute-vm (51.250.92.102) ────────────────────────┐ │
│ │ Роль: Ansible controller + Nginx reverse proxy │ │
│ │ Порт 8080 → проксирует на zabbix:80 │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘


---

## 3. Список ресурсов и доступы

### 3.1. Веб-ресурсы (доступны из браузера)

| Ресурс | URL | Назначение |
|--------|-----|------------|
| **Zabbix Web UI** | http://51.250.92.102:8080/zabbix/ | Мониторинг метрик |
| **OpenSearch Dashboards** | http://153.51.189.20:5601 | Визуализация логов |

**Учётные данные Zabbix:**
- Username: `Admin`
- Password: `zabbix`

---

## 4. Подтверждение работы компонентов

### 4.1. Nginx на web1 и web2

```bash
ansible web_servers -m shell -a 'sudo systemctl status nginx | head -3'
```
## stdout:

web1 | CHANGED | rc=0 >>
● nginx.service - A high performance web server and a reverse proxy server
     Active: active (running)

web2 | CHANGED | rc=0 >>
● nginx.service - A high performance web server and a reverse proxy server
     Active: active (running)

## Проверка HTTP-ответа:

ssh bastion 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://10.99.2.22/'
# HTTP 200
ssh bastion 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://10.99.3.16/'
# HTTP 200

## 4.2. Fluent Bit (сбор логов)

ansible web_servers -m shell -a 'sudo systemctl status fluent-bit | head -3'

## stdout:

web1 | CHANGED | rc=0 >>
● fluent-bit.service - Fluent Bit
     Active: active (running)

web2 | CHANGED | rc=0 >>
● fluent-bit.service - Fluent Bit
     Active: active (running)

## Конфиг Fluent Bit (/etc/fluent-bit/fluent-bit.conf):

[SERVICE]
    Flush 5
    Log_Level info
    Parsers_File /etc/fluent-bit/parsers.conf

[INPUT]
    Name tail
    Path /var/log/nginx/access.log,/var/log/nginx/error.log
    Tag nginx.logs
    Parser nginx
    Refresh_Interval 5

[OUTPUT]
    Name opensearch
    Match *
    Host 10.99.2.34
    Port 9200
    Index nginx-logs
    Generate_ID On
    Suppress_Type_Name On

## 4.3. OpenSearch (хранилище логов)

ssh elasticsearch 'curl -s http://localhost:9200/_cat/indices?v'

## stdout:

health status index                        uuid                   pri rep docs.count store.size
green  open   nginx-logs                   AGt--1e6SKqJPZg1hFBCyg   1   1         31      8.6kb
green  open   .plugins-ml-config           U_hq86UnR_a4ZMN_XvcjAQ   1   0          1      4kb
green  open   .opensearch-observability    5iTpzjDwQMW62zso_Yvedw   1   0          0    208b
green  open   .ql-datasources              s9p9Y_nSQsCWxibo58Vc2Q   1   0          0    208b
green  open   top_queries-2026.12.23-19106 Dsbp9YfIQOWzKxYxzbQ9-w   1   0         30     72.5kb
green  open   .kibana_1                    PvebZSinTAuq2BdDv3Zl5Q   1   0          1    5.3kb

## 4.4. Zabbix Server

ssh zabbix 'sudo systemctl status zabbix-server | head -3'

## stdout:

● zabbix-server.service - Zabbix Server
     Loaded: loaded (/lib/systemd/system/zabbix-server.service; enabled)
     Active: active (running)

## Проверка веб-интерфейса:

ssh zabbix 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://localhost/zabbix/'
# HTTP 200

## 4.5. Zabbix Agent на monitored хостах

ansible web_servers -m shell -a 'sudo systemctl status zabbix-agent | head -3'

## stdout:

web1 | CHANGED | rc=0 >>
● zabbix-agent.service - Zabbix Agent
     Active: active (running)

web2 | CHANGED | rc=0 >>
● zabbix-agent.service - Zabbix Agent
     Active: active (running)

## 4.6. OpenSearch Dashboards

ssh kibana 'sudo systemctl status opensearch-dashboards | head -3'

## stdout:

● opensearch-dashboards.service - "OpenSearch Dashboards"
     Loaded: loaded (/lib/systemd/system/opensearch-dashboards.service; enabled)
     Active: active (running)

## HTTP-проверка:

curl -s -o /dev/null -w "HTTP %{http_code}\n" http://153.51.189.20:5601
# HTTP 302 (редирект на /app/home — норма)

## 4.7. Nginx reverse proxy на compute-vm

sudo systemctl status nginx | head -3
cat /etc/nginx/sites-available/zabbix-proxy

## stdout:

● nginx.service - A high performance web server and a reverse proxy server
     Active: active (running)

server {
    listen 8080;
    server_name _;
    location /zabbix/ {
        proxy_pass http://10.99.1.22/zabbix/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}

## 5. Решения и компромиссы
## 5.1. Почему OpenSearch вместо Elasticsearch?
Причина: Elastic.co блокирует скачивание пакетов из России (HTTP 403). OpenSearch — это open-source форк Elasticsearch от AWS, полностью совместимый с API и доступный без ограничений.
Компромисс: Незначительные различия в UI, но для сбора логов Nginx разницы нет.

## 5.2. Почему Fluent Bit вместо Filebeat?
Причина: Filebeat тоже блокируется Elastic.co (HTTP 403 при скачивании .deb). Fluent Bit — лёгкая альтернатива от CNCF, доступная из собственного репозитория packages.fluentbit.io.
Компромисс: Fluent Bit легче Filebeat (~66 MB vs ~137 MB), потребляет меньше RAM, но имеет меньше готовых интеграций. Для сбора логов Nginx этого достаточно.

## 5.3. Почему reverse proxy на compute-vm для Zabbix?
Причина: Zabbix находится в private subnet (10.99.1.22) и недоступен из интернета напрямую. Security Group zabbix разрешает порт 80 из 0.0.0.0/0, но трафик из Windows-браузера не доходил (возможно, блокировка провайдером или особенности маршрутизации Yandex Cloud).
Решение: Установлен Nginx на compute-vm (51.250.92.102) как reverse proxy на порт 8080 → http://10.99.1.22/zabbix/.
Компромисс: Дополнительный узел с Nginx, но это также демонстрирует навык настройки reverse proxy.

## 5.4. Почему _type вызывал ошибку в OpenSearch?
Причина: Fluent Bit 5.x по умолчанию отправляет параметр _type, который OpenSearch 2.x не поддерживает (возвращает illegal_argument_exception).
Решение: Добавлен параметр Suppress_Type_Name On в OUTPUT-секции конфига Fluent Bit.

## 5.5. Почему парсер nginx не был зарегистрирован?
Причина: В конфиге Fluent Bit не был указан Parsers_File, а встроенного парсера nginx в Fluent Bit 5.x нет.
Решение: Создан файл /etc/fluent-bit/parsers.conf с regex-парсером для формата логов Nginx и подключён через Parsers_File /etc/fluent-bit/parsers.conf в секции [SERVICE].

## 5.6. Почему битый репозиторий Hashicorp?
Причина: На compute-vm был добавлен репозиторий apt.releases.hashicorp.com для Ubuntu Jammy, но пакетов для этого релиза там нет (404).
Решение: Удалён файл /etc/apt/sources.list.d/hashicorp.list, после чего apt update и установка nginx прошли успешно.

## 6. Структура репозитория

diplom/
├── README.md                  # Этот отчёт
├── ansible/
│   ├── inventory.ini          # Инвентарь Ansible
│   ├── ansible.cfg            # Конфиг Ansible
│   └── playbooks/
│       ├── install_nginx.yml
│       ├── install_zabbix_agent.yml
│       ├── install_zabbix_server.yml
│       ├── install_opensearch.yml
│       ├── install_opensearch_dashboards.yml
│       ├── install_fluent_bit.yml
│       ├── configure_fluent_bit.yml
│       └── install_zabbix_web.yml
└── docs/
    ├── architecture.png       # Схема архитектуры
    ├── zabbix_dashboard.png   # Скриншот Zabbix
    ├── opensearch_dashboard.png # Скриншот OpenSearch Dashboards
    └── indices.png            # Скриншот _cat/indices

## 7. Инструкция по развёртыванию

## 7.1. Предварительные требования
Yandex Cloud аккаунт с квотами
CLI yc настроен и авторизован
SSH-ключи сгенерированы
Ansible установлен на compute-vm

## 8. Скриншоты
<img width="1920" height="918" alt="2026-12-23_12-39-02" src="https://github.com/user-attachments/assets/ac4ea067-4adf-437e-b0e6-a49ffb32f28c" />

<img width="1920" height="918" alt="2026-12-23_12-40-40" src="https://github.com/user-attachments/assets/058e3c94-5118-45c1-af5c-687f25956a00" />

<img width="1353" height="263" alt="2026-12-23_12-44-48" src="https://github.com/user-attachments/assets/5abfe16a-4924-4848-a5f0-06c6724fa47a" />

<img width="1920" height="989" alt="2026-12-23_13-22-59" src="https://github.com/user-attachments/assets/2ddd4fca-c023-4fb8-adb7-6f7a4da700b7" />

<img width="1920" height="996" alt="2026-12-23_13-23-58" src="https://github.com/user-attachments/assets/f0c24608-2be4-4655-a8b1-122dfc7e4601" />

<img width="1920" height="926" alt="2026-12-23_13-24-46" src="https://github.com/user-attachments/assets/63ce18fc-fb40-422d-87f2-987cebacf60b" />

<img width="1443" height="598" alt="2026-12-23_13-38-13" src="https://github.com/user-attachments/assets/727d98cb-3bf7-42ee-8deb-886e8ab734f1" />

## 9. Соответствие требованиям задачи

<img width="739" height="425" alt="2026-12-23_16-50-54" src="https://github.com/user-attachments/assets/a7faef84-c932-4814-a9cc-8599f71116a6" />

## 10. Структура Terraform

## balancer.tf 
'''bash
resource "yandex_lb_target_group" "web" {
  name = "web-tg-v5"

  target {
    subnet_id = yandex_vpc_subnet.private.id
    address   = yandex_compute_instance.web["web1"].network_interface[0].ip_address
  }

  target {
    subnet_id = yandex_vpc_subnet.private_e.id
    address   = yandex_compute_instance.web["web2"].network_interface[0].ip_address
  }
}

resource "yandex_lb_network_load_balancer" "web" {
  name = "web-nlb-v5"
  type = "external"

  listener {
    name        = "http-listener"
    port        = 80
    protocol    = "tcp"
    target_port = 80
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.web.id

    healthcheck {
      name                = "tcp-check"
      interval            = 3
      timeout             = 2
      healthy_threshold   = 2
      unhealthy_threshold = 3

      tcp_options {
        port = 80
      }
    }
  }
}
'''
## compute.tf
'''bash
data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2204-lts"
  folder_id = "standard-images"
}

locals {
  zone = "ru-central1-d"
  vm_labels = {
    project = "diplom"
    owner   = "student"
  }
  # Формат метаданных ssh-keys для Yandex Cloud: "username:ssh-key"
  ssh_keys = "admin:${var.ssh_public_key}"
}

resource "yandex_compute_instance" "bastion" {
  name                      = "bastion"
  hostname                  = "bastion"
  zone                      = local.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 10
      type     = "network-hdd"
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.public.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.sg_bastion.id]
  }

  metadata = {
    ssh-keys           = local.ssh_keys
    serial-port-enable = "1"
  }

  scheduling_policy { preemptible = var.preemptible }
  labels            = local.vm_labels
}

resource "yandex_compute_instance" "web" {
  for_each = {
    web1 = {
      zone   = "ru-central1-d"
      subnet = yandex_vpc_subnet.private.id
    }
    web2 = {
      zone   = "ru-central1-e"
      subnet = yandex_vpc_subnet.private_e.id
    }
  }

  name                      = each.key
  hostname                  = each.key
  zone                      = each.value.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 10
      type     = "network-hdd"
    }
  }

  network_interface {
    subnet_id          = each.value.subnet
    nat                = false
    security_group_ids = [yandex_vpc_security_group.sg_web.id]
  }

  metadata = {
    ssh-keys           = local.ssh_keys
    serial-port-enable = "1"
  }

  scheduling_policy { preemptible = var.preemptible }
  labels            = local.vm_labels
}

resource "yandex_compute_instance" "zabbix" {
  name                      = "zabbix"
  hostname                  = "zabbix"
  zone                      = local.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = 4
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 15
      type     = "network-hdd"
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.public.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.sg_zabbix.id]
  }

  metadata = {
    ssh-keys           = local.ssh_keys
    serial-port-enable = "1"
  }

  scheduling_policy { preemptible = var.preemptible }
  labels            = local.vm_labels
}

resource "yandex_compute_instance" "elasticsearch" {
  name                      = "elasticsearch"
  hostname                  = "elasticsearch"
  zone                      = local.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = 4
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 20
      type     = "network-hdd"
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.private.id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.sg_elasticsearch.id]
  }

  metadata = {
    ssh-keys           = local.ssh_keys
    serial-port-enable = "1"
  }

  scheduling_policy { preemptible = var.preemptible }
  labels            = local.vm_labels
}

resource "yandex_compute_instance" "kibana" {
  name                      = "kibana"
  hostname                  = "kibana"
  zone                      = local.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores         = 2
    memory        = 4
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      size     = 15
      type     = "network-hdd"
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.public.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.sg_kibana.id]
  }

  metadata = {
    ssh-keys           = local.ssh_keys
    serial-port-enable = "1"
  }

  scheduling_policy { preemptible = var.preemptible }
  labels            = local.vm_labels
}
'''
## network.tf
'''bash
data "yandex_vpc_network" "default" {
  name = "default"
}

locals {
  vpc_id = data.yandex_vpc_network.default.id
}

resource "yandex_vpc_subnet" "public" {
  name           = "public-d-v5"
  zone           = "ru-central1-d"
  network_id     = local.vpc_id
  v4_cidr_blocks = ["10.99.1.0/24"]
}

resource "yandex_vpc_subnet" "private" {
  name           = "private-d-v5"
  zone           = "ru-central1-d"
  network_id     = local.vpc_id
  v4_cidr_blocks = ["10.99.2.0/24"]
  route_table_id = yandex_vpc_route_table.private_rt.id
}

resource "yandex_vpc_subnet" "private_e" {
  name           = "private-e-v5"
  zone           = "ru-central1-e"
  network_id     = local.vpc_id
  v4_cidr_blocks = ["10.99.3.0/24"]
  route_table_id = yandex_vpc_route_table.private_rt.id
}

resource "yandex_vpc_gateway" "nat" {
  name = "nat-gateway-v5"
}

resource "yandex_vpc_route_table" "private_rt" {
  name       = "private-rt-d-v5"
  network_id = local.vpc_id

  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}
user@compute-vm-2-2-20-hdd-1797412017420:~/diplom/terraform$ cat outputs.tf 
output "bastion_public_ip" {
  value = yandex_compute_instance.bastion.network_interface[0].nat_ip_address
}

output "zabbix_public_ip" {
  value = yandex_compute_instance.zabbix.network_interface[0].nat_ip_address
}

output "kibana_public_ip" {
  value = yandex_compute_instance.kibana.network_interface[0].nat_ip_address
}

output "web_internal_ips" {
  value = {
    web1 = yandex_compute_instance.web["web1"].network_interface[0].ip_address
    web2 = yandex_compute_instance.web["web2"].network_interface[0].ip_address
  }
}

output "nlb_public_ip" {
  value = yandex_lb_network_load_balancer.web.listener
}
'''
## security_groups.tf
''' bash
resource "yandex_vpc_security_group" "sg_bastion" {
  name       = "sg-bastion-v5"
  network_id = local.vpc_id

  ingress {
    description    = "SSH from internet"
    port           = 22
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description    = "Allow all outbound"
    from_port      = 0
    to_port        = 65535
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "sg_web" {
  name       = "sg-web-v5"
  network_id = local.vpc_id

  ingress {
    description    = "HTTP from NLB"
    port           = 80
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description       = "SSH from bastion"
    port              = 22
    protocol          = "TCP"
    security_group_id = yandex_vpc_security_group.sg_bastion.id
  }

  egress {
    description    = "Allow all outbound"
    from_port      = 0
    to_port        = 65535
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "sg_zabbix" {
  name       = "sg-zabbix-v5"
  network_id = local.vpc_id

  ingress {
    description    = "SSH from internet"
    port           = 22
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "Zabbix frontend"
    port           = 80
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description    = "Zabbix agent trapper"
    port           = 10051
    protocol       = "TCP"
    v4_cidr_blocks = ["10.99.0.0/16"]
  }

  egress {
    description    = "Allow all outbound"
    from_port      = 0
    to_port        = 65535
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "sg_elasticsearch" {
  name       = "sg-elasticsearch-v5"
  network_id = local.vpc_id

  ingress {
    description       = "SSH from bastion"
    port              = 22
    protocol          = "TCP"
    security_group_id = yandex_vpc_security_group.sg_bastion.id
  }

  ingress {
    description       = "ES from web"
    port              = 9200
    protocol          = "TCP"
    security_group_id = yandex_vpc_security_group.sg_web.id
  }

  ingress {
    description       = "ES from kibana"
    port              = 9200
    protocol          = "TCP"
    security_group_id = yandex_vpc_security_group.sg_kibana.id
  }

  egress {
    description    = "Allow all outbound"
    from_port      = 0
    to_port        = 65535
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "sg_kibana" {
  name       = "sg-kibana-v5"
  network_id = local.vpc_id

  ingress {
    description    = "Kibana UI"
    port           = 5601
    protocol       = "TCP"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description       = "SSH from bastion"
    port              = 22
    protocol          = "TCP"
    security_group_id = yandex_vpc_security_group.sg_bastion.id
  }

  egress {
    description    = "Allow all outbound"
    from_port      = 0
    to_port        = 65535
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
'''
## variables.tf
'''bash
variable "cloud_id" {
  description = "Yandex Cloud ID"
  type        = string
}

variable "folder_id" {
  description = "Yandex Cloud Folder ID"
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key for admin user"
  type        = string
}

variable "preemptible" {
  description = "Use preemptible instances"
  type        = bool
  default     = true
}

variable "default_zone" {
  description = "Default availability zone"
  type        = string
  default     = "ru-central1-d"
}
'''
zabbix_agent_sg.tf
'''bash
resource "yandex_vpc_security_group_rule" "zabbix_agent_web" {
  security_group_binding = "enp0tavvs9dvct8c8mia"
  description            = "Zabbix Agent from Zabbix Server"
  direction              = "INGRESS"
  ports                  = ["10050"]
  protocol               = "TCP"
  v4_cidr_blocks         = ["10.99.1.22/32"]
}
user@compute-vm-2-2-20-hdd-1797412017420:~/diplom/terraform$ cat versions.tf 
terraform {
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "~> 0.130"
    }
  }
  required_version = ">= 1.17.3"
}

provider "yandex" {
  service_account_key_file = file("./sa-key.json")
  cloud_id                 = var.cloud_id
  folder_id                = var.folder_id
  zone                     = var.default_zone
}
'''

## 11. Решение ansible

hosts.yml
'''bash
all:
  children:
    jump_hosts:
      hosts:
        bastion:
          ansible_host: 81.26.189.67
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma

    web_servers:
      hosts:
        web1:
          ansible_host: 10.99.2.22
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma
          ansible_ssh_common_args: '-o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentityFile=/home/user/.ssh/diploma ubuntu@81.26.189.67"'
        web2:
          ansible_host: 10.99.3.16
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma
          ansible_ssh_common_args: '-o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentityFile=/home/user/.ssh/diploma ubuntu@81.26.189.67"'

    monitoring:
      hosts:
        zabbix:
          ansible_host: 84.201.149.168
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma

    elk_stack:
      hosts:
        elasticsearch:
          ansible_host: 10.99.2.34
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma
          ansible_ssh_common_args: '-o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentityFile=/home/user/.ssh/diploma ubuntu@81.26.189.67"'
        kibana:
          ansible_host: 153.51.189.20
          ansible_user: ubuntu
          ansible_ssh_private_key_file: /home/user/.ssh/diploma
'''


## 11. Заключение

В ходе дипломного проекта была успешно развёрнута полноценная инфраструктура мониторинга и сбора логов в Yandex Cloud. Все компоненты работают стабильно:
✅ Zabbix собирает метрики с 3 хостов (web1, web2, bastion)
✅ Fluent Bit собирает логи Nginx с web1 и web2
✅ OpenSearch хранит логи в индексе nginx-logs
✅ OpenSearch Dashboards визуализирует логи через дашборд
✅ Ansible автоматизирует развёртывание всех компонентов
✅ Nginx reverse proxy обеспечивает доступ к Zabbix из интернета



