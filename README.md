# LAN Transfer · 局域网传输工具

> 零配置、跨平台、实时 — 在局域网内像聊天一样传文件

**只需 Node.js，一条命令启动。**

```bash
npm install && npm start
```

打开浏览器，开始传东西。

---

## 目录

- [功能概览](#功能概览)
- [快速开始](#快速开始)
  - [Windows（原生）](#windows原生)
  - [macOS / Linux](#macos--linux)
  - [WSL（增强模式）](#wsl增强模式)
- [配置](#配置)
- [技术栈](#技术栈)
- [设计细节](#设计细节)
  - [双通道消息模型](#双通道消息模型)
  - [实时推送](#实时推送)
  - [前端交互细节](#前端交互细节)
- [WSL 增强（可选）](#wsl-增强可选)
- [项目结构](#项目结构)
- [为什么还有 WSL 相关文件？](#为什么还有-wsl-相关文件)

---

## 功能概览

- ✅ **文字传输** — 发送任意文本，支持多行，一键复制
- ✅ **文件传输** — 拖拽或点击选择，自动上传
- ✅ **图片预览** — 图片文件自动生成缩略图，点击放大
- ✅ **实时推送** — WebSocket 实时推送，新消息即时出现
- ✅ **传输记录** — 持久化保存，刷新页面不丢失
- ✅ **深色主题** — 原生暗色 UI，护眼且美观
- ✅ **零配置部署** — 仅需 Node.js，一条命令启动

---

## 快速开始

### 前置要求

- [Node.js](https://nodejs.org/) ≥ 16（推荐 18+）
- 所有设备在**同一个局域网**内

### Windows（原生）

```bat
:: 1. 下载或克隆项目
git clone https://github.com/你的用户名/lan-transfer
cd lan-transfer

:: 2. 安装依赖
npm install

:: 3. 启动服务
npm start
```

或者直接双击 **`start.bat**（新文件，纯 Node.js 服务，不需要 WSL）。

启动后终端会显示两个地址：

```
🌐 本机访问:   http://localhost:3000
📡 局域网访问: http://192.168.1.100:3000
```

在手机、平板、其他电脑上打开 **局域网访问** 地址即可。

> **Windows 防火墙提示**：如果其他设备连不上，请在 Windows 防火墙中放行 `3000` 端口（或你自定义的端口）。

### macOS / Linux

```bash
# 1. 下载或克隆项目
git clone https://github.com/你的用户名/lan-transfer
cd lan-transfer

# 2. 安装依赖
npm install

# 3. 启动服务
npm start
```

> macOS 和 Linux 的防火墙一般默认放行本地监听端口，如果连不上请检查系统防火墙设置。

### WSL（增强模式）

如果你在 **WSL2（Windows Subsystem for Linux）** 中开发，可以使用增强脚本自动配置端口转发：

```bash
cd lan-transfer
npm install
bash start.sh
```

`start.sh` 会自动完成：
- 获取 WSL 的 IP 地址
- 检查/提示配置 Windows `netsh` 端口转发（需要管理员权限）
- 提示配置 Windows 防火墙规则

详情见 [WSL 增强（可选）](#wsl-增强可选) 章节。

---

## 配置

LAN Transfer 通过**环境变量**进行配置，无需修改代码。

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `PORT` | `3000` | 服务监听端口 |
| `HOST` | `0.0.0.0` | 监听地址（`0.0.0.0` = 所有网卡） |
| `UPLOAD_DIR` | `./uploads` | 上传文件存储目录 |
| `MESSAGES_FILE` | `./messages.json` | 消息持久化文件路径 |

**设置方式（任选其一）：**

```bash
# 方式 1：命令行前缀（一次有效）
PORT=4000 npm start

# 方式 2：导出环境变量（当前会话有效）
export PORT=4000
npm start

# 方式 3：Node 20+ 的 --env-file（推荐）
# 先复制 .env.example 为 .env 并修改
node --env-file=.env server.js

# Windows cmd
set PORT=4000 && npm start

# Windows PowerShell
$env:PORT=4000; npm start
```

项目提供了 `.env.example` 作为配置模板，复制为 `.env` 后按需修改即可。

---

## 技术栈

| 层 | 技术 |
|---|---|
| 后端 | Node.js HTTP Server + WebSocket (ws) |
| 前端 | 原生 HTML/CSS/JS（无框架） |
| 实时通信 | WebSocket（事件推送） |
| 数据持久化 | JSON 文件存储 |
| 端口转发（可选） | netsh（WSL → Windows 转发） |

> 特意选择了零框架方案 — 一个 `server.js` + 一个 `index.html`，没有构建工具、没有 npm run build，拿到就能用。

---

## 设计细节

### 双通道消息模型

消息分两种类型：

1. **文本消息** — 直接 POST 提交，存入 JSON，推送到所有连接
2. **文件消息** — multipart 上传，以 UUID 重命名存储在 `uploads/` 目录，自动推导 MIME 类型

每个消息包含唯一 ID、类型、时间戳，前端根据类型渲染不同的 UI。

### 实时推送

使用 WebSocket 实现三个事件的实时推送：

```javascript
// 新消息
{ event: 'new', message: { id, type, content|filename, time } }

// 删除消息
{ event: 'delete', id: 'xxx' }

// 清空所有
{ event: 'clear' }
```

所有已连接的客户端会即时同步，无需手动刷新。

### 前端交互细节

- **拖拽上传** — 支持拖拽文件到页面任意位置
- **Ctrl+Enter 发送** — 键盘快捷键
- **复制反馈** — 点击复制后显示"已复制!"动画
- **图片放大** — 点击缩略图打开暗色模态框
- **深色主题** — CSS 变量驱动，全程无框架纯原生

---

## WSL 增强（可选）

当在 **WSL2** 中运行服务时，WSL 有独立的虚拟 IP，局域网设备无法直接访问。需要通过 Windows 的端口转发功能将流量从 Windows 转发到 WSL。

### 一键配置（需管理员权限）

项目提供了以下脚本帮你搞定：

| 文件 | 用途 | 运行环境 |
|------|------|----------|
| `start.sh` | WSL 一键启动 + 端口转发检测 | WSL 终端 |
| `setup-portforward.bat` | 手动配置端口转发和防火墙规则 | Windows（管理员） |
| `cleanup-portforward.bat` | 清理端口转发和防火墙规则 | Windows（管理员） |
| `cleanup.sh` | 从 WSL 中清理端口转发 | WSL 终端 |

### 手动配置步骤

如果自动配置遇到问题，可以手动操作：

```bat
:: 以管理员身份运行 cmd

:: 1. 获取 WSL IP（在 WSL 中运行 hostname -I）
set WSL_IP=172.x.x.x

:: 2. 添加端口转发
netsh interface portproxy add v4tov4 listenport=3000 listenaddress=0.0.0.0 connectport=3000 connectaddress=%WSL_IP%

:: 3. 添加防火墙规则
netsh advfirewall firewall add rule name="LAN Transfer" dir=in action=allow protocol=TCP localport=3000

:: 4. 验证
netsh interface portproxy show v4tov4
```

> **不需要 WSL 端口转发？** 如果你直接在 Windows 原生环境下运行（双击 `start.bat` 或 `npm start`），无需配置端口转发，服务直接在 Windows 本机监听，局域网设备可直接访问。

---

## 项目结构

```
lan-transfer/
├── server.js                 # HTTP + WebSocket 服务端
├── index.html                # 前端页面（单页应用）
├── package.json              # 依赖配置
├── start.bat                 # Windows 快速启动（双击可用）
├── .env.example              # 环境变量配置模板
├── start.sh                  # WSL 增强启动（含端口转发）
├── setup-portforward.bat     # Windows 手动配置端口转发
├── cleanup-portforward.bat   # Windows 清理端口转发
├── cleanup.sh                # WSL 清理端口转发
├── uploads/                  # 上传文件存储目录（git 忽略）
├── messages.json             # 消息持久化存储（git 忽略）
└── .gitignore
```

---

## 为什么还有 WSL 相关文件？

LAN Transfer 最初在 WSL 中开发，`start.sh` 等脚本是为了解决 WSL 的特殊网络问题。**跨平台改造后，WSL 脚本是完全可选的**：

- 在 **Windows 原生**环境 → 双击 `start.bat` 或 `npm start`
- 在 **macOS / Linux** 环境 → `npm start`
- 在 **WSL** 环境 → `bash start.sh`（获得端口转发的便利）

所有平台共享同一个 `server.js`，功能完全一致。

---

## 真实使用场景

1. 把 Windows 桌面上的 **PDF、Word 文档** 快速传到手机
2. 在同事之间 **分享文本通知** — 复制粘贴到页面，发送后大家都能看到
3. WSL 开发环境生成的 **报表、截图**，直接浏览器拖拽上传到 Windows 桌面
4. 跨设备传**代码片段、链接、密码** — 打开浏览器就能用，不用掏数据线

---

## 设计哲学

1. **零学习成本** — 打开浏览器就能用
2. **零依赖** — 一个 Node.js 文件 + 一个 HTML 文件
3. **即时反馈** — 无刷新实时同步
4. **隐私优先** — 数据只存在本地局域网，不上云

---

*如果你也有跨设备传文件的需求，不妨试试 — 或者直接 fork 改成你想要的版本。*
