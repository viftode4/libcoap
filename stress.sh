#!/bin/bash
# libcoap multi-thread server stress. usage: B=<build dir> stress.sh SECONDS PORT [server args]
B=${B:?set B to the cmake build dir containing coap-server and coap-client}
T=${1:-120}; P=${2:-15683}; shift 2
TSAN_OPTIONS="halt_on_error=0 exitcode=0 second_deadlock_stack=1" $B/coap-server -p $P -v 3 "$@" > server.$P.out 2> server.$P.err & SP=$!
sleep 2
end=$((SECONDS+T))
client() {
  local i=$1 n=0
  while [ $SECONDS -lt $end ]; do
    n=$((n+1)); r=$((RANDOM % 10)); sc=coap; [ $((RANDOM%3)) = 0 ] && sc=coap+tcp
    case $r in
      0) timeout -k 1 4 $B/coap-client -B 3 -s 2 $sc://127.0.0.1:$P/time ;;
      1) timeout -k 1 4 $B/coap-client -B 2 -m put -e "v$i-$n" $sc://127.0.0.1:$P/dyn$((RANDOM%20)) ;;
      2) timeout -k 1 4 $B/coap-client -B 2 -m delete $sc://127.0.0.1:$P/dyn$((RANDOM%20)) ;;
      3) timeout -k 1 4 $B/coap-client -B 2 -b 16 $sc://127.0.0.1:$P/example_data ;;
      4) timeout -k 1 4 $B/coap-client -B 2 -m put -b 16 -f /etc/services $sc://127.0.0.1:$P/example_data ;;
      5) timeout -k 1 4 $B/coap-client -B 3 "$sc://127.0.0.1:$P/async?$((RANDOM%3))" ;;
      6) timeout -k 1 1 $B/coap-client -B 3 -s 3 $sc://127.0.0.1:$P/time ;;   # killed mid-way
      7) timeout -k 1 4 $B/coap-client -B 2 -m get $sc://127.0.0.1:$P/dyn$((RANDOM%20)) ;;
      8) timeout -k 1 4 $B/coap-client -B 2 -m post -e x $sc://127.0.0.1:$P/ ;;
      9) timeout -k 1 4 $B/coap-client -B 2 $sc://127.0.0.1:$P/.well-known/core ;;
    esac > /dev/null 2>&1
  done
}
for i in $(seq 12); do client $i & done
wait $(jobs -p | grep -v "^$SP$") 2>/dev/null
sleep 1; kill -INT $SP; sleep 3; kill -9 $SP 2>/dev/null
echo "warnings: $(grep -c 'WARNING: ThreadSanitizer' server.$P.err)"
grep SUMMARY server.$P.err | sed 's/(BuildId.*//; s|$SRC/||' | sort | uniq -c | sort -rn | head -20
