#!/bin/bash

# Python 3 bootstrap for the provisioning control host.
sudo apt-get install python3-pip
sudo pip3 install -U pip
sudo -H pip3 install ansible
