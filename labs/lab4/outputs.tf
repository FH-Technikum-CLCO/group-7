output "policy_assignments" {
  description = "Names of the policy assignments on the subscription"
  value       = concat([for a in azurerm_subscription_policy_assignment.builtin : a.display_name], [azurerm_subscription_policy_assignment.mcsb.display_name])
}
