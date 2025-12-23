// Example Production Cluster Specification
//
// This is a template for creating production cluster specs.
// Copy and customize for each cluster in your organization.

local aws = import '../cloud_providers/aws/accounts.libsonnet';
local realm = import '../realms/production_v0.libsonnet';

// Cluster configuration
local cluster_name = 'prod-01';  // Change to your cluster name (e.g., zulu, yankee, etc.)
local aws_region = 'us-east-1';   // Change to your region

// Generate resources using the production realm pattern
realm.resources(
  cluster_name,
  aws.production_account_number,
  aws_region,
)
