variable "location" {
  description = "Azure region. Must be one of the regions allowed by the subscription policy."
  type        = string
  default     = "austriaeast"

  validation {
    condition     = contains(["austriaeast", "switzerlandnorth", "germanywestcentral", "norwayeast", "polandcentral"], var.location)
    error_message = "Only the regions allowed by the 'Allowed resource deployment regions' policy can be used."
  }
}

variable "prefix" {
  description = "Short name used in all resource names."
  type        = string
  default     = "g7lab3"
}

variable "tags" {
  description = "Tags for every resource, e.g. for cost tracking."
  type        = map(string)
  default = {
    course = "clco"
    group  = "7"
    lab    = "3"
  }
}

variable "python_version" {
  description = "Python version of the function app (must be supported by Flex Consumption)."
  type        = string
  default     = "3.13"
}

variable "cosmos_location" {
  description = "Region for Cosmos DB (Austria East does not allow regular accounts for this subscription)."
  type        = string
  default     = "germanywestcentral"

  validation {
    condition     = contains(["germanywestcentral", "switzerlandnorth", "norwayeast", "polandcentral"], var.cosmos_location)
    error_message = "Must be an allowed region where the subscription can create Cosmos DB accounts."
  }
}

variable "docintel_location" {
  description = "Region for Document Intelligence (not offered in Austria East)."
  type        = string
  default     = "germanywestcentral"

  validation {
    condition     = contains(["germanywestcentral", "switzerlandnorth", "norwayeast"], var.docintel_location)
    error_message = "Must be an allowed region that offers Document Intelligence."
  }
}
