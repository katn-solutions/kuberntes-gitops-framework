# Bare-Metal vs Cloud Clusters

## Why Bare-Metal?

**Cost optimization for high-throughput workloads:**

Cloud providers (AWS, GCP, Azure) charge for:
- ✅ Ingress: **Free** (data coming in)
- ❌ Egress: **Expensive** (data going out)

For services with high data egress (market data feeds, large file downloads, streaming), bare-metal is dramatically cheaper.

**Example: Market data service**
- Sends 10TB/month to clients
- AWS egress: ~$900/month
- Bare-metal: Included in colo bandwidth

Over 12 months: **$10,800 savings per service**

## Key Differences

### Storage

| Feature | AWS (EKS) | Bare-Metal (Talos) |
|---------|-----------|---------------------|
| **Block storage** | EBS volumes (gp3, io2) | Local NVMe, Ceph RBD |
| **File storage** | EFS | NFS, CephFS |
| **Object storage** | S3 | MinIO, Ceph Object Gateway |
| **StorageClass** | aws-ebs-gp3 | local-path, ceph-block |
| **Dynamic provisioning** | ✅ Built-in | ⚠️ Requires setup |
| **Snapshots** | ✅ EBS snapshots | ⚠️ Manual or Velero |

**Critical:** Bare-metal StorageClasses must be explicitly defined. There's no default.

### Load Balancers

| Feature | AWS (EKS) | Bare-Metal (Talos) |
|---------|-----------|---------------------|
| **Type LoadBalancer** | AWS NLB/ALB | MetalLB, kube-vip |
| **Ingress** | AWS ALB Controller | NGINX Ingress |
| **External IPs** | Automatic | Static IP pool required |
| **TLS termination** | ALB/NLB | Ingress controller |
| **Cost** | Per LB (~$18/month) | Free (own IPs) |

**Critical:** Bare-metal requires L4 load balancer (MetalLB/kube-vip) to provide LoadBalancer service type.

### Autoscaling

| Feature | AWS (EKS) | Bare-Metal (Talos) |
|---------|-----------|---------------------|
| **Node autoscaling** | Cluster Autoscaler | ❌ Not available |
| **Node provisioning** | Karpenter | Manual |
| **Pod autoscaling** | HPA/VPA (same) | HPA/VPA (same) |

**Critical:** Bare-metal node capacity is fixed. Scale horizontally by adding more physical nodes (manual process).

### IAM / RBAC

| Feature | AWS (EKS) | Bare-Metal (Talos) |
|---------|-----------|---------------------|
| **Pod identity** | IRSA (IAM roles) | Service Accounts only |
| **AWS API access** | Automatic via IRSA | Requires credentials |
| **Secrets** | AWS Secrets Manager | Vault (recommended) |

**Critical:** Bare-metal pods can't use IRSA. Must use Vault or K8s secrets for credentials.

## Realm Patterns

### AWS Realms

**Characteristics:**
- Dynamic provisioning
- Cloud-native integrations
- Pay for what you use
- Fast scaling

**Use for:**
- Services with variable load
- AWS-integrated workloads
- Lower data egress services

### Bare-Metal Realms

**Characteristics:**
- Fixed capacity
- Manual provisioning
- Predictable costs
- High throughput

**Use for:**
- High-egress services
- Predictable load
- Cost-sensitive workloads
- Data-intensive applications

## Cluster Pairing: AWS + Bare-Metal

This framework uses **paired clusters** per realm:

### Production Realm
- **zulu** (AWS) - Primary production, autoscaling workloads
- **whiskey** (Bare-metal) - High-egress market data services

### Development Realm
- **charlie** (AWS) - Standard dev workloads
- **echo** (Bare-metal) - Testing bare-metal configs

**Strategy:** Deploy to both, route traffic based on workload characteristics.

## Configuration Differences

### StorageClass Example

**AWS (automatic):**
```yaml
# No explicit StorageClass needed - aws-ebs-gp3 is default
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data-volume
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 100Gi
  # storageClassName: aws-ebs-gp3  (implicit)
```

**Bare-metal (explicit):**
```yaml
# Must specify StorageClass - no default
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data-volume
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 100Gi
  storageClassName: local-path  # Required!
```

### Service LoadBalancer Example

**AWS (automatic):**
```yaml
apiVersion: v1
kind: Service
metadata:
  name: my-service
spec:
  type: LoadBalancer
  # AWS automatically provisions NLB
  ports:
    - port: 80
  selector:
    app: my-app
```

**Bare-metal (requires MetalLB):**
```yaml
apiVersion: v1
kind: Service
metadata:
  name: my-service
  annotations:
    metallb.universe.tf/address-pool: production-pool
spec:
  type: LoadBalancer
  loadBalancerIP: 10.0.0.100  # From MetalLB pool
  ports:
    - port: 80
  selector:
    app: my-app
```

### IAM/IRSA vs Vault

**AWS with IRSA:**
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: my-service
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::ACCOUNT:role/my-service
---
# Pod automatically gets AWS credentials
```

**Bare-metal with Vault:**
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: my-service
---
apiVersion: secrets.hashicorp.com/v1beta1
kind: VaultStaticSecret
metadata:
  name: my-service-aws-creds
spec:
  vaultAuthRef: my-service
  mount: aws
  path: my-service-role
  destination:
    name: aws-credentials
---
# Pod must explicitly mount aws-credentials secret
```

## Realm File Organization

Following this pattern:

```
cluster/realms/
├── production_v0.libsonnet          # AWS production
├── metal_prod_v0.libsonnet          # Bare-metal production
├── dev_v0.libsonnet                 # AWS development
└── metal_dev_v0.libsonnet           # Bare-metal development
```

### Why Separate Files?

1. **Different AWS accounts** - AWS vs bare-metal may use different accounts
2. **Different resource patterns** - No autoscaler, different storage
3. **Different RBAC** - May want different access controls
4. **Independent evolution** - Can update bare-metal pattern without affecting cloud

## Infrastructure Components

### Required for Bare-Metal

**Load Balancing:**
- MetalLB or kube-vip
- BGP configuration (optional)
- Static IP pool

**Storage:**
- local-path-provisioner (simple)
- Ceph (production)
- Longhorn (alternative)

**Ingress:**
- NGINX Ingress Controller
- Cert-manager for TLS
- External-DNS (optional)

**Monitoring:**
- Node exporter (hardware metrics)
- SMART monitoring (disk health)
- Temperature sensors

### Optional for Cloud (Bare-Metal Needs)

**Not needed on AWS:**
- ❌ MetalLB (AWS provides LoadBalancers)
- ❌ Ceph (EBS provides storage)
- ❌ Hardware monitoring (AWS manages)

**Must have on bare-metal:**
- ✅ MetalLB/kube-vip
- ✅ Storage provisioner
- ✅ Hardware monitoring

## Cost Comparison Example

**High-egress service: 50TB/month data transfer**

### AWS Cost
```
Compute (5 x m5.2xlarge):   $730/month
EBS (5TB):                  $500/month
Data egress (50TB):         $4,500/month
Load Balancers (2):         $36/month
---
Total:                      $5,766/month
Annual:                     $69,192
```

### Bare-Metal Cost
```
Hardware (5 servers):       $3,000/month (amortized)
Colocation:                 $1,500/month
Bandwidth (included):       $0/month
---
Total:                      $4,500/month
Annual:                     $54,000

Savings:                    $15,192/year (22%)
```

**Break-even:** Hardware pays for itself in ~18 months for high-egress workloads.

## When to Use Each

### Use AWS/Cloud When:
- 🔄 Load is variable (autoscaling valuable)
- 🚀 Rapid provisioning needed
- ☁️ Using cloud-native services (RDS, S3, etc.)
- 📉 Low data egress
- 💸 CapEx avoidance preferred

### Use Bare-Metal When:
- 📊 High data egress (10+ TB/month)
- 📈 Predictable load
- 💰 Cost optimization critical
- ⚡ Network latency sensitive
- 🔒 Data sovereignty requirements

### Use Hybrid (Recommended):
- 💚 Best of both worlds
- ⚖️ Route traffic based on workload
- 🛡️ Redundancy across providers
- 💡 Optimize for cost + performance

## Migration Strategy

### Moving AWS → Bare-Metal

1. **Deploy to both environments**
2. **Test on bare-metal thoroughly** (storage, networking)
3. **Route small % of traffic** to bare-metal
4. **Monitor costs and performance**
5. **Gradually shift traffic**
6. **Decommission AWS when confident**

### Critical: Test These on Bare-Metal

- ✅ PVC provisioning (StorageClass works?)
- ✅ LoadBalancer service (MetalLB configured?)
- ✅ Ingress traffic (DNS pointing correctly?)
- ✅ Inter-pod networking (CNI working?)
- ✅ Egress traffic (routing correct?)
- ✅ Monitoring/metrics (node exporter?)

## Common Pitfalls

### ❌ Assuming EBS Works on Bare-Metal

**Problem:** PVCs fail with "no storage class available"

**Solution:** Install and configure storage provisioner (Ceph, local-path, etc.)

### ❌ Assuming LoadBalancer Type Works

**Problem:** Services stuck in "pending" state

**Solution:** Install MetalLB or kube-vip, configure IP pools

### ❌ Forgetting IRSA Doesn't Work

**Problem:** Pods can't access AWS APIs

**Solution:** Use Vault for credentials, mount as secrets

### ❌ Not Monitoring Hardware

**Problem:** Disk failures, overheating go unnoticed

**Solution:** Install hardware monitoring (SMART, IPMI, temperature sensors)

## Realm Configuration Examples

### AWS Production Realm

```jsonnet
// cluster/realms/production_v0.libsonnet
local aws = import '../cloud_providers/aws/accounts.libsonnet';

{
  resources(cluster, aws_account_number, aws_region):: {
    // Include AWS-specific resources:
    // - Cluster Autoscaler
    // - IRSA ServiceAccounts
    // - EBS CSI Driver
    // - AWS Load Balancer Controller
  }
}
```

### Bare-Metal Production Realm

```jsonnet
// cluster/realms/metal_prod_v0.libsonnet
{
  resources(cluster, datacenter, ip_range):: {
    // Include bare-metal-specific resources:
    // - MetalLB configuration
    // - Ceph StorageClass
    // - Hardware monitoring
    // - Static node configs
    // No autoscaler, no IRSA, no cloud integrations
  }
}
```

## Summary

Bare-metal clusters trade **operational complexity** for **cost savings**:

**Bare-Metal Pros:**
- ✅ Much cheaper for high-egress
- ✅ Predictable costs
- ✅ Full hardware control
- ✅ No cloud vendor lock-in

**Bare-Metal Cons:**
- ❌ Manual node provisioning
- ❌ No autoscaling
- ❌ More infrastructure to manage
- ❌ Longer hardware lead times

**Recommended:** Use hybrid approach - AWS for agility, bare-metal for cost optimization of high-throughput services.
