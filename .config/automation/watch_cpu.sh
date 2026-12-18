#!/usr/bin/env bash

# Live per-core CPU clocks in MHz, sorted.
watch "grep 'cpu MHz' /proc/cpuinfo | awk '{print \$4}' | sort -n"
