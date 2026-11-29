# GCP ↔ AWS over Partner Cross-Cloud Interconnect, dual stack

A private 1 Gbps link between a GCP VPC in Tokyo (`asia-northeast1`) and an AWS
VPC in Tokyo (`ap-northeast-1`), built from a single Terraform root module and
carrying IPv4 and IPv6 at the same time. Nothing between the two VMs crosses the
public internet.

Coursework for CIS 4517 (Cloud Computing) at Temple University Japan. The link
was built, verified with `ping` and `ping6` in both directions, and destroyed the
same day — see **Cost**, that part is not optional.

## Topology

```
GCP  asia-northeast1                      AWS  ap-northeast-1
┌──────────────────────────────┐          ┌──────────────────────────────┐
│ vpc1-gcp      custom mode    │          │ vpc2-aws    10.20.20.0/24    │
│  vpc1-subnet  10.10.10.0/24  │          │  vpc2-subnet  same /24       │
│    ULA fd20::/48 → /64       │          │    IPv6 /56 → first /64      │
│  vm1  e2-micro, no public IP │          │  ec2  t3.micro, public IP    │
│    SSH via IAP               │          │    SSH from my own address   │
└───────────┬──────────────────┘          └───────────┬──────────────────┘
            │ peering                                 │ attach
┌───────────▼──────────────────┐          ┌───────────▼──────────────────┐
│ transport's own VPC          │          │ vpc2-vgw      ASN 64512      │
│ in a Google-managed project  │          └───────────┬──────────────────┘
└───────────┬──────────────────┘                      │ association
            │                             ┌───────────▼──────────────────┐
            │  transport, 1 Gbps          │ vpc2-dxgw     ASN 64513      │
            └────────────────────────────►│   accepted interconnect      │
                                          └──────────────────────────────┘
```

Two things here trip people up. On the GCP side the transport does not attach to
your VPC — it creates a VPC inside a project Google manages, and you peer with
that, which is why `google_compute_network_peering.to_transport` exists at all.
On the AWS side there are two gateways in series: the VPC attaches to the **VGW**,
the VGW is *associated* with the **DXGW**, and the accepted interconnect binds to
the DXGW. The association is also where the advertised prefixes are declared.

## Order of operations

`terraform apply` cannot finish the link on its own — one step happens in the AWS
console, in the middle.

1. **Apply.** The transport comes up and prints an activation key.
2. **AWS console** → Direct Connect → *Accept multicloud Interconnect* → paste
   the key → bind it to `vpc2-dxgw`. State goes to `Available` once both ends
   agree.
3. Routes start flowing. `aws_vpn_gateway_route_propagation` already put the
   learned prefixes into the route table, and the peering already imports and
   exports custom routes, so there is nothing left to click.

```bash
terraform output -raw activation_key
```

`advertised_routes` on the transport holds **your own** prefixes — the subnet's
IPv4 CIDR and its `internal_ipv6_prefix`. It is what you announce to the other
side, not what you want to reach. Leave the v6 prefix out and v4 works while v6
silently does not.

## One module, two providers, one dependency graph

The interesting part of this repo is that each cloud's firewall is written in
terms of the *other* cloud's dynamically assigned IPv6 range. Neither range
exists until apply time, and Terraform resolves the ordering itself:

```hcl
# GCP firewall, sourced from the AWS VPC's generated /56
resource "google_compute_firewall" "allow_icmpv6_from_aws" {
  source_ranges = [aws_vpc.vpc2.ipv6_cidr_block]
  allow { protocol = "58" }   # ICMPv6 has no name here
}
```

```hcl
# AWS security group, sourced from the GCP subnet's ULA /64
ingress {
  protocol         = "icmpv6"
  ipv6_cidr_blocks = [google_compute_subnetwork.subnet.internal_ipv6_prefix]
}
```

Note the asymmetry in how the two providers name the same protocol: GCP wants the
number `58`, AWS accepts `"icmpv6"`. A GCP rule written as `icmp` matches v4 only
and will not pass a `ping6`.

## Dual stack, side by side

| | GCP | AWS |
|---|---|---|
| Getting a range | `enable_ula_internal_ipv6` on the network, `ipv6_access_type = "INTERNAL"` on the subnet | `assign_generated_ipv6_cidr_block` hands the VPC a `/56`; carve a `/64` with `cidrsubnet(..., 8, 0)` |
| Address on the instance | `stack_type = "IPV4_IPV6"` on the NIC | `assign_ipv6_address_on_creation` on the subnet |
| Egress | allowed by default | needs `ipv6_cidr_blocks = ["::/0"]`; the `0.0.0.0/0` rule does not cover v6 |
| Advertising across the link | `advertised_routes` on the transport | `allowed_prefixes` on the DXGW association |

## Not transitive

The transport joins exactly two networks. Anything peered to `vpc1-gcp` gets no
route to AWS, and anything peered to `vpc2-aws` gets no route to GCP. Same rule
as VPC peering, and the same rule as the Google-managed VPC in the middle — it
forwards for this pair and nothing else.

## Cost

About **$4.9 per hour** while the link exists: roughly $1.37 on the AWS side and
$3.50 on the GCP side for 1 Gbps. It bills whether or not a packet moves.
`terraform destroy` the moment the demo is over.

## Running it

```bash
ssh-keygen -t ed25519 -f ~/.ssh/cis4517     # aws.tf reads ~/.ssh/cis4517.pub
cp terraform.tfvars.example terraform.tfvars
# fill in gcp_project, aws_account_id, my_ip_cidr

terraform init
terraform apply          # then accept the key in the AWS console
terraform destroy
```

**Do not interrupt `apply`.** Ctrl-C partway through left the state file at zero
bytes while seventeen resources existed in two clouds with nothing tracking them;
they had to be deleted by hand with `gcloud` and `aws`. If it is hanging, let it
finish and then destroy. On a laptop, keep it awake: `caffeinate -i terraform apply`.

`terraform.tfstate` and `terraform.tfvars` are gitignored — the first holds every
attribute read back from both clouds, the second holds the project id, the account
id and a home address.
