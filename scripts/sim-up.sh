#!/bin/bash
# Creates virtual CAN (vcan0) and the virtual I-Bus serial pair. Quiet: socat log goes to /tmp/socat.log
sudo modprobe vcan
sudo ip link add dev vcan0 type vcan 2>/dev/null
sudo ip link set up vcan0
pkill -f "link=/tmp/ibus_sim" 2>/dev/null
nohup socat \
  pty,raw,echo=0,b9600,cs8,parenb=1,parodd=0,link=/tmp/ibus_sim \
  pty,raw,echo=0,b9600,cs8,parenb=1,parodd=0,link=/tmp/ibus_head > /tmp/socat.log 2>&1 &
sleep 1
echo "--- ready ---"
ls -l /tmp/ibus_sim /tmp/ibus_head
ip -br link show vcan0
