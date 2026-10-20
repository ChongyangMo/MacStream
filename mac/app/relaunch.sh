#!/bin/sh
attempt=0
while /bin/kill -0 "$1" 2>/dev/null; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 100 ]; then exit 1; fi
    /bin/sleep 0.1
done
/usr/bin/open "$2"
