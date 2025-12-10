# Jambonz Feature Server - Complete Deployment Guide

Complete guide for deploying Jambonz platform with external services (MySQL, Redis, InfluxDB) on VM and Kubernetes microservices.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              KUBERNETES CLUSTER                              │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────────────────┐  │
│  │    Drachtio     │  │   FreeSWITCH    │  │   Jambonz Feature Server    │  │
│  │   (SIP Proxy)   │  │ (Media Server)  │  │    (Application Logic)      │  │
│  │   Port: 9022    │  │   Port: 8021    │  │       Port: 3000            │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ Network
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                         EXTERNAL VM (comsrv1)                                │
│                         IP: 192.168.10.239                                   │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────────────────┐  │
│  │      MySQL      │  │      Redis      │  │          InfluxDB           │  │
│  │   Port: 3306    │  │   Port: 6379    │  │        Port: 8086           │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Configuration Reference

| Service    | Host             | Port  | Credentials                    |
|------------|------------------|-------|--------------------------------|
| MySQL      | 192.168.10.239   | 3306  | jambones / Simple#123!         |
| Redis      | 192.168.10.239   | 6379  | No password                    |
| InfluxDB   | 192.168.10.239   | 8086  | Database: jambonz              |
| Drachtio   | drachtio (K8S)   | 9022  | Secret: cymru                  |
| FreeSWITCH | freeswitch (K8S) | 8021  | Password: JambonzR0ck$         |

---

# Part 1: External Services Setup (comsrv1)

All commands below are executed remotely via SSH. Assumes `~/.ssh/config` is configured for `comsrv1`.

## 1.1 MySQL Server

### Install MySQL

```bash
# Install MySQL 8.0
ssh comsrv1 'sudo apt update && sudo apt install -y mysql-server'

# Enable and start service
ssh comsrv1 'sudo systemctl enable mysql && sudo systemctl start mysql'

# Verify installation
ssh comsrv1 'sudo systemctl status mysql --no-pager'
```

### Configure Remote Access

```bash
# Enable remote connections (bind to all interfaces)
ssh comsrv1 'sudo sed -i "s/^bind-address.*/bind-address = 0.0.0.0/" /etc/mysql/mysql.conf.d/mysqld.cnf'

# Restart MySQL to apply changes
ssh comsrv1 'sudo systemctl restart mysql'
```

### Create Database and User

```bash
# Create database, user, and grant privileges
ssh comsrv1 'sudo mysql -e "
CREATE DATABASE IF NOT EXISTS jambones CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '"'"'jambones'"'"'@'"'"'%'"'"' IDENTIFIED BY '"'"'Simple#123!'"'"';
GRANT ALL PRIVILEGES ON jambones.* TO '"'"'jambones'"'"'@'"'"'%'"'"';
FLUSH PRIVILEGES;
"'
```

### Apply Jambonz Schema

```bash
# Copy schema file to remote server
scp k8s/docs/jambonz-schema.sql comsrv1:/tmp/

# Apply schema
ssh comsrv1 'mysql -u jambones -p"Simple#123!" jambones < /tmp/jambonz-schema.sql'

# Cleanup
ssh comsrv1 'rm /tmp/jambonz-schema.sql'
```

### Configure Firewall

```bash
# Allow MySQL port through firewall
ssh comsrv1 'sudo ufw allow 3306/tcp'
```

### Verify MySQL Setup

```bash
# Test connection from local machine (using mysql client)
mysql -h 192.168.10.239 -u jambones -p"Simple#123!" -e "SELECT 'MySQL connection successful!' AS status;"

# Verify tables were created
mysql -h 192.168.10.239 -u jambones -p"Simple#123!" jambones -e "SHOW TABLES;"
```

---

## 1.2 Redis Server

### Install Redis

```bash
# Install Redis
ssh comsrv1 'sudo apt update && sudo apt install -y redis-server'

# Enable and start service
ssh comsrv1 'sudo systemctl enable redis-server && sudo systemctl start redis-server'

# Verify installation
ssh comsrv1 'sudo systemctl status redis-server --no-pager'
```

### Configure Remote Access

```bash
# Configure Redis to listen on all interfaces and disable protected mode
ssh comsrv1 'sudo sed -i "s/^bind 127.0.0.1.*/bind 0.0.0.0/" /etc/redis/redis.conf'
ssh comsrv1 'sudo sed -i "s/^protected-mode yes/protected-mode no/" /etc/redis/redis.conf'

# Restart Redis to apply changes
ssh comsrv1 'sudo systemctl restart redis-server'
```

### Configure Firewall

```bash
# Allow Redis port through firewall
ssh comsrv1 'sudo ufw allow 6379/tcp'
```

### Verify Redis Setup

```bash
# Test connection from local machine (using redis-cli)
redis-cli -h 192.168.10.239 ping
# Expected output: PONG

# Test write/read
redis-cli -h 192.168.10.239 SET test_key "Redis connection successful!"
redis-cli -h 192.168.10.239 GET test_key
redis-cli -h 192.168.10.239 DEL test_key
```

---

## 1.3 InfluxDB Server

### Install InfluxDB 1.x

```bash
# Add InfluxDB repository
ssh comsrv1 'wget -qO- https://repos.influxdata.com/influxdata-archive_compat.key | sudo apt-key add -'
ssh comsrv1 'echo "deb https://repos.influxdata.com/debian stable main" | sudo tee /etc/apt/sources.list.d/influxdb.list'

# Install InfluxDB
ssh comsrv1 'sudo apt update && sudo apt install -y influxdb'

# Enable and start service
ssh comsrv1 'sudo systemctl enable influxdb && sudo systemctl start influxdb'

# Verify installation
ssh comsrv1 'sudo systemctl status influxdb --no-pager'
```

### Configure Remote Access

```bash
# InfluxDB binds to all interfaces by default
# Verify configuration
ssh comsrv1 'grep -E "^bind-address|^\[http\]" /etc/influxdb/influxdb.conf'
```

### Create Jambonz Database

```bash
# Create database for jambonz time-series data
ssh comsrv1 'influx -execute "CREATE DATABASE jambonz"'

# Verify database was created
ssh comsrv1 'influx -execute "SHOW DATABASES"'
```

### Configure Firewall

```bash
# Allow InfluxDB port through firewall
ssh comsrv1 'sudo ufw allow 8086/tcp'
```

### Verify InfluxDB Setup

```bash
# Test connection from local machine (using curl)
curl -s "http://192.168.10.239:8086/ping" && echo "InfluxDB connection successful!"

# Verify database exists
curl -s "http://192.168.10.239:8086/query?q=SHOW+DATABASES" | grep -q jambonz && echo "Database 'jambonz' exists!"
```

---

## 1.4 Verify All External Services

Run this script to verify all services are accessible:

```bash
echo "=== Checking External Services on comsrv1 (192.168.10.239) ==="

echo -n "MySQL:    "
mysql -h 192.168.10.239 -u jambones -p"Simple#123!" -e "SELECT 1" &>/dev/null && echo "OK" || echo "FAILED"

echo -n "Redis:    "
redis-cli -h 192.168.10.239 ping 2>/dev/null | grep -q PONG && echo "OK" || echo "FAILED"

echo -n "InfluxDB: "
curl -s "http://192.168.10.239:8086/ping" &>/dev/null && echo "OK" || echo "FAILED"

echo "=== Done ==="
```

---

# Part 2: Kubernetes Deployment

All kubectl commands are executed from your local system.

## 2.1 Prerequisites

Ensure kubectl is configured and can access your cluster:

```bash
# Verify kubectl access
kubectl cluster-info
kubectl get nodes
```

## 2.2 Deployment Order

Deploy components in this specific order:

```
1. Namespace       → Creates jambonz namespace
2. ConfigMap       → Configuration for all services
3. Secrets         → Credentials for all services
4. Drachtio        → SIP proxy server
5. FreeSWITCH      → Media server
6. Feature Server  → Main application
```

---

## Step 1: Create Namespace

```bash
kubectl apply -f k8s/base/namespace.yaml
```

Verify:
```bash
kubectl get namespace jambonz
```

Expected output:
```
NAME      STATUS   AGE
jambonz   Active   5s
```

---

## Step 2: Apply ConfigMap

```bash
kubectl apply -f k8s/base/configmap.yaml
```

Verify:
```bash
kubectl get configmap jambonz-config -n jambonz
kubectl describe configmap jambonz-config -n jambonz
```

Expected configuration values:
```
mysql-host:       192.168.10.239
redis-host:       192.168.10.239
influxdb-host:    192.168.10.239
drachtio-host:    drachtio
freeswitch-host:  freeswitch
```

---

## Step 3: Apply Secrets

```bash
kubectl apply -f k8s/base/secrets.yaml
```

Verify:
```bash
kubectl get secret jambonz-secrets -n jambonz
kubectl describe secret jambonz-secrets -n jambonz
```

Expected keys (values are base64 encoded):
```
mysql-user, mysql-password, mysql-database
redis-password
drachtio-secret
freeswitch-password
encryption-secret
```

---

## Step 4: Deploy Drachtio (SIP Proxy)

```bash
kubectl apply -f k8s/drachtio/deployment.yaml
```

Verify:
```bash
# Check deployment
kubectl get deployment drachtio -n jambonz

# Check pods
kubectl get pods -n jambonz -l app=drachtio

# Check service
kubectl get service drachtio -n jambonz

# Check logs
kubectl logs -n jambonz -l app=drachtio --tail=20
```

Wait for pod to be Ready (1/1):
```bash
kubectl wait --for=condition=Ready pod -l app=drachtio -n jambonz --timeout=120s
```

---

## Step 5: Deploy FreeSWITCH (Media Server)

```bash
kubectl apply -f k8s/freeswitch/deployment.yaml
```

Verify:
```bash
# Check deployment
kubectl get deployment freeswitch -n jambonz

# Check pods
kubectl get pods -n jambonz -l app=freeswitch

# Check service
kubectl get service freeswitch -n jambonz

# Check logs
kubectl logs -n jambonz -l app=freeswitch --tail=20
```

Wait for pod to be Ready (1/1):
```bash
kubectl wait --for=condition=Ready pod -l app=freeswitch -n jambonz --timeout=120s
```

---

## Step 6: Deploy Feature Server (Main Application)

```bash
kubectl apply -f k8s/feature-server/deployment.yaml
```

Verify:
```bash
# Check deployment
kubectl get deployment jambonz-feature-server -n jambonz

# Check pods
kubectl get pods -n jambonz -l app=jambonz-feature-server

# Check service
kubectl get service jambonz-feature-server -n jambonz

# Check logs
kubectl logs -n jambonz -l app=jambonz-feature-server --tail=50
```

Wait for pod to be Ready (1/1):
```bash
kubectl wait --for=condition=Ready pod -l app=jambonz-feature-server -n jambonz --timeout=180s
```

---

## 2.3 Verify Complete Deployment

### Check All Resources

```bash
echo "=== Jambonz Kubernetes Resources ==="
kubectl get all -n jambonz
```

Expected output:
```
NAME                                          READY   STATUS    RESTARTS   AGE
pod/drachtio-xxxxxxxxxx-xxxxx                 1/1     Running   0          5m
pod/freeswitch-xxxxxxxxxx-xxxxx               1/1     Running   0          4m
pod/jambonz-feature-server-xxxxxxxxxx-xxxxx   1/1     Running   0          3m

NAME                             TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)
service/drachtio                 ClusterIP   10.96.xxx.xxx    <none>        9022/TCP,5060/UDP,5060/TCP
service/freeswitch               ClusterIP   10.96.xxx.xxx    <none>        8021/TCP,5060/UDP
service/jambonz-feature-server   ClusterIP   10.96.xxx.xxx    <none>        3000/TCP

NAME                                     READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/drachtio                 1/1     1            1           5m
deployment.apps/freeswitch               1/1     1            1           4m
deployment.apps/jambonz-feature-server   1/1     1            1           3m
```

### Check Feature Server Logs

```bash
kubectl logs -n jambonz deployment/jambonz-feature-server --tail=30
```

Expected successful startup logs:
```json
{"msg":"jambonz-feature-server started",...}
{"msg":"SBC inventory",...}
{"msg":"freeswitch inventory",...}
{"msg":"connected to freeswitch at ..."}
{"msg":"listening for HTTP requests on port 3000",...}
{"msg":"connected to drachtio listening on ..."}
```

### Test Internal Connectivity

```bash
# Test feature server HTTP endpoint from within cluster
kubectl run test-curl --rm -it --image=curlimages/curl --restart=Never -n jambonz -- \
  curl -s http://jambonz-feature-server:3000/ && echo "Feature Server HTTP OK"
```

---

# Part 3: Troubleshooting

## 3.1 Common Issues

### Feature Server Crash: assert(opts.host)

**Cause**: `JAMBONES_TIME_SERIES_HOST` environment variable not set or InfluxDB not accessible.

**Solution**:
```bash
# Verify InfluxDB is running on comsrv1
ssh comsrv1 'sudo systemctl status influxdb --no-pager'

# Verify configmap has influxdb-host
kubectl get configmap jambonz-config -n jambonz -o yaml | grep influxdb

# Verify deployment has JAMBONES_TIME_SERIES_HOST
kubectl get deployment jambonz-feature-server -n jambonz -o yaml | grep -A5 TIME_SERIES
```

### Cannot Connect to MySQL

**Solution**:
```bash
# Check MySQL is listening on all interfaces
ssh comsrv1 'sudo netstat -tlnp | grep 3306'

# Check MySQL user can connect from any host
ssh comsrv1 'sudo mysql -e "SELECT user, host FROM mysql.user WHERE user='"'"'jambones'"'"';"'
```

### Cannot Connect to Redis

**Solution**:
```bash
# Check Redis configuration
ssh comsrv1 'grep -E "^bind|^protected-mode" /etc/redis/redis.conf'

# Check Redis is listening
ssh comsrv1 'sudo netstat -tlnp | grep 6379'
```

### Pod Stuck in Init State

**Solution**:
```bash
# Check init container logs
kubectl logs -n jambonz <pod-name> -c wait-for-freeswitch

# Verify FreeSWITCH service is accessible
kubectl get endpoints freeswitch -n jambonz
```

## 3.2 Useful Commands

```bash
# View all pod logs
kubectl logs -n jambonz -l app=jambonz-feature-server -f

# Restart deployment
kubectl rollout restart deployment/jambonz-feature-server -n jambonz

# Get events for debugging
kubectl get events -n jambonz --sort-by='.lastTimestamp'

# Exec into pod for debugging
kubectl exec -it -n jambonz deployment/jambonz-feature-server -- /bin/sh

# Delete and recreate all resources
kubectl delete -f k8s/feature-server/deployment.yaml
kubectl delete -f k8s/freeswitch/deployment.yaml
kubectl delete -f k8s/drachtio/deployment.yaml
kubectl apply -f k8s/drachtio/deployment.yaml
kubectl apply -f k8s/freeswitch/deployment.yaml
kubectl apply -f k8s/feature-server/deployment.yaml
```

---

# Part 4: Quick Reference

## Full Deployment Script

```bash
#!/bin/bash
# deploy-jambonz.sh - Complete deployment script

set -e

echo "=== Deploying Jambonz to Kubernetes ==="

echo "[1/6] Creating namespace..."
kubectl apply -f k8s/base/namespace.yaml

echo "[2/6] Applying ConfigMap..."
kubectl apply -f k8s/base/configmap.yaml

echo "[3/6] Applying Secrets..."
kubectl apply -f k8s/base/secrets.yaml

echo "[4/6] Deploying Drachtio..."
kubectl apply -f k8s/drachtio/deployment.yaml
kubectl wait --for=condition=Ready pod -l app=drachtio -n jambonz --timeout=120s

echo "[5/6] Deploying FreeSWITCH..."
kubectl apply -f k8s/freeswitch/deployment.yaml
kubectl wait --for=condition=Ready pod -l app=freeswitch -n jambonz --timeout=120s

echo "[6/6] Deploying Feature Server..."
kubectl apply -f k8s/feature-server/deployment.yaml
kubectl wait --for=condition=Ready pod -l app=jambonz-feature-server -n jambonz --timeout=180s

echo "=== Deployment Complete ==="
kubectl get pods -n jambonz
```

## Cleanup Script

```bash
#!/bin/bash
# cleanup-jambonz.sh - Remove all jambonz resources

echo "=== Cleaning up Jambonz ==="

kubectl delete -f k8s/feature-server/deployment.yaml --ignore-not-found
kubectl delete -f k8s/freeswitch/deployment.yaml --ignore-not-found
kubectl delete -f k8s/drachtio/deployment.yaml --ignore-not-found
kubectl delete -f k8s/base/secrets.yaml --ignore-not-found
kubectl delete -f k8s/base/configmap.yaml --ignore-not-found
kubectl delete -f k8s/base/namespace.yaml --ignore-not-found

echo "=== Cleanup Complete ==="
```

## External Services Quick Setup

```bash
#!/bin/bash
# setup-external-services.sh - Setup MySQL, Redis, InfluxDB on comsrv1

set -e

echo "=== Setting up External Services on comsrv1 ==="

# MySQL
echo "[1/3] Installing MySQL..."
ssh comsrv1 'sudo apt update && sudo apt install -y mysql-server'
ssh comsrv1 'sudo systemctl enable mysql && sudo systemctl start mysql'
ssh comsrv1 'sudo sed -i "s/^bind-address.*/bind-address = 0.0.0.0/" /etc/mysql/mysql.conf.d/mysqld.cnf'
ssh comsrv1 'sudo systemctl restart mysql'
ssh comsrv1 'sudo mysql -e "CREATE DATABASE IF NOT EXISTS jambones; CREATE USER IF NOT EXISTS '"'"'jambones'"'"'@'"'"'%'"'"' IDENTIFIED BY '"'"'Simple#123!'"'"'; GRANT ALL PRIVILEGES ON jambones.* TO '"'"'jambones'"'"'@'"'"'%'"'"'; FLUSH PRIVILEGES;"'

# Redis
echo "[2/3] Installing Redis..."
ssh comsrv1 'sudo apt install -y redis-server'
ssh comsrv1 'sudo systemctl enable redis-server && sudo systemctl start redis-server'
ssh comsrv1 'sudo sed -i "s/^bind 127.0.0.1.*/bind 0.0.0.0/" /etc/redis/redis.conf'
ssh comsrv1 'sudo sed -i "s/^protected-mode yes/protected-mode no/" /etc/redis/redis.conf'
ssh comsrv1 'sudo systemctl restart redis-server'

# InfluxDB
echo "[3/3] Installing InfluxDB..."
ssh comsrv1 'wget -qO- https://repos.influxdata.com/influxdata-archive_compat.key | sudo apt-key add -'
ssh comsrv1 'echo "deb https://repos.influxdata.com/debian stable main" | sudo tee /etc/apt/sources.list.d/influxdb.list'
ssh comsrv1 'sudo apt update && sudo apt install -y influxdb'
ssh comsrv1 'sudo systemctl enable influxdb && sudo systemctl start influxdb'
ssh comsrv1 'influx -execute "CREATE DATABASE jambonz"'

# Firewall
ssh comsrv1 'sudo ufw allow 3306/tcp && sudo ufw allow 6379/tcp && sudo ufw allow 8086/tcp'

echo "=== External Services Setup Complete ==="
```

