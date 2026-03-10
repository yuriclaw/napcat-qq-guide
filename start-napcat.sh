#!/bin/bash
# NapCat 启动脚本
# 用法: sudo bash start-napcat.sh <QQ号> [NapCat安装路径]
#
# 示例: sudo bash start-napcat.sh 123456789
#        sudo bash start-napcat.sh 123456789 /opt/Napcat

QQ_NUMBER="${1:?请提供QQ号: bash start-napcat.sh <QQ号>}"
NAPCAT_DIR="${2:-/root/Napcat}"
QQ_BIN="$NAPCAT_DIR/opt/QQ/qq"

if [ ! -f "$QQ_BIN" ]; then
  echo "错误: 找不到 QQ 可执行文件: $QQ_BIN"
  echo "请确认 NapCat 安装路径正确"
  exit 1
fi

# 检查依赖
for cmd in screen xvfb-run; do
  if ! command -v $cmd &>/dev/null; then
    echo "错误: 缺少 $cmd，请安装: sudo apt install -y xvfb screen"
    exit 1
  fi
done

# 清理旧的 screen 会话
screen -wipe 2>/dev/null

# 检查是否已有 napcat 会话在运行
if screen -ls | grep -q "napcat"; then
  echo "⚠️  已有 napcat 会话在运行，先关闭..."
  screen -S napcat -X quit 2>/dev/null
  sleep 1
fi

# 启动
echo "🚀 启动 NapCat，QQ号: $QQ_NUMBER"
screen -dmS napcat bash -c "xvfb-run -a $QQ_BIN --no-sandbox -q $QQ_NUMBER"

sleep 2

if screen -ls | grep -q "napcat"; then
  echo "✅ NapCat 已启动！"
  echo "   查看日志/扫码: screen -r napcat"
  echo "   退出查看: Ctrl+A+D"
else
  echo "❌ 启动失败，请检查日志"
fi
