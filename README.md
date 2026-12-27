# 🏗️ Дипломный проект: Отказоустойчивая инфраструктура мониторинга и сбора логов в Yandex Cloud

**Студент:** [Захарян Николай Артурович]  
**Дата:** 27.12.2026  

---

## 📋 Содержание

1. [Описание задачи](#1-описание-задачи)
2. [Архитектура инфраструктуры](#2-архитектура-инфраструктуры)
3. [Список ресурсов и доступы](#3-список-ресурсов-и-доступы)
4. [Полный код Terraform](#4-полный-код-terraform)
5. [Полный код Ansible](#5-полный-код-ansible)
6. [Подтверждение работы компонентов](#6-подтверждение-работы-компонентов)
7. [Решения и компромиссы](#7-решения-и-компромиссы)
8. [Структура репозитория](#8-структура-репозитория)
9. [Инструкция по развёртыванию](#9-инструкция-по-развёртыванию)
10. [Скриншоты](#10-скриншоты)
11. [Соответствие требованиям задачи](#11-соответствие-требованиям-задачи)
12. [Заключение](#12-заключение)

---

## 1. Описание задачи

Реализовать отказоустойчивую инфраструктуру в Yandex Cloud, включающую:
- ✅ **Веб-серверы** с балансировкой нагрузки через Network Load Balancer (NLB)
- ✅ **Систему мониторинга метрик** (Zabbix Server + Zabbix Agent)
- ✅ **Систему сбора и анализа логов** (OpenSearch + Fluent Bit + OpenSearch Dashboards)
- ✅ **Автоматизацию развёртывания** (Terraform + Ansible)
- ✅ **Безопасную сетевую архитектуру** (Bastion host, private subnets, NAT Gateway, Security Groups)
- ✅ **Отказоустойчивость** через размещение в двух зонах доступности (ru-central1-d, ru-central1-e)

---

## 2. Архитектура инфраструктуры

<img width="213" height="310" alt="Безымянный" src="https://github.com/user-attachments/assets/4b2c19ef-4cbb-479c-b9b5-565b923a6e46" />

### Сетевая топология

<img width="298" height="251" alt="Безымянный2" src="https://github.com/user-attachments/assets/32f801a2-3fdb-4ad6-a2ab-8318545d1e37" />


---

## 3. Список ресурсов и доступы

### 3.1. Веб-ресурсы (доступны из браузера)

| Ресурс | URL | Назначение |
|--------|-----|------------|
| **Zabbix Web UI** | http://51.250.92.102:8080/zabbix/ | Мониторинг метрик (через reverse proxy) |
| **OpenSearch Dashboards** | http://153.51.189.20:5601 | Визуализация логов Nginx |
| **NLB (балансировщик)** | http://51.250.92.103/ | Балансировка между web1 и web2 |

**Учётные данные Zabbix:**
- Username: `Admin`
- Password: `zabbix`

### 3.2. Внутренние ресурсы (доступ через Bastion)

| Ресурс | IP | Зона | Назначение |
|--------|-----|------|------------|
| **web1** | 10.99.2.22 | ru-central1-d | Nginx + Fluent Bit |
| **web2** | 10.99.3.16 | ru-central1-e | Nginx + Fluent Bit |
| **elasticsearch** | 10.99.2.34 | ru-central1-d | OpenSearch 2.x (хранилище логов) |
| **zabbix** | 10.99.1.22 | ru-central1-d | Zabbix Server + PostgreSQL |

---

## 4. Полный код Terraform

### 4.1. `terraform/versions.tf`

```hcl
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
```
## 4.2. terraform/variables.tf

```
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
```

## 4.3. terraform/network.tf

```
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
```

## 4.4. terraform/security_groups.tf

```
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
```

## 4.5. terraform/zabbix_agent_sg.tf

```
resource "yandex_vpc_security_group_rule" "zabbix_agent_web" {
  security_group_binding = "enp0tavvs9dvct8c8mia"
  description            = "Zabbix Agent from Zabbix Server"
  direction              = "INGRESS"
  ports                  = ["10050"]
  protocol               = "TCP"
  v4_cidr_blocks         = ["10.99.1.22/32"]
}
```

## 4.6. terraform/compute.tf

```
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
```

## 4.7. terraform/balancer.tf

```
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
```

## 4.8. terraform/outputs.tf

```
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
```

### 5. Полный код Ansible
## 5.1. ansible/inventory.ini

```
[all:vars]
ansible_user=admin
ansible_ssh_private_key_file=~/.ssh/id_rsa
ansible_python_interpreter=/usr/bin/python3

[bastion]
bastion ansible_host=<BASTION_PUBLIC_IP>

[web_servers]
web1 ansible_host=10.99.2.22
web2 ansible_host=10.99.3.16

[zabbix_server]
zabbix ansible_host=10.99.1.22

[elk]
elasticsearch ansible_host=10.99.2.34
kibana ansible_host=<KIBANA_PUBLIC_IP>

[compute]
compute_vm ansible_host=<COMPUTE_PUBLIC_IP>

[monitored:children]
web_servers
bastion
zabbix_server
elk
```

## 5.2. ansible/ansible.cfg

```
[defaults]
inventory = ./inventory.ini
host_key_checking = False
retry_files_enabled = False
stdout_callback = yaml
timeout = 30

[ssh_connection]
ssh_args = -o ControlMaster=auto -o ControlPersist=60s -o StrictHostKeyChecking=no
pipelining = True
```

## 5.3. ansible/playbooks/01_install_nginx.yml

```
---
- name: Install Nginx on web servers
  hosts: web_servers
  become: yes
  gather_facts: no

  tasks:
    - name: Update apt cache
      apt:
        update_cache: yes
        cache_valid_time: 3600

    - name: Install Nginx
      apt:
        name: nginx
        state: present

    - name: Enable and start Nginx
      service:
        name: nginx
        state: started
        enabled: yes

    - name: Create default index page
      copy:
        dest: /var/www/html/index.html
        content: |
          <html>
          <head><title>Web Server</title></head>
          <body>
            <h1>Welcome to {{ inventory_hostname }}</h1>
            <p>Deployed with Ansible</p>
          </body>
          </html>
        mode: '0644'
```

## 5.4. ansible/playbooks/02_install_zabbix_agent.yml

```
---
- name: Install Zabbix Agent on monitored hosts
  hosts: monitored
  become: yes
  gather_facts: no

  vars:
    zabbix_server_ip: "10.99.1.22"

  tasks:
    - name: Add Zabbix repository
      apt:
        deb: https://repo.zabbix.com/zabbix/6.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_6.0-4+ubuntu22.04_all.deb
        state: present

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install Zabbix Agent
      apt:
        name: zabbix-agent
        state: present

    - name: Configure Zabbix Agent
      lineinfile:
        path: /etc/zabbix/zabbix_agentd.conf
        regexp: '^Server='
        line: "Server={{ zabbix_server_ip }}"

    - name: Configure Zabbix Agent ServerActive
      lineinfile:
        path: /etc/zabbix/zabbix_agentd.conf
        regexp: '^ServerActive='
        line: "ServerActive={{ zabbix_server_ip }}"

    - name: Configure Zabbix Agent Hostname
      lineinfile:
        path: /etc/zabbix/zabbix_agentd.conf
        regexp: '^Hostname='
        line: "Hostname={{ inventory_hostname }}"

    - name: Enable and start Zabbix Agent
      service:
        name: zabbix-agent
        state: started
        enabled: yes
```

## 5.5. ansible/playbooks/03_install_zabbix_server.yml

```
---
- name: Install Zabbix Server
  hosts: zabbix_server
  become: yes
  gather_facts: no

  tasks:
    - name: Add Zabbix repository
      apt:
        deb: https://repo.zabbix.com/zabbix/6.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_6.0-4+ubuntu22.04_all.deb
        state: present

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install Zabbix Server, frontend and dependencies
      apt:
        name:
          - zabbix-server-pgsql
          - zabbix-frontend-php
          - zabbix-nginx-conf
          - zabbix-sql-scripts
          - php8.1-pgsql
          - nginx
          - php-fpm
        state: present

    - name: Install PostgreSQL
      apt:
        name: postgresql
        state: present

    - name: Start PostgreSQL
      service:
        name: postgresql
        state: started
        enabled: yes

    - name: Create Zabbix database user
      become_user: postgres
      postgresql_user:
        name: zabbix
        password: zabbix
        db: zabbix
        priv: ALL

    - name: Create Zabbix database
      become_user: postgres
      postgresql_db:
        name: zabbix
        owner: zabbix

    - name: Import initial schema
      become_user: postgres
      command: zcat /usr/share/zabbix-sql-scripts/postgresql/server.sql.gz | psql -U zabbix -d zabbix
      args:
        creates: /tmp/schema_imported

    - name: Mark schema as imported
      file:
        path: /tmp/schema_imported
        state: touch

    - name: Configure Zabbix Server database
      lineinfile:
        path: /etc/zabbix/zabbix_server.conf
        regexp: '^DBPassword='
        line: "DBPassword=zabbix"

    - name: Configure Nginx for Zabbix
      copy:
        dest: /etc/nginx/conf.d/zabbix.conf
        content: |
          server {
              listen 80;
              server_name _;
              root /usr/share/zabbix;
              index index.php;

              location ~ \.php$ {
                  include snippets/fastcgi-php.conf;
                  fastcgi_pass unix:/run/php/php8.1-fpm.sock;
              }
          }
        mode: '0644'

    - name: Enable and start Zabbix Server
      service:
        name: zabbix-server
        state: started
        enabled: yes

    - name: Enable and start Nginx
      service:
        name: nginx
        state: restarted
        enabled: yes

    - name: Enable and start PHP-FPM
      service:
        name: php8.1-fpm
        state: started
        enabled: yes
```

## 5.6. ansible/playbooks/04_install_opensearch.yml

```
- name: Install OpenSearch
  hosts: elasticsearch
  become: yes
  gather_facts: no

  tasks:
    - name: Install dependencies
      apt:
        name:
          - apt-transport-https
          - gnupg2
          - curl
        state: present

    - name: Add OpenSearch GPG key
      apt_key:
        url: https://artifacts.opensearch.org/publickeys/opensearch.pgp
        state: present

    - name: Add OpenSearch repository
      apt_repository:
        repo: "deb https://artifacts.opensearch.org/releases/bundle/opensearch/2.x/apt stable main"
        state: present

    - name: Configure OpenSearch for single-node
      copy:
        dest: /etc/opensearch/opensearch.yml
        content: |
          cluster.name: diplom-cluster
          node.name: node-1
          network.host: 0.0.0.0
          http.port: 9200
          discovery.type: single-node
          plugins.security.disabled: true
          bootstrap.memory_lock: false
        mode: '0644'

    - name: Update OpenSearch JVM options
      lineinfile:
        path: /etc/opensearch/jvm.options.d/jvm.options
        regexp: '^-Xms'
        line: "-Xms1g"

    - name: Update OpenSearch JVM options max
      lineinfile:
        path: /etc/opensearch/jvm.options.d/jvm.options
        regexp: '^-Xmx'
        line: "-Xmx1g"

    - name: Install OpenSearch
      apt:
        name: opensearch
        state: present

    - name: Enable and start OpenSearch
      service:
        name: opensearch
        state: started
        enabled: yes

    - name: Wait for OpenSearch to start
      uri:
        url: http://localhost:9200
        status_code: 200
      register: opensearch_status
      until: opensearch_status.status == 200
      retries: 30
      delay: 10
```

## 5.7. ansible/playbooks/05_install_opensearch_dashboards.yml

```
- name: Install OpenSearch Dashboards
  hosts: kibana
  become: yes
  gather_facts: no

  tasks:
    - name: Install dependencies
      apt:
        name:
          - apt-transport-https
          - gnupg2
          - curl
        state: present

    - name: Add OpenSearch GPG key
      apt_key:
        url: https://artifacts.opensearch.org/publickeys/opensearch.pgp
        state: present

    - name: Add OpenSearch Dashboards repository
      apt_repository:
        repo: "deb https://artifacts.opensearch.org/releases/bundle/opensearch-dashboards/2.x/apt stable main"
        state: present

    - name: Install OpenSearch Dashboards
      apt:
        name: opensearch-dashboards
        state: present

    - name: Configure OpenSearch Dashboards
      copy:
        dest: /etc/opensearch-dashboards/opensearch_dashboards.yml
        content: |
          server.host: "0.0.0.0"
          server.port: 5601
          opensearch.hosts: ["http://10.99.2.34:9200"]
          opensearch.ssl.verificationMode: none
          opensearch.username: ""
          opensearch.password: ""
        mode: '0644'

    - name: Enable and start OpenSearch Dashboards
      service:
        name: opensearch-dashboards
        state: started
        enabled: yes

    - name: Wait for Dashboards to start
      uri:
        url: http://localhost:5601
        status_code:
          - 200
          - 302
      register: dashboards_status
      until: dashboards_status.status in [200, 302]
      retries: 30
      delay: 10
```

## 5.8. ansible/playbooks/06_install_fluent_bit.yml

```
---
- name: Install Fluent Bit
  hosts: web_servers
  become: yes
  gather_facts: no

  tasks:
    - name: Install dependencies
      apt:
        name:
          - apt-transport-https
          - gnupg2
          - curl
        state: present

    - name: Add Fluent Bit GPG key
      apt_key:
        url: https://packages.fluentbit.io/fluentbit.key
        state: present

    - name: Add Fluent Bit repository
      apt_repository:
        repo: "deb https://packages.fluentbit.io/ubuntu/jammy jammy main"
        state: present

    - name: Install Fluent Bit
      apt:
        name: fluent-bit
        state: present
        update_cache: yes
```

## 5.9. ansible/playbooks/07_configure_fluent_bit.yml

```
---
- name: Configure Fluent Bit
  hosts: web_servers
  become: yes
  gather_facts: no

  vars:
    opensearch_host: "10.99.2.34"

  tasks:
    - name: Create parsers.conf
      copy:
        dest: /etc/fluent-bit/parsers.conf
        content: |
          [PARSER]
              Name nginx
              Format regex
              Regex ^(?<remote>[^ ]*) - (?<user>[^ ]*) \[(?<time>[^\]]*)\] "(?<method>\S+)(?: +(?<path>[^ ]*?)(?: +\S*)?)?" (?<code>[^ ]*) (?<size>[^ ]*)(?: "(?<referer>[^\"]*)" "(?<agent>[^\"]*)")?$
              Time_Key time
              Time_Format %d/%b/%Y:%H:%M:%S %z
        mode: '0644'

    - name: Configure Fluent Bit
      copy:
        dest: /etc/fluent-bit/fluent-bit.conf
        content: |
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
              Host {{ opensearch_host }}
              Port 9200
              Index nginx-logs
              Generate_ID On
              Suppress_Type_Name On
        mode: '0644'

    - name: Enable and start Fluent Bit
      service:
        name: fluent-bit
        state: started
        enabled: yes
```

## 5.10. ansible/playbooks/08_install_zabbix_proxy.yml

```
---
- name: Install Nginx reverse proxy for Zabbix on compute-vm
  hosts: compute_vm
  become: yes
  gather_facts: no

  vars:
    zabbix_private_ip: "10.99.1.22"

  tasks:
    - name: Remove broken Hashicorp repository
      file:
        path: /etc/apt/sources.list.d/hashicorp.list
        state: absent

    - name: Update apt cache
      apt:
        update_cache: yes

    - name: Install Nginx
      apt:
        name: nginx
        state: present

    - name: Remove default Nginx site
      file:
        path: /etc/nginx/sites-enabled/default
        state: absent

    - name: Configure Nginx reverse proxy for Zabbix
      copy:
        dest: /etc/nginx/sites-available/zabbix-proxy
        content: |
          server {
              listen 8080;
              server_name _;

              location /zabbix/ {
                  proxy_pass http://{{ zabbix_private_ip }}/zabbix/;
                  proxy_set_header Host $host;
                  proxy_set_header X-Real-IP $remote_addr;
                  proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                  proxy_set_header X-Forwarded-Proto $scheme;
              }
          }
        mode: '0644'

    - name: Enable Zabbix proxy site
      file:
        src: /etc/nginx/sites-available/zabbix-proxy
        dest: /etc/nginx/sites-enabled/zabbix-proxy
        state: link

    - name: Enable and start Nginx
      service:
        name: nginx
        state: started
        enabled: yes
```

### 6. Подтверждение работы компонентов
## 6.1. Nginx на web1 и web2

ansible web_servers -m shell -a 'sudo systemctl status nginx | head -3'

## stdout:

web1 | CHANGED | rc=0 >>
● nginx.service - A high performance web server and a reverse proxy server
     Active: active (running)

web2 | CHANGED | rc=0 >>
● nginx.service - A high performance web server and a reverse proxy server
     Active: active (running)

## Проверка через NLB:

ssh bastion 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://10.99.2.22/'
### HTTP 200
ssh bastion 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://10.99.3.16/'
### HTTP 200

## 6.2. Fluent Bit (сбор логов)

ansible web_servers -m shell -a 'sudo systemctl status fluent-bit | head -3'

### stdout:

web1 | CHANGED | rc=0 >>
● fluent-bit.service - Fluent Bit
     Active: active (running)

web2 | CHANGED | rc=0 >>
● fluent-bit.service - Fluent Bit
     Active: active (running)

## 6.3. OpenSearch (хранилище логов)

ssh elasticsearch 'curl -s http://localhost:9200/_cat/indices?v'

### stdout:

health status index                        uuid                   pri rep docs.count store.size
green  open   nginx-logs                   AGt--1e6SKqJPZg1hFBCyg   1   1         31      8.6kb
green  open   .plugins-ml-config           U_hq86UnR_a4ZMN_XvcjAQ   1   0          1      4kb
green  open   .opensearch-observability    5iTpzjDwQMW62zso_Yvedw   1   0          0    208b
green  open   .ql-datasources              s9p9Y_nSQsCWxibo58Vc2Q   1   0          0    208b
green  open   top_queries-2026.12.23-19106 Dsbp9YfIQOWzKxYxzbQ9-w   1   0         30     72.5kb
green  open   .kibana_1                    PvebZSinTAuq2BdDv3Zl5Q   1   0          1    5.3kb

## Подсчёт документов в индексе логов:

ssh elasticsearch 'curl -s http://localhost:9200/nginx-logs/_count | jq .count'
### 31

## 6.4. Zabbix Server

ssh zabbix 'sudo systemctl status zabbix-server | head -3'

### stdout:

● zabbix-server.service - Zabbix Server
     Loaded: loaded (/lib/systemd/system/zabbix-server.service; enabled)
     Active: active (running)

## Проверка веб-интерфейса:

ssh zabbix 'curl -s -o /dev/null -w "HTTP %{http_code}\n" http://localhost/zabbix/'
### HTTP 200

## 6.5. Zabbix Agent monitored на хостах

ansible web_servers -m shell -a 'sudo systemctl status zabbix-agent | head -3'

## stdout:

web1 | CHANGED | rc=0 >>
● zabbix-agent.service - Zabbix Agent
     Active: active (running)

web2 | CHANGED | rc=0 >>
● zabbix-agent.service - Zabbix Agent
     Active: active (running)

## 6.6. OpenSearch Dashboards

ssh kibana 'sudo systemctl status opensearch-dashboards | head -3'

## stdout:

● opensearch-dashboards.service - "OpenSearch Dashboards"
     Loaded: loaded (/lib/systemd/system/opensearch-dashboards.service; enabled)
     Active: active (running)

## HTTP-проверка:

curl -s -o /dev/null -w "HTTP %{http_code}\n" http://<KIBANA_PUBLIC_IP>:5601
### HTTP 302 (редирект на /app/home — норма)

## 6.7. Nginx reverse proxy на compute-vm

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

## 7. Решения и компромиссы
## 7.1. Почему OpenSearch вместо Elasticsearch?
Причина: Elastic.co блокирует скачивание пакетов из России (HTTP 403 Forbidden). OpenSearch — open-source форк Elasticsearch от AWS, полностью совместимый с API и доступный без ограничений.
Компромисс: Незначительные различия в UI, но для сбора логов Nginx разницы нет. API полностью совместим.
## 7.2. Почему Fluent Bit вместо Filebeat?
Причина: Filebeat тоже блокируется Elastic.co (HTTP 403 при скачивании .deb). Fluent Bit — лёгкая альтернатива от CNCF, доступная из собственного репозитория packages.fluentbit.io.
Компромисс: Fluent Bit легче Filebeat (~66 MB vs ~137 MB), потребляет меньше RAM, но имеет меньше готовых интеграций. Для сбора логов Nginx этого достаточно.
## 7.3. Почему Network Load Balancer?
Причина: NLB работает на L4 (TCP), обеспечивает высокую производительность и низкую задержку. В отличие от ALB (L7), NLB не анализирует HTTP-заголовки, что делает его быстрее.
Компромисс: Нет балансировки на уровне HTTP (например, по URL), но для статичного контента Nginx это не критично.
## 7.4. Почему preemptible инстансы?
Причина: Снижение стоимости на ~80% по сравнению с обычными инстансами. Для учебного проекта это оптимальный выбор.
Компромисс: Инстансы могут быть остановлены облаком с уведомлением за 60 секунд. Для production-окружения это неприемлемо, но для диплома — допустимо.
## 7.5. Почему core_fraction = 20%?
Причина: Гарантированная доля vCPU 20% снижает стоимость инстанса. Для веб-серверов с низкой нагрузкой этого достаточно.
Компромисс: При пиковой нагрузке производительность может снижаться. Для production рекомендуется 100%.
## 7.6. Почему две зоны доступности?
Причина: web1 размещён в ru-central1-d, web2 — в ru-central1-e. Это обеспечивает отказоустойчивость: при отказе одной зоны второй веб-сервер продолжит работать.
Компромисс: Увеличение стоимости (два инстанса вместо одного), но для диплома это демонстрирует знание принципов HA.
## 7.7. Почему NAT Gateway для private подсетей?
Причина: Private инстансы (web1, web2, elasticsearch) не имеют публичного IP. NAT Gateway обеспечивает им выход в интернет для:
Обновления пакетов (apt update)
Скачивания репозиториев (Fluent Bit, OpenSearch)
Синхронизации времени (NTP)
Компромисс: Дополнительная стоимость NAT Gateway (~1.5 руб/час), но это стандартная практика для private подсетей.
## 7.8. Почему reverse proxy на compute-vm для Zabbix?
Причина: Zabbix имеет публичный IP, но трафик из Windows-браузера не доходил напрямую (возможно, блокировка провайдером или особенности маршрутизации Yandex Cloud). Решение: Nginx reverse proxy на compute-vm (порт 8080 → zabbix:80).
Компромисс: Дополнительный узел с Nginx, но это также демонстрирует навык настройки reverse proxy.
## 7.9. Почему _type вызывал ошибку в OpenSearch?
Причина: Fluent Bit 5.x по умолчанию отправляет параметр _type, который OpenSearch 2.x не поддерживает (возвращает illegal_argument_exception).
Решение: Добавлен параметр Suppress_Type_Name On в OUTPUT-секции конфига Fluent Bit.
## 7.10. Почему парсер nginx не был зарегистрирован?
Причина: В конфиге Fluent Bit не был указан Parsers_File, а встроенного парсера nginx в Fluent Bit 5.x нет.
Решение: Создан файл /etc/fluent-bit/parsers.conf с regex-парсером для формата логов Nginx и подключён через Parsers_File /etc/fluent-bit/parsers.conf в секции [SERVICE].
## 8. Структура репозитория

diplom/
├── README.md                          # Этот отчёт
├── .gitignore
├── terraform/
│   ├── versions.tf                    # Версии провайдеров
│   ├── variables.tf                   # Входные переменные
│   ├── network.tf                     # VPC, подсети, NAT Gateway, route table
│   ├── security_groups.tf             # Security Groups
│   ├── compute.tf                     # Виртуальные машины
│   ├── balancer.tf                    # Network Load Balancer
│   ├── outputs.tf                     # Выходные значения
│   ├── zabbix_agent_sg.tf             # Доп. правило SG для Zabbix Agent
│   └── sa-key.json                    # Service Account key (в .gitignore)
├── ansible/
│   ├── inventory.ini                  # Инвентарь Ansible
│   ├── ansible.cfg                    # Конфиг Ansible
│   └── playbooks/
│       ├── 01_install_nginx.yml
│       ├── 02_install_zabbix_agent.yml
│       ├── 03_install_zabbix_server.yml
│       ├── 04_install_opensearch.yml
│       ├── 05_install_opensearch_dashboards.yml
│       ├── 06_install_fluent_bit.yml
│       ├── 07_configure_fluent_bit.yml
│       └── 08_install_zabbix_proxy.yml
└── docs/
    ├── architecture.png               # Схема архитектуры
    ├── zabbix_dashboard.png           # Скриншот Zabbix
    ├── zabbix_hosts.png               # Скриншот Zabbix Hosts
    ├── opensearch_dashboard.png       # Скриншот OpenSearch Dashboards
    ├── opensearch_discover.png        # Скриншот Discover
    ├── indices.png                    # Скриншот _cat/indices
    └── yc_console.png                 # Скриншот Yandex Cloud Console

## 9. Инструкция по развёртыванию
## 9.1. Предварительные требования
Yandex Cloud аккаунт с квотами
CLI yc настроен и авторизован (yc init)
Service Account с ролью editor и ключом (sa-key.json)
SSH-ключи сгенерированы (~/.ssh/id_rsa)
Terraform >= 1.17.3 установлен
Ansible установлен на локальной машине
## 9.2. Развёртывание инфраструктуры (Terraform)

1. Клонировать репозиторий
git clone https://github.com/<ВАШ_ЛОГИН>/diplom.git
cd diplom/terraform

2. Создать sa-key.json (Service Account key)
Скачать из Yandex Cloud Console → Service Accounts → Create authorized key

3. Заполнить переменные
cat > terraform.tfvars << EOF
cloud_id       = "b1gXXXXXXXXXXXXXXXX"
folder_id      = "b1gYYYYYYYYYYYYYYYY"
ssh_public_key = "$(cat ~/.ssh/id_rsa.pub)"
preemptible    = true
default_zone   = "ru-central1-d"
EOF

4. Инициализация и применение
terraform init
terraform plan
terraform apply -auto-approve

5. Сохранить IP-адреса
terraform output > ../ansible/inventory.ini


## 9.3. Установка сервисов (Ansible)

cd ../ansible

# Обновить inventory.ini с реальными IP из terraform output
nano inventory.ini

Запустить все плейбуки по порядку
ansible-playbook playbooks/01_install_nginx.yml
ansible-playbook playbooks/02_install_zabbix_agent.yml
ansible-playbook playbooks/03_install_zabbix_server.yml
ansible-playbook playbooks/04_install_opensearch.yml
ansible-playbook playbooks/05_install_opensearch_dashboards.yml
ansible-playbook playbooks/06_install_fluent_bit.yml
ansible-playbook playbooks/07_configure_fluent_bit.yml
ansible-playbook playbooks/08_install_zabbix_proxy.yml

## 9.4. Проверка

### Все сервисы активны
ansible all -m shell -a 'systemctl is-active nginx zabbix-agent fluent-bit opensearch opensearch-dashboards zabbix-server 2>/dev/null'

### Логи поступают в OpenSearch
ssh elasticsearch 'curl -s http://localhost:9200/nginx-logs/_count | jq .count'
31

### Дашборд доступен
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://<KIBANA_PUBLIC_IP>:5601
HTTP 302

### Zabbix доступен через reverse proxy
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://<COMPUTE_PUBLIC_IP>:8080/zabbix/
HTTP 200

## Скрины

<img width="1443" height="598" alt="2026-12-23_13-38-13" src="https://github.com/user-attachments/assets/507c54d6-75ea-4ff5-8beb-5683b6cd7af4" />
<img width="1920" height="926" alt="2026-12-23_13-24-46" src="https://github.com/user-attachments/assets/37206cce-ca41-4396-86d9-d950942898bd" />
<img width="1920" height="996" alt="2026-12-23_13-23-58" src="https://github.com/user-attachments/assets/9e53e8e8-1b77-444e-96a0-36d23129f8bd" />
<img width="1920" height="989" alt="2026-12-23_13-22-59" src="https://github.com/user-attachments/assets/9c3112b4-deb1-4d20-bbf0-b3a41ba1c8d1" />
<img width="1353" height="263" alt="2026-12-23_12-44-48" src="https://github.com/user-attachments/assets/463c91f6-8996-4118-b50f-cb6581fc2b52" />
<img width="1920" height="918" alt="2026-12-23_12-40-40" src="https://github.com/user-attachments/assets/033e8a95-7249-4367-8d35-1f19b7c22824" />
<img width="1920" height="918" alt="2026-12-23_12-39-02" src="https://github.com/user-attachments/assets/419e7677-6a98-499c-819f-1b9cbf188b55" />

