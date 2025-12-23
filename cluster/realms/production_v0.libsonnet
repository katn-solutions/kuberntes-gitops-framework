// Production Realm Pattern
//
// This realm defines production cluster resources with appropriate RBAC and monitoring.
// Customize for your organization's production requirements.

local config = import '../../config/organization.libsonnet';
local imageupdateautomations_v0 = import '../../libsonnet/imageupdateautomations/v0.libsonnet';
local kustomizations_v0 = import '../../libsonnet/kustomizations/v0.libsonnet';
local namespaces_v0 = import '../../libsonnet/namespaces/v0.libsonnet';
local clusterroles_v0 = import '../../libsonnet/clusterroles/v0.libsonnet';
local clusterrolebindings_v0 = import '../../libsonnet/clusterrolebindings/v0.libsonnet';

{
  resources(
    cluster,
    aws_account_number,
    aws_region,
  )::
    local fmt_context = {
      cluster: cluster,
      aws_account_number: aws_account_number,
      aws_region: aws_region,
    };

    local namespace_name = 'flux-system';

    // Git Repository Configuration
    local git_repo_name = config.git.repo;
    local git_repo_url = config.git.url;
    local git_branch = config.git.branch;

    // Vault Configuration
    local vault_auth_output = 'vault-auth.json';
    local vault_auth_name = 'flux';
    local vault_auth_role = 'flux';
    local vault_auth_sa_name = 'default';

    local flux_vault_secret_output = 'vault-secret-flux.json';
    local flux_vault_secret_name = 'flux-system';
    local flux_secret_mount = config.vault.mount_points.infra;
    local flux_secret_path = 'flux-deploy-prod';

    // Flux paths
    local flux_source_path = './cluster/resources/%(cluster)s' % fmt_context;
    local infra_source_path = './infra/overlays/%(cluster)s' % fmt_context;

    // AWS-specific resources (EKS)
    local aws_auth_configmap_output = 'aws-auth-configmap.json';
    local aws_nodegroup_roles = '- groups:\n  - system:bootstrappers\n  - system:nodes\n  rolearn: arn:aws:iam::%(aws_account_number)s:role/%(cluster)s-node-group\n  username: system:node:{{EC2PrivateDNSName}}\n' % fmt_context;

    local aws_node_service_account_output = 'aws-node-serviceaccount.json';
    local aws_cni_role_arn = 'arn:aws:iam::%(aws_account_number)s:role/k8s-cni-%(cluster)s' % fmt_context;

    // Cluster Autoscaler (optional - remove if not using)
    local autoscaler_role_arn = 'arn:aws:iam::%(aws_account_number)s:role/cluster-autoscaler-%(cluster)s' % fmt_context;

    // Namespaces for production
    local namespaces = (
      {}
      + namespaces_v0.resources(
        name='monitoring',
        istio='disabled',
        sec_profile='privileged',
      )
      // Add your application namespaces here
      // + namespaces_v0.resources(
      //   name='prod-01',
      //   istio='disabled',
      //   sec_profile='baseline',
      // )
    );

    // Flux Kustomizations
    local kustomizations = (
      {}
      + kustomizations_v0.resources(
        name='cluster',
        namespace=namespace_name,
        repo=git_repo_name,
        repo_namespace=namespace_name,
        path=flux_source_path,
        prune=true,
      )
      + kustomizations_v0.resources(
        name='infra',
        namespace=namespace_name,
        repo=git_repo_name,
        repo_namespace=namespace_name,
        path=infra_source_path,
        prune=true,
      )
      // Add your app kustomizations here
      // + kustomizations_v0.resources(
      //   name='prod-01',
      //   namespace=namespace_name,
      //   repo=git_repo_name,
      //   repo_namespace=namespace_name,
      //   path='./apps/resources/prod-01',
      //   prune=true,
      // )
    );

    // Image Update Automations (optional)
    local image_update_automations = (
      {}
      + imageupdateautomations_v0.resources(
        'infra',
        namespace_name,
        git_repo_name,
        'flux-system',
        git_branch,
        infra_source_path
      )
      // Add app-level image automations as needed
    );

    // RBAC Configuration
    // Production: Strict RBAC, ops and engineering have limited access

    local admin_clusterrolebinding_output = 'admin-clusterrolebinding.json';
    local ops_clusterrole_output = 'ops-clusterrole.json';
    local ops_clusterrolebinding_output = 'ops-clusterrolebinding.json';
    local engineering_clusterrole_output = 'engineering-clusterrole.json';
    local engineering_clusterrolebinding_output = 'engineering-clusterrolebinding.json';

    // ServiceAccount for Vault token review
    local serviceaccount_tokenreview_clusterrolebinding_output = 'sa-tokenreview-clusterrolebinding.json';

    {
      // AWS Auth ConfigMap (EKS-specific)
      [aws_auth_configmap_output]: {
        apiVersion: 'v1',
        kind: 'ConfigMap',
        metadata: {
          name: 'aws-auth',
          namespace: 'kube-system',
        },
        data: {
          mapRoles: aws_nodegroup_roles,
        },
      },

      // AWS CNI ServiceAccount (EKS-specific)
      [aws_node_service_account_output]: {
        apiVersion: 'v1',
        kind: 'ServiceAccount',
        metadata: {
          name: 'aws-node',
          namespace: 'kube-system',
          annotations: {
            'eks.amazonaws.com/role-arn': aws_cni_role_arn,
          },
        },
      },

      // Vault Auth for Flux
      [vault_auth_output]: {
        apiVersion: 'secrets.hashicorp.com/v1beta1',
        kind: 'VaultAuth',
        metadata: {
          name: vault_auth_name,
          namespace: namespace_name,
        },
        spec: {
          method: 'kubernetes',
          mount: 'kubernetes-%(cluster)s' % fmt_context,
          kubernetes: {
            role: vault_auth_role,
            serviceAccount: vault_auth_sa_name,
          },
        },
      },

      // Vault Secret for Flux Git Access
      [flux_vault_secret_output]: {
        apiVersion: 'secrets.hashicorp.com/v1beta1',
        kind: 'VaultStaticSecret',
        metadata: {
          name: flux_vault_secret_name,
          namespace: namespace_name,
        },
        spec: {
          type: 'Opaque',
          mount: flux_secret_mount,
          path: flux_secret_path,
          destination: {
            name: flux_vault_secret_name,
            create: true,
          },
          vaultAuthRef: vault_auth_name,
        },
      },

      // Git Repository
      ['git-repository.json']: {
        apiVersion: 'source.toolkit.fluxcd.io/v1',
        kind: 'GitRepository',
        metadata: {
          name: git_repo_name,
          namespace: namespace_name,
        },
        spec: {
          interval: '5m',
          url: git_repo_url,
          ref: {
            branch: git_branch,
          },
          secretRef: {
            name: flux_vault_secret_name,
          },
        },
      },

      // ServiceAccount TokenReview ClusterRoleBinding (for Vault)
      [serviceaccount_tokenreview_clusterrolebinding_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRoleBinding',
        metadata: {
          name: 'vault-tokenreview',
        },
        roleRef: {
          apiGroup: 'rbac.authorization.k8s.io',
          kind: 'ClusterRole',
          name: 'system:auth-delegator',
        },
        subjects: [
          {
            kind: 'ServiceAccount',
            name: 'default',
            namespace: namespace_name,
          },
        ],
      },

      // Admin ClusterRoleBinding
      [admin_clusterrolebinding_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRoleBinding',
        metadata: {
          name: '%s-admin' % config.rbac.roles.admin,
        },
        roleRef: {
          apiGroup: 'rbac.authorization.k8s.io',
          kind: 'ClusterRole',
          name: 'cluster-admin',
        },
        subjects: [
          {
            apiGroup: 'rbac.authorization.k8s.io',
            kind: 'Group',
            name: config.oidc.groups.admin,
          },
        ],
      },

      // Ops ClusterRole (read-only + common operations)
      [ops_clusterrole_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRole',
        metadata: {
          name: config.rbac.roles.ops,
        },
        rules: [
          {
            apiGroups: ['*'],
            resources: ['*'],
            verbs: ['get', 'list', 'watch'],
          },
          {
            apiGroups: [''],
            resources: ['pods/log', 'pods/portforward'],
            verbs: ['get', 'list', 'create'],
          },
          {
            apiGroups: ['apps'],
            resources: ['deployments/scale', 'statefulsets/scale'],
            verbs: ['patch', 'update'],
          },
        ],
      },

      [ops_clusterrolebinding_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRoleBinding',
        metadata: {
          name: '%s-ops' % config.rbac.roles.ops,
        },
        roleRef: {
          apiGroup: 'rbac.authorization.k8s.io',
          kind: 'ClusterRole',
          name: config.rbac.roles.ops,
        },
        subjects: [
          {
            apiGroup: 'rbac.authorization.k8s.io',
            kind: 'Group',
            name: config.oidc.groups.ops,
          },
        ],
      },

      // Engineering ClusterRole (read-only, logs, port-forward)
      [engineering_clusterrole_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRole',
        metadata: {
          name: config.rbac.roles.engineering,
        },
        rules: [
          {
            apiGroups: ['*'],
            resources: ['*'],
            verbs: ['get', 'list', 'watch'],
          },
          {
            apiGroups: [''],
            resources: ['pods/log', 'pods/portforward'],
            verbs: ['get', 'list', 'create'],
          },
        ],
      },

      [engineering_clusterrolebinding_output]: {
        apiVersion: 'rbac.authorization.k8s.io/v1',
        kind: 'ClusterRoleBinding',
        metadata: {
          name: '%s-engineering' % config.rbac.roles.engineering,
        },
        roleRef: {
          apiGroup: 'rbac.authorization.k8s.io',
          kind: 'ClusterRole',
          name: config.rbac.roles.engineering,
        },
        subjects: [
          {
            apiGroup: 'rbac.authorization.k8s.io',
            kind: 'Group',
            name: config.oidc.groups.engineering,
          },
        ],
      },
    }
    + namespaces
    + kustomizations
    + image_update_automations,
}
