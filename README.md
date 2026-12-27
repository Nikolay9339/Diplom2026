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
| **Elasticsearch Dashboards** | http://153.51.189.20:5601 | Визуализация логов Nginx |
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

## 4.1. terraform/versions.tf

## 4.2. terraform/variables.tf

## 4.3. terraform/network.tf

## 4.4. terraform/security_groups.tf

## 4.5. terraform/zabbix_agent_sg.tf

## 4.6. terraform/compute.tf

## 4.7. terraform/balancer.tf

## 4.8. terraform/outputs.tf


### 5. Полный код Ansible
## 5.1. ansible/inventory/hosts.ini

## 5.2. ansible/inventory/hosts.yml

## 5.3. ansible/ansible.cfg

## 5.4. ansible/playbooks/install_nginx.yml

## 5.5. ansible/playbooks/install_zabbix_agent.yml

## 5.6. ansible/playbooks/install_zabbix.yml

## 5.7. ansible/playbooks/install_elasticsearch.yml

## 5.8. ansible/playbooks/configure_zabbix_frontend.yml

## 5.9. ansible/playbooks/create_zabbix_conf.yml

## 5.10. ansible/playbooks/install_filebeat.yml

## 5.11. ansible/playbooks/install_kibana.yml

## 5.12. ansible/playbooks/setup_all.yml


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

