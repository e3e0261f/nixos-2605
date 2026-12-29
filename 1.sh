#!/usr/bin/env bash
set -u

TEST_URL="https://mirrors.tuna.tsinghua.edu.cn/archlinux/iso/latest/archlinux-x86_64.iso"
GW=$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')
IFACE=$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')

echo "=================================================="
echo "  本地网络抗压诊断 (接口: ${IFACE:-未知} | 网关: ${GW:-未知})"
echo "=================================================="

if [ -z "${GW:-}" ]; then
  echo "[错误] 未检测到默认网关，当前处于断网状态。"
  exit 1
fi

run_stage() {
  local title="$1"
  local mode="$2"
  echo ""
  echo "[$title]"

  local ping_log="/tmp/netcheck-ping.$$"
  ping -i 0.2 -c 25 "$GW" > "$ping_log" 2>&1 &
  local ping_pid=$!

  local dmesg_before
  dmesg_before=$(dmesg 2>/dev/null | wc -l || echo 0)

  if [ "$mode" = "idle" ]; then
    sleep 5
  elif [ "$mode" = "single5m" ]; then
    curl -fsSL --limit-rate 5M --max-time 6 -o /dev/null "$TEST_URL" || echo "  [警告] 单线程下载中断/失败"
  elif [ "$mode" = "multi8" ]; then
    echo "  -> 正在发起 8 路并发连接 (持续 6 秒)..."
    for _ in $(seq 1 8); do
      curl -fsSL --max-time 6 -o /dev/null "$TEST_URL" &
    done
    wait
  fi

  wait "$ping_pid" 2>/dev/null || true
  grep -E "packet loss|rtt" "$ping_log" | sed 's/^/  网关检测: /'
  rm -f "$ping_log"

  local dmesg_after
  dmesg_after=$(dmesg 2>/dev/null | wc -l || echo 0)
  if [ "$dmesg_after" -gt "$dmesg_before" ]; then
    echo "  [!] 测试期间有新内核日志（请留意是否网卡报错）:"
    dmesg 2>/dev/null | tail -n $((dmesg_after - dmesg_before)) | head -n 5 | sed 's/^/      /'
  fi
}

run_stage "1/3 空载基准测试" "idle"
run_stage "2/3 单线程限速 5MB/s 测试" "single5m"
run_stage "3/3 8线程并发压测 (模拟 aria2c / ollama)" "multi8"

echo ""
echo "=================================================="
echo "  诊断结论参考:"
echo "  - 第 2 步丢包=0%，第 3 步网关丢包>5%或断网 -> 本地 Wi-Fi/路由器扛不住高并发"
echo "  - 三步都正常，唯独开 ollama/aria2c 才断     -> 尝试临时 sudo systemctl stop dae 后再测一次做对比"
echo "=================================================="
