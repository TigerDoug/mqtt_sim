# EC2 Deployment Guide

Simple MQTT broker and IIoT data simulator running on a single EC2 instance.

## Prerequisites

- AWS account with EC2 access
- AWS CLI configured
- EC2 key pair created
- (Optional) mosquitto-clients installed locally for testing

## Quick Start (5 minutes)

### 1. Create EC2 Key Pair (if you don't have one)

```bash
aws ec2 create-key-pair --key-name mqtt-sim-key --region us-east-1 --query 'KeyMaterial' --output text > mqtt-sim-key.pem
chmod 400 mqtt-sim-key.pem
```

### 2. Deploy to EC2

```bash
# Set your repository URL (where you've pushed this code)
export REPO_URL="https://github.com/yourusername/mqtt_sim.git"
export KEY_NAME="mqtt-sim-key"

# Make script executable
chmod +x deploy-ec2.sh

# Deploy
./deploy-ec2.sh
```

The script will:
- Launch an EC2 instance (t2.micro - free tier eligible)
- Install Docker
- Clone your repository
- Start the MQTT broker and simulator
- Open port 1883 to the internet
- Print the public IP address

### 3. Connect and Test

Once the script completes, you'll get the public IP. Test the connection:

```bash
# Using mosquitto client
mosquitto_sub -h <PUBLIC_IP> -t "UNS/#" -v

# Or using Docker
docker run -it --rm eclipse-mosquitto mosquitto_sub -h <PUBLIC_IP> -t "UNS/#" -v
```

You should see messages like:
```
UNS/manufacturing/plant1/area1/machine1/temperature {"timestamp": "...", "value": 65.42, ...}
UNS/manufacturing/plant1/area1/machine1/pressure {"timestamp": "...", "value": 152.3, ...}
```

## Managing Your Instance

### SSH into the instance

```bash
ssh -i mqtt-sim-key.pem ec2-user@<PUBLIC_IP>
```

### View logs

```bash
cd mqtt_sim
docker-compose logs -f
```

### Stop/start the services

```bash
cd mqtt_sim
docker-compose stop
docker-compose start
```

### Rebuild and redeploy (after code changes)

```bash
cd mqtt_sim
git pull
docker-compose down
docker-compose up -d
```

## Cleaning Up

To avoid charges, terminate the instance when done:

```bash
aws ec2 terminate-instances --instance-ids <INSTANCE_ID> --region us-east-1
```

## Configuration

### Change Publishing Frequency

SSH into the instance and edit `simulator.py`:

```bash
cd mqtt_sim
nano simulator.py
# Find: time.sleep(1)
# Change to: time.sleep(5)  # for every 5 seconds

docker-compose restart simulator
```

### Add/Modify Tags

Edit the `TAGS` dictionary in `simulator.py`:

```python
TAGS = {
    "my_new_tag": {
        "description": "My custom metric",
        "unit": "units",
        "min": 0,
        "max": 100,
        "current": 50,
        "trend": 0
    }
}
```

Then restart:

```bash
docker-compose restart simulator
```

### Change Namespace

Edit `UNS_NAMESPACE` in `simulator.py`:

```python
UNS_NAMESPACE = "UNS/mycompany/facility1/zone1/machine1"
```

## Monitoring

### CloudWatch (optional)

To monitor your instance:

```bash
# View instance status
aws ec2 describe-instance-status --instance-ids <INSTANCE_ID> --region us-east-1

# View system metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/EC2 \
  --metric-name CPUUtilization \
  --dimensions Name=InstanceId,Value=<INSTANCE_ID> \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 300 \
  --statistics Average \
  --region us-east-1
```

### Instance Console

View logs in AWS Console:
1. Go to EC2 Dashboard
2. Select your instance
3. Click "Monitor and troubleshoot" tab
4. Click "System log" to see startup output

## Cost

- **t2.micro**: Free tier eligible (first 12 months, 750 hours/month)
- **Data transfer**: Minimal (just MQTT messages)
- **Total**: ~$0 if within free tier

## Troubleshooting

### Can't connect to broker

1. Verify the instance is running
2. Check security group allows port 1883
3. SSH in and check docker-compose logs:
   ```bash
   docker-compose logs
   ```

### Instance won't start

Check the system logs in EC2 console for errors during startup.

### Docker compose not found after SSH

The instance is still initializing. Wait 2-3 minutes and try again.

## Next Steps

- Add authentication to Mosquitto
- Implement TLS/SSL
- Create a dashboard to visualize the data
- Scale to multiple machines with different namespaces
