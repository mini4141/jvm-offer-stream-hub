variable "subscription_id" {
  type        = string
  description = "Azure subscription id (passed by scripts/deploy.sh)"
}

variable "location" {
  type    = string
  default = "southeastasia"
}

variable "aks_vm_size" {
  type    = string
  default = "Standard_B2s"
}
