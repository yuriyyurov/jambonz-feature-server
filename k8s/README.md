# Jambonz Feature Server - Kubernetes Deployment

Instructions for deploying jambonz-feature-server on a local Kubernetes cluster.

**Architecture:** MySQL, Redis, and InfluxDB on external VM (comsrv1), other components in K8S.

> **Complete Guide:** See [docs/DEPLOYMENT-GUIDE.md](docs/DEPLOYMENT-GUIDE.md) for detailed step-by-step instructions including SSH commands for remote setup.

## Requirements

- Kubernetes cluster (minikube, kind, k3s, Docker Desktop, etc.)
- kubectl
- kustomize (built into kubectl v1.14+)
- SSH access to external VM (`ssh comsrv1`)
- **MySQL Server** - on external VM (192.168.10.239:3306)
- **Redis Server** - on external VM (192.168.10.239:6379)
- **InfluxDB Server** - on external VM (192.168.10.239:8086)

## Structure

```
k8s/
├── base/
│   ├── namespace.yaml      # Namespace jambonz
│   ├── secrets.yaml        # Passwords and secrets
│   └── configmap.yaml      # Configuration (VM IP addresses)
├── drachtio/
│   └── deployment.yaml     # Drachtio SIP Server + Service
├── freeswitch/
│   └── deployment.yaml     # FreeSWITCH Media Server + Service
├── feature-server/
│   └── deployment.yaml     # Jambonz Feature Server + Service
├── scripts/
│   ├── build-image.sh      # Build Docker image
│   ├── deploy.sh           # Deploy to K8S
│   └── cleanup.sh          # Remove from K8S
├── docs/
│   ├── DEPLOYMENT-GUIDE.md # Complete deployment guide (SSH + kubectl)
│   ├── jambonz-schema.sql  # SQL schema for MySQL
│   └── external-services-setup.md  # Legacy: MySQL/Redis setup
├── kustomization.yaml      # Kustomize configuration
└── README.md               # This documentation
```

## Quick Start

### 1. Setup External Services (comsrv1)

Follow the complete guide in [docs/DEPLOYMENT-GUIDE.md](docs/DEPLOYMENT-GUIDE.md):

```bash
# Install MySQL, Redis, InfluxDB on comsrv1
ssh comsrv1 'sudo apt update && sudo apt install -y mysql-server redis-server'
# ... see DEPLOYMENT-GUIDE.md for complete instructions
```

### 2. Configure K8S Settings

The configuration is already set for comsrv1 (192.168.10.239):

**configmap.yaml:**
```yaml
data:
  mysql-host: "192.168.10.239"
  redis-host: "192.168.10.239"
  influxdb-host: "192.168.10.239"
```

**secrets.yaml:**
```yaml
stringData:
  mysql-user: "jambones"
  mysql-password: "Simple#123!"
  mysql-database: "jambones"
```

### 3. Deployment

```bash
# Navigate to k8s directory
cd k8s

# Preview manifests (optional)
kubectl kustomize .

# Apply all manifests
kubectl apply -k .
```

### 4. Check Status

```bash
# Check all pods
kubectl get pods -n jambonz

# Check services
kubectl get svc -n jambonz

# View feature-server logs
kubectl logs -n jambonz -l app=jambonz-feature-server -f
```

### 5. Expected Result

All pods should be in `Running` state:

```
NAME                                      READY   STATUS    RESTARTS   AGE
drachtio-xxxx                             1/1     Running   0          2m
freeswitch-xxxx                           1/1     Running   0          2m
jambonz-feature-server-xxxx               1/1     Running   0          1m
```

## Building Local Image (optional)

```bash
# Build and load into local cluster
./scripts/build-image.sh

# Then modify k8s/feature-server/deployment.yaml:
# image: jambonz-feature-server:local
# imagePullPolicy: Never
```

## Accessing Services

### Port-forward for debugging

```bash
# Feature Server API
kubectl port-forward -n jambonz svc/jambonz-feature-server 3000:3000
```

## Removal

```bash
# Delete all K8S resources
kubectl delete -k .

# Or delete the entire namespace
kubectl delete namespace jambonz
```

## Troubleshooting

### Feature Server crashes with assert(opts.host)

```bash
# InfluxDB not accessible - verify it's running
ssh comsrv1 'sudo systemctl status influxdb'

# Test InfluxDB from local
curl -s http://192.168.10.239:8086/ping && echo "OK"
```

### Feature Server cannot connect to MySQL

```bash
# Check logs
kubectl logs -n jambonz -l app=jambonz-feature-server

# Test MySQL connection from local
mysql -h 192.168.10.239 -u jambones -p"Simple#123!" -e "SELECT 1"
```

### Feature Server cannot connect to Redis

```bash
# Test Redis connection from local
redis-cli -h 192.168.10.239 ping
```

### Check Network Connectivity

```bash
# Start a debug pod
kubectl run debug --rm -it --image=busybox --restart=Never -n jambonz -- sh

# Inside the pod:
nc -zv 192.168.10.239 3306   # MySQL
nc -zv 192.168.10.239 6379   # Redis
nc -zv 192.168.10.239 8086   # InfluxDB
```

## Components

| Component | Location | Image | Port |
|-----------|----------|-------|------|
| MySQL | **External VM (comsrv1)** | - | 3306 |
| Redis | **External VM (comsrv1)** | - | 6379 |
| InfluxDB | **External VM (comsrv1)** | - | 8086 |
| Drachtio | K8S | drachtio/drachtio-server:0.8.26 | 9022, 5060 |
| FreeSWITCH | K8S | drachtio/drachtio-freeswitch-mrf:0.9.2-4 | 8021 |
| Feature Server | K8S | jambonz/feature-server:latest | 3000 |

## Next Steps

For full integration with external SIP trunks, you'll need SBC components:
- `sbc-inbound` - receive incoming calls
- `sbc-outbound` - outgoing calls

Documentation: https://docs.jambonz.org/
