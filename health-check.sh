#!/bin/bash
# ============================================
# Linux系统健康检查脚本
# 用途：一键检查CPU/内存/磁盘/网络/进程/日志
# ============================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
THRESHOLD_CPU=80
THRESHOLD_MEM=80
THRESHOLD_DISK=80

TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")
HOSTNAME=$(hostname)

echo "========================================="
echo "  系统健康检查报告"
echo "  时间: $TIMESTAMP"
echo "  主机: $HOSTNAME"
echo "========================================="

# 1. 系统负载
echo -e "\n${YELLOW}[1/7] 系统负载${NC}"
LOAD=$(uptime | awk -F'load average:' '{print $2}')
CPU_COUNT=$(nproc)
echo "  负载: $LOAD  (CPU核数: $CPU_COUNT)"

# 2. CPU使用率
echo -e "\n${YELLOW}[2/7] CPU使用率${NC}"
CPU_IDLE=$(top -bn1 | grep "Cpu(s)" | awk '{print $8}' | cut -d'%' -f1)
CPU_USED=$(echo "100 - $CPU_IDLE" | bc 2>/dev/null || echo "N/A")
if [ "$(echo "$CPU_USED > $THRESHOLD_CPU" | bc 2>/dev/null)" = "1" ]; then
    echo -e "  CPU: ${RED}${CPU_USED}%${NC} ⚠️ 超过阈值(${THRESHOLD_CPU}%)"
else
    echo -e "  CPU: ${GREEN}${CPU_USED}%${NC}"
fi

# 3. 内存使用率
echo -e "\n${YELLOW}[3/7] 内存使用率${NC}"
MEM_TOTAL=$(free -m | awk 'NR==2{print $2}')
MEM_USED=$(free -m | awk 'NR==2{print $3}')
MEM_PCT=$(awk "BEGIN {printf \"%.1f\", ($MEM_USED/$MEM_TOTAL)*100}")
if [ "$(echo "$MEM_PCT > $THRESHOLD_MEM" | bc 2>/dev/null)" = "1" ]; then
    echo -e "  内存: ${RED}${MEM_PCT}%${NC} (${MEM_USED}M/${MEM_TOTAL}M) ⚠️"
else
    echo -e "  内存: ${GREEN}${MEM_PCT}%${NC} (${MEM_USED}M/${MEM_TOTAL}M)"
fi

# 4. 磁盘使用率
echo -e "\n${YELLOW}[4/7] 磁盘使用率${NC}"
df -h / | awk 'NR==2{print "  根分区: "$5" ("$3"/"$2")"}'
df -h | grep -vE '^Filesystem|tmpfs|udev|loop' | while read line; do
    USAGE=$(echo $line | awk '{print $5}' | sed 's/%//')
    MOUNT=$(echo $line | awk '{print $6}')
    if [ "$USAGE" -gt "$THRESHOLD_DISK" ] 2>/dev/null; then
        echo -e "  ${RED}${MOUNT}: ${USAGE}% ⚠️${NC}"
    fi
done

# 5. 网络状态
echo -e "\n${YELLOW}[5/7] 网络状态${NC}"
TCP_ESTAB=$(ss -tan state established | wc -l)
TCP_TIMEWAIT=$(ss -tan state time-wait | wc -l)
TCP_CLOSEWAIT=$(ss -tan state close-wait | wc -l)
echo "  ESTABLISHED: $TCP_ESTAB"
echo "  TIME_WAIT:   $TCP_TIMEWAIT"
[ "$TCP_CLOSEWAIT" -gt 5 ] 2>/dev/null && echo -e "  ${RED}CLOSE_WAIT: $TCP_CLOSEWAIT ⚠️ 可能有连接泄漏${NC}"

# 6. 关键服务进程
echo -e "\n${YELLOW}[6/7] 关键进程${NC}"
for svc in nginx dockerd sshd; do
    if pgrep -x "$svc" > /dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} $svc"
    else
        echo -e "  ${RED}✗${NC} $svc (未运行)"
    fi
done

# 7. 系统日志错误
echo -e "\n${YELLOW}[7/7] 最近系统错误${NC}"
dmesg --level=err,crit 2>/dev/null | tail -5 | sed 's/^/  /' || echo "  无权限或无错误"

echo -e "\n${GREEN}检查完毕${NC}"
