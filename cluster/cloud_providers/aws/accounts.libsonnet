// AWS Account Configuration
//
// This file imports from the organization config and provides AWS-specific helpers.

local config = import '../../../config/organization.libsonnet';

{
  // AWS Account Numbers (imported from config)
  iam_account_number: config.cloud.aws.accounts.iam,
  dev_account_number: config.cloud.aws.accounts.dev,
  internal_account_number: config.cloud.aws.accounts.internal,
  production_account_number: config.cloud.aws.accounts.production,

  // Primary region
  region: config.cloud.aws.region,

  // Helper: Get account number by realm
  get_account(realm)::
    config.cloud.aws.accounts[realm],

  // Helper: Generate ECR URL
  ecr_url(realm)::
    config.registry.ecr[realm],

  // Helper: Generate IAM role ARN
  iam_role_arn(realm, role_name)::
    'arn:aws:iam::%s:role/%s' % [self.get_account(realm), role_name],
}
