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
10. [Заключение](#10-заключение)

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

## 10. Заключение

В ходе дипломного проекта была успешно развёрнута полноценная инфраструктура мониторинга и сбора логов в Yandex Cloud. Все компоненты работают стабильно:
✅ Zabbix собирает метрики с 3 хостов (web1, web2, bastion)
✅ Fluent Bit собирает логи Nginx с web1 и web2
✅ OpenSearch хранит логи в индексе nginx-logs
✅ OpenSearch Dashboards визуализирует логи через дашборд
✅ Ansible автоматизирует развёртывание всех компонентов
✅ Nginx reverse proxy обеспечивает доступ к Zabbix из интернета



