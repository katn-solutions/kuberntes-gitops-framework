# Bare Metal Clusters

# Ports
6443/tcp      # Kubernetes API server
2379-2380/tcp # etcd server client API
10250/tcp     # Kubelet API
10251/tcp     # kube-scheduler
10252/tcp     # kube-controller-manager
8285/udp      # Flannel
8472/udp      # Flannel
4789/udp      # VXLAN