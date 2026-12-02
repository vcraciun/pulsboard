locals {
  # The single source of truth for the estate. Verified 2026-11-22.
  #
  # Every node is cpx32 (4 vCPU / 8 GB / 160 GB) in hel1. server_id is needed
  # by the import blocks in imports.tf, because these servers were created by
  # hand before Terraform was introduced.
  nodes = {
    "devops-1" = {
      server_id  = "174000096"
      role       = "k8s-control"
      public_ip  = "77.42.88.41"
      wg_ip      = "10.8.0.11"
    }
    "devops-2" = {
      server_id  = "174001194"
      role       = "k8s-worker"
      public_ip  = "37.27.85.206"
      wg_ip      = "10.8.0.12"
    }
    "devops-3" = {
      server_id  = "174001952"
      role       = "k8s-worker"
      public_ip  = "37.27.83.180"
      wg_ip      = "10.8.0.13"
    }
    "devops-mentor" = {
      server_id  = "174001601"
      role       = "tooling"
      public_ip  = "37.27.81.152"
      wg_ip      = "10.8.0.10"
      # The tooling host is reached as an unprivileged user with sudo, not
      # as root, so the inventory must not claim ansible_user=root for it.
      ssh_user = "vcraciun"
    }
  }

  # Per-node SSH user, defaulting to root for the cluster nodes.
  ssh_users = {
    for name, cfg in local.nodes : name => try(cfg.ssh_user, var.admin_user)
  }

  # Every node must accept WireGuard from every other node. Because the
  # projects are separate, this has to be an explicit list of public /32s --
  # there is no shared network CIDR to reference.
  all_public_ips = [for n in local.nodes : "${n.public_ip}/32"]

  common_labels = {
    managed_by  = "terraform"
    environment = var.environment
    course      = "devops-advanced"
  }
}
