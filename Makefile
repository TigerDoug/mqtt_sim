.PHONY: help build up down logs monitor test deploy clean

help:
	@echo "IIoT MQTT Simulator - Available Commands"
	@echo "========================================"
	@echo ""
	@echo "Local Development:"
	@echo "  make up              - Start broker and simulator locally"
	@echo "  make down            - Stop all containers"
	@echo "  make logs            - View simulator logs"
	@echo "  make logs-broker     - View broker logs"
	@echo "  make monitor         - Monitor MQTT messages"
	@echo "  make build           - Build Docker images"
	@echo "  make test            - Test MQTT connectivity"
	@echo ""
	@echo "AWS EC2 Deployment:"
	@echo "  make deploy-ec2      - Deploy to AWS EC2"
	@echo ""
	@echo "Cleanup:"
	@echo "  make clean           - Remove containers and volumes"
	@echo "  make clean-images    - Remove all images"
	@echo ""

# Local Development
up:
	docker-compose up -d
	@echo "Waiting for services to start..."
	@sleep 3
	@docker-compose ps

down:
	docker-compose down

logs:
	docker-compose logs -f simulator

logs-broker:
	docker-compose logs -f mosquitto

monitor:
	python3 monitor.py

build:
	docker-compose build --no-cache

test:
	docker exec mqtt-broker mosquitto_sub -h localhost -t "UNS/+/+/+/+/+" -v | head -20

# AWS EC2 Deployment
deploy-ec2:
	chmod +x deploy-ec2.sh
	./deploy-ec2.sh

# Cleanup
clean:
	docker-compose down -v
	@echo "Containers and volumes removed"

clean-images:
	docker-compose down -v
	docker rmi mqtt-broker iiot-simulator
	@echo "Images, containers, and volumes removed"

# Development utilities
shell-simulator:
	docker exec -it mqtt-simulator bash

shell-broker:
	docker exec -it mqtt-broker sh

# Check status
ps:
	docker-compose ps

version:
	@echo "Eclipse Mosquitto: latest"
	@echo "Python: 3.11"
	@echo "paho-mqtt: 1.7.0"
	@echo "faker: 20.0.0"
