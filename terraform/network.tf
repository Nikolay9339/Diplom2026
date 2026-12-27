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
