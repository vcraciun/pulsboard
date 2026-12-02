terraform {
  required_version = ">= 1.6"

  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.49"
    }
  }

  # Production would use a remote backend with locking. The lab keeps state
  # local on the control node (devops-mentor); see envs/README.md.
  # backend "s3" { ... }
}

# ---------------------------------------------------------------------------
# One provider configuration per Hetzner PROJECT.
#
# The four servers live in four separate projects, each with its own API
# token. A Hetzner token is scoped to exactly one project, so there is no
# way to manage all four from a single provider configuration -- hence four
# aliases rather than one provider and `for_each`.
#
# This is also why there is no hcloud_network anywhere in this configuration:
# private networks cannot span projects. The WireGuard overlay on
# 10.8.0.0/24 replaces it. See REST/ESTATE.md.
# ---------------------------------------------------------------------------

provider "hcloud" {
  alias = "n1"
  token = var.hcloud_token_devops_1
}

provider "hcloud" {
  alias = "n2"
  token = var.hcloud_token_devops_2
}

provider "hcloud" {
  alias = "n3"
  token = var.hcloud_token_devops_3
}

provider "hcloud" {
  alias = "mentor"
  token = var.hcloud_token_mentor
}
