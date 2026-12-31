#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_IP_FILE="$SCRIPT_DIR/best_opennic.txt"

SERVERS=(
    "ns5.fi.dns.opennic.glue|95.216.99.249"
    "ns2.mo.us.dns.opennic.glue|147.93.130.20"
    "ns1.ca.dns.opennic.glue|148.113.235.58"
    "ns1.wa.us.dns.opennic.glue|144.202.80.220"
    "ns4.eng.gb.dns.opennic.glue|185.132.43.64"
    "ns1.at.dns.opennic.glue|37.252.191.197"
    "ns8.fr.dns.opennic.glue|91.190.185.43"
    "ns29.de.dns.opennic.glue|194.36.144.87"
)

COUNT=30
INTERVAL=0.5
DOMAIN="opennic.glue"
TMP_FILE=$(mktemp)

echo "⏱️ 開始長時抖動壓測並自動篩選最佳 IP..."

for entry in "${SERVERS[@]}"; do
    HOST="${entry%%|*}"
    IP="${entry##*|}"
    TIMES=()
    SUCCESS=0

    for ((i=1; i<=COUNT; i++)); do
        OUT=$(dig +tcp @"$IP" "$DOMAIN" +tries=1 +time=2 2>/dev/null)
        if echo "$OUT" | grep -q "Query time:"; then
            MS=$(echo "$OUT" | awk '/Query time:/ {print $4}')
            TIMES+=("$MS")
            ((SUCCESS++))
        fi
        [ "$i" -lt "$COUNT" ] && sleep "$INTERVAL"
    done

    LOSS_PCT=$(awk -v s="$SUCCESS" -v c="$COUNT" 'BEGIN { printf "%.1f", ((c - s) / c) * 100 }')

    if [ "$SUCCESS" -gt 0 ]; then
        STATS=$(printf "%s\n" "${TIMES[@]}" | awk '{sum+=$1; sumsq+=$1^2; n++} END {avg=sum/n; var=(n>1)?(sumsq-sum^2/n)/(n-1):0; if(var<0)var=0; printf "%.2f %.2f", avg, sqrt(var)}')
        AVG=$(echo "$STATS" | awk '{print $1}')
        STDDEV=$(echo "$STATS" | awk '{print $2}')
        printf "%-30s | %-16s | Avg: %6s ms | Jitter: %6s ms | Loss: %s%%\n" "$HOST" "$IP" "$AVG" "$STDDEV" "$LOSS_PCT"

        if [ "$LOSS_PCT" == "0.0" ]; then
            echo "$AVG|$STDDEV|$IP|$HOST" >> "$TMP_FILE"
        fi
    else
        printf "%-30s | %-16s | Timeout\n" "$HOST" "$IP"
    fi
done

if [ -s "$TMP_FILE" ]; then
    BEST_LINE=$(sort -t'|' -k1,1n "$TMP_FILE" | head -n 1)
    BEST_IP=$(echo "$BEST_LINE" | cut -d'|' -f3)
    BEST_HOST=$(echo "$BEST_LINE" | cut -d'|' -f4)

    echo "$BEST_IP" > "$OUT_IP_FILE"
    echo ""
    echo "✅ 已將最佳節點 $BEST_HOST ($BEST_IP) 寫入 $OUT_IP_FILE"
    echo "🚀 現在可直接執行：sudo nixos-rebuild switch"
else
    echo "❌ 本次測試無 0% 掉包節點，保留原有設定不覆寫。"
fi

rm -f "$TMP_FILE"
