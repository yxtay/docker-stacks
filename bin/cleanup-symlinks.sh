#!/usr/bin/env bash
set -euo pipefail

sudo find /mnt/torrent -xdev -xtype l -delete
