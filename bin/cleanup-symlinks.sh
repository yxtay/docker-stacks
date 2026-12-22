#!/usr/bin/env bash
set -euo pipefail

mountpoint -q /mnt/remote/decypharr || exit 0

sudo find /mnt -xdev -xtype l -delete
