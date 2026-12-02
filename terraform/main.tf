# ---------------------------------------------------------------------------
# Four module blocks, one per Hetzner project.
#
# This is NOT a missed opportunity for for_each. A module's `providers`
# mapping cannot vary per instance, so a single `for_each` module cannot
# spread its instances across four provider configurations. Four explicit
# blocks is the correct shape for four projects.
#
# Terraform/Ansible Module 2 contrasts this with the single-project case,
# where `for_each` over a map of nodes IS the right answer.
# ---------------------------------------------------------------------------

module "devops_1" {
  source    = "./modules/node"
  providers = { hcloud = hcloud.n1 }

  name                  = "devops-1"
  role                  = local.nodes["devops-1"].role
  ssh_key_name          = var.ssh_key_name
  ssh_sources           = var.ssh_sources
  peer_ips              = local.all_public_ips
  wireguard_port        = var.wireguard_port
  expose_nodeport_range = var.expose_nodeport_range
  labels                = local.common_labels
}

module "devops_2" {
  source    = "./modules/node"
  providers = { hcloud = hcloud.n2 }

  name                  = "devops-2"
  role                  = local.nodes["devops-2"].role
  ssh_key_name          = var.ssh_key_name
  ssh_sources           = var.ssh_sources
  peer_ips              = local.all_public_ips
  wireguard_port        = var.wireguard_port
  expose_nodeport_range = var.expose_nodeport_range
  labels                = local.common_labels
}

module "devops_3" {
  source    = "./modules/node"
  providers = { hcloud = hcloud.n3 }

  name                  = "devops-3"
  role                  = local.nodes["devops-3"].role
  ssh_key_name          = var.ssh_key_name
  ssh_sources           = var.ssh_sources
  peer_ips              = local.all_public_ips
  wireguard_port        = var.wireguard_port
  expose_nodeport_range = var.expose_nodeport_range
  labels                = local.common_labels
}

module "devops_mentor" {
  source    = "./modules/node"
  providers = { hcloud = hcloud.mentor }

  name           = "devops-mentor"
  role           = local.nodes["devops-mentor"].role
  ssh_key_name   = var.ssh_key_name
  ssh_sources    = var.ssh_sources
  peer_ips       = local.all_public_ips
  wireguard_port = var.wireguard_port
  labels         = local.common_labels

  # The tooling host also publishes GitLab (8929) and its SSH shell (2224).
  extra_tcp_ports = ["8929", "2224"]
}
