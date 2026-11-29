resource "google_compute_network" "net" {
  name                     = "vpc1-gcp"
  auto_create_subnetworks  = false
  enable_ula_internal_ipv6 = true # IPv6: VPC gets an internal fd20::/48 range
}

resource "google_compute_subnetwork" "subnet" {
  name             = "vpc1-subnet"
  ip_cidr_range    = var.gcp_subnet_cidr
  region           = var.gcp_region
  network          = google_compute_network.net.id
  stack_type       = "IPV4_IPV6" # IPv6: dual stack
  ipv6_access_type = "INTERNAL"  # IPv6: internal /64, not public
}

resource "google_compute_firewall" "allow_icmp_from_aws" {
  name          = "allow-icmp-from-aws"
  network       = google_compute_network.net.id
  direction     = "INGRESS"
  source_ranges = [var.aws_vpc_cidr]
  target_tags   = ["vm1"]

  allow {
    protocol = "icmp"
  }
}

resource "google_compute_firewall" "allow_icmpv6_from_aws" {
  name          = "allow-icmpv6-from-aws"
  network       = google_compute_network.net.id
  direction     = "INGRESS"
  source_ranges = [aws_vpc.vpc2.ipv6_cidr_block]
  target_tags   = ["vm1"]

  allow {
    protocol = "58" # ICMPv6
  }
}

resource "google_compute_firewall" "allow_ssh_iap" {
  name          = "allow-ssh-iap"
  network       = google_compute_network.net.id
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["vm1"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_instance" "vm1" {
  name         = "vm1"
  machine_type = "e2-micro"
  zone         = "${var.gcp_region}-a"
  tags         = ["vm1"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.subnet.id
    stack_type = "IPV4_IPV6" # IPv6: VM gets an IPv6 address
  }
}

resource "google_compute_network_peering" "to_transport" {
  name                 = "to-transport"
  network              = google_compute_network.net.self_link
  peer_network         = google_network_connectivity_transport.ic.peering_network
  import_custom_routes = true
  export_custom_routes = true
  stack_type           = "IPV4_IPV6"
}