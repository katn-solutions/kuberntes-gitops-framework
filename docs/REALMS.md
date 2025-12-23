# Realm Model - Trust Boundaries

## What Are Realms?

Realms are **security and trust boundaries** that define:
- Who can access what (RBAC policies)
- What data lives where
- How strictly changes are controlled
- Recovery time objectives (RTO)

**Realms are NOT environments.** You can have multiple environments within a realm.

## The Three Realms

### Internal Realm - HIGHEST Trust

**Purpose:** Business-critical infrastructure that everything else depends on

**Contains:**
- Identity/Authentication (Dex IDP, OIDC providers)
- Central observability (Prometheus federation, Loki aggregation, Grafana)
- Secrets management (Vault)
- GitOps control plane (can trigger deployments to prod)
- Internal tools (depctl, ffctl, admin dashboards)
- CI/CD infrastructure

**Characteristics:**
- ⚠️ **No customer data** - but company can't function without it
- ⚠️ **Highest scrutiny** - compromise affects EVERYTHING
- ⚠️ **Strictest RBAC** - very limited access
- ⚠️ **Slowest changes** - tested exhaustively
- ⚠️ **Highest availability** - single point of failure for company

**Why highest trust?**

If internal realm is compromised:
- Attacker can access all other clusters (auth provider)
- Can view all logs/metrics across company (observability)
- Can read all secrets (Vault)
- Can deploy to production (GitOps control)
- Can impersonate any user (OIDC)

**Example clusters:** alpha (AWS internal)

---

### Production Realm - High Trust

**Purpose:** Customer-facing services and data

**Contains:**
- Customer-facing applications
- Customer data (transactions, PII, financial records)
- Public APIs
- Payment processing
- Trading engines

**Characteristics:**
- ⚠️ **Contains customer data** - privacy/compliance critical
- ⚠️ **High availability** - customer impact if down
- ⚠️ **Strict RBAC** - limited to ops + read-only for engineering
- ⚠️ **Controlled changes** - manual deployments via depctl
- ⚠️ **Regular audits** - compliance requirements

**Why high trust but not highest?**

Compromise affects customers directly, but doesn't give access to:
- Other production clusters
- Internal infrastructure
- Authentication for other systems

It's isolated damage, not cascading failure.

**Example clusters:** zulu (AWS prod), whiskey (bare-metal prod)

---

### Development Realm - Lower Trust

**Purpose:** Testing, experimentation, staging environments

**Contains:**
- Development workloads
- Staging environments (pre-production testing)
- Performance testing
- Feature branch deployments
- Learning/onboarding environments

**Characteristics:**
- ✅ **No customer data** - synthetic or anonymized only
- ✅ **Lower availability** - can tolerate downtime
- ✅ **Permissive RBAC** - engineers can experiment
- ✅ **Rapid changes** - auto-deploy on merge
- ✅ **No compliance burden** - not regulated

**Why lower trust?**

Compromise has minimal business impact:
- No customer data exposed
- No production systems affected
- Easy to rebuild from scratch
- Expected to break frequently

**Example clusters:** charlie (AWS dev), echo (bare-metal dev)

---

## Trust Hierarchy

```
Internal Realm    ← Infrastructure for everything
    ↓
    ├─→ Production Realm    ← Customer data/services
    │
    └─→ Development Realm   ← Testing/experiments
```

**Key relationships:**
- Internal provides services TO production and dev
- Production and dev DO NOT talk to each other
- Internal can access prod/dev for monitoring
- Prod/dev CANNOT access internal (only consume services)

## Realm RBAC Patterns

### Internal Realm

**Highest scrutiny - most restricted access**

| Group | Access | Justification |
|-------|--------|---------------|
| **admin** | cluster-admin | Break-glass only, 2FA required |
| **ops** | Read + limited write | Infrastructure maintenance |
| **engineering** | Read + logs | Debugging only |

**Rationale:**
- Very few people need access
- Changes are rare and carefully planned
- Access is logged and audited
- MFA required for all access

### Production Realm

**High scrutiny - controlled access**

| Group | Access | Justification |
|-------|--------|---------------|
| **admin** | cluster-admin | Emergency access only |
| **ops** | Read + scale + logs | Operations and incident response |
| **engineering** | Read + logs | Application debugging |

**Rationale:**
- Ops can scale deployments, view logs, port-forward
- Engineering can debug their services
- No write access to deployments (GitOps only)
- All changes via git for audit trail

### Development Realm

**Lower scrutiny - permissive access**

| Group | Access | Justification |
|-------|--------|---------------|
| **admin** | cluster-admin | Full access |
| **ops** | cluster-admin | Infrastructure testing |
| **engineering** | Read + write (namespaced) | Deploy and test features |
| **onboarding** | Read + write (personal namespace) | Learning environment |

**Rationale:**
- Engineers need freedom to experiment
- Breaking dev is expected and acceptable
- Fast iteration more important than stability
- No customer impact if compromised

## Infrastructure Rollout Strategy

### Critical Infrastructure (kube-prometheus, cert-manager, ingress)

**Order of rollout:**
```
1. Dev cluster (charlie)       - Test new version, 1-2 weeks
2. Internal cluster (alpha)    - Validate with business workloads, 1-2 weeks
3. Production clusters (zulu)  - Deploy to production, only after 4+ weeks testing
```

**Why this order?**

1. **Dev first** - Safe to break, catches obvious issues
2. **Internal second** - Business-critical but internal-only, validates real load
3. **Production last** - Customer impact, only after thorough validation

**Special case: Internal gets it BEFORE production**

Even though internal is highest trust, it gets infrastructure updates before production because:
- Internal infrastructure is complex (federation, aggregation, etc.)
- Better to find bugs in internal than production
- Internal team can handle issues quickly
- Customer-facing impact is indirect (monitoring delayed, not down)

### Application Deployments

Different pattern:

```
1. Dev cluster         - Auto-deploy on merge
2. Staging (in dev)    - Auto-deploy, manual testing
3. Production          - Manual promotion via depctl
```

Internal realm doesn't run customer applications.

## Security Posture by Realm

### Internal Realm Security

**Strictest controls:**
- Multi-factor authentication required
- IP allowlisting for admin access
- Audit logs to separate system
- Secrets in Vault, never in configs
- Change control process required
- Penetration testing quarterly

### Production Realm Security

**Strict controls:**
- Multi-factor authentication required
- Customer data encrypted at rest
- PII access logged and monitored
- Compliance scanning automated
- Change control for schema changes
- Annual audits

### Development Realm Security

**Standard controls:**
- Single-factor authentication
- No real customer data
- Test secrets rotated monthly
- Experimental security features
- Learn-by-breaking encouraged

## Common Mistakes

### ❌ "Internal is just for internal tools"

**Wrong.** Internal is for infrastructure that EVERYTHING depends on. It's not a dumping ground for company tools.

**Correct:** Internal runs identity, observability, secrets - the foundational infrastructure.

### ❌ "Dev → Int → Prod rollout order"

**Wrong.** Internal isn't a stepping stone between dev and prod.

**Correct:** Dev → Int (for infra) and Dev → Stage → Prod (for apps). Different rollout patterns.

### ❌ "Internal can have lower availability than prod"

**Wrong.** If internal is down, everything breaks. It needs HIGHER availability.

**Correct:** Internal realm requires redundancy, backups, and DR plans equal to or better than production.

### ❌ "Production is the most sensitive realm"

**Wrong.** Internal realm compromise is worse - it's the skeleton key.

**Correct:** Internal realm should have the STRICTEST access controls and change management.

## Realm Design Questions

When deciding what realm a workload belongs in, ask:

### 1. "Does it contain customer data?"
- **Yes** → Production realm
- **No** → Continue...

### 2. "Do other systems depend on it?"
- **Yes** → Internal realm
- **No** → Continue...

### 3. "Is it experimental or in development?"
- **Yes** → Development realm
- **No** → Review questions again

### Examples

**Dex IDP** → Internal (auth for everything)
**Prometheus Federation** → Internal (metrics from everywhere)
**Customer API** → Production (customer data)
**New feature branch** → Development (experimental)
**Load testing tool** → Development (synthetic traffic)
**Grafana dashboards** → Internal (observability for everything)
**Payment processing** → Production (customer funds)

## Migration Between Realms

### Promoting Dev → Production

1. Service tested in dev
2. Security review passed
3. Compliance approval (if customer data)
4. Documentation complete
5. Runbooks written
6. Deploy to production realm

### Moving to Internal Realm

**Very rare.** Only if:
- Service becomes foundational
- Multiple systems depend on it
- Downtime affects company operations
- Requires highest trust/security

**Process:**
1. Architecture review
2. Security audit
3. Redundancy planning
4. Disaster recovery plan
5. Gradual migration with fallbacks

## Monitoring by Realm

### Internal Realm

**Most comprehensive monitoring:**
- Federated metrics from all clusters
- Centralized logs from all clusters
- Custom dashboards per service
- Alerting to on-call + escalation
- Synthetic monitoring of services

### Production Realm

**Customer-focused monitoring:**
- Application metrics
- Customer transaction metrics
- SLA/SLO tracking
- Business metrics
- Customer-facing alerts

### Development Realm

**Basic monitoring:**
- Application metrics
- Error rates
- Resource usage
- No on-call (break during business hours only)

## Summary

The realm model is about **trust boundaries and blast radius**:

- **Internal** - Infrastructure for everything (highest trust)
- **Production** - Customer-facing (high trust, customer data)
- **Development** - Testing and experimentation (lower trust)

The counter-intuitive insight: **Internal realm is MORE critical than production** because it's the foundation everything else depends on. Treat it with appropriate paranoia.
