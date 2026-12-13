#!/usr/bin/env bash

# 格式: "顯示名稱/持久化網址|IP"
# 預設精選上次連通的 OpenNIC 節點 + 支援 OpenNIC 的持久化 DoT/DoH 節點
SERVERS=(
    # --- OpenNIC 實測可用節點 ---
    "ns5.fi.dns.opennic.glue|95.216.99.249"
    "ns2.mo.us.dns.opennic.glue|147.93.130.20"
    "ns1.ca.dns.opennic.glue|148.113.235.58"
    "ns1.wa.us.dns.opennic.glue|144.202.80.220"
    "ns4.eng.gb.dns.opennic.glue|185.132.43.64"
    "ns1.at.dns.opennic.glue|37.252.191.197"
    "ns8.fr.dns.opennic.glue|91.190.185.43"
    "ns29.de.dns.opennic.glue|194.36.144.87"

    # --- 支援 OpenNIC 且具備持久化網域的節點 (防 IP 變動) ---
    "https://dnslibre.com.mx (US-CHI)|107.174.78.121"
    "https://dnslibre.com.mx (US-NY)|107.172.222.53"
    "https://dnslibre.com.mx (US-LA)|104.223.50.46"
    "ns1.opennameserver.org (DE)|217.160.70.42"
    "ns2.opennameserver.org (DE)|213.202.211.221"
)

COUNT=30          # 每個節點測試次數 (30次 * 0.5秒 ≈ 連續觀察 15 秒)
INTERVAL=0.5      # 每次查詢間隔秒數，模擬真實持續連線負載
DOMAIN="opennic.glue"
TMP_FILE=$(mktemp)

if ! command -v dig >/dev/null 2>&1; then
    echo "❌ 錯誤：找不到 dig 指令。在 NixOS 中可執行：nix-shell -p dig"
    exit 1
fi

TOTAL_NODES=${#SERVERS[@]}
EST_SEC=$(( TOTAL_NODES * COUNT / 2 ))

echo "⏱️  開始長時抖動壓測：共 ${TOTAL_NODES} 個節點，每個連續測試 ${COUNT} 次 (間隔 ${INTERVAL}s)"
echo "⏳ 預計總耗時約 $(( EST_SEC / 60 )) 分 $(( EST_SEC % 60 )) 秒，請稍候..."
echo "------------------------------------------------------------------------------------------------------------------------"
printf "%-32s %-18s %-9s %-9s %-9s %-11s %-7s\n" "Hostname / 持久化網址" "IP" "Min(ms)" "Avg(ms)" "Max(ms)" "Jitter(ms)" "Loss"
echo "------------------------------------------------------------------------------------------------------------------------"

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
        # 最後一次不等待
        if [ "$i" -lt "$COUNT" ]; then
            sleep "$INTERVAL"
        fi
    done

    LOSS_PCT=$(awk -v s="$SUCCESS" -v c="$COUNT" 'BEGIN { printf "%.1f", ((c - s) / c) * 100 }')

    if [ "$SUCCESS" -gt 0 ]; then
        STATS=$(printf "%s\n" "${TIMES[@]}" | awk '
        NR == 1 { min = $1; max = $1 }
        {
            if ($1 < min) min = $1;
            if ($1 > max) max = $1;
            sum += $1;
            sumsq += ($1)^2;
            count++;
        }
        END {
            avg = sum / count;
            if (count > 1) {
                variance = (sumsq - (sum^2)/count) / (count - 1);
                if (variance < 0) variance = 0;
                stddev = sqrt(variance);
            } else {
                stddev = 0;
            }
            printf "%.1f %.2f %.1f %.2f", min, avg, max, stddev;
        }')
        MIN=$(echo "$STATS" | awk '{print $1}')
        AVG=$(echo "$STATS" | awk '{print $2}')
        MAX=$(echo "$STATS" | awk '{print $3}')
        STDDEV=$(echo "$STATS" | awk '{print $4}')

        printf "%-32s %-18s %-9s %-9s %-9s %-11s %s%%\n" "$HOST" "$IP" "$MIN" "$AVG" "$MAX" "$STDDEV" "$LOSS_PCT"
        
        # 掉包率低於 10% 的節點納入最終排名
        IS_OK=$(awk -v l="$LOSS_PCT" 'BEGIN { print (l < 10.0) ? 1 : 0 }')
        if [ "$IS_OK" -eq 1 ]; then
            echo "$AVG|$STDDEV|$MIN|$MAX|$LOSS_PCT|$HOST|$IP" >> "$TMP_FILE"
        fi
    else
        printf "%-32s %-18s %-9s %-9s %-9s %-11s %s%%\n" "$HOST" "$IP" "-" "Timeout" "-" "-" "100.0"
    fi
done

echo ""
echo "========================================================================================================================"
echo "📊 長時壓測總結 (掉包率 < 10% 之可用節點)"
echo "========================================================================================================================"

if [ ! -s "$TMP_FILE" ]; then
    echo "❌ 沒有任何節點掉包率低於 10%，請檢查網路環境。"
    rm -f "$TMP_FILE"
    exit 1
fi

echo ""
echo "🛡️ 【最穩定 Top 5】 (長時抖動 Jitter 最小，海纜波動影響最低)"
sort -t'|' -k2,2n -k1,1n "$TMP_FILE" | head -n 5 | awk -F'|' '{printf "  %-32s | %-16s | 抖動: %6s ms | 平均: %6s ms (Min:%s / Max:%s / 掉包:%s%%)\n", $6, $7, $2, $1, $3, $4, $5}'

echo ""
echo "🏆 【延遲最低 Top 5】 (平均速度最快)"
sort -t'|' -k1,1n "$TMP_FILE" | head -n 5 | awk -F'|' '{printf "  %-32s | %-16s | 平均: %6s ms | 抖動: %6s ms (Min:%s / Max:%s / 掉包:%s%%)\n", $6, $7, $1, $2, $3, $4, $5}'

echo ""
echo "🐢 【延遲最高 Top 5】 (平均速度最慢)"
sort -t'|' -k1,1nr "$TMP_FILE" | head -n 5 | awk -F'|' '{printf "  %-32s | %-16s | 平均: %6s ms | 抖動: %6s ms (Min:%s / Max:%s / 掉包:%s%%)\n", $6, $7, $1, $2, $3, $4, $5}'

rm -f "$TMP_FILE"
