# Image Automation Pattern

## The "latest" Tag as Canary

**Critical Safety Pattern:** All application images in git use the `:latest` tag. This is **intentionally wrong** and serves as a canary to detect broken automation.

### How It Works

```
Developer writes jsonnet:
  image: 'ecr.aws/account-service:latest'
                                  ^^^^^^
                          Placeholder, never deployed

↓ Jsonnet build generates YAML

Git contains:
  image: 444444444444.dkr.ecr.us-east-1.amazonaws.com/account-service:latest

↓ Flux ImageUpdateAutomation runs

Kustomization.yaml updated:
  images:
    - name: 444444444444.dkr.ecr.us-east-1.amazonaws.com/account-service
      newTag: v0.2.18  #{"$imagepolicy": "prod-01:account-service:tag"}

↓ Kustomize patches on deployment

Pod runs:
  image: 444444444444.dkr.ecr.us-east-1.amazonaws.com/account-service:v0.2.18
```

### Why This Pattern?

**Problem:** How do you know if image automation is broken?

**Without canary pattern:**
- Automation fails silently
- Old versions keep running
- No obvious indication of failure
- Deployments appear successful but nothing updates

**With canary pattern:**
- Automation failure = `:latest` tag appears in cluster
- Immediately obvious something is wrong
- Alerts can trigger on `:latest` tag presence
- Forces investigation before production impact

### The Safety Mechanism

`:latest` tag serves as **proof of automation health:**

✅ **Automation working:**
```bash
# Git has placeholder
$ grep 'image:' apps/resources/prod-01/generated/account-service.yaml
image: ecr.aws/account-service:latest

# Kustomization has real version
$ grep 'newTag:' apps/resources/prod-01/kustomization.yaml
newTag: v0.2.18

# Cluster runs real version
$ kubectl get pod account-service-xxx -n prod-01 -o json | jq '.spec.containers[0].image'
"ecr.aws/account-service:v0.2.18"
```

❌ **Automation broken:**
```bash
# Git has placeholder (same as before)
$ grep 'image:' apps/resources/prod-01/generated/account-service.yaml
image: ecr.aws/account-service:latest

# Kustomization MISSING newTag or stale
$ grep 'newTag:' apps/resources/prod-01/kustomization.yaml
# (no output or old version)

# Cluster runs :latest (WRONG!)
$ kubectl get pod account-service-xxx -n prod-01 -o json | jq '.spec.containers[0].image'
"ecr.aws/account-service:latest"
```

## FluxCD Image Automation Components

The pattern relies on three Flux CRDs:

### 1. ImageRepository
Points to container registry (ECR, Docker Hub, etc.)

```yaml
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImageRepository
metadata:
  name: account-service
  namespace: prod-01
spec:
  image: 444444444444.dkr.ecr.us-east-1.amazonaws.com/account-service
  interval: 5m
```

Lists all available tags in the registry.

### 2. ImagePolicy
Determines which tag is "latest" based on semver

```yaml
apiVersion: image.toolkit.fluxcd.io/v1beta2
kind: ImagePolicy
metadata:
  name: account-service
  namespace: prod-01
spec:
  imageRepositoryRef:
    name: account-service
  policy:
    semver:
      range: '>=0.0.0'  # Auto-deploy newest semver tag
    # OR
    semver:
      range: '0.2.18'   # Pin to specific version
```

**Floating range:** Auto-deploy latest matching semver (dev environments)
**Pinned version:** Manual control via version string (production)

### 3. ImageUpdateAutomation
Updates git with new image tags

```yaml
apiVersion: image.toolkit.fluxcd.io/v1beta1
kind: ImageUpdateAutomation
metadata:
  name: prod-01
  namespace: flux-system
spec:
  sourceRef:
    kind: GitRepository
    name: control-kubernetes
  git:
    checkout:
      ref:
        branch: main
    commit:
      author:
        name: flux-image-automation
        email: flux@example.com
      messageTemplate: |
        {{range .Updated.Images}}{{println .}}{{end}}
    push:
      branch: main
  interval: 5m
  update:
    path: ./apps/resources/prod-01
    strategy: Setters
```

Commits changes back to git, updating `kustomization.yaml`.

## Deployment Workflows

### Dev Environment (Auto-Deploy)

```yaml
# ImagePolicy with floating range
policy:
  semver:
    range: '>=0.0.0'
```

**Workflow:**
1. CI builds image, tags with semver: `v0.2.19`
2. Pushes to ECR
3. ImageRepository detects new tag (5min)
4. ImagePolicy selects v0.2.19 as latest
5. ImageUpdateAutomation updates kustomization.yaml
6. Commits to git
7. Flux syncs from git
8. New version deployed

**Timeline:** ~10 minutes from CI push to production

### Production Environment (Manual Control)

```yaml
# ImagePolicy with pinned version
policy:
  semver:
    range: '0.2.18'
```

**Workflow:**
1. Dev auto-deploys v0.2.19
2. Test in dev for days/weeks
3. Product manager approves for production
4. Update ImagePolicy: `range: '0.2.19'`
5. ImageUpdateAutomation updates kustomization.yaml
6. Flux deploys v0.2.19 to production

**Control:** Human approval required, no automatic production deploys

### Rollback

**Simple:** Update ImagePolicy to previous version

```yaml
# Rollback from v0.2.19 to v0.2.18
policy:
  semver:
    range: '0.2.18'
```

ImageUpdateAutomation will commit the change, Flux will deploy.

**Timeline:** ~5-10 minutes for rollback to complete

## Detection and Alerting

### Git-Level Detection

**Check for stale image tags:**
```bash
# Should show recent commit timestamps
git log --oneline --since='1 hour ago' -- apps/resources/prod-01/kustomization.yaml

# If empty, automation might be stuck
```

### Cluster-Level Detection

**Alert on :latest tags in production:**
```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: image-automation-health
spec:
  groups:
    - name: image-automation
      interval: 1m
      rules:
        - alert: LatestTagInProduction
          expr: |
            count(kube_pod_container_info{
              namespace=~"prod-.*",
              image=~".*:latest"
            }) > 0
          for: 5m
          labels:
            severity: critical
          annotations:
            summary: "Pod running :latest tag in production"
            description: "Image automation is broken - pod {{ $labels.pod }} running :latest"
```

**Dashboard query:**
```promql
# Count of pods running :latest per namespace
count by (namespace) (kube_pod_container_info{image=~".*:latest"})
```

### Flux Health Check

**Check ImageUpdateAutomation status:**
```bash
kubectl get imageupdateautomations -A
kubectl describe imageupdateautomation prod-01 -n flux-system
```

Look for errors:
- Git authentication failures
- Registry authentication failures
- Semver parse errors
- Commit/push failures

## Common Issues

### Issue: :latest Tags Appearing in Production

**Symptoms:**
- Pods running `:latest` tag
- Kustomization.yaml missing `newTag` entries

**Causes:**
1. ImageUpdateAutomation not running
2. Git authentication broken
3. ECR authentication expired
4. ImagePolicy misconfigured

**Resolution:**
```bash
# Check ImageUpdateAutomation status
kubectl describe imageupdateautomation prod-01 -n flux-system

# Check ImageRepository can access ECR
kubectl describe imagerepository account-service -n prod-01

# Check ImagePolicy
kubectl describe imagepolicy account-service -n prod-01

# Force reconciliation
flux reconcile image repository account-service -n prod-01
flux reconcile image update prod-01 -n flux-system
```

### Issue: Images Not Updating

**Symptoms:**
- New images pushed to ECR
- Kustomization.yaml not updating
- Deployments stuck on old version

**Causes:**
1. ImagePolicy semver range doesn't match new tags
2. ImageRepository interval too long
3. ImageUpdateAutomation path wrong

**Resolution:**
```bash
# Check what tags ImageRepository sees
kubectl get imagerepository account-service -n prod-01 -o yaml

# Check what tag ImagePolicy selected
kubectl get imagepolicy account-service -n prod-01 -o yaml

# Verify path in ImageUpdateAutomation
kubectl get imageupdateautomation prod-01 -n flux-system -o yaml
```

### Issue: Wrong Version Deployed

**Symptoms:**
- Kustomization.yaml has correct version
- Pods running different version

**Causes:**
1. Kustomization not reconciled
2. Image pull errors
3. Deployment rollout stuck

**Resolution:**
```bash
# Force Flux reconciliation
flux reconcile kustomization apps-prod-01

# Check deployment status
kubectl rollout status deployment account-service -n prod-01

# Check image pull errors
kubectl describe pod account-service-xxx -n prod-01
```

## Best Practices

### 1. Always Use Semver Tags

**Good:**
```
v0.2.18
v1.0.0-rc.1
v2.1.3+build.42
```

**Bad:**
```
latest
main
commit-abc123
```

ImagePolicy semver ranges require proper semantic versioning.

### 2. Different Strategies Per Environment

**Dev:** Floating range, auto-deploy
```yaml
policy:
  semver:
    range: '>=0.0.0'
```

**Production:** Pinned versions, manual promotion
```yaml
policy:
  semver:
    range: '0.2.18'
```

### 3. Monitor Image Automation Health

Essential alerts:
- `:latest` tags in production namespaces
- ImageUpdateAutomation reconciliation failures
- Stale kustomization.yaml (no updates in 24h)
- ImageRepository authentication failures

### 4. Immutable Registry Tags

Configure ECR/registry for **immutable tags:**
- Cannot overwrite existing tag
- Forces proper versioning
- Prevents "v0.2.18 changed under us" issues

### 5. Test Image Automation in Dev First

Before using in production:
1. Deploy to dev with floating range
2. Verify auto-updates work
3. Test rollback procedure
4. Validate alerting triggers
5. Then enable for production with pinned versions

## Security Considerations

### Registry Authentication

ImageRepository needs credentials to access private registries:

**AWS ECR (IRSA):**
```yaml
spec:
  secretRef:
    name: ecr-credentials
  provider: aws
```

**ServiceAccount with IRSA:**
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: image-reflector-controller
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::ACCOUNT:role/image-reflector
```

### Git Authentication

ImageUpdateAutomation needs git write access:

**SSH Key:**
```yaml
spec:
  git:
    checkout:
      ref:
        branch: main
    commit:
      author:
        name: flux
        email: flux@example.com
    push:
      branch: main
  sourceRef:
    kind: GitRepository
    name: control-kubernetes  # References secret with SSH key
```

**GitRepository secret:**
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: flux-system
  namespace: flux-system
type: Opaque
data:
  identity: <base64-encoded-ssh-private-key>
  known_hosts: <base64-encoded-known-hosts>
```

### Least Privilege

ImageUpdateAutomation should only update image tags:
- Read access to entire repo
- Write access ONLY to `apps/resources/*/kustomization.yaml`
- Use branch protection rules
- Require PR reviews for manual ImagePolicy changes

## Framework Integration

This pattern is integrated into the framework:

**libsonnet/imagepolicies/v0.libsonnet** - ImagePolicy factory
**libsonnet/imagerepositories/v0.libsonnet** - ImageRepository factory
**libsonnet/imageupdateautomations/v0.libsonnet** - ImageUpdateAutomation factory

Organizations should:
1. Use `:latest` in all app jsonnet
2. Let ImageUpdateAutomation manage actual versions
3. Alert on `:latest` in production
4. Use the canary pattern as automation health check

## Summary

The `:latest` tag pattern provides:

✅ **Automation health monitoring** - Broken automation is immediately obvious
✅ **Separation of concerns** - Developers don't manage versions
✅ **Consistent workflow** - Same pattern across all services
✅ **Safety** - Impossible to accidentally deploy `:latest` if automation works
✅ **Auditability** - All version changes committed to git

**Remember:** If you see `:latest` running in production, **automation is broken**. This is by design - it forces investigation and prevents silent failures.
