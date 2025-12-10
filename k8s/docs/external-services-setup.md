# External Services Setup (MySQL and Redis)

Instructions for installing MySQL and Redis on an external server/VM.

## Prerequisites

- Ubuntu/Debian-based Linux server
- Root or sudo access
- Network connectivity to your Kubernetes cluster

---

## 1. MySQL Server

### Installation (Ubuntu/Debian)

```bash
# Update packages
sudo apt update && sudo apt upgrade -y

# Install MySQL 8.0
sudo apt install -y mysql-server

# Start and enable on boot
sudo systemctl start mysql
sudo systemctl enable mysql
```

### Initial Configuration

```bash
# Secure MySQL installation
sudo mysql_secure_installation
```

### Enable Remote Connections

```bash
# Edit MySQL config
sudo nano /etc/mysql/mysql.conf.d/mysqld.cnf
```

Change `bind-address`:
```ini
bind-address = 0.0.0.0
```

```bash
# Restart MySQL
sudo systemctl restart mysql
```

### Create Database and User

```bash
# Connect to MySQL
sudo mysql

# Create database and user
CREATE DATABASE jambones CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'jambones'@'%' IDENTIFIED BY 'Simple#123!';
GRANT ALL PRIVILEGES ON jambones.* TO 'jambones'@'%';
FLUSH PRIVILEGES;
EXIT;
```

### Apply Schema

```bash
# Copy jambonz-schema.sql to the server and run:
mysql -h 192.168.10.239 -u jambones -p jambones < jambonz-schema.sql
```

### Firewall Configuration

```bash
# Allow MySQL port
sudo ufw allow 3306/tcp
```

### Verify Installation

```bash
# Test local connection
mysql -u jambones -p -e "SELECT 1"

# Test remote connection (from another machine)
mysql -h YOUR_SERVER_IP -u jambones -p -e "SELECT 1"
```

---

## 2. Redis Server

### Installation (Ubuntu/Debian)

```bash
# Update packages
sudo apt update && sudo apt upgrade -y

# Install Redis
sudo apt install -y redis-server

# Start and enable on boot
sudo systemctl start redis-server
sudo systemctl enable redis-server
```

### Enable Remote Connections

```bash
# Edit Redis config
sudo nano /etc/redis/redis.conf
```

Make the following changes:
```ini
# Listen on all interfaces
bind 0.0.0.0

# Disable protected-mode (or configure password)
protected-mode no

# Optional: set password for security
# requirepass YOUR_REDIS_PASSWORD
```

```bash
# Restart Redis
sudo systemctl restart redis-server
```

### Verify Installation

```bash
# Local test
redis-cli ping
# Response: PONG

# Remote test (from another machine)
redis-cli -h YOUR_SERVER_IP ping
```

### Firewall Configuration

```bash
# Allow Redis port
sudo ufw allow 6379/tcp
```

---

## 3. Configure Kubernetes

After setting up the external services, update files in `k8s/base/`:

### configmap.yaml

```yaml
data:
  mysql-host: "192.168.10.239"    # IP of your server
  redis-host: "192.168.10.239"    # IP of your server
```

### secrets.yaml

```yaml
stringData:
  mysql-user: "jambones"
  mysql-password: "YOUR_SECURE_PASSWORD"  # Same password as created above
  mysql-database: "jambones"
  redis-password: ""  # If you set a Redis password
```

---

## 4. Test Connection from K8S

```bash
# Create a test pod for MySQL
kubectl run test-mysql --rm -it --image=mysql:8.0 --restart=Never -n jambonz -- \
  mysql -h YOUR_SERVER_IP -u jambones -pYOUR_PASSWORD -e "SELECT 1"

# Test Redis
kubectl run test-redis --rm -it --image=redis:7 --restart=Never -n jambonz -- \
  redis-cli -h YOUR_SERVER_IP ping
```

---

## 5. Deploy

After configuring external services:

```bash
# Apply manifests
kubectl apply -k k8s/

# Check pods
kubectl get pods -n jambonz
```

---

## Production Recommendations

### MySQL
- Configure replication (master-slave)
- Regular backups: `mysqldump -u root -p jambones > backup.sql`
- Monitoring via Prometheus/Grafana

### Redis
- Configure persistence (RDB or AOF)
- For HA use Redis Sentinel or Cluster
- Regular snapshots

### Security
- Use private network between VM and K8S
- Restrict access by IP via firewall
- Use strong passwords
- Consider SSL/TLS for connections
