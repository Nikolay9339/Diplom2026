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
