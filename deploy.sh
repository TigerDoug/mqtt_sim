#!/bin/bash

# IIoT MQTT Simulator - AWS ECS Deployment Script
# This script automates the deployment to AWS ECS

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID:-}
ECR_REPO_NAME="iiot-simulator"
ENVIRONMENT=${ENVIRONMENT:-dev}
CLUSTER_NAME=${CLUSTER_NAME:-iiot-cluster}

echo -e "${YELLOW}IIoT MQTT Simulator - ECS Deployment${NC}"
echo "======================================"

# Check prerequisites
echo -e "\n${YELLOW}Checking prerequisites...${NC}"
if ! command -v aws &> /dev/null; then
    echo -e "${RED}AWS CLI not found. Please install AWS CLI.${NC}"
    exit 1
fi

if ! command -v docker &> /dev/null; then
    echo -e "${RED}Docker not found. Please install Docker.${NC}"
    exit 1
fi

# Get AWS Account ID if not provided
if [ -z "$AWS_ACCOUNT_ID" ]; then
    echo -e "${YELLOW}Fetching AWS Account ID...${NC}"
    AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
fi

ECR_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${ECR_REPO_NAME}"

echo -e "${GREEN}✓ AWS Account ID: ${AWS_ACCOUNT_ID}${NC}"
echo -e "${GREEN}✓ AWS Region: ${AWS_REGION}${NC}"
echo -e "${GREEN}✓ ECR Repository: ${ECR_URI}${NC}"

# Create ECR repository if it doesn't exist
echo -e "\n${YELLOW}Checking ECR repository...${NC}"
if ! aws ecr describe-repositories --repository-names ${ECR_REPO_NAME} --region ${AWS_REGION} &> /dev/null; then
    echo -e "${YELLOW}Creating ECR repository: ${ECR_REPO_NAME}${NC}"
    aws ecr create-repository \
        --repository-name ${ECR_REPO_NAME} \
        --region ${AWS_REGION}
    echo -e "${GREEN}✓ ECR repository created${NC}"
else
    echo -e "${GREEN}✓ ECR repository already exists${NC}"
fi

# Authenticate Docker with ECR
echo -e "\n${YELLOW}Authenticating Docker with ECR...${NC}"
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com
echo -e "${GREEN}✓ Docker authenticated${NC}"

# Build simulator image
echo -e "\n${YELLOW}Building simulator Docker image...${NC}"
docker build -f Dockerfile.simulator -t ${ECR_URI}:latest -t ${ECR_URI}:$(date +%Y%m%d-%H%M%S) .
echo -e "${GREEN}✓ Docker image built${NC}"

# Push to ECR
echo -e "\n${YELLOW}Pushing image to ECR...${NC}"
docker push ${ECR_URI}:latest
echo -e "${GREEN}✓ Image pushed to ECR${NC}"

# Create CloudWatch Log Groups
echo -e "\n${YELLOW}Creating CloudWatch Log Groups...${NC}"
aws logs create-log-group --log-group-name /ecs/${ENVIRONMENT}/mqtt-broker --region ${AWS_REGION} 2>/dev/null || true
aws logs create-log-group --log-group-name /ecs/${ENVIRONMENT}/iiot-simulator --region ${AWS_REGION} 2>/dev/null || true
echo -e "${GREEN}✓ Log groups created${NC}"

# Show next steps
echo -e "\n${GREEN}======================================"
echo "Deployment preparation complete!"
echo "=====================================${NC}"
echo -e "\nNext steps:"
echo "1. Update CloudFormation parameters in cloudformation-template.yaml or deploy with:"
echo ""
echo -e "${YELLOW}aws cloudformation create-stack \\"
echo "  --stack-name iiot-mqtt-simulator \\"
echo "  --template-body file://cloudformation-template.yaml \\"
echo "  --parameters \\"
echo "    ParameterKey=EnvironmentName,ParameterValue=${ENVIRONMENT} \\"
echo "    ParameterKey=ECSClusterName,ParameterValue=${CLUSTER_NAME} \\"
echo "    ParameterKey=VpcId,ParameterValue=vpc-xxxxx \\"
echo "    ParameterKey=SubnetIds,ParameterValue='subnet-xxxxx,subnet-xxxxx' \\"
echo "    ParameterKey=SimulatorImageUri,ParameterValue=${ECR_URI}:latest \\"
echo "  --region ${AWS_REGION}${NC}"
echo ""
echo "2. Or register task definition and create service manually:"
echo ""
echo -e "${YELLOW}aws ecs register-task-definition \\"
echo "  --cli-input-json file://ecs-task-definition-simulator.json \\"
echo "  --region ${AWS_REGION}${NC}"
echo ""
echo "3. Monitor logs:"
echo ""
echo -e "${YELLOW}aws logs tail /ecs/${ENVIRONMENT}/iiot-simulator --follow --region ${AWS_REGION}${NC}"
echo ""
