# Cluster Layer - Foundation

**Purpose:** Cluster bootstrap, Flux GitOps machinery, and realm-based RBAC

## What Lives Here

The cluster layer contains the **foundation resources** required for a cluster to function:

- **Flux CRDs and controllers** - GitOps automation
- **GitRepository** - Link to this repository
- **Kustomizations** - References to cluster/, infra/, and apps/ layers
- **Vault integration** - VaultAuth and secrets for Flux
- **RBAC** - Realm-based access control (prod/int/dev)
- **Cloud-specific setup** - AWS auth, CNI configuration, etc.
- **Monitoring bootstraps** - Cluster-level prometheus rules

## Structure

```
cluster/
├── cloud_providers/          # Cloud provider configs
│   ├── aws/
│   │   └── accounts.libsonnet
│   ├── gcp/
│   └── azure/
│
├── realms/                   # Realm patterns (dev/int/prod)
│   ├── dev_v0.libsonnet
│   ├── internal_v0.libsonnet
│   └── production_v0.libsonnet
│
├── specs/                    # Individual cluster definitions
│   ├── example-prod.jsonnet
│   ├── example-dev.jsonnet
│   └── [your clusters]
│
├── resources/                # Generated YAML (committed to git)
│   ├── cluster-01/generated/
│   ├── cluster-02/generated/
│   └── [per cluster]
│
└── bootstrap/                # Manual bootstrap procedures
    ├── README.md
    ├── Flux.md
    └── BareMetal.md
```

## Realms vs. Clusters

**Realm** = Security boundary + RBAC policy (dev, internal, production)
**Cluster** = Physical Kubernetes cluster

- Multiple clusters can share a realm (e.g., zulu and yankee are both production)
- Realms define RBAC: Who can do what
- Clusters define infrastructure: Where things run

## Creating a New Cluster

### 1. Configure Your Organization

```bash
cd /path/to/kubernetes-gitops-framework
cp config/organization.libsonnet.example config/organization.libsonnet
vim config/organization.libsonnet  # Customize
```

### 2. Choose or Create a Realm

Pick the realm that matches your security requirements:

- **production_v0.libsonnet** - Strict RBAC, ops/engineering read-only
- **internal_v0.libsonnet** - Moderate RBAC, ops has more access
- **dev_v0.libsonnet** - Permissive RBAC, full access for all groups

Or create a custom realm by copying and modifying.

### 3. Create Cluster Spec

```bash
cp cluster/specs/example-prod.jsonnet cluster/specs/my-cluster.jsonnet
vim cluster/specs/my-cluster.jsonnet
```

Update:
```jsonnet
local cluster_name = 'my-cluster';
local aws_region = 'us-west-2';
```

### 4. Build Cluster Resources

```bash
./build-cluster.sh my-cluster
```

This generates YAML in `cluster/resources/my-cluster/generated/`.

### 5. Review Generated Resources

```bash
ls cluster/resources/my-cluster/generated/
kustomize build cluster/resources/my-cluster
```

### 6. Bootstrap the Cluster

Follow the [bootstrap procedure](bootstrap/README.md).

**Critical:** Some resources must be applied manually before GitOps can take over (chicken-egg problem).

## Build Process

The build script:

1. Runs jsonnet with `-J` flag pointing to libsonnet/
2. Generates JSON files
3. Converts to YAML via gojsontoyaml
4. Creates kustomization.yaml listing all resources
5. Commits to git

**Build command:**
```bash
jsonnet -J /path/to/framework \
        -m cluster/resources/CLUSTER/generated \
        cluster/specs/CLUSTER.jsonnet
```

## What Changes Rarely

Cluster layer resources change infrequently:

✅ **Initial bootstrap** - Set up once
✅ **Major K8s upgrades** - Annually
✅ **Flux upgrades** - Semi-annually
✅ **Realm RBAC changes** - Rarely
✅ **New cluster creation** - As needed

Most day-to-day work happens in `infra/` (infrastructure) or `apps/` (applications).

## Realm RBAC Patterns

### Production Realm

**Security Model:** Strict - minimize access, maximize auditability

| Group | Access | Rationale |
|-------|--------|-----------|
| admin | cluster-admin | Break-glass only |
| ops | Read + scale + logs | Operations debugging |
| engineering | Read + logs | Application debugging |

### Internal Realm

**Security Model:** Moderate - operations teams need more access for internal tools

| Group | Access | Rationale |
|-------|--------|-----------|
| admin | cluster-admin | Admin tasks |
| ops | Read + write (most resources) | Infrastructure management |
| engineering | Read + logs | Application debugging |

### Dev Realm

**Security Model:** Permissive - enable rapid development

| Group | Access | Rationale |
|-------|--------|-----------|
| admin | cluster-admin | |
| ops | cluster-admin | |
| engineering | Read + write (namespaced) | Deploy and test |
| onboarding | Read + write (namespaced) | Learning environment |

## Cloud Provider Integration

### AWS (EKS)

Cluster specs include:
- AWS Auth ConfigMap (map IAM roles to K8s groups)
- IRSA ServiceAccounts (EKS → IAM role mapping)
- Cluster Autoscaler (optional)
- AWS CNI configuration

### GCP (GKE)

Add GCP-specific patterns:
- Workload Identity mapping
- GKE-specific node configs

### Azure (AKS)

Add Azure-specific patterns:
- Azure AD integration
- AKS-specific node configs

### Bare-Metal

Remove cloud-specific resources, add:
- Static node definitions
- Load balancer configurations
- Storage class definitions

## Integration with Other Layers

```
cluster/resources/CLUSTER/generated/
  ↓ (Applied via Flux)
Creates Kustomizations that reference:
  ├── ./cluster/resources/CLUSTER  (self-reference)
  ├── ./infra/overlays/CLUSTER      (infra layer)
  └── ./apps/resources/*            (app layers)
```

The cluster layer **bootstraps** the other layers via Kustomization CRDs.

## Troubleshooting

### Issue: Jsonnet Build Fails

**Check:**
```bash
# Verify config exists
ls config/organization.libsonnet

# Test jsonnet syntax
jsonnet cluster/specs/my-cluster.jsonnet

# Check import paths
jsonnet -J . cluster/specs/my-cluster.jsonnet
```

### Issue: Flux Not Syncing

**Check:**
```bash
# Verify GitRepository
kubectl get gitrepository -n flux-system

# Check Kustomization status
kubectl get kustomization -n flux-system

# Describe for errors
kubectl describe kustomization cluster -n flux-system
```

### Issue: RBAC Not Working

**Check:**
```bash
# Verify OIDC groups in token
kubectl auth whoami

# Check ClusterRoleBindings
kubectl get clusterrolebindings | grep platform

# Test access
kubectl auth can-i get pods --all-namespaces
```

## Security Considerations

### Principle of Least Privilege

- Start with minimal access
- Grant additional permissions only when needed
- Use namespace-scoped roles where possible
- Reserve cluster-admin for emergencies

### Audit Trail

- All changes go through git (GitOps)
- Cluster resources rarely change
- Git history = audit log
- OIDC groups map to real identities

### Secret Management

- Never commit secrets to git
- Use Vault for all sensitive data
- VaultAuth maps K8s ServiceAccounts to Vault roles
- VaultStaticSecret syncs secrets into cluster

## Best Practices

### 1. One Cluster Spec Per Cluster

Don't try to parameterize a single spec for multiple clusters. It's not DRY, but it's explicit and safe.

### 2. Test in Dev First

New realm patterns should be:
1. Tested in dev cluster
2. Validated with real workloads
3. Promoted to internal
4. Finally applied to production

### 3. Version Your Realms

Realm files have `_v0` suffix to allow evolution:
- `production_v0.libsonnet` - Current production pattern
- `production_v1.libsonnet` - New pattern being tested
- Migrate clusters one at a time

### 4. Document Deviations

If a cluster needs custom resources:
- Add comments explaining why
- Consider if it should be in realm pattern
- Document in cluster-specific README

### 5. Keep It Boring

Cluster layer should be **boring**:
- Rare changes
- Well-tested patterns
- No experiments
- Conservative upgrades

Excitement belongs in `infra/` or `apps/`, not here.

## Additional Resources

- [Bootstrap Guide](bootstrap/README.md) - How to bootstrap a new cluster
- [Flux Documentation](https://fluxcd.io/) - GitOps automation
- [Vault Secrets Operator](https://developer.hashicorp.com/vault/docs/platform/k8s/vso) - Secret management
