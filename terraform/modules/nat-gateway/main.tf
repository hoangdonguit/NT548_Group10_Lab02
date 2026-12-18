resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = merge(var.tags, { Name = "${var.name}-nat-eip" })
}

# NAT Gateway đặt ở Public Subnet để Private Subnet ra Internet (chỉ chiều đi ra)
resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = var.public_subnet_id
  tags          = merge(var.tags, { Name = "${var.name}-nat" })

  # NAT cần IGW đã gắn vào VPC
  depends_on = [var.igw_id]
}
