data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "vpc2" {
  cidr_block                       = var.aws_vpc_cidr
  assign_generated_ipv6_cidr_block = true # IPv6: AWS gives the VPC a /56
  enable_dns_hostnames             = true
  enable_dns_support               = true

  tags = { Name = "vpc2-aws" }
}

resource "aws_subnet" "app" {
  vpc_id                          = aws_vpc.vpc2.id
  cidr_block                      = var.aws_subnet_cidr
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc2.ipv6_cidr_block, 8, 0) # IPv6: first /64 of the /56
  assign_ipv6_address_on_creation = true                                            # IPv6: EC2 gets an IPv6 address
  availability_zone               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch         = true

  tags = { Name = "vpc2-subnet" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc2.id

  tags = { Name = "vpc2-igw" }
}

resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.vpc2.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  route {
    ipv6_cidr_block = "::/0" # IPv6: internet route
    gateway_id      = aws_internet_gateway.igw.id
  }

  tags = { Name = "vpc2-rt" }
}

resource "aws_route_table_association" "rta" {
  subnet_id      = aws_subnet.app.id
  route_table_id = aws_route_table.rt.id
}

resource "aws_security_group" "ec2" {
  name        = "vpc2-ec2-sg"
  description = "ICMP from GCP VPC1, SSH from my IP"
  vpc_id      = aws_vpc.vpc2.id

  ingress {
    description = "ICMP from GCP VPC1"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.gcp_subnet_cidr]
  }

  ingress {
    description      = "ICMPv6 from GCP VPC1" # IPv6
    from_port        = -1
    to_port          = -1
    protocol         = "icmpv6"
    ipv6_cidr_blocks = [google_compute_subnetwork.subnet.internal_ipv6_prefix]
  }

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  egress {
    description      = "All outbound"
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"] # IPv6: replies and pings go out
  }

  tags = { Name = "vpc2-ec2-sg" }
}

resource "aws_vpn_gateway" "vgw" {
  vpc_id          = aws_vpc.vpc2.id
  amazon_side_asn = var.aws_asn

  tags = { "Name" = "vpc2-vgw" }
}

resource "aws_vpn_gateway_route_propagation" "prop" {
  vpn_gateway_id = aws_vpn_gateway.vgw.id
  route_table_id = aws_route_table.rt.id
}

resource "aws_key_pair" "key" {
  key_name   = "cis4517-key"
  public_key = file("~/.ssh/cis4517.pub")
}

resource "aws_instance" "ec2" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.app.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  key_name               = aws_key_pair.key.key_name
  tags                   = { Name = "vpc2-ec2" }
}

resource "aws_dx_gateway" "dxgw" {
  name            = "vpc2-dxgw"
  amazon_side_asn = 64513
}

resource "aws_dx_gateway_association" "assoc" {
  dx_gateway_id         = aws_dx_gateway.dxgw.id
  associated_gateway_id = aws_vpn_gateway.vgw.id
  allowed_prefixes      = [aws_vpc.vpc2.cidr_block, aws_vpc.vpc2.ipv6_cidr_block] # IPv6: advertise both to GCP
}