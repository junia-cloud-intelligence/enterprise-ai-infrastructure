location         = "francecentral"
vnet_cidr        = "10.0.0.0/16"
app_subnet_cidr  = "10.0.1.0/24"
data_subnet_cidr = "10.0.2.0/24"

tags = {
  owner       = "cloud-team"
  project     = "enterprise-ai"
  environment = "prod"
}
