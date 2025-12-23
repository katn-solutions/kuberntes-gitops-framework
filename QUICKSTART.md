# Quick Start Guide

Get your first cluster bootstrapped with the framework.

## Prerequisites

Install required tools:

```bash
# Jsonnet
brew install jsonnet  # macOS
# OR
go install github.com/google/go-jsonnet/cmd/jsonnet@latest

# Jsonnet bundler (dependency management)
go install -a github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest

# YAML converter
go install github.com/brancz/gojsontoyaml@latest

# Kustomize
brew install kustomize  # macOS
# OR see https://kubectl.docs.kubernetes.io/installation/kustomize/

# Kubectl
# See https://kubernetes.io/docs/tasks/tools/
```

## Step 1: Set Up Framework

The framework is designed to be copied into your own private repository.

```bash
# Create your private repo (GitHub, GitLab, etc)
# Then locally:

# Download the framework
wget https://github.com/katn-solutions/kubernetes-gitops-framework/archive/refs/heads/main.tar.gz
tar -xzf main.tar.gz
cd kubernetes-gitops-framework-main

# Copy into your repo
cp -r * ~/projects/my-platform/
cd ~/projects/my-platform

# Set up your private repo
git init
git remote add origin git@github.com:your-org/your-platform-repo.git
```

**Note:** This is not a fork - it's a one-time copy. You own and customize this code for your organization.

## Step 2: Install Dependencies

The framework includes a `jsonnetfile.json` that declares the required libraries.

```bash
# Install jsonnet libraries (reads from jsonnetfile.json)
jb install

# This creates vendor/ with required libraries
ls vendor/  # Should see kubernetes-jsonnet/
```

**If jsonnetfile.json is missing**, create it:
```bash
jb init
jb install github.com/katn-solutions/kubernetes-jsonnet@main
```

## Step 3: Configure Your Organization

```bash
# Copy the template
cp config/organization.libsonnet.example config/organization.libsonnet

# Edit for your organization
vim config/organization.libsonnet
```

**Minimum required changes:**
- `organization.name` - Your company name
- `organization.domain` - Your domain
- `git.org` - GitHub/GitLab organization
- `git.repo` - Repository name
- `git.url` - Full git URL
- `cloud.aws.accounts.*` - Your AWS account IDs
- `oidc.groups.*` - Your OIDC group names

## Step 4: Create Your First Cluster Spec

```bash
# Copy the example
cp cluster/specs/example-prod.jsonnet cluster/specs/my-cluster.jsonnet

# Edit cluster details
vim cluster/specs/my-cluster.jsonnet
```

Change:
```jsonnet
local cluster_name = 'my-cluster';  // Your cluster name
local aws_region = 'us-east-1';     // Your region
```

## Step 5: Build Cluster Resources

```bash
# Build the cluster configuration
./build-cluster.sh my-cluster

# Review what was generated
ls cluster/resources/my-cluster/generated/

# Test kustomize build
kustomize build cluster/resources/my-cluster
```

## Step 4: Commit to Git

```bash
git add config/organization.libsonnet
git add cluster/specs/my-cluster.jsonnet
git add cluster/resources/my-cluster/generated/
git commit -m "cluster: add my-cluster configuration"
git push
```

## Step 5: Bootstrap the Cluster

The cluster resources are now in git, but you need to manually bootstrap before Flux can take over.

See [cluster/bootstrap/README.md](cluster/bootstrap/README.md) for detailed bootstrap procedures.

**Key steps:**
1. Create cluster via Terraform/other tool
2. Apply Vault Secrets Operator CRDs
3. Configure Vault authentication
4. Apply Flux CRDs
5. Create flux-system namespace
6. Apply VaultAuth and VaultStaticSecret for Flux git access
7. Apply cluster kustomization
8. Verify Flux is syncing

## What You've Created

After completing these steps, you have:

✅ **GitOps-managed cluster** - All changes through git
✅ **Flux automation** - Syncs every 5 minutes
✅ **Vault secrets** - No secrets in git
✅ **RBAC configured** - Realm-based access control
✅ **Three-tier structure** - cluster/, infra/, apps/

## Next Steps

### Add Infrastructure

Create infrastructure overlays:

```bash
mkdir -p infra/overlays/my-cluster
cp -r infra/overlays/example/* infra/overlays/my-cluster/
vim infra/overlays/my-cluster/kustomization.yaml
```

### Add Applications

Build your first app layer:

```bash
# Coming soon - see apps/ layer documentation
```

### Customize Realm

If the default production realm doesn't fit your needs:

```bash
cp cluster/realms/production_v0.libsonnet cluster/realms/custom_v0.libsonnet
vim cluster/realms/custom_v0.libsonnet
# Update your cluster spec to use custom realm
```

## Troubleshooting

### Build fails with "config/organization.libsonnet not found"

You need to create the config file:
```bash
cp config/organization.libsonnet.example config/organization.libsonnet
vim config/organization.libsonnet
```

### Jsonnet import errors

Make sure you're running build-cluster.sh from the framework root:
```bash
cd /path/to/kubernetes-gitops-framework
./build-cluster.sh my-cluster
```

### Kustomize fails to add resources

Check that YAML files were generated:
```bash
ls cluster/resources/my-cluster/generated/*.yaml
```

If empty, check jsonnet output for errors.

## Getting Help

- **Documentation:** See [docs/](docs/) directory
- **Examples:** See [examples/](examples/) directory
- **Issues:** GitHub Issues for bug reports
- **Consulting:** [KATN Solutions](https://katn-solutions.io) for professional support

## What's Next?

Once you have your first cluster working:

1. **Add more clusters** - Repeat steps 2-5 for each cluster
2. **Add infrastructure** - Populate infra/ layer with your stack
3. **Add applications** - Build apps/ layer for your services
4. **Iterate and improve** - Framework evolves with your needs

The framework grows with you - start simple, add complexity as needed.
