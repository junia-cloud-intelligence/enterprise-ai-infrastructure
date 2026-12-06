resource "azurerm_policy_definition" "required_project_tags" {
  name         = "enterprise-ai-required-tags"
  policy_type  = "Custom"
  mode         = "Indexed"
  display_name = "Audit missing Enterprise AI project tags"
  description  = "Audits taggable resources missing owner, project, or environment."
  metadata     = jsonencode({ category = "Tags" })

  policy_rule = jsonencode({
    if = {
      anyOf = [for key in ["owner", "project", "environment"] : {
        field  = "tags[${key}]"
        exists = "false"
      }]
    }
    then = { effect = "audit" }
  })
}

resource "azurerm_resource_group_policy_assignment" "project_tags" {
  name                 = "enterprise-ai-tags-audit"
  display_name         = "Enterprise AI required tags audit"
  resource_group_id    = azurerm_resource_group.prod.id
  policy_definition_id = azurerm_policy_definition.required_project_tags.id
}

