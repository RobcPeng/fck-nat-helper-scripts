module "fck-nat" {
  source = "git::https://github.com/RaJiska/terraform-aws-fck-nat.git"
  
  name      = "databricks-example-fck-nat"
  vpc_id    = "vpc-123456"
  subnet_id = "subnet-12345"
  
  update_route_tables = true
  route_tables_ids = {
    "databricks-private" = "rtb-012345"
  }
}