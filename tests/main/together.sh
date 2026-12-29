#!/usr/bin/env bash
exec nice -n 19 python3 "$(dirname "$0")/together.py" "$@"
