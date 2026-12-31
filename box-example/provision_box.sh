#!/bin/bash

# Provisions the box play (box.yml) against a remote host using plain
# ansible-playbook. Connection parameters come from the environment:
#   REMOTE_HOST   (required) address of the target box
#   BOX_DEPLOY_USER    (optional, default root)
#   BOX_DEPLOY_PASS    (optional) ssh password, if not using keys
#   BOX_NAME      (optional, default sa-vpn-softether-box)

# Static parameters
WORKSPACE=$(
  cd "$(dirname "$0")"
  pwd
)

BOX_PLAYBOOK=$WORKSPACE/box.yml
BOX_NAME=${BOX_NAME:-sa-vpn-softether-box}
BOX_ADDRESS=${REMOTE_HOST:?REMOTE_HOST is required}
BOX_USER=${BOX_DEPLOY_USER:-root}

# Write safe shell scripts
set -euf -o pipefail
# Keep environment clean
export LC_ALL="C"

EXTRA_OPTS=()
if [ -n "${BOX_DEPLOY_PASS:-}" ]; then
  EXTRA_OPTS+=(--extra-vars "ansible_password=${BOX_DEPLOY_PASS}")
fi

ansible-playbook -i "${BOX_ADDRESS}," -u "${BOX_USER}" \
  "${EXTRA_OPTS[@]}" \
  "${BOX_PLAYBOOK}"
