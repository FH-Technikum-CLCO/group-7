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