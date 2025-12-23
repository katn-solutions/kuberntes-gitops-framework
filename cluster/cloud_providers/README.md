# Cloud Provider Configurations

This directory contains cloud provider-specific configuration patterns.

## Structure

```
cloud_providers/
├── aws/
│   └── accounts.libsonnet       # AWS account numbers and helpers
├── gcp/
│   └── projects.libsonnet       # GCP project IDs and helpers
└── azure/
    └── subscriptions.libsonnet  # Azure subscription IDs and helpers
```

## Purpose

Cloud provider files serve as thin wrappers around `config/organization.libsonnet`, providing:
- Cloud-specific helper functions
- Consistent naming patterns
- Type-safe access to cloud resources

## Usage

All values come from `config/organization.libsonnet`. These files just provide convenient accessors.

### AWS Example

```jsonnet
local aws = import '../cloud_providers/aws/accounts.libsonnet';

{
  // Get account number
  account: aws.production_account_number,

  // Or by realm
  account: aws.get_account('production'),

  // Generate ECR URL
  image_repo: aws.ecr_url('production'),

  // Generate IAM role ARN
  role: aws.iam_role_arn('production', 'my-service'),
}
```

### GCP Example

```jsonnet
local gcp = import '../cloud_providers/gcp/projects.libsonnet';

{
  project: gcp.production_project_id,
  region: gcp.region,
}
```

## Customization

Organizations using multiple cloud providers can:
1. Keep only the providers they use
2. Add custom helpers specific to their cloud setup
3. Extend with additional cloud-specific patterns

The key principle: **Configuration lives in `config/organization.libsonnet`**, these files just provide convenient access patterns.
