# Kubernetes GitOps Framework

**Battle-tested three-tier GitOps framework for production Kubernetes operations**

*Aut viam inveniemus, aut faciemus* (Either we will find a way, or we'll make one)

## What Is This?

A production-proven GitOps framework extracted from a fintech cryptocurrency trading platform managing 73 microservices across 11 Kubernetes clusters. This framework enables:

- **Junior engineers to ship features** without understanding Kubernetes internals
- **Mid-level engineers to operate infrastructure** independently
- **Organizations to own their platform** without ongoing consultant dependency

## The Three-Tier Architecture

```
cluster/    Foundation Layer (Jsonnet)
            ├─ Flux, RBAC, cluster bootstrap
            └─ Changes rarely, affects entire cluster

infra/      Shock Absorber Layer (Kustomize)
            ├─ Infrastructure experimentation
            ├─ Phased rollouts (dev → prod/int)
            └─ Blast radius containment

apps/       Application Layer (Jsonnet)
            ├─ Business services
            └─ Safe, rapid iteration
```

### Why Three Tiers?

**Not about technology - about risk management and cognitive load:**

- `cluster/` - Changes affect everything, requires deep expertise, changes rarely
- `infra/` - Needs independent version control per cluster for safe rollouts
- `apps/` - High iteration velocity, isolated blast radius

**Key Insight:** Product engineers don't need to understand monitoring infrastructure. Infrastructure engineers don't need to understand cluster bootstrap. Platform engineers handle the deep magic.

## Philosophy

### "Shouldn't Have To Care"

The three tiers separate concerns by **role**, not just technology:

- Product engineers deploy features without caring about cert-manager
- Infrastructure engineers upgrade Prometheus without touching app configs
- Platform engineers handle cluster foundations once

This isn't about hiding information (it's GitOps - everything is visible), it's about **cognitive load management** that enables team autonomy.

### The Shock Absorber Pattern

The `infra/` layer solves two critical problems:

1. **Experimentation** - Try new tech before abstracting to jsonnet
2. **Blast Radius Containment** - Infrastructure changes need phased rollouts

**Example:** kube-prometheus is stable, but when you DO upgrade:
- Test in dev for 2 weeks
- Promote to internal for 2 weeks
- Finally upgrade production

You cannot big-bang upgrade monitoring across all clusters. The `infra/` layer's Kustomize overlays enable independent version control per cluster.

## Quick Start

**Prerequisites:**
- [jsonnet](https://jsonnet.org/)
- [gojsontoyaml](https://github.com/brancz/gojsontoyaml)
- [kustomize](https://kustomize.io/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)

**Get Started:**

```bash
# 1. Clone the framework
git clone https://github.com/katn-solutions/kubernetes-gitops-framework.git
cd kubernetes-gitops-framework

# 2. Create your organization config
cp config/organization.libsonnet.example config/organization.libsonnet
vim config/organization.libsonnet  # Customize for your org

# 3. Explore examples
cd examples/minimal  # Start here - simplest possible setup
cd examples/small-company  # Realistic startup scale
cd examples/enterprise  # Production-scale reference
```

## What's Included

### Core Libraries (libsonnet/)

Battle-tested factories for:
- **Databases:** PostgreSQL + TimescaleDB, ClickHouse, Neo4j
- **Streaming:** Kafka (Strimzi), Redis (standalone/sentinel/cluster)
- **GitOps:** Flux resources (Kustomizations, ImagePolicies, GitRepositories)
- **Secrets:** Vault integration (VaultAuth, VaultStaticSecret)
- **Monitoring:** Prometheus rules, ServiceMonitors, PodMonitors
- **Autoscaling:** HPA, VPA, KEDA ScaledObjects
- **40+ more** K8s resource factories

### Framework Patterns

- Three-tier separation (cluster/infra/apps)
- Realm-based RBAC (prod/int/dev)
- Cluster pairing strategy (alpha/bravo for zero-downtime replacements)
- Image automation with Flux
- Secrets management with Vault
- Phased infrastructure rollouts

### Documentation

- **Architecture guides** - Why this exists, how it works
- **Decision guides** - What goes in each layer
- **Migration guides** - Moving from helm/kustomize/manual
- **Operational runbooks** - Bootstrap, upgrades, incident response

## Who This Is For

### Startups

Get enterprise-grade infrastructure without enterprise costs:
- Production-ready from day one
- Junior engineers can maintain it
- No expensive senior engineers on permanent payroll

### Scale-ups

Tame the YAML sprawl:
- Replace copy-paste chaos with deterministic builds
- Establish engineering standards
- Enable team autonomy through proper separation

### Enterprises

Modern GitOps without vendor lock-in:
- Complete ownership of infrastructure code
- Compliance-friendly (everything auditable through git)
- Battle-tested at production scale

## The Value Proposition

**What's Free (Open Source):**
- Framework code and patterns
- Complete documentation
- Reference implementations
- Testing tools

**What's Not (Consulting):**
- Initial setup and bootstrap
- Migration from existing systems
- Team training
- Architecture review
- Understanding what belongs where
- Production support

The code is table stakes. The **wisdom** is the product.

## Real Results

This framework powers a production fintech platform with:
- 73 microservices
- 11 Kubernetes clusters (AWS + bare-metal)
- Zero security incidents from code quality
- 85% MTTR reduction through systematic operations
- 76% cost reduction through multi-cloud optimization

## Documentation

- [Architecture](docs/ARCHITECTURE.md) - The three-tier model deep dive
- [Layer Decision Guide](docs/LAYER_DECISION_GUIDE.md) - What goes where
- [Shock Absorber Pattern](docs/SHOCK_ABSORBER.md) - Why infra/ exists
- [Bootstrap Guide](docs/BOOTSTRAP.md) - Cluster setup procedures
- [Migration Guide](docs/MIGRATION.md) - Moving from existing setups

## Examples

- [Minimal](examples/minimal/) - Simplest viable setup (1 cluster, 1 app)
- [Small Company](examples/small-company/) - Realistic startup (2 clusters, ~10 services)
- [Enterprise](examples/enterprise/) - Production scale (multi-cluster fintech)

## Contributing

This framework is extracted from production use. Contributions welcome, especially:
- Additional infrastructure factories (libsonnet/)
- Documentation improvements
- Bug fixes in existing patterns
- New example implementations

## License

MIT License - See [LICENSE](LICENSE) for details

## Support

**Community Support:**
- GitHub Issues for bug reports
- GitHub Discussions for questions

**Professional Support:**
- Bootstrap consulting (1-2 weeks)
- Migration services (2-4 weeks)
- Team training workshops (1 week)
- Architecture review (1-2 days)
- Production support retainers

Contact: [KATN Solutions](https://katn-solutions.io)

## Credits

Battle-tested framework extracted from production fintech infrastructure. Proven at scale managing high-availability cryptocurrency trading platform.

Developed by [Nik Ogura](https://github.com/nikogura) with 25+ years experience across Apple, AWS, Scribd, and startups.

---

**This is not theory. This is how production works.**
