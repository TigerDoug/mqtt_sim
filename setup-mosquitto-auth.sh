#!/bin/bash
# Setup Mosquitto authentication with tigermqtt password

# Create empty password file
touch mosquitto_passwd

# Add simulator user (internal publisher)
docker run --rm -v $(pwd)/mosquitto_passwd:/mosquitto_passwd \
  eclipse-mosquitto mosquitto_passwd -b /mosquitto_passwd simulator tigermqtt

# Add reader user (external read-only access)
docker run --rm -v $(pwd)/mosquitto_passwd:/mosquitto_passwd \
  eclipse-mosquitto mosquitto_passwd -b /mosquitto_passwd reader tigermqtt

echo "✓ Password file created: mosquitto_passwd"
echo ""
echo "Users created:"
echo "  - simulator: password 'tigermqtt' (internal publisher)"
echo "  - reader: password 'tigermqtt' (external read-only access)"
