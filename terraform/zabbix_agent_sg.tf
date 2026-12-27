resource "yandex_vpc_security_group_rule" "zabbix_agent_web" {
  security_group_binding = yandex_vpc_security_group.sg_web.id
  description            = "Zabbix Agent from Zabbix Server"
  direction              = "INGRESS"
  ports                  = ["10050"]
  protocol               = "TCP"
  v4_cidr_blocks         = ["10.99.1.22/32"]
}
