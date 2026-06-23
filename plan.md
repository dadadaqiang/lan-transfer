# Plan: LAN Transfer 通过 VPS 公网访问

## Objective

让 LAN Transfer 不限于局域网使用，通过已有 VPS 实现从**任何地方**（4G/5G/其他网络）都能访问，同时保证**基本的安全性**（不是直接裸奔到公网）。

---

## ⚠️ 必须先解决的安全问题

LAN Transfer **当前没有任何认证机制**。如果直接暴露到公网：

- 任何人都可以给你的服务发文字、传文件
- 任何人都能查看所有传输记录、下载文件
- 任何人都能清空数据

**底线要求**：必须加一层访问控制，无论选哪种方案。

---

## 可选方案对比

### 方案 A：直接部署到 VPS（最简单）

```
用户 → 互联网 → VPS:3000 → LAN Transfer
```

操作：
```bash
scp -r lan-transfer user@vps:/home/user/
ssh user@vps
cd ~/lan-transfer && npm install
node server.js
```

| 优点 | 缺点 |
|------|------|
| 一条命令搞定 | ❌ 裸奔到公网，谁都能访问 |
| 不需要改代码 | ❌ 无 HTTPS，流量明文 |
| | ❌ VPS 防火墙要开端口 |

**结论**：不安全，不推荐。

---

### 方案 B：VPS + Nginx 反向代理 + HTTPS

```
用户 → 互联网 → VPS:443 (HTTPS) → Nginx → localhost:3000 → LAN Transfer
```

操作：
1. VPS 上装 Nginx，配置反向代理到 `127.0.0.1:3000`
2. 用 acme.sh 或 Certbot 申请 Let's Encrypt 免费 SSL 证书
3. 绑定域名（或直接用 IP）

**Nginx 配置示例**：
```nginx
server {
    listen 443 ssl;
    server_name your-domain.com;

    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
```

**同时加一道简单密码**（修改 `server.js` 或 Nginx 添加 `auth_basic`）。

| 优点 | 缺点 |
|------|------|
| ✅ HTTPS 加密传输 | ❌ 需要域名（或接受浏览器证书警告） |
| ✅ Nginx 可加简单认证 | ❌ 需在 VPS 上部署/配置 |
| ✅ WebSocket 支持 | ❌ 项目文件要传到 VPS |

---

### 方案 C：VPS + SSH 反向隧道（数据不存 VPS）

```
用户 → 互联网 → VPS:3000 → SSH 隧道 → 本地电脑:3000 → LAN Transfer
```

操作（本地电脑执行）：
```bash
ssh -R 3000:localhost:3000 user@vps
```

需要 VPS 上改 `sshd_config`：
```
GatewayPorts yes    # 让远程端口监听在 0.0.0.0 而非 127.0.0.1
```

| 优点 | 缺点 |
|------|------|
| ✅ 项目文件不用部署到 VPS | ❌ SSH 断开会断开连接 |
| ✅ 数据不经过 VPS 磁盘 | ❌ 需要 autossh 保活 |
| ✅ 本地开发机不用开防火墙 | ❌ 延迟比直接部署高 |
| | ❌ 同样无认证、无 HTTPS |

---

### 方案 D：Cloudflare Tunnel（推荐）

```
用户 → 互联网 → Cloudflare 边缘 → cloudflared → localhost:3000 → LAN Transfer
```

操作：
1. 注册 Cloudflare 账号（免费）
2. 在 VPS（或本地电脑）安装 `cloudflared`
3. `cloudflared tunnel create lan-transfer`
4. `cloudflared tunnel route dns lan-transfer xxx.example.com`
5. 配置 `config.yml` 指向 `localhost:3000`

| 优点 | 缺点 |
|------|------|
| ✅ HTTPS 自动搞定 | ❌ 需要 Cloudflare 账号 |
| ✅ 不需要开放 VPS 端口 | ❌ 域名最好走 Cloudflare DNS |
| ✅ DDoS 防护 | |
| ✅ 免费 | |
| ✅ 可在本地运行，VPS 做跳板 | |

---

### 方案 E：Tailscale（零信任组网）

```
用户手机 → Tailscale 虚拟网络 → 本地电脑:3000 → LAN Transfer
```

所有设备装 Tailscale，加入同一网络，直接通过 Tailscale IP 或 MagicDNS 访问。

| 优点 | 缺点 |
|------|------|
| ✅ 零配置，装好即用 | ❌ 对方设备也要装 Tailscale |
| ✅ 端到端加密 | ❌ 不适合"给不特定人用"场景 |
| ✅ 不需要公网 IP | |
| ✅ 免费（个人版 3 用户） | |

---

## 我的推荐

### 场景一：只想自己和家人/朋友用（推荐 Tailscale）

- 你、家人、朋友的手机/电脑都装 **Tailscale**
- 本地运行 `node server.js`
- 所有人通过 Tailscale 分配的 IP 访问
- **零配置、端到端加密、无需 VPS**

### 场景二：想让不特定的人通过浏览器访问，有 VPS（推荐方案 B）

- 项目部署到 VPS，Nginx 反向代理 + HTTPS
- 加上**最简单的密码保护**（给 `server.js` 加个 `AUTH_TOKEN` 环境变量，前端输入密码才能用）
- 这样既安全又方便

### 场景三：项目想保留在本地，通过 VPS 暴露（推荐方案 C + autossh）

- 本地运行，`autossh` 保持 SSH 隧道
- VPS 只做流量转发

---

## 待确认问题

在开始实现之前，需要你回答几个问题：

1. **你的 VPS 是什么操作系统？**（Ubuntu / Debian / CentOS 等）—— 影响安装命令
2. **有没有域名？**—— 影响方案 B（HTTPS）的可行性
3. **主要的使用对象是谁？**
   - 只有你自己和熟人（手机/电脑）→ **推荐 Tailscale**
   - 需要给不特定的人通过浏览器访问 → **推荐方案 B + 密码保护**
4. **你希望数据存在哪里？**
   - VPS 上 → 方案 A/B
   - 本地电脑上 → 方案 C/D

---

## 方案 C 详细实施步骤

### 原理

```
用户手机/电脑  →  互联网  →  VPS 公网 IP:3000
                                ↓
                         SSH 反向隧道（加密）
                                ↓
                        本地电脑 localhost:3000
                                ↓
                        LAN Transfer 服务
```

**SSH 反向隧道（`-R` 参数）的核心含义**：
> 把 VPS 的 3000 端口和本地的 3000 端口绑定。任何访问 VPS:3000 的流量，自动通过 SSH 加密隧道转发到本地的 LAN Transfer。

不需要把项目文件传到 VPS，数据不落盘，VPS 只做流量二传手。

---

### Step 1：VPS 准备工作

#### 1.1 修改 SSH 允许端口转发到公网

默认 `ssh -R 3000:localhost:3000` 会把端口绑在 VPS 的 `127.0.0.1`（只能 VPS 本机访问）。要让外网能连，有两个方法：

**方法一（推荐，不改 VPS 配置）**：加 `0.0.0.0` 前缀
```bash
ssh -R 0.0.0.0:3000:localhost:3000 root@你的VPS_IP
```

**方法二（改 VPS 配置，一劳永逸）**：修改 `/etc/ssh/sshd_config`，添加或取消注释：
```
GatewayPorts yes
```
然后重启 SSH：
```bash
sudo systemctl restart sshd
```
这样以后 `ssh -R 3000:localhost:3000` 不用写 `0.0.0.0` 也能公网访问。

#### 1.2 防火墙放行 3000 端口

```bash
# Ubuntu/Debian 用 ufw
sudo ufw allow 3000

# CentOS/RHEL 用 firewalld
sudo firewall-cmd --add-port=3000/tcp --permanent
sudo firewall-cmd --reload
```

> **如果 VPS 有云平台防火墙**（阿里云安全组、腾讯云安全组等），也要在云控制台放行 TCP 3000 端口。

---

### Step 2：本地一键隧道脚本

#### 2.1 安装 autossh（自动重连）

SSH 连接如果断开会丢掉隧道，`autossh` 会自动检测并重连：

```bash
# macOS
brew install autossh

# Ubuntu/Debian
sudo apt install autossh

# Windows (WSL 中)
sudo apt install autossh
```

#### 2.2 新建 `tunnel.sh`

```bash
#!/bin/bash
# LAN Transfer SSH 隧道脚本
# 通过 VPS 暴露本地服务到公网
#
# 用法:
#   ./tunnel.sh                    # 以配置的用户/VPS 建立隧道
#   ./tunnel.sh stop               # 停止隧道
#   VPS_IP=1.2.3.4 ./tunnel.sh     # 指定 VPS IP
#
# 首次使用前请执行:
#   export VPS_IP=你的VPS_IP
#   export VPS_USER=root

VPS_IP="${VPS_IP:-你的VPS_IP}"
VPS_USER="${VPS_USER:-root}"
PORT="${PORT:-3000}"

case "${1:-start}" in
  start)
    echo ""
    echo "  🔗 正在建立 SSH 隧道..."
    echo "  📡 VPS:  $VPS_USER@$VPS_IP"
    echo "  🔌 端口: $PORT → $PORT"
    echo ""
    echo "  访问地址: http://$VPS_IP:$PORT"
    echo "  按 Ctrl+C 断开隧道"
    echo ""
    autossh -M 0 \
      -o "ServerAliveInterval=30" \
      -o "ServerAliveCountMax=3" \
      -o "ExitOnForwardFailure=yes" \
      -R "0.0.0.0:$PORT:localhost:$PORT" \
      "$VPS_USER@$VPS_IP"
    ;;
  stop)
    echo "  🛑 停止隧道..."
    pkill -f "autossh.*$VPS_IP" 2>/dev/null || echo "  ⚠️  未找到运行中的隧道"
    ;;
  *)
    echo "用法: $0 {start|stop}"
    ;;
esac
```

#### 2.3 设置环境变量（可选，避免每次输入）

在 `~/.bashrc` 或 `~/.zshrc` 中添加：
```bash
export VPS_IP=你的VPS_IP
export VPS_USER=root
```

---

### Step 3：加密码保护

**这是必选项**。暴露到公网后，任何人扫到你的 VPS:3000 就能用你的服务。加一道简单密码：

#### 3.1 `server.js` 改动

- 新增 `AUTH_TOKEN` 环境变量
- 如果设置了 `AUTH_TOKEN`，所有 API 请求必须在 Header 或 URL 中带 token，否则返回 401
- 如果没设置（局域网场景），行为不变，不影响现有用户

```javascript
// server.js 顶部新增
const AUTH_TOKEN = process.env.AUTH_TOKEN || '';
```

**API 检查逻辑**：在每个路由处理前检查 `AUTH_TOKEN`，如果已设置且请求未携带有效 token，返回 401。

#### 3.2 `index.html` 改动

- 如果服务端设置了 `AUTH_TOKEN`，页面加载时先显示密码输入界面
- 验证通过后才显示聊天界面
- 密码存储在 `sessionStorage` 中，后续请求自动带在 Header 里

#### 3.3 使用时

```bash
# 启动时设置密码
AUTH_TOKEN=mysecret npm start

# 或写进 .env
# AUTH_TOKEN=mysecret
```

---

### Step 4：完整使用流程

```bash
# 1. （一次性）克隆项目
cd lan-transfer
npm install

# 2. 启动本地服务（带密码）
AUTH_TOKEN=mysecret npm start
# 服务运行在 localhost:3000

# 3. 另一个终端，建立 SSH 隧道
./tunnel.sh

# 4. 手机/其他电脑浏览器打开
# http://你的VPS_IP:3000
# 输入密码 mysecret
```

---

### 需要改动的文件

| 文件 | 改动 | 原因 |
|------|------|------|
| `server.js` | 新增 `AUTH_TOKEN` 环境变量 + API 认证检查 | 暴露到公网必须加认证 |
| `index.html` | 新增密码输入界面（当 `AUTH_TOKEN` 设置时显示） | 前端输入密码才能使用 |
| **新文件** `tunnel.sh` | SSH 隧道一键脚本（含 autossh 保活） | 方便快速建立隧道 |
| `.env.example` | 新增 `AUTH_TOKEN` 说明 | 文档化新配置项 |
| `README.md` | 新增"通过 VPS 公网访问"章节 | 操作指南 |

---

### 不改动的文件

- `package.json` — 不需要新依赖
- `start.sh` — WSL 启动脚本，仍然可用
- `start.bat` — Windows 启动脚本，仍然可用
- `messages.json` / `uploads/` — 存储格式不变

---

### 实现步骤

#### Step 1: `server.js` — 新增 AUTH_TOKEN 认证

在顶部添加：
```javascript
const AUTH_TOKEN = process.env.AUTH_TOKEN || '';
```

添加认证检查中间件函数：
```javascript
function checkAuth(req, res) {
  if (!AUTH_TOKEN) return true; // 局域网模式，不需要认证
  const token = req.headers['x-auth-token'];
  if (token === AUTH_TOKEN) return true;
  res.writeHead(401, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'Unauthorized', needAuth: true }));
  return false;
}
```

在所有路由（除静态文件外）开始处调用 `checkAuth`。

新增一个 API 路由 `/api/auth` 用于前端验证 token：
```javascript
if (pathname === '/api/auth' && req.method === 'POST') {
  // 验证 token，返回是否有效
}
```

#### Step 2: `index.html` — 新增登录界面

- 页面加载时，先调用 `/api/auth` 检查是否需认证
- 如果服务端返回 `needAuth: true`，显示密码输入框
- 密码正确后，将 token 存入 `sessionStorage`
- 后续所有 fetch 请求自动添加 `X-Auth-Token` header

具体改动：
- 新增一个 `#loginOverlay` 全屏遮罩层（和现在已有的 modal 类似风格）
- 密码输入框 + "确定"按钮
- 验证成功后隐藏遮罩，显示正常界面

#### Step 3: 创建 `tunnel.sh`

按照上面 Step 2 中的脚本创建。

#### Step 4: 更新 `.env.example`

新增：
```
# 公网访问密码（不设置 = 局域网模式，无需密码）
# AUTH_TOKEN=
```

#### Step 5: 更新 `README.md`

新增"通过 VPS 公网访问"章节，包含：
- 方案 C 原理图解
- VPS 准备工作（GatewayPorts、防火墙）
- 安装 autossh
- `tunnel.sh` 脚本说明
- 完整使用流程
- 安全提醒

---

### 风险与注意事项

| 风险 | 缓解措施 |
|------|----------|
| SSH 隧道断开导致服务不可用 | autossh 自动重连 + `ServerAliveInterval` 心跳 |
| 密码被暴力破解 | `AUTH_TOKEN` 建议用长随机字符串（`openssl rand -hex 16`） |
| HTTP 明文传输，密码可能被截获 | 方案 C 天然是 HTTP 无加密。如果担心可在 VPS 加 Nginx HTTPS（方案 B + C 混合） |
| `GatewayPorts` 让 VPS 端口暴露到公网 | VPS 防火墙只放行必要端口 + 云平台安全组限制源 IP |
| autossh 在 Windows 下不可用 | WSL 中使用，或 Windows 可以用 PowerShell 脚本配合 `ssh` 的 `-o ExitOnForwardFailure` |
