# NapCat + OpenClaw QQ 接入指南

通过 NapCat（第三方无头QQ客户端）让 OpenClaw AI 助手在 QQ 上收发消息。

## 架构概览

```
QQ用户 ←→ 腾讯QQ服务器 ←→ NapCat（本地无头QQ客户端）←→ OpenClaw
                                    ↑                          ↑
                              HTTP API :3000            Webhook :18789
                              WebSocket :3001
```

**消息流：**
- **收消息：** QQ群/私聊 → 腾讯服务器 → NapCat → Webhook推送到OpenClaw → AI处理
- **发消息：** AI回复 → OpenClaw调用NapCat HTTP API → NapCat以QQ号身份发送 → QQ群/私聊

## 前置条件

- Linux 系统（Ubuntu 推荐）
- 一个可用的 QQ 号（用于机器人登录）
- OpenClaw 已安装并运行
- `xvfb`（虚拟显示，NapCat 需要）
- `screen`（后台运行）

```bash
sudo apt install -y xvfb screen
```

## 第一步：安装 NapCat

1. 从 [NapCat 官方仓库](https://github.com/NapNeko/NapCatQQ) 下载最新版本
2. 解压到你选择的目录，例如 `/root/Napcat/`

目录结构大致如下：
```
/root/Napcat/
├── opt/QQ/
│   ├── qq                    # QQ 可执行文件
│   └── resources/app/
│       └── app_launcher/
│           └── napcat/
│               └── config/   # NapCat 配置目录
└── usr/share/applications/
    └── qq.desktop
```

## 第二步：配置 NapCat

在 `napcat/config/` 目录下创建以下配置文件：

### napcat.json — 基础配置
```json
{
  "fileLog": false,
  "consoleLog": true,
  "fileLogLevel": "debug",
  "consoleLogLevel": "info",
  "packetBackend": "auto",
  "packetServer": "",
  "o3HookMode": 1,
  "bypass": {
    "hook": false,
    "window": false,
    "module": false,
    "process": false,
    "container": false,
    "js": false
  }
}
```

### onebot11_<你的QQ号>.json — OneBot11 网络配置
```json
{
  "network": {
    "httpServers": [
      {
        "name": "http-server",
        "enable": true,
        "host": "0.0.0.0",
        "port": 3000,
        "enableCors": true,
        "enableWebsocket": true,
        "messagePostFormat": "array",
        "token": ""
      }
    ],
    "httpSseServers": [],
    "httpClients": [
      {
        "name": "openclaw-webhook",
        "enable": true,
        "url": "http://127.0.0.1:3002",
        "messagePostFormat": "array",
        "reportSelfMessage": false,
        "token": ""
      }
    ],
    "websocketServers": [
      {
        "name": "ws-server",
        "enable": true,
        "host": "0.0.0.0",
        "port": 3001,
        "messagePostFormat": "array",
        "token": ""
      }
    ],
    "websocketClients": [],
    "plugins": []
  },
  "musicSignUrl": "",
  "enableLocalFile2Url": false,
  "parseMultMsg": false,
  "imageDownloadProxy": ""
}
```

> **注意：** 文件名中的 QQ 号替换为你自己的。webhook URL 的端口取决于 OpenClaw 的 QQ 插件监听端口。

### webui.json — WebUI 管理面板（可选）
```json
{
  "host": "::",
  "port": 6099,
  "token": "你的管理密码",
  "loginRate": 10,
  "autoLoginAccount": "",
  "disableWebUI": false,
  "accessControlMode": "none"
}
```

## 第三步：启动 NapCat

使用 `screen` + `xvfb-run` 在后台启动：

```bash
# 首次启动（需要扫码登录）
screen -dmS napcat bash -c "xvfb-run -a /root/Napcat/opt/QQ/qq --no-sandbox -q <你的QQ号>"

# 查看日志/扫码
screen -r napcat

# 按 Ctrl+A+D 退出 screen（不关闭进程）
```

首次启动时会显示二维码，用手机 QQ 扫码登录。登录成功后，NapCat 会记住登录状态。

## 第四步：配置 OpenClaw

在 OpenClaw 配置文件（`~/.openclaw/openclaw.json`）中添加 QQ 通道：

### channels 部分
```json
{
  "channels": {
    "qq": {
      "enabled": true,
      "serverUrl": "http://127.0.0.1:3000",
      "webhookPath": "/qq-webhook",
      "dmPolicy": "allowlist",
      "allowFrom": ["<允许私聊的QQ号>"],
      "groupPolicy": "allowlist",
      "groupAllowFrom": ["<允许群聊指令的QQ号>"],
      "groups": {
        "<群号>": {
          "requireMention": false
        }
      }
    }
  }
}
```

### plugins 部分
```json
{
  "plugins": {
    "entries": {
      "qq-onebot": {
        "enabled": true
      }
    }
  }
}
```

### bindings 部分
```json
{
  "bindings": [
    {
      "agentId": "<你的agent-id>",
      "match": {
        "channel": "qq"
      }
    }
  ]
}
```

配置完成后重启 OpenClaw：
```bash
openclaw gateway restart
```

## 第五步：验证

1. 在 QQ 群里 @机器人 或直接发消息
2. 如果配置了 `requireMention: false`，群内所有消息都会被处理
3. 检查 NapCat 日志：`sudo screen -r napcat`
4. 测试 API 是否正常：
```bash
# 检查登录状态
curl http://127.0.0.1:3000/get_login_info

# 手动发送测试消息
curl http://127.0.0.1:3000/send_group_msg \
  -H "Content-Type: application/json" \
  -d '{"group_id": <群号>, "message": [{"type":"text","data":{"text":"Hello from NapCat!"}}]}'
```

## 常见问题

### Q: NapCat 掉线了怎么办？
重新启动并扫码：
```bash
sudo screen -r napcat   # 先查看状态
# 如果进程已死：
sudo screen -wipe        # 清理死掉的 screen
screen -dmS napcat bash -c "xvfb-run -a /root/Napcat/opt/QQ/qq --no-sandbox -q <QQ号>"
```

### Q: 消息发不出去？
检查 NapCat HTTP API 是否正常：`curl http://127.0.0.1:3000/get_login_info`

### Q: OpenClaw 收不到消息？
检查 webhook 配置中的 URL 和端口是否匹配 OpenClaw 的监听端口。

## 关键端口

| 服务 | 端口 | 用途 |
|------|------|------|
| NapCat HTTP API | 3000 | 发送消息、查询信息 |
| NapCat WebSocket | 3001 | 实时事件（备用） |
| NapCat WebUI | 6099 | 管理面板 |
| OpenClaw Gateway | 18789 | 接收 webhook 推送 |

## ⚠️ 注意事项

- NapCat 是**第三方非官方方案**，通过逆向QQ协议实现，存在被封号风险
- 建议使用**小号**作为机器人号
- 腾讯已在开发官方的「小龙虾」QQ机器人接入方案，未来可能有更稳定的官方通道
- 支持 Markdown、图片、语音、文件等多媒体消息
