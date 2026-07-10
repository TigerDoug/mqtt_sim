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

echo "Cloning repository..."
cd /home/ec2-user
git clone https://github.com/tigerdoug/mqtt_sim.git mqtt_sim
cd mqtt_sim

echo "Starting MQTT simulator..."
docker-compose up -d

echo "Setup complete!"
echo "MQTT Broker is running on port 1883"
docker-compose logs
