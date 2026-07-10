provider "aws" {
  alias  = "us_east_2"
  region = "us-east-2"
}

resource "aws_vpc" "vpc_A" {
  cidr_block = var.peer_vpc_A.cidr_block
  region     = var.peer_vpc_A.region
  tags = {
    Name        = var.peer_vpc_A.tags.Name
    Environment = var.peer_vpc_A.tags.Environment
  }
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_route_table" "route_table_A" {
  vpc_id = aws_vpc.vpc_A.id

  route {
    cidr_block                = var.peer_vpc_B.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.A_peer_B.id
  }

  tags = {
    Name = "${var.peer_vpc_A.tags.Name}_route_table"
  }
}


resource "aws_subnet" "Vpc_A_subents" {
  vpc_id                  = aws_vpc.vpc_A.id
  for_each                = var.subnet_vpc_A
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = each.value.map_public_ip_on_launch
  tags = {
    Name        = each.value.tags.Name
    Environment = each.value.tags.Environment
    Type        = each.value.tags.Type
  }
}
resource "aws_internet_gateway" "igw_A" {
  vpc_id = aws_vpc.vpc_A.id
  tags = {
    Name        = "${var.peer_vpc_A.tags.Name}_igw"
    Environment = var.peer_vpc_A.tags.Environment
  }
}

resource "aws_route" "pucblic_route_to_igw" {
  route_table_id         = aws_route_table.route_table_A.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw_A.id
}
resource "aws_route_table_association" "public_subnet_route_Vpc_A" {
  route_table_id = aws_route_table.route_table_A.id
  for_each = {
    for k, v in var.subnet_vpc_A :
    k => v
    if v.map_public_ip_on_launch == true
  }
  subnet_id  = aws_subnet.Vpc_A_subents[each.key].id
  depends_on = [aws_subnet.Vpc_A_subents]
}

resource "aws_security_group" "sg_Vpc_A" {
  name        = "peering_Sg_Vpc_A"
  description = "Allow inbound access form vpcB and my ip"
  vpc_id      = aws_vpc.vpc_A.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_B.cidr_block}"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_B.cidr_block}"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_B.cidr_block}"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "TCP"
    cidr_blocks = ["49.180.120.203/32"]
  }
  ingress {
    from_port   = 1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["${var.peer_vpc_B.cidr_block}"]
  }


  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.peer_vpc_A.tags.Name}_security_group"
    Environment = var.peer_vpc_A.tags.Environment
  }
}

resource "aws_instance" "terraform_instance" {
  ami           = var.ec2.ami
  instance_type = var.ec2.type
  for_each = {
    for k, v in var.subnet_vpc_A :
    k => v
    if v.map_public_ip_on_launch == true
  }
  subnet_id              = aws_subnet.Vpc_A_subents[each.key].id
  vpc_security_group_ids = [aws_security_group.sg_Vpc_A.id]
  key_name               = var.ec2.key_name_a
  tags = {
    Name        = var.ec2.tags.name
    Project     = var.ec2.tags.project
    Environment = var.ec2.tags.environment
  }
}


resource "aws_vpc_peering_connection" "A_peer_B" {
  peer_vpc_id = aws_vpc.vpc_B.id
  vpc_id      = aws_vpc.vpc_A.id
  peer_region = var.peer_vpc_B.region
  auto_accept = false
  tags = {
    Name        = var.A_peer_B.Name
    Environment = var.A_peer_B.Environment
  }
}
resource "aws_vpc_peering_connection_accepter" "connection_accept_Vpc_B" {
  region                    = var.peer_vpc_B.region
  vpc_peering_connection_id = aws_vpc_peering_connection.A_peer_B.id
  auto_accept               = true
  tags = {
    Name        = "${var.peer_vpc_B.tags.Name}_connection_accepter"
    Environment = var.peer_vpc_B.tags.Environment
  }
}


resource "aws_vpc" "vpc_B" {
  cidr_block = var.peer_vpc_B.cidr_block
  provider   = aws.us_east_2
  region     = var.peer_vpc_B.region
  tags = {
    Name        = var.peer_vpc_B.tags.Name
    Environment = var.peer_vpc_B.tags.Environment
  }
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_route_table" "route_table_B" {
  vpc_id   = aws_vpc.vpc_B.id
  provider = aws.us_east_2

  route {
    cidr_block                = var.peer_vpc_A.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.A_peer_B.id
  }

  tags = {
    Name = "${var.peer_vpc_B.tags.Name}_route_table"
  }
}

resource "aws_subnet" "Vpc_B_subnets" {
  provider                = aws.us_east_2
  vpc_id                  = aws_vpc.vpc_B.id
  for_each                = var.subnet_vpc_B
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = each.value.map_public_ip_on_launch
  tags = {
    Name        = each.value.tags.Name
    Environment = each.value.tags.Environment
    Type        = each.value.tags.Type
  }
}
resource "aws_internet_gateway" "igw_B" {
  provider = aws.us_east_2
  vpc_id   = aws_vpc.vpc_B.id
  tags = {
    Name        = "${var.peer_vpc_B.tags.Name}_igw"
    Environment = var.peer_vpc_B.tags.Environment
  }
}
resource "aws_route" "public_route_to_igw_B" {
  provider               = aws.us_east_2
  route_table_id         = aws_route_table.route_table_B.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw_B.id
}

resource "aws_route_table_association" "public_subnet_route_Vpc_B" {
  provider       = aws.us_east_2
  route_table_id = aws_route_table.route_table_B.id
  for_each = {
    for k, v in var.subnet_vpc_B :
    k => v
    if v.map_public_ip_on_launch == true
  }
  subnet_id  = aws_subnet.Vpc_B_subnets[each.key].id
  depends_on = [aws_subnet.Vpc_B_subnets]
}

resource "aws_security_group" "sg_Vpc_B" {
  provider    = aws.us_east_2
  name        = "peering_Sg_VpcB"
  description = "Allow inbound access form vpcA and my ip"
  vpc_id      = aws_vpc.vpc_B.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_A.cidr_block}"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_A.cidr_block}"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "TCP"
    cidr_blocks = ["${var.peer_vpc_A.cidr_block}"]
  }
  ingress {
    from_port   = 1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["${var.peer_vpc_A.cidr_block}"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "TCP"
    cidr_blocks = ["49.180.120.203/32"]
  }


  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.peer_vpc_B.tags.Name}_security_group"
    Environment = var.peer_vpc_B.tags.Environment
  }
}

resource "aws_instance" "terraform_instance_B" {
  provider      = aws.us_east_2
  ami           = var.ec2.amib
  instance_type = var.ec2.type
  for_each = {
    for k, v in var.subnet_vpc_B :
    k => v
    if v.map_public_ip_on_launch == true
  }
  subnet_id              = aws_subnet.Vpc_B_subnets[each.key].id
  vpc_security_group_ids = [aws_security_group.sg_Vpc_B.id]
  key_name               = var.ec2.key_name
  tags = {
    Name        = var.ec2.tags.name
    Project     = var.ec2.tags.project
    Environment = var.ec2.tags.environment
  }
}
