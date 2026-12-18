#!/usr/bin/env bash
set -euo pipefail

sync
echo 3 | sudo tee /proc/sys/vm/drop_caches
