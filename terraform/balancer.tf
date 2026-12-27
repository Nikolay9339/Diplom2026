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
