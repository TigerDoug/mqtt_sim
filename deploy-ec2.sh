#!/bin/bash

# IIoT MQTT Simulator - EC2 Deployment Script
# Simple and straightforward EC2 setup

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${YELLOW}IIoT MQTT Simulator - EC2 Deployment${NC}"
echo "========================================"

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
INSTANCE_TYPE=${INSTANCE_TYPE:-t3.small}
KEY_NAME=${KEY_NAME:-}

# Check prerequisites
if ! command -v aws &> /dev/null; then
    echo -e "${RED}AWS CLI not found. Please install AWS CLI.${NC}"
    exit 1
fi

if [ -z "$KEY_NAME" ]; then
    echo -e "${YELLOW}Available EC2 key pairs:${NC}"
    aws ec2 describe-key-pairs --region $AWS_REGION --query 'KeyPairs[*].KeyName' --output text
    echo ""
    read -p "Enter EC2 key pair name: " KEY_NAME
fi

echo -e "${YELLOW}Launching EC2 instance...${NC}"

# Get latest Amazon Linux 2 AMI
AMI_ID=$(aws ec2 describe-images \
    --owners amazon \
    --filters "Name=name,Values=amzn2-ami-hvm-*-x86_64-gp2" \
    "Name=state,Values=available" \
    --query 'Images | sort_by(@, &CreationDate) | [-1].ImageId' \
    --region $AWS_REGION \
    --output text)

echo -e "${GREEN}✓ AMI ID: $AMI_ID${NC}"

# Update user data script with repo URL
REPO_URL=${REPO_URL:-"https://github.com/yourusername/mqtt_sim.git"}
# Reset userdata script to ensure clean state
git checkout ec2-userdata.sh 2>/dev/null || true
sed -i "s|<REPO_URL>|$REPO_URL|g" ec2-userdata.sh

# Launch instance
INSTANCE=$(aws ec2 run-instances \
    --image-id $AMI_ID \
    --instance-type $INSTANCE_TYPE \
    --key-name $KEY_NAME \
    --user-data file://ec2-userdata.sh \
    --security-groups default \
    --region $AWS_REGION \
    --query 'Instances[0].[InstanceId,PrivateIpAddress]' \
    --output text)

INSTANCE_ID=$(echo $INSTANCE | awk '{print $1}')
PRIVATE_IP=$(echo $INSTANCE | awk '{print $2}')

echo -e "${GREEN}✓ Instance launched: $INSTANCE_ID${NC}"
echo -e "${GREEN}✓ Private IP: $PRIVATE_IP${NC}"

echo -e "\n${YELLOW}Waiting for instance to start...${NC}"
aws ec2 wait instance-running --instance-ids $INSTANCE_ID --region $AWS_REGION

# Get public IP
PUBLIC_IP=$(aws ec2 describe-instances \
    --instance-ids $INSTANCE_ID \
    --region $AWS_REGION \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

echo -e "${GREEN}✓ Instance is running${NC}"
echo -e "${GREEN}✓ Public IP: $PUBLIC_IP${NC}"

# Allow SSH port
echo -e "\n${YELLOW}Configuring security group for SSH (port 22)...${NC}"
aws ec2 authorize-security-group-ingress \
    --group-name default \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0 \
    --region $AWS_REGION 2>/dev/null || echo "Rule already exists or error (that's OK)"

# Allow MQTT port
echo -e "\n${YELLOW}Configuring security group for MQTT (port 1883)...${NC}"
aws ec2 authorize-security-group-ingress \
    --group-name default \
    --protocol tcp \
    --port 1883 \
    --cidr 0.0.0.0/0 \
    --region $AWS_REGION 2>/dev/null || echo "Rule already exists or error (that's OK)"

echo -e "${GREEN}✓ Security group updated${NC}"

echo -e "\n${GREEN}========================================"
echo "Deployment Complete!"
echo "========================================${NC}"
echo ""
echo "MQTT Broker Details:"
echo "  Host: $PUBLIC_IP"
echo "  Port: 1883"
echo "  Topics: UNS/manufacturing/plant1/area1/machine1/*"
echo ""
echo "SSH into instance:"
echo "  ssh -i /path/to/$KEY_NAME.pem ec2-user@$PUBLIC_IP"
echo ""
echo "Connect with MQTT client:"
echo "  mosquitto_sub -h $PUBLIC_IP -t 'UNS/#' -v"
echo ""
echo "View logs:"
echo "  ssh -i /path/to/$KEY_NAME.pem ec2-user@$PUBLIC_IP 'cd mqtt_sim && docker-compose logs -f'"
echo ""
echo "Instance ID: $INSTANCE_ID"
echo ""
