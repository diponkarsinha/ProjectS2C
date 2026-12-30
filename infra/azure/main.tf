variable "env" {
  description = "Environment name: dev, test or prod"
  type        = string
  default     = "dev"
}

variable "location" {
  type    = string
  default = "switzerlandnorth"
}

# One small, free resource, so the state has something to remember.
resource "azurerm_resource_group" "s2c" {
  name     = "rg-ps2c-${var.env}"
  location = var.location

  tags = {
    project = "ps2c"
    owner   = "diponkar"
    env     = var.env
  }
}
