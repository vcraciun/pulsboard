# A child module must declare which provider SOURCE its local name refers to.
#
# Without this block Terraform assumes the local name "hcloud" means
# "hashicorp/hcloud" and the root module's `providers = { hcloud = hcloud.n1 }`
# mapping fails with:
#
#   The local name "hcloud.n1" in the root module represents
#   "hetznercloud/hcloud", but "hcloud" in module.devops_1 represents
#   "hashicorp/hcloud".
#
# Declaring required_providers (without a version constraint duplicate) is
# how a module says "my hcloud is the Hetzner one".
terraform {
  required_providers {
    hcloud = {
      source = "hetznercloud/hcloud"
    }
  }
}
