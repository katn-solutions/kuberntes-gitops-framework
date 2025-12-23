# Jsonnet Bundler Integration

The framework uses [jsonnet-bundler](https://github.com/jsonnet-bundler/jsonnet-bundler) for dependency management, following the same pattern as kube-prometheus and other production jsonnet projects.

## Why jsonnet-bundler?

**Advantages over git submodules:**

✅ **Version pinning** - Lock to specific library versions
✅ **Dependency resolution** - Handles transitive dependencies
✅ **Standard pattern** - Used by kube-prometheus, grafonnet, etc.
✅ **Simple workflow** - `jb install` and you're done
✅ **Works everywhere** - CI, local dev, no special git config

**Why NOT git submodules:**
- Painful to update (recursive init, detached HEAD states)
- Manual dependency resolution
- CI/CD complexity
- Everyone who's used them has war stories

## Installation

```bash
# Install jsonnet-bundler
go install -a github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest

# Verify installation
jb --version
```

## Framework Setup

The framework's `jsonnetfile.json` defines dependencies:

```json
{
  "version": 1,
  "dependencies": [
    {
      "source": {
        "git": {
          "remote": "https://github.com/katn-solutions/jsonnet-k8s-libsonnet.git",
          "subdir": ""
        }
      },
      "version": "main"
    }
  ],
  "legacyImports": true
}
```

**Key fields:**
- `version` - jsonnet-bundler format version
- `dependencies` - Array of library dependencies
- `legacyImports` - Allow imports without package prefix (simpler)

## Workflow

### Initial Setup (First Time)

```bash
cd kubernetes-gitops-framework

# Install dependencies (creates vendor/)
jb install

# Verify libraries installed
ls vendor/
# Should see: jsonnet-k8s-libsonnet/
```

This creates:
- `vendor/` - Downloaded dependencies
- `jsonnetfile.lock.json` - Locked versions (commit this!)

### Building Resources

```bash
# Build uses vendor/ automatically
./build-cluster.sh my-cluster

# Jsonnet imports from vendor/
jsonnet -J vendor -m output/ cluster/specs/my-cluster.jsonnet
```

### Updating Dependencies

```bash
# Update to latest version
jb update

# Or update specific dependency
jb update github.com/katn-solutions/jsonnet-k8s-libsonnet

# Review changes
git diff jsonnetfile.lock.json

# Test
./build-cluster.sh my-cluster

# Commit lock file if everything works
git add jsonnetfile.lock.json
git commit -m "deps: update jsonnet-k8s-libsonnet"
```

### Pinning to Specific Version

**Recommended for production:**

```bash
# Edit jsonnetfile.json
vim jsonnetfile.json

# Change version to specific tag/commit
{
  "dependencies": [
    {
      "source": {
        "git": {
          "remote": "https://github.com/katn-solutions/jsonnet-k8s-libsonnet.git"
        }
      },
      "version": "v1.2.0"  # Specific tag
    }
  ]
}

# Reinstall
jb install

# Test and commit
./build-cluster.sh my-cluster
git add jsonnetfile.json jsonnetfile.lock.json
git commit -m "deps: pin jsonnet-k8s-libsonnet to v1.2.0"
```

## Import Patterns

With `legacyImports: true`, imports work intuitively:

```jsonnet
// Import from vendor/
local postgres = import 'postgres/postgres-v2.libsonnet';
local kafka = import 'kafkas/v1.libsonnet';
local flux = import 'kustomizations/v0.libsonnet';

// Use factories
postgres.resources(...) +
kafka.resources(...) +
flux.resources(...)
```

**Without legacyImports**, you'd need:
```jsonnet
// More verbose
local postgres = import 'github.com/katn-solutions/jsonnet-k8s-libsonnet/postgres/postgres-v2.libsonnet';
```

We enable `legacyImports` for simpler code.

## Git Workflow

### What to Commit

✅ **Commit:**
- `jsonnetfile.json` - Dependency declarations
- `jsonnetfile.lock.json` - Locked versions

❌ **Don't commit:**
- `vendor/` - Downloaded dependencies (in .gitignore)

### Why Commit Lock File?

The lock file ensures everyone uses identical dependency versions:

```bash
# Developer A
jb install  # Gets version from lock file

# Developer B
jb install  # Gets SAME version from lock file

# CI/CD
jb install  # Gets SAME version from lock file
```

Without lock file, everyone might get different versions → breakage.

## CI/CD Integration

### GitHub Actions Example

```yaml
name: Build Cluster Resources

on: [push, pull_request]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3

      - name: Install Go
        uses: actions/setup-go@v4
        with:
          go-version: '1.21'

      - name: Install jsonnet tools
        run: |
          go install github.com/google/go-jsonnet/cmd/jsonnet@latest
          go install github.com/brancz/gojsontoyaml@latest
          go install -a github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest

      - name: Install jsonnet dependencies
        run: jb install

      - name: Build cluster resources
        run: ./build-cluster.sh prod-01

      - name: Verify build output
        run: ls cluster/resources/prod-01/generated/
```

## Troubleshooting

### Issue: `jb: command not found`

**Problem:** jsonnet-bundler not installed

**Solution:**
```bash
go install -a github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb@latest

# Add to PATH if needed
export PATH=$PATH:$(go env GOPATH)/bin
```

### Issue: `vendor/ directory missing`

**Problem:** Dependencies not installed

**Solution:**
```bash
jb install
```

### Issue: Import errors after update

**Problem:** Library API changed

**Solution:**
```bash
# Rollback to previous version
git checkout jsonnetfile.lock.json
jb install

# Or update code to new API
vim cluster/specs/my-cluster.jsonnet
```

### Issue: `jsonnetfile.lock.json` conflicts

**Problem:** Multiple people updating dependencies

**Solution:**
```bash
# Accept one side
git checkout --theirs jsonnetfile.lock.json
# Or
git checkout --ours jsonnetfile.lock.json

# Reinstall
jb install

# Test
./build-cluster.sh my-cluster
```

## Version Strategy

### For Development

```json
{
  "version": "main"  // Latest changes
}
```

Use `main` branch to get latest features while developing.

### For Staging

```json
{
  "version": "v1.2.0"  // Specific stable release
}
```

Pin to specific tags for testing.

### For Production

```json
{
  "version": "v1.2.0"  // Well-tested release
}
```

Always pin production to tested versions. Never use `main` in production.

## Multiple Dependencies

As your project grows, add more dependencies:

```json
{
  "version": 1,
  "dependencies": [
    {
      "source": {
        "git": {
          "remote": "https://github.com/katn-solutions/jsonnet-k8s-libsonnet.git"
        }
      },
      "version": "v1.2.0"
    },
    {
      "source": {
        "git": {
          "remote": "https://github.com/grafana/grafonnet.git"
        }
      },
      "version": "v10.4.0"
    },
    {
      "source": {
        "git": {
          "remote": "https://github.com/prometheus-operator/kube-prometheus.git",
          "subdir": "jsonnet/kube-prometheus"
        }
      },
      "version": "v0.13.0"
    }
  ],
  "legacyImports": true
}
```

All libraries installed to `vendor/`, imports work seamlessly.

## Local Development

### Testing Library Changes

When developing libraries locally:

```bash
# Option 1: Use local path temporarily
jsonnet -J /path/to/local/jsonnet-k8s-libsonnet \
        -J vendor \
        -m output/ cluster/specs/prod.jsonnet

# Option 2: Symlink to vendor (hackier)
rm -rf vendor/jsonnet-k8s-libsonnet
ln -s /path/to/local/jsonnet-k8s-libsonnet vendor/jsonnet-k8s-libsonnet
```

Once changes are tested and merged to library repo:
```bash
jb update
```

## Comparison: jsonnet-bundler vs Alternatives

### vs Git Submodules

| Feature | jsonnet-bundler | Git Submodules |
|---------|----------------|----------------|
| Setup | `jb install` | `git submodule init --recursive` |
| Update | `jb update` | `git submodule update --remote` |
| Version lock | `jsonnetfile.lock.json` | Commit SHA in .gitmodules |
| CI/CD | Works automatically | Need `--recursive` everywhere |
| Pain level | Low | High |

### vs Manual Vendor

| Feature | jsonnet-bundler | Manual Copy |
|---------|----------------|-------------|
| Updates | `jb update` | Manual copy/paste |
| Version tracking | Lock file | Git history? |
| Transitive deps | Automatic | Manual |
| Pain level | Low | Very high |

### vs Go Modules for Jsonnet

| Feature | jsonnet-bundler | (Doesn't exist) |
|---------|----------------|----------------|
| Go-style modules | No | Would be nice |
| Works today | Yes | No |
| Community standard | Yes | No |

## Best Practices

### 1. Commit Lock File

**Always commit** `jsonnetfile.lock.json`:
```bash
git add jsonnetfile.lock.json
```

This ensures reproducible builds.

### 2. Review Lock File Changes

```bash
# Before committing updates
git diff jsonnetfile.lock.json

# Understand what changed
jb install
./build-cluster.sh my-cluster  # Test
```

### 3. Pin Production to Tags

Development can use `main`, production should use tags:
```json
{
  "version": "v1.2.0"  // Not "main"
}
```

### 4. Test Before Updating

```bash
# Create test branch
git checkout -b test-deps-update

# Update
jb update

# Build and test
./build-cluster.sh prod-01
kustomize build cluster/resources/prod-01

# If works, merge
git checkout main
git merge test-deps-update
```

### 5. Document Breaking Changes

When updating libraries with breaking changes, document:
```bash
git commit -m "deps: update jsonnet-k8s-libsonnet v1 -> v2

Breaking changes:
- postgres factory now requires 'backup' parameter
- kafka factory renamed 'storage_size' to 'volume_size'

Updated all cluster specs accordingly."
```

## Summary

jsonnet-bundler provides:
- ✅ Simple dependency management
- ✅ Version locking
- ✅ Standard pattern (kube-prometheus uses it)
- ✅ CI/CD friendly
- ✅ No git submodule pain

**Key commands:**
```bash
jb install   # Install dependencies (first time)
jb update    # Update to latest versions
jb --help    # Show all commands
```

**Key files:**
- `jsonnetfile.json` - Dependency declarations (commit)
- `jsonnetfile.lock.json` - Locked versions (commit)
- `vendor/` - Downloaded dependencies (don't commit)

This is the same pattern used by production jsonnet projects. It works.
