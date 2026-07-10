# Quick Start Guide

## Local Development (5 minutes)

### 1. Start the stack locally

```bash
docker-compose up
```

### 2. View messages in another terminal

```bash
docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/+/+/+/+/+" -v
```

You should see messages like:
```
UNS/manufacturing/plant1/area1/machine1/temperature {"timestamp": "2024-01-15T10:30:45.123456Z", "tag": "temperature", "value": 65.42, "unit": "°C", ...}
UNS/manufacturing/plant1/area1/machine1/pressure {"timestamp": "2024-01-15T10:30:45.234567Z", "tag": "pressure", "value": 152.3, "unit": "PSI", ...}
```

### 3. Stop

```bash
docker-compose down
```

---

## AWS ECS Deployment (15-20 minutes)

### Prerequisites

- AWS account
- AWS CLI configured
- VPC with at least 2 subnets in different AZs
- Docker installed

### 1. Prepare AWS resources

Set your AWS configuration:
```bash
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=207844969311
export CLUSTER_NAME=iiot-cluster
export ENVIRONMENT=dev
```

### 2. Run deployment script

```bash
chmod +x deploy.sh
./deploy.sh
```

This will:
- Build the Docker image
- Push to ECR
- Create log groups
- Print next steps

### 3. Deploy with CloudFormation

```bash
aws cloudformation create-stack \
  --stack-name iiot-mqtt-simulator \
  --template-body file://cloudformation-template.yaml \
  --parameters \
    ParameterKey=EnvironmentName,ParameterValue=dev \
    ParameterKey=ECSClusterName,ParameterValue=iiot-cluster \
    ParameterKey=VpcId,ParameterValue=vpc-0dfdf813d145ba93e \
    ParameterKey=SubnetIds,ParameterValue=subnet-024473810eb2300d2 \
    ParameterKey=SubnetIds,ParameterValue=subnet-0a3db00c62014b3e6 \
    ParameterKey=SimulatorImageUri,ParameterValue=207844969311.dkr.ecr.us-east-1.amazonaws.com/iiot-simulator:latest \
  --capabilities CAPABILITY_IAM \
  --region us-east-1
```

Replace:
- `vpc-xxxxx` with your VPC ID
- `subnet-xxxxx` with your subnet IDs
- `123456789012` with your AWS account ID

### 4. Verify deployment

Check stack status:
```bash
aws cloudformation describe-stacks --stack-name iiot-mqtt-simulator --region us-east-01
```

View logs:
```bash
aws logs tail /ecs/dev/iiot-simulator --follow
```

List running tasks:
```bash
aws ecs list-tasks --cluster iiot-cluster
```

---

## Customization

### Change Publishing Frequency

Edit `simulator.py`, line with `time.sleep(1)`:
```python
time.sleep(5)  # Publish every 5 seconds instead
```

### Add More Sensors

Edit the `TAGS` dictionary in `simulator.py`:
```python
TAGS = {
    ...
    "my_new_sensor": {
        "description": "My custom sensor",
        "unit": "units",
        "min": 0,
        "max": 100,
        "current": 50,
        "trend": 0
    }
}
```

### Change Namespace

Edit `simulator.py`, line with `UNS_NAMESPACE`:
```python
UNS_NAMESPACE = "UNS/mycompany/facility2/zone1/equipment1"
```

### Enable MQTT Authentication

Edit `mosquitto.conf`:
```conf
allow_anonymous false
password_file /mosquitto/config/passwd
```

---

## Monitoring

### Local
```bash
# Subscribe to all topics
docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/#" -v

# Subscribe to specific tag
docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/manufacturing/plant1/area1/machine1/temperature"
```

### AWS
```bash
# View simulator logs
aws logs tail /ecs/dev/iiot-simulator --follow --region us-east-1

# View broker logs
aws logs tail /ecs/dev/mqtt-broker --follow --region us-east-1

# Get recent task activity
aws ecs describe-services --cluster iiot-cluster --services dev-iiot-simulator
```

---

## Troubleshooting

### Local: "Connection refused"
- Make sure `docker-compose up` completed successfully
- Check if port 1883 is already in use: `netstat -tuln | grep 1883`

### Local: "No messages appearing"
- Verify simulator is running: `docker ps`
- Check simulator logs: `docker logs mqtt-broker-simulator`

### AWS: Simulator can't connect to broker
- Check security group allows port 1883 from simulator
- Verify broker is running: `aws ecs describe-tasks --cluster iiot-cluster --tasks <task-id>`
- Check network connectivity between subnets

### AWS: Task keeps failing
- Check logs: `aws logs tail /ecs/dev/iiot-simulator --follow`
- Verify ECR image exists: `aws ecr describe-images --repository-name iiot-simulator`
- Check task definition: `aws ecs describe-task-definition --task-definition dev-iiot-simulator`

---

## Next Steps

- Add authentication to Mosquitto
- Implement TLS/SSL for secure connections
- Add data aggregation/analytics
- Create visualizations with MQTT data
- Scale to multiple machines/areas
