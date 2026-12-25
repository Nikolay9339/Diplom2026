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
### HTTP 200
ssh bastion 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://10.99.3.16/'
### HTTP 200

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

balancer.tf 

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

compute.tf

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

network.tf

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

security_groups.tf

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

variables.tf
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
---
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

configure_zabbix_frontend.yml 
---
- name: Configure Zabbix frontend manually (bypass web installer)
  hosts: zabbix
  become: yes
  gather_facts: no

  vars:
    db_name: "zabbix"
    db_user: "zabbix"
    db_password: "zabbix_password_diplom"
    zabbix_server_host: "127.0.0.1"
    zabbix_server_port: "10051"

  tasks:
    - name: Create Zabbix web configuration directory
      file:
        path: /etc/zabbix/web
        state: directory
        mode: '0755'

    - name: Create Zabbix frontend configuration file
      copy:
        dest: /etc/zabbix/web/zabbix.conf.php
        content: |
          <?php
          // Zabbix GUI configuration file.
          global $DB;

          $DB['TYPE']     = 'POSTGRESQL';
          $DB['SERVER']   = '{{ zabbix_server_host }}';
          $DB['PORT']     = '5432';
          $DB['DATABASE'] = '{{ db_name }}';
          $DB['USER']     = '{{ db_user }}';
          $DB['PASSWORD'] = '{{ db_password }}';

          // Schema name. Used for PostgreSQL.
          $DB['SCHEMA'] = '';

          // Used for TLS connection.
          $DB['ENCRYPTION'] = false;
          $DB['KEY_FILE'] = '';
          $DB['CERT_FILE'] = '';
          $DB['CA_FILE'] = '';
          $DB['VERIFY_HOST'] = false;
          $DB['CIPHER_LIST'] = '';

          // Vault configuration. Used for vault secrets.
          $DB['VAULT_URL'] = '';
          $DB['VAULT_DB_PATH'] = '';
          $DB['VAULT_TOKEN'] = '';
          $DB['VAULT_CERT_PATH'] = '';
          $DB['VAULT_KEY_PATH'] = '';

          $ZBX_SERVER = '{{ zabbix_server_host }}';
          $ZBX_SERVER_PORT = '{{ zabbix_server_port }}';
          $ZBX_SERVER_NAME = 'zabbix';

          $IMAGE_FORMAT_DEFAULT = IMAGE_FORMAT_PNG;

          // Uncomment this block only if you are using Elasticsearch.
          // Elasticsearch url (can be string if same url is used for all types).
          //$HISTORY['url'] = [
          //    'uint' => 'http://localhost:9200',
          //    'text' => 'http://localhost:9200'
          //];
          // Value types stored in Elasticsearch.
          //$HISTORY['types'] = ['uint', 'text'];

          // Used for SAML authentication.
          // Uncomment to override the default paths to SP private key, SP and IdP X.509 certificates, and to set extra settings.
          //$SSO['SP_KEY'] = 'conf/certs/sp.key';
          //$SSO['SP_CERT'] = 'conf/certs/sp.crt';
          //$SSO['IDP_CERT'] = 'conf/certs/idp.crt';
          //$SSO['SETTINGS'] = [];
        mode: '0644'
        owner: www-data
        group: www-data

    - name: Restart PHP-FPM to apply configuration
      service:
        name: php8.1-fpm
        state: restarted

    - name: Restart Nginx
      service:
        name: nginx
        state: restarted

    - name: Display login credentials
      debug:
        msg: |
          Zabbix frontend is now configured!
          
          Open your browser and go to: http://{{ ansible_host }}
          
          Login credentials:
          - Username: Admin
          - Password: zabbix

create_zabbix_conf.yml 
---
- name: Create Zabbix frontend configuration file
  hosts: zabbix
  become: yes
  gather_facts: no

  tasks:
    - name: Create /etc/zabbix directory
      file:
        path: /etc/zabbix
        state: directory
        mode: '0755'

    - name: Create zabbix.conf.php with correct DB credentials
      copy:
        dest: /etc/zabbix/zabbix.conf.php
        content: |
          <?php
          // Zabbix GUI configuration file.
          global $DB;

          $DB['TYPE']     = 'POSTGRESQL';
          $DB['SERVER']   = '127.0.0.1';
          $DB['PORT']     = '5432';
          $DB['DATABASE'] = 'zabbix';
          $DB['USER']     = 'zabbix';
          $DB['PASSWORD'] = 'zabbix_password_diplom';

          $DB['SCHEMA'] = '';
          $DB['ENCRYPTION'] = false;
          $DB['KEY_FILE'] = '';
          $DB['CERT_FILE'] = '';
          $DB['CA_FILE'] = '';
          $DB['VERIFY_HOST'] = false;
          $DB['CIPHER_LIST'] = '';

          $ZBX_SERVER      = '127.0.0.1';
          $ZBX_SERVER_PORT  = '10051';
          $ZBX_SERVER_NAME  = 'zabbix';

          $IMAGE_FORMAT_DEFAULT = IMAGE_FORMAT_PNG;
        mode: '0640'
        owner: root
        group: www-data

    - name: Restart PHP-FPM and Nginx
      service:
        name: "{{ item }}"
        state: restarted
      loop:
        - php8.1-fpm
        - nginx

install_elasticsearch.yml 
---
- name: Install OpenSearch (Elasticsearch alternative)
  hosts: elasticsearch
  become: yes
  gather_facts: yes

  vars:
    opensearch_version: "2.19.9"

  tasks:
    - name: Install prerequisites
      apt:
        name:
          - apt-transport-https
          - ca-certificates
          - curl
          - gnupg
          - wget
          - openjdk-11-jdk-headless
        state: present

    - name: Set vm.max_map_count for OpenSearch
      sysctl:
        name: vm.max_map_count
        value: '262144'
        state: present
        reload: yes

    - name: Import OpenSearch GPG key
      apt_key:
        url: https://artifacts.opensearch.org/publickeys/opensearch.pgp
        state: present

    - name: Add OpenSearch repository
      apt_repository:
        repo: "deb https://artifacts.opensearch.org/releases/bundle/opensearch/2.x/apt stable main"
        state: present

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install OpenSearch with admin password
      shell: |
        OPENSEARCH_INITIAL_ADMIN_PASSWORD='MyStrongP@ssw0rd!' apt-get install -y opensearch
      environment:
        OPENSEARCH_INITIAL_ADMIN_PASSWORD: 'MyStrongP@ssw0rd!'
      register: install_result
      failed_when: install_result.rc != 0

    - name: Configure OpenSearch heap size
      copy:
        dest: /etc/opensearch/jvm.options.d/heap.options
        content: |
          -Xms1g
          -Xmx1g
        mode: '0644'

    - name: Configure OpenSearch network settings
      lineinfile:
        path: /etc/opensearch/opensearch.yml
        regexp: "^#?{{ item.key }}:"
        line: "{{ item.key }}: {{ item.value }}"
      loop:
        - { key: "network.host", value: "0.0.0.0" }
        - { key: "http.port", value: "9200" }
        - { key: "cluster.name", value: "diplom-cluster" }
        - { key: "node.name", value: "opensearch-node" }
        - { key: "discovery.type", value: "single-node" }

    - name: Disable OpenSearch security plugin
      shell: |
        if [ -f /usr/share/opensearch/plugins/opensearch-security/tools/install_demo_configuration.sh ]; then
          echo "Security plugin exists"
        fi
        echo "plugins.security.disabled: true" >> /etc/opensearch/opensearch.yml
      ignore_errors: yes

    - name: Reload systemd
      systemd:
        daemon_reload: yes

    - name: Ensure OpenSearch is started and enabled
      service:
        name: opensearch
        state: started
        enabled: yes

    - name: Wait for OpenSearch to be ready
      uri:
        url: "http://localhost:9200"
        return_content: yes
        status_code: 200
        headers:
          Authorization: "Basic YWRtaW46TXlTdHJvbmdQQHNzdzByZCE="
      register: os_result
      until: os_result.status == 200
      retries: 30
      delay: 10

    - name: Display OpenSearch status
      debug:
        msg: "OpenSearch is running on port 9200"

install_filebeat.yml 
---
- name: Install Filebeat on web servers
  hosts: web_servers
  become: yes
  gather_facts: no

  vars:
    filebeat_version: "7.17.15"
    opensearch_host: "10.99.2.34"

  tasks:
    - name: Install prerequisites
      apt:
        name:
          - apt-transport-https
          - ca-certificates
          - curl
          - gnupg
          - wget
        state: present

    - name: Download Filebeat .deb package directly
      get_url:
        url: "https://artifacts.elastic.co/downloads/beats/filebeat/filebeat-{{ filebeat_version }}-amd64.deb"
        dest: "/tmp/filebeat-{{ filebeat_version }}-amd64.deb"
        mode: '0644'
        timeout: 60
      register: download_result
      retries: 5
      delay: 10
      until: download_result is success

    - name: Install Filebeat from .deb package
      apt:
        deb: "/tmp/filebeat-{{ filebeat_version }}-amd64.deb"
        state: present

    - name: Configure Filebeat to collect Nginx logs
      copy:
        dest: /etc/filebeat/filebeat.yml
        content: |
          filebeat.inputs:
          - type: log
            enabled: true
            paths:
              - /var/log/nginx/access.log
              - /var/log/nginx/error.log
            fields:
              log_type: nginx
              host: "{{ inventory_hostname }}"

          output.elasticsearch:
            hosts: ["{{ opensearch_host }}:9200"]
            index: "nginx-logs-%{+yyyy.MM.dd}"

          setup.template.name: "nginx"
          setup.template.pattern: "nginx-logs-*"
        mode: '0644'

    - name: Ensure Filebeat is started and enabled
      service:
        name: filebeat
        state: started
        enabled: yes

    - name: Wait for Filebeat to be ready
      wait_for:
        path: /var/lib/filebeat/registry
        timeout: 30
      ignore_errors: yes

install_kibana.yml 
---
- name: Install OpenSearch Dashboards
  hosts: kibana
  become: yes
  gather_facts: no

  vars:
    opensearch_host: "10.99.2.34"

  tasks:
    - name: Install prerequisites
      apt:
        name:
          - apt-transport-https
          - ca-certificates
          - curl
          - gnupg
          - wget
        state: present

    - name: Import OpenSearch GPG key
      apt_key:
        url: https://artifacts.opensearch.org/publickeys/opensearch.pgp
        state: present

    - name: Add OpenSearch Dashboards repository
      apt_repository:
        repo: "deb https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/2.x/apt stable main"
        state: present

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install OpenSearch Dashboards
      shell: |
        OPENSEARCH_INITIAL_ADMIN_PASSWORD='MyStrongP@ssw0rd!' apt-get install -y opensearch-dashboards
      environment:
        OPENSEARCH_INITIAL_ADMIN_PASSWORD: 'MyStrongP@ssw0rd!'

    - name: Configure OpenSearch Dashboards
      lineinfile:
        path: /etc/opensearch-dashboards/opensearch_dashboards.yml
        regexp: "^#?{{ item.key }}:"
        line: "{{ item.key }}: {{ item.value }}"
      loop:
        - { key: "server.host", value: '"0.0.0.0"' }
        - { key: "server.port", value: "5601" }
        - { key: "opensearch.hosts", value: '["http://{{ opensearch_host }}:9200"]' }
        - { key: "opensearch.username", value: "admin" }
        - { key: "opensearch.password", value: "MyStrongP@ssw0rd!" }
        - { key: "opensearch.ssl.verificationMode", value: "none" }

    - name: Ensure OpenSearch Dashboards is started and enabled
      service:
        name: opensearch-dashboards
        state: started
        enabled: yes

    - name: Wait for OpenSearch Dashboards to be ready (with auth)
      uri:
        url: "http://localhost:5601/api/status"
        return_content: yes
        status_code: 200
        user: "admin"
        password: "MyStrongP@ssw0rd!"
        force_basic_auth: yes
      register: osd_result
      until: osd_result.status == 200
      retries: 30
      delay: 10

    - name: Display OpenSearch Dashboards status
      debug:
        msg: "OpenSearch Dashboards is running on port 5601"

install_nginx.yml 
---
- name: Install and configure Nginx on web servers
  hosts: web_servers
  become: yes
  gather_facts: yes

  tasks:
    - name: Install Nginx
      apt:
        name: nginx
        state: present
        update_cache: yes

    - name: Create custom index.html with hostname
      copy:
        dest: /var/www/html/index.html
        content: |
          <!DOCTYPE html>
          <html>
          <head>
              <title>Diplom Project</title>
          </head>
          <body>
              <h1 style="color: green; text-align: center;">
                  Hello from {{ ansible_hostname }}!
              </h1>
              <p style="text-align: center;">Internal IP: {{ ansible_default_ipv4.address }}</p>
          </body>
          </html>
        mode: '0644'

    - name: Ensure Nginx is started and enabled
      service:
        name: nginx
        state: started
        enabled: yes

install_zabbix.yml 
---
- name: Install and configure Zabbix Server (Ubuntu Repo)
  hosts: zabbix
  become: yes
  gather_facts: yes

  vars:
    db_name: "zabbix"
    db_user: "zabbix"
    db_password: "zabbix_password_diplom"

  tasks:
    - name: Enable universe repository
      shell: add-apt-repository -y universe

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install Zabbix, PostgreSQL, Nginx and required Python libraries
      apt:
        name:
          - zabbix-server-pgsql
          - zabbix-frontend-php
          - php8.1-pgsql
          - php8.1-fpm
          - zabbix-agent
          - postgresql
          - postgresql-contrib
          - python3-psycopg2
          - nginx
        state: present

    - name: Stop and disable Apache2 if it exists (common port 80 conflict)
      service:
        name: apache2
        state: stopped
        enabled: no
      ignore_errors: yes

    - name: Force kill ANY process holding port 80
      shell: fuser -k 80/tcp || true
      ignore_errors: yes

    - name: Ensure PostgreSQL is started and enabled
      service:
        name: postgresql
        state: started
        enabled: yes

    - name: Create Zabbix PostgreSQL database
      become_user: postgres
      postgresql_db:
        name: "{{ db_name }}"
        state: present

    - name: Create Zabbix PostgreSQL user
      become_user: postgres
      postgresql_user:
        name: "{{ db_user }}"
        password: "{{ db_password }}"
        state: present

    - name: Grant all privileges on database to Zabbix user
      become_user: postgres
      postgresql_privs:
        db: "{{ db_name }}"
        role: "{{ db_user }}"
        privs: ALL
        type: database

    - name: Import initial Zabbix schema and data
      become_user: postgres
      shell: |
        zcat /usr/share/zabbix-server-pgsql/schema.sql.gz | psql -d {{ db_name }}
        zcat /usr/share/zabbix-server-pgsql/images.sql.gz | psql -d {{ db_name }}
        zcat /usr/share/zabbix-server-pgsql/data.sql.gz | psql -d {{ db_name }}
      args:
        creates: /var/lib/postgresql/zabbix_schema_imported.flag

    - name: Create flag file to prevent re-import
      file:
        path: /var/lib/postgresql/zabbix_schema_imported.flag
        state: touch
        owner: postgres
        group: postgres

    - name: Configure Zabbix server database connection
      lineinfile:
        path: /etc/zabbix/zabbix_server.conf
        regexp: "^{{ item.key }}="
        line: "{{ item.key }}={{ item.value }}"
      loop:
        - { key: "DBPassword", value: "{{ db_password }}" }
        - { key: "DBUser", value: "{{ db_user }}" }

    - name: Ensure /etc/nginx/conf.d directory exists
      file:
        path: /etc/nginx/conf.d
        state: directory
        mode: '0755'

    - name: Create Nginx configuration for Zabbix frontend
      copy:
        dest: /etc/nginx/conf.d/zabbix.conf
        content: |
          server {
              listen 80;
              server_name _;
              root /usr/share/zabbix;
              
              index index.php;

              location = /favicon.ico {
                  log_not_found off;
              }

              location / {
                  try_files $uri $uri/ =404;
              }

              location ~ ^/(api|conf|include)/ {
                  deny all;
              }

              location ~ \.php$ {
                  include snippets/fastcgi-php.conf;
                  fastcgi_pass unix:/run/php/php8.1-fpm.sock;
              }
          }

    - name: Remove ALL default Nginx sites to guarantee no port 80 conflict
      shell: rm -f /etc/nginx/sites-enabled/*

    - name: Ensure PHP-FPM is started FIRST
      service:
        name: php8.1-fpm
        state: started
        enabled: yes

    - name: Start Nginx
      service:
        name: nginx
        state: started
        enabled: yes

    - name: Ensure Zabbix server and agent are started and enabled
      service:
        name: "{{ item }}"
        state: started
        enabled: yes
      loop:
        - zabbix-server
        - zabbix-agent

install_zabbix_agent.yml 
---
- name: Install Zabbix Agent on web servers
  hosts: web_servers
  become: yes
  gather_facts: no

  vars:
    zabbix_server_ip: "153.51.177.249"

  tasks:
    - name: Enable universe repository
      shell: add-apt-repository -y universe

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install Zabbix Agent from Ubuntu repo
      apt:
        name:
          - zabbix-agent
        state: present

    - name: Configure Zabbix Agent to send data to Zabbix Server
      lineinfile:
        path: /etc/zabbix/zabbix_agentd.conf
        regexp: "^{{ item.key }}="
        line: "{{ item.key }}={{ item.value }}"
      loop:
        - { key: "Server", value: "{{ zabbix_server_ip }}" }
        - { key: "ServerActive", value: "{{ zabbix_server_ip }}" }
        - { key: "Hostname", value: "{{ inventory_hostname }}" }

    - name: Ensure Zabbix Agent is started and enabled
      service:
        name: zabbix-agent
        state: restarted
        enabled: yes
 
      
setup_all.yml 
---
- name: Basic server setup for all nodes
  hosts: all
  become: yes
  gather_facts: yes
  
  tasks:
    - name: Update apt cache
      apt:
        update_cache: yes
        cache_valid_time: 3600

    - name: Install basic packages
      apt:
        name:
          - vim
          - curl
          - wget
          - htop
          - net-tools
          - jq
          - apt-transport-https
          - ca-certificates
        state: present

    - name: Disable swap temporarily
      command: swapoff -a
      when: ansible_swaptotal_mb > 0
      ignore_errors: yes

    - name: Disable swap permanently
      lineinfile:
        path: /etc/fstab
        regexp: '.*swap.*'
        state: absent

    - name: Set timezone to UTC
      timezone:
        name: UTC

    - name: Ensure NTP is running
      service:
        name: systemd-timesyncd
        state: started
        enabled: yes


## 11. Заключение

В ходе дипломного проекта была успешно развёрнута полноценная инфраструктура мониторинга и сбора логов в Yandex Cloud. Все компоненты работают стабильно:
✅ Zabbix собирает метрики с 3 хостов (web1, web2, bastion)
✅ Fluent Bit собирает логи Nginx с web1 и web2
✅ OpenSearch хранит логи в индексе nginx-logs
✅ OpenSearch Dashboards визуализирует логи через дашборд
✅ Ansible автоматизирует развёртывание всех компонентов
✅ Nginx reverse proxy обеспечивает доступ к Zabbix из интернета



