terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.75.0"
    }
  }
}

provider "proxmox" {
  endpoint = "https://192.168.0.200:8006"
  insecure = true
  username = "root@pam"
  password = "!QAZxsw2123"
}

# Скачивание Ubuntu 22.04 ISO
resource "proxmox_virtual_environment_download_file" "ubuntu_iso" {
  content_type = "iso"
  datastore_id = "local"
  node_name    = "px"
  url          = "https://releases.ubuntu.com/22.04/ubuntu-22.04.5-live-server-amd64.iso"
  file_name    = "ubuntu-22.04.5-live-server-amd64.iso"
}

# Виртуальная машина
resource "proxmox_virtual_environment_vm" "ubuntu_vm" {
  name      = "terraform-vm"
  node_name = "px"
  vm_id     = 100
  on_boot   = true
  started   = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "local-lvm"
    file_format  = "raw"
    interface    = "scsi0"
    size         = 20
  }

  cdrom {
    file_id = proxmox_virtual_environment_download_file.ubuntu_iso.id
  }

  network_device {
    bridge = "vmbr0"
  }
}
