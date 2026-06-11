output "vm_id" {
  description = "ID созданной ВМ"
  value       = proxmox_virtual_environment_vm.ubuntu_vm.vm_id
}

output "vm_name" {
  description = "Имя созданной ВМ"
  value       = proxmox_virtual_environment_vm.ubuntu_vm.name
}

output "vm_ip" {
  description = "IP-адрес ВМ (может быть пустым до запуска)"
  value       = try(proxmox_virtual_environment_vm.ubuntu_vm.ipv4_addresses[1][0], "ожидание DHCP...")
}
