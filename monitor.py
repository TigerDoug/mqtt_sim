#!/usr/bin/env python3
"""
MQTT Message Monitor - View and analyze IIoT data streams.
Useful for testing and monitoring the simulator.
"""

import paho.mqtt.client as mqtt
import json
import time
from datetime import datetime
from collections import defaultdict

# Configuration
MQTT_BROKER = "localhost"
MQTT_PORT = 1883
MQTT_TOPIC = "UNS/#"

# Statistics
message_count = defaultdict(int)
last_values = {}
start_time = None


def on_connect(client, userdata, flags, rc):
    """Callback when client connects."""
    if rc == 0:
        print(f"[{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}] Connected to MQTT broker")
        client.subscribe(MQTT_TOPIC)
        print(f"Subscribed to: {MQTT_TOPIC}\n")
    else:
        print(f"Failed to connect, return code {rc}")


def on_message(client, userdata, msg):
    """Callback when message is received."""
    global start_time, message_count, last_values

    if start_time is None:
        start_time = time.time()

    try:
        payload = json.loads(msg.payload.decode())
        tag = payload.get("tag", "unknown")
        value = payload.get("value")
        unit = payload.get("unit")
        timestamp = payload.get("timestamp")

        message_count[tag] += 1
        last_values[tag] = {"value": value, "unit": unit, "timestamp": timestamp}

        # Print message
        print(f"[{timestamp}] {tag:20} = {str(value):10} {unit}")

    except json.JSONDecodeError:
        print(f"Error decoding message from {msg.topic}")
    except Exception as e:
        print(f"Error processing message: {e}")


def on_disconnect(client, userdata, rc):
    """Callback when client disconnects."""
    if rc != 0:
        print(f"Unexpected disconnection. Return code: {rc}")


def print_statistics():
    """Print statistics about received messages."""
    elapsed = time.time() - start_time if start_time else 0
    print("\n" + "=" * 80)
    print("MESSAGE STATISTICS")
    print("=" * 80)
    print(f"Elapsed time: {elapsed:.1f}s")
    print(f"Total messages received: {sum(message_count.values())}")
    print(f"Average message rate: {sum(message_count.values()) / max(elapsed, 1):.1f} msg/sec")
    print("\nMessages per tag:")
    for tag in sorted(message_count.keys()):
        count = message_count[tag]
        rate = count / max(elapsed, 1)
        latest = last_values.get(tag, {})
        print(f"  {tag:25} {count:5} messages  ({rate:.2f} msg/sec)  Latest: {latest.get('value')} {latest.get('unit')}")
    print("=" * 80 + "\n")


def main():
    """Main monitoring loop."""
    client = mqtt.Client(client_id="mqtt-monitor")
    client.on_connect = on_connect
    client.on_message = on_message
    client.on_disconnect = on_disconnect

    print(f"Connecting to {MQTT_BROKER}:{MQTT_PORT}...")
    try:
        client.connect(MQTT_BROKER, MQTT_PORT, keepalive=60)
        client.loop_start()

        # Print stats every 30 seconds
        last_stat_time = time.time()
        while True:
            time.sleep(1)
            current_time = time.time()
            if current_time - last_stat_time >= 30:
                print_statistics()
                last_stat_time = current_time

    except KeyboardInterrupt:
        print("\nShutting down...")
        print_statistics()
    except Exception as e:
        print(f"Error: {e}")
    finally:
        client.loop_stop()
        client.disconnect()


if __name__ == "__main__":
    main()
