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
