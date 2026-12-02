# One Hetzner project: the firewall we create, and the server we adopt.
#
# The provider configuration is supplied by the caller through the module's
# `providers` argument, which is why there is no provider block here.

data "hcloud_ssh_key" "course" {
  name = var.ssh_key_name
}

resource "hcloud_firewall" "node" {
  name   = "${var.name}-fw"
  labels = var.labels

  # SSH. Narrow var.ssh_sources in production.
  rule {
    direction  = "in"
    protocol   = "tcp"
    port       = "22"
    source_ips = var.ssh_sources
  }

  # WireGuard. Only the other nodes of the estate may speak to the overlay.
  # Everything else between nodes -- the k3s API, kubelet, Flannel, Prometheus --
  # travels inside wg0 and therefore needs no public rule at all.
  rule {
    direction  = "in"
    protocol   = "udp"
    port       = tostring(var.wireguard_port)
    source_ips = var.peer_ips
  }

  # ICMP from the admin ranges, so "is it up" is answerable.
  rule {
    direction  = "in"
    protocol   = "icmp"
    source_ips = var.ssh_sources
  }

  # Kubernetes NodePort range, for the Ingress lab in Kubernetes M4.
  dynamic "rule" {
    for_each = var.expose_nodeport_range ? [1] : []
    content {
      direction  = "in"
      protocol   = "tcp"
      port       = "30000-32767"
      source_ips = var.ssh_sources
    }
  }

  # Extra per-node openings (for example GitLab on the tooling host).
  dynamic "rule" {
    for_each = var.extra_tcp_ports
    content {
      direction  = "in"
      protocol   = "tcp"
      port       = rule.value
      source_ips = var.ssh_sources
    }
  }
}

resource "hcloud_server" "this" {
  name         = var.name
  server_type  = var.server_type
  image        = var.image
  location     = var.location
  firewall_ids = [hcloud_firewall.node.id]
  labels       = merge(var.labels, { role = var.role })

  lifecycle {
    # These attributes are only consulted when Hetzner CREATES a server.
    # On an adopted (imported) server they do not reflect reality, and
    # letting Terraform "correct" them would force a REPLACEMENT -- i.e.
    # destroy and recreate a running machine. Ignoring them is what makes
    # importing a pre-existing server safe.
    ignore_changes = [
      ssh_keys,
      image,
      user_data,
    ]

    # Uncomment once the estate is considered production:
    # prevent_destroy = true
  }
}
