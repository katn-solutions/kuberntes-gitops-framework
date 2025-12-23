# Cluster Bootstrap Components

These resources are somewhat special.  Many need to be applied before normal kustomization can commence.  It's a chicken:egg problem.

These consist of:

* Flux CD CRD's

* Vault Secrets Operator CRD's

* Monitoring and VaultSecretsOperator Namespaces

* Prometheus Operator CRD's

# Installation Instructions

Execute the following steps in order:

1. Create the cluster via terraform.  Note the IP addresses of the control plan nodes in the terraform output.

1. Get the talos config terraform via:

       tf output talos-config-<cluster name>

1. Modify ~/.talos/config, adding data returned from the command above.  Be sure to populate the `nodes` and `endpoints` arrays with the control plane IP addresses from above.

1. Provision Vault Auth with cluster info.  You will need the address of the cluster apiserver, and the CA certificate from the cluster.

1. Create the `flux-system` namespace via:
    
        kubectl create ns flux-system

1. Apply the Vault Secrets Operator CRD's via:

        kubectl apply -f infra/overlays/<cluster>/vault-secrets-operator/crds

1. Launch the Vault Secrets Operator Resources via: 
       
        kubectl apply -f infra/overlays/<cluster>/vault-secrets-operator/resources

1. Apply the FLux CRD's via:

        kubectl apply -k cluster/resources/<cluster>/flux

1. Configure the default Vault CA and Connection via: 

        kubectl apply -k infra/overlays/<cluster>/vault-secrets-operator

1. Apply the Prometheus Operator CRD's via: 

         kubectl apply -f infra/base/kube-prometheus/generated/setup --server-side=true

1. Apply the Prometheus Operator Resources via: 

        kubectl apply -f infra/base/kube-prometheus/generated

1. Find the Resources in `cluster/resources/<cluster>/generated`.  Apply some of them manually to preposition the secrets required for flux to connect to git via:

        kubectl apply -f cluster/resources/<cluster>/generated/sa-tokenreview-clusterrolebinding.yaml

        kubectl apply -f cluster/resources/<cluster>/generated/vault-auth.yaml
   
        kubectl apply -f cluster/resources/<cluster>/generated/vault-secret-flux.yaml

1. Verify `flux-system` secret is getting created in the `flux-system` namespace.  If it does not appear, you need to troubleshoot the Vault configs and connection.

        k describe vaultauth -n flux-system
        k describe vaultstaticsecret -n flux-system
        k get secrets -n flux-system

1. Apply the flux kustomization via:

        kubectl apply -k cluster/resources/<cluster name>

1. Enable OIDC Auth to the cluster.

        k get --raw /.well-known/openid-configuration > openid-configuration
        AWS_PROFILE=<PROFILE> aws s3 cp openid-configuration s3://<ORG>-oidc-<CLUSTER>/.well-known/openid-configuration

        k get --raw /openid/v1/jwks > jwks.json
        AWS_PROFILE=<PROFILE> aws s3 cp jwks.json s3://<ORG>-oidc-<CLUSTER>/.well-known/jwks.json

1. Once OIDC Auth is confirmed, update Talos Admin Config in 1password.


1. Configure ECR Image Auth.  Ensure infra/overlays/ecr-image-auth is added to the new cluster, then follow the instructions in the README to bootstrap image auth.

1. Refactor annotations in ingress-nginx to work with account VPC.
