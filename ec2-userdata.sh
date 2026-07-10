#!/bin/bash
set -e

echo "Installing Docker..."
yum update -y
yum install -y docker git

echo "Starting Docker..."
systemctl start docker
systemctl enable docker

echo "Adding ec2-user to docker group..."
usermod -aG docker ec2-user

echo "Installing Docker Compose v2..."
mkdir -p /usr/local/lib/docker/cli-plugins
curl -SL https://github.com/docker/compose/releases/download/v2.24.0/docker-compose-linux-x86_64 -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

echo "Cloning repository..."
cd /home/ec2-user
git clone <REPO_URL> mqtt_sim
cd mqtt_sim

echo "Starting MQTT simulator..."
docker compose up -d

echo "Setup complete!"
echo "MQTT Broker is running on port 1883"
docker compose logs
