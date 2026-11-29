resource "google_network_connectivity_transport" "ic" {
  provider          = google-beta
  name              = "gcp-to-aws"
  network           = google_compute_network.net.id
  region            = var.gcp_region
  remote_profile    = "aws-ap-northeast-1" # check with remote-profiles list
  stack_type        = "IPV4_IPV6"
  advertised_routes = [var.gcp_subnet_cidr, google_compute_subnetwork.subnet.internal_ipv6_prefix]
  bandwidth         = "BPS_1G"
  remote_account_id = var.aws_account_id
}

output "activation_key" {
  value     = google_network_connectivity_transport.ic.generated_activation_key
  sensitive = true
}

output "vm_ips" {
  value = {
    gcp_ipv4 = google_compute_instance.vm1.network_interface[0].network_ip
    gcp_ipv6 = google_compute_instance.vm1.network_interface[0].ipv6_address
    aws_ipv4 = aws_instance.ec2.private_ip
    aws_ipv6 = aws_instance.ec2.ipv6_addresses
  }
}

output "ec2_public_ip" {
  value = aws_instance.ec2.public_ip
}
