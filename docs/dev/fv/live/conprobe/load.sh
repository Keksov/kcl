#!/bin/bash
# load.sh SECONDS — one busy CPU for at most SECONDS (ends by itself)
end=$((SECONDS + ${1:-25}))
while (( SECONDS < end )); do :; done
