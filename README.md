# IIoT MQTT Simulator

An MQTT broker with simulated Industrial IoT (IIoT) data using Python, Faker, and Mosquitto. Run locally or deploy to AWS EC2.

## Quick Start

**Local:** `docker-compose up`  
**AWS EC2:** `./deploy-ec2.sh`

See [EC2-DEPLOYMENT.md](EC2-DEPLOYMENT.md) for AWS setup.

## Architecture

- **MQTT Broker**: Eclipse Mosquitto for message publishing/subscribing
- **Data Simulator**: Python application that generates realistic IIoT sensor data
- **UNS Namespace**: Unified Namespace convention for topic organization
- **Containerized**: Docker and Docker Compose for all deployments

## Simulated Tags (10 sensors)

All tags publish every second to `UNS/manufacturing/plant1/area1/machine1/{tagname}`:

| Tag | Description | Unit | Range |
|-----|-------------|------|-------|
| `temperature` | Machine body temperature | °C | 20-95 |
| `pressure` | Hydraulic pressure | PSI | 0-350 |
| `vibration` | Bearing vibration level | mm/s | 0-20 |
| `motor_speed` | Motor RPM | RPM | 0-3000 |
| `power_consumption` | Electrical power consumption | kW | 0-50 |
| `humidity` | Ambient humidity | % | 20-80 |
| `machine_status` | Operating status | 0/1 | stopped/running |
| `bearing_temperature` | Bearing temperature | °C | 30-120 |
| `hydraulic_oil_temp` | Hydraulic oil temperature | °C | 20-85 |
| `production_rate` | Production units per hour | units/hr | 0-500 |

## Local Development

### Prerequisites

- Docker and Docker Compose

### Running Locally

```bash
# Start both Mosquitto broker and simulator
docker-compose up

# In another terminal, subscribe to all messages
docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/+/+/+/+/+" -v

# Or subscribe to specific tag
docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/manufacturing/plant1/area1/machine1/temperature" -v
```

### Stopping

```bash
docker-compose down
```

## AWS ECS Deployment

### Prerequisites

- AWS account with ECS access
- ECR (Elastic Container Registry) repository for the simulator image
- CloudWatch Logs groups created
- EFS (Elastic File System) for persistent Mosquitto data (optional)
- VPC with subnets and security groups configured

### Step 1: Build and Push Docker Images

```bash
# Authenticate with ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com

# Build simulator image
docker build -f Dockerfile.simulator -t ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/iiot-simulator:latest .

# Push to ECR
docker push ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/iiot-simulator:latest

# Note: Mosquitto uses public image from Docker Hub, no push needed
```

### Step 2: Create CloudWatch Log Groups

```bash
aws logs create-log-group --log-group-name /ecs/mqtt-broker --region us-east-1
aws logs create-log-group --log-group-name /ecs/iiot-simulator --region us-east-1
```

### Step 3: Update Task Definitions

Edit the task definition JSON files:
- Replace `ACCOUNT_ID` with your AWS account ID
- Replace `REGION` with your AWS region (e.g., us-east-1)
- Replace `fs-xxxxx` EFS file system IDs with your actual EFS IDs
- Update `mqtt-broker.internal.yourdomain.com` with your actual broker DNS

### Step 4: Register Task Definitions

```bash
# For combined task (broker + simulator in one task)
aws ecs register-task-definition --cli-input-json file://ecs-task-definition-simulator.json --region us-east-1

# OR for separate broker task
aws ecs register-task-definition --cli-input-json file://ecs-task-definition-broker.json --region us-east-1
```

### Step 5: Create ECS Service

```bash
aws ecs create-service \
  --cluster your-cluster-name \
  --service-name iiot-simulator \
  --task-definition iiot-simulator:1 \
  --desired-count 1 \
  --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[subnet-xxx],securityGroups=[sg-xxx],assignPublicIp=DISABLED}" \
  --region us-east-1
```

## Configuration

### Environment Variables

- `MQTT_BROKER`: MQTT broker hostname (default: `localhost`)
- `MQTT_PORT`: MQTT broker port (default: `1883`)

### UNS Namespace Structure

Edit the `UNS_NAMESPACE` variable in `simulator.py` to change the topic structure:

```python
UNS_NAMESPACE = "UNS/manufacturing/plant1/area1/machine1"
```

### Adding/Modifying Tags

Edit the `TAGS` dictionary in `simulator.py`:

```python
TAGS = {
    "your_tag": {
        "description": "Tag description",
        "unit": "unit of measurement",
        "min": 0,
        "max": 100,
        "current": 50,
        "trend": 0
    }
}
```

## Message Format

Each published message is JSON with the following structure:

```json
{
  "timestamp": "2024-01-15T10:30:45.123456Z",
  "tag": "temperature",
  "value": 65.42,
  "unit": "°C",
  "description": "Machine body temperature"
}
```

## Monitoring

### View Logs in CloudWatch

```bash
# Simulator logs
aws logs tail /ecs/iiot-simulator --follow

# Broker logs
aws logs tail /ecs/mqtt-broker --follow
```

### Subscribe to MQTT Topic in ECS

```bash
# SSH into task and subscribe
aws ecs execute-command \
  --cluster your-cluster-name \
  --task <task-id> \
  --container mosquitto \
  --interactive \
  --command "/bin/sh -c 'mosquitto_sub -h localhost -t \"UNS/+/+/+/+/+\" -v'"
```

## Troubleshooting

### Simulator can't connect to broker
- Check security group allows port 1883 inbound
- Verify broker is running and healthy
- Check network connectivity between tasks

### No messages appearing
- Check CloudWatch logs for errors
- Verify MQTT_BROKER environment variable is correct
- Test broker directly with `mosquitto_sub`

### High memory usage
- Increase task memory in ECS task definition
- Consider running simulator and broker in separate tasks

## Scale and Performance

- **Current setup**: 10 tags publishing every second = ~10 msgs/sec
- **Expected throughput**: Mosquitto can handle thousands of messages per second
- **To scale**: Run multiple simulator instances with different namespaces or device identifiers

## Security Considerations

- Enable authentication in Mosquitto (edit `mosquitto.conf`)
- Use TLS/SSL for MQTT connections
- Implement network security groups to restrict access
- Consider VPC endpoints for private connectivity

## Further Development

- Add authentication to Mosquitto
- Implement persistent storage with EFS
- Add monitoring/alerting via CloudWatch
- Create alerting based on threshold values
- Add data aggregation/processing layer
