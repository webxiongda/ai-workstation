---
name: deploy-ecs
description: 把任意本地项目（纯前端静态站 / 前端+Node.js后端 / Java / Python）部署到阿里云 ECS 宝塔服务器 <ECS_HOST>，含打包上传、构建、PM2 守护、Nginx 配置、开放安全组端口、全链路验证；SSH 不通时自动切 Cloud Assistant 兜底通道。已上线项目的日常运维/看日志走 ssh-ecs skill。
---

# 部署到阿里云 ECS（宝塔）完整指南

## 服务器基本信息
- **IP**: <ECS_HOST>  
- **用户**: `root`（密码走环境变量 `ECS_PW`，不落盘 —— 见下方「凭据管理」）
- **实例 ID**: <ECS_INSTANCE_ID>
- **安全组 ID**: <ECS_SECURITY_GROUP_ID>
- **区域**: cn-beijing
- **Node.js**: v20.20.2（已装 npm、PM2、aliyun CLI）
- **Nginx 配置目录**: `/www/server/panel/vhost/nginx/`
- **站点根目录**: `/www/wwwroot/<项目名>/`
- **未装的工具**：`git`（重部署不靠 git pull，从 GitHub 拉 tarball 即可）
- **远程命令通道**：阿里云 Cloud Assistant（`aliyun ecs RunCommand` / `DescribeInvocationResults`）— **完全绕开 SSH**，是 SSH 不通时的兜底执行通道；只能跑命令、不能直接传文件（文件靠 GitHub 私有仓 tarball / OSS 中转）

---

## 🔐 凭据管理（先读这段）

**本 skill 及 `ssh-ecs` 都不保存任何明文凭据。** 密码只在 shell 环境变量里，来源二选一：

```bash
# 方式 A（推荐）：keychain 取，一次配置永久生效
export ECS_PW="$(security find-generic-password -a root -s ecs -w)"

# 方式 B：临时交互输入，不留 shell history
read -rs "ECS_PW?ECS root 密码: " && export ECS_PW
```

前置检查，**任何部署动作前必跑**：

```bash
[ -n "$ECS_PW" ] || { echo "❌ ECS_PW 未设置，见上方凭据管理"; exit 1; }
```

> ✅ **2026-09-28 已完成**：旧密码（曾进入 GitHub 历史）**已轮换并确认失效**；
> 新密码已存 keychain；**SSH 公钥已装到服务器**，指纹 `<SSH_FINGERPRINT>`。
> 从国内网络可直接 `ssh -i ~/.ssh/id_ed25519_ecs root@<ECS_HOST>`，无需密码。
> 从境外网络仍超时（阿里云上游丢包），走 Cloud Assistant 兜底通道。
> 详见 `ssh-ecs` skill 的「凭据」段。

---


| 工具 | 用途 | 检查命令 |
|------|------|---------|
| `aliyun` CLI | 调 ECS、安全组、Cloud Assistant、OSS | `aliyun configure list`（应有 default profile，region=cn-beijing） |
| `gh` CLI | 兜底路径拉私有仓 tarball；取 token 用 `gh auth token` | `gh auth status`（应显示 logged in 且有 `repo` scope） |
| `sshpass` | SSH 路径用 | `which sshpass` |
| `nc` | 连通性自检 | macOS / Linux 自带 |

> 本地还自备两个快捷入口：`<ECS_HELPER> <命令>`（Cloud Assistant 交互式 shell，免 SSH）和
> `<ECS_HELPER> --info`（查实例状态）。SSH 不通时优先用它们。

---

## 🚨 第 0 步 · SSH 连通性自检（决策树，永远先跑这一步）

```bash
nc -zv -G 5 <ECS_HOST> 22
```

- **succeeded** → 用项目自带 `deploy/ecs-deploy.sh` 一键重部署（Path A）
- **timed out** → **不要**去加安全组规则。原因：本地出口 IP 若在境外，阿里云上游会针对北京区 22 端口的境外 SYN 包做静默丢弃，**安全组规则在该层之下、即便加了也不生效**（tcpdump 抓不到包）。直接切兜底路径（Path B）：
  - 已部署的 portfolio → 跳到下面 portfolio 条目的 "Path B" 命令
  - 全新项目 → 参考 [Cloud Assistant 兜底部署](#cloud-assistant-兜底部署ssh-不通时)

> 一般场景：手机热点 / VPN 切国内节点 → Path A；境外网络 / Claude 海外出口 → 直接 Path B。

---

## 已部署项目 · 一键重部署

下列项目已自带部署脚本，重部署只需在该项目根目录执行命令即可（`SERVER_PW` 即环境变量 `$ECS_PW`）。

### portfolio — 个人品牌站（Next.js 16 SSR + Prisma）
- 仓库 `github.com/webxiongda/resumeTemplateWebsite`（**PRIVATE**）；服务器目录 `/www/wwwroot/portfolio`
- 对外 **8085**（内网 3003，Nginx 反代）；脚本已内置低内存防 OOM（自动挂 swap + `vm.swappiness=100` + `npm ci --ignore-scripts`），1.8G 小内存机也能顺利构建
- **持久化目录（重部署务必保留）**：`/www/wwwroot/portfolio/.env` + `/www/wwwroot/portfolio/data/`（SQLite）
- **PM2 进程名**：`portfolio` · **Nginx 配置**：`/www/server/panel/vhost/nginx/portfolio.conf`（已存在，重部署只 reload）
- 线上：http://<ECS_HOST>:8085/

#### Path A — SSH 通时（最快）
本地代码必须已构建完整、改动愿意走本地 tar 上传：
```bash
SERVER_PW="$ECS_PW" bash deploy/ecs-deploy.sh
```

#### Path B — SSH 不通时（境外出口 IP / Claude 海外节点）
**前置**：本地 `gh auth status` 已登录且 token 有 `repo` scope；本地 master 已 push 到 GitHub。
**原理**：阿里云 Cloud Assistant 在服务器上跑脚本 → `curl` GitHub API 拉私有仓 tarball（token 由本地 `gh auth token` 即时注入，不落盘到仓库）→ 解压 → 构建 → 重启 PM2 → reload Nginx。

```bash
# 一键复制执行（在 portfolio 项目根目录）
GH_TOKEN=$(gh auth token)

# Step 1: 下载 + 解压（保留 .env 和 data/）
cat > /tmp/_p_step1.sh <<'EOF'
set -eo pipefail
SITE_DIR=/www/wwwroot/portfolio; DATA_DIR=$SITE_DIR/data; TAR=/tmp/portfolio.tar.gz
rm -f "$TAR"
http=$(curl -sSL -o "$TAR" -w '%{http_code}' --max-time 180 \
  -H "Authorization: token __TOKEN__" -H 'Accept: application/vnd.github+json' \
  "https://api.github.com/repos/webxiongda/resumeTemplateWebsite/tarball/master")
[ "$http" = "200" ] || { echo "下载失败 HTTP=$http"; exit 1; }
tar -tzf "$TAR" >/dev/null
mkdir -p "$DATA_DIR"
if [ -d "$SITE_DIR" ]; then
  tmp=$(mktemp -d); mkdir -p "$tmp/data"
  cp -a "$DATA_DIR/." "$tmp/data/" 2>/dev/null || true
  cp -a "$SITE_DIR/.env" "$tmp/.env" 2>/dev/null || true
  rm -rf "${SITE_DIR}-bak" && mv "$SITE_DIR" "${SITE_DIR}-bak"
  mkdir -p "$SITE_DIR" "$DATA_DIR"
  cp -a "$tmp/data/." "$DATA_DIR/" 2>/dev/null || true
  cp -a "$tmp/.env" "$SITE_DIR/.env" 2>/dev/null || true
fi
cd "$SITE_DIR" && tar -xzf "$TAR" --strip-components=1 && rm -f "$TAR"
echo 'STEP1 DONE'; ls -1 | head -20
EOF
sed -i.bak "s|__TOKEN__|${GH_TOKEN}|" /tmp/_p_step1.sh
IID1=$(aliyun ecs RunCommand --region cn-beijing --Type RunShellScript --Timeout 300 \
  --InstanceId.1 <ECS_INSTANCE_ID> \
  --CommandContent "$(cat /tmp/_p_step1.sh)" | python3 -c "import sys,json; print(json.load(sys.stdin)['InvokeId'])")
rm -f /tmp/_p_step1.sh /tmp/_p_step1.sh.bak
echo "Step1 InvokeId=$IID1"
# 轮询直至完成
while :; do s=$(aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID1 | python3 -c "import sys,json; print(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0]['InvocationStatus'])"); echo "  $s"; case "$s" in Running|Pending) sleep 6;; *) break;; esac; done
aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID1 | python3 -c "import sys,json,base64; print(base64.b64decode(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0].get('Output','')).decode())"

# Step 2: 构建 + PM2 重启 + Nginx reload
cat > /tmp/_p_step2.sh <<'EOF'
set -eo pipefail
SITE_DIR=/www/wwwroot/portfolio; INTERNAL_PORT=3003; PM2_NAME=portfolio
SWAP_FILE=/swapfile-deploy; SWAP_SIZE=4G
cd "$SITE_DIR"; export PATH=$PATH:/usr/local/bin
mem_mb=$(free -m | awk '/^Mem:/{print $2}')
if [ "$mem_mb" -lt 2560 ] && ! swapon --show 2>/dev/null | grep -q "$SWAP_FILE"; then
  fallocate -l "$SWAP_SIZE" "$SWAP_FILE" 2>/dev/null || dd if=/dev/zero of="$SWAP_FILE" bs=1M count=4096 status=none
  chmod 600 "$SWAP_FILE"; mkswap "$SWAP_FILE" >/dev/null; swapon "$SWAP_FILE"
fi
sysctl -w vm.swappiness=100 >/dev/null 2>&1 || true
export NODE_OPTIONS=--max-old-space-size=1280
npm ci --ignore-scripts --no-audit --no-fund 2>&1 | tail -5
npx prisma generate 2>&1 | tail -3
npx prisma migrate deploy 2>&1 | tail -5
npm run build 2>&1 | tail -10
cp -r public .next/standalone/
mkdir -p .next/standalone/.next
cp -r .next/static .next/standalone/.next/
cp -rn "${SITE_DIR}-bak/.next/static/." .next/standalone/.next/static/ 2>/dev/null || true
pm2 delete "$PM2_NAME" 2>/dev/null || true
PORT="$INTERNAL_PORT" HOSTNAME=127.0.0.1 pm2 start 'node .next/standalone/server.js' --name "$PM2_NAME" --cwd "$SITE_DIR"
pm2 save --force
sleep 3
curl -fsS -o /dev/null -w 'internal HTTP %{http_code}\n' "http://127.0.0.1:${INTERNAL_PORT}/"
nginx -t && nginx -s reload && echo 'STEP2 DONE'
EOF
IID2=$(aliyun ecs RunCommand --region cn-beijing --Type RunShellScript --Timeout 1200 \
  --InstanceId.1 <ECS_INSTANCE_ID> \
  --CommandContent "$(cat /tmp/_p_step2.sh)" | python3 -c "import sys,json; print(json.load(sys.stdin)['InvokeId'])")
rm -f /tmp/_p_step2.sh
echo "Step2 InvokeId=$IID2（构建较慢，5-10 分钟）"
while :; do s=$(aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID2 | python3 -c "import sys,json; print(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0]['InvocationStatus'])"); echo "  $(date +%T) $s"; case "$s" in Running|Pending) sleep 15;; *) break;; esac; done
aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID2 | python3 -c "import sys,json,base64; print(base64.b64decode(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0].get('Output','')).decode())"

# Step 3: 外网验证
curl -s --max-time 12 http://<ECS_HOST>:8085/ -o /tmp/_p.html -w 'HTTP %{http_code}\n'
grep -oE '<title[^>]*>[^<]+</title>' /tmp/_p.html | head -1
curl -s --max-time 10 -X POST http://<ECS_HOST>:8085/api/visitors
```

- 站点密钥（`DEEPSEEK_API_KEY` / `GITHUB_USERNAME` / `GITHUB_TOKEN` / `RESEND_API_KEY`）保存在服务器 `/www/wwwroot/portfolio/.env`，重部署自动保留、**绝不进仓库**；改完 `pm2 restart portfolio` 生效

---

## 部署前确认清单

开始前先问用户（或从代码中推断）以下信息：
1. **项目类型**：纯前端静态站 / 前端 + Node.js 后端
2. **站点名称**（对应 `/www/wwwroot/<name>/`）
3. **对外端口**（如 8082、8083，不要和已用端口冲突）
4. **后端端口**（如 3001，仅内网，Nginx 代理）
5. **本地构建命令**（npm run build / vite build 等）
6. **后端入口**（如 apps/api/dist/index.js）
7. **需要哪些环境变量**（PORT、ADMIN_API_KEY 等）

---

## 已使用端口（勿冲突）

| 端口 | 用途 |
|------|------|
| 80 / 443 | 域名站（面试派等） |
| 8080 | xiong-interview-ip-admin |
| 8081 | xiong-interview-ip-api |
| 8082 | baixiong-digital 官网 |
| 8083 | nginx 站点（已被占） |
| 8084 | nginx 站点（已被占） |
| 8085 | portfolio 个人品牌站 |
| 3001 | baixiong-api 后端（内网） |
| 3002 | 旧 interview 后端（内网） |
| 3003 | portfolio Next.js standalone（内网，被 nginx 反代） |
| 8888 | 宝塔面板（仅 117.151.28.148 可访问） |
| 3306 | MySQL |

> 选新外网端口时优先 8086+，避开 808x 已被 nginx 占满的范围。

---

## 完整部署流程

### STEP 1 — 本地打包

```bash
# 在项目根目录执行，根据实际情况调整 --exclude 列表
tar \
  --exclude='./node_modules' \
  --exclude='./dist' \
  --exclude='./.git' \
  --exclude='./open-source-assets' \
  --exclude='./apps/api/node_modules' \
  --exclude='./apps/api/dist' \
  --exclude='./apps/api/data' \
  --exclude='./docs' \
  --exclude='./.claude' \
  --exclude='./.DS_Store' \
  -czf /tmp/<项目名>-deploy.tar.gz .

echo "Archive size: $(du -sh /tmp/<项目名>-deploy.tar.gz | cut -f1)"
```

### STEP 2 — 上传到服务器

```bash
sshpass -p "$ECS_PW" scp -o StrictHostKeyChecking=no \
  /tmp/<项目名>-deploy.tar.gz \
  root@<ECS_HOST>:/tmp/

echo "Upload done"
```

### STEP 3 — 服务器端：备份旧版、解压新代码

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
# 备份旧版（如有）
mv /www/wwwroot/<项目名> /www/wwwroot/<项目名>-bak-$(date +%Y%m%d) 2>/dev/null || true
mkdir -p /www/wwwroot/<项目名>

# 解压
cd /www/wwwroot/<项目名>
tar -xzf /tmp/<项目名>-deploy.tar.gz .
ls -la
'
```

### STEP 4A — 纯前端静态站构建

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cd /www/wwwroot/<项目名>
npm install 2>&1 | tail -5
npm run build 2>&1 | tail -10
echo "=== dist 目录 ==="
ls dist/
'
```

### STEP 4B — 前端 + Node.js 后端构建

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
# 前端
cd /www/wwwroot/<项目名>
npm install 2>&1 | tail -5
npm run build 2>&1 | tail -10
echo "Frontend done"

# 后端（以 apps/api 为例，按实际路径调整）
cd apps/api
npm install 2>&1 | tail -5
npm run build 2>&1 | tail -5
echo "Backend done: $(ls dist/)"
'
```

### STEP 5 — 创建后端环境变量

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cat > /www/wwwroot/<项目名>/apps/api/.env << EOF
PORT=3001
NODE_ENV=production
ADMIN_API_KEY=$(openssl rand -hex 16)
FRONTEND_URL=http://<ECS_HOST>:<外网端口>
EOF
cat /www/wwwroot/<项目名>/apps/api/.env
'
```

### STEP 6 — 创建 PM2 ecosystem 配置并启动

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cat > /www/wwwroot/<项目名>/apps/api/ecosystem.config.cjs << PMEOF
module.exports = {
  apps: [{
    name: "<pm2进程名>",
    script: "dist/index.js",
    cwd: "/www/wwwroot/<项目名>/apps/api",
    env: {
      NODE_ENV: "production",
      PORT: "3001",
      ADMIN_API_KEY: "<从.env读取>",
      FRONTEND_URL: "http://<ECS_HOST>:<外网端口>"
    },
    instances: 1,
    autorestart: true,
    watch: false,
    max_memory_restart: "200M"
  }]
};
PMEOF

# 停止旧进程（如有）
pm2 delete <pm2进程名> 2>/dev/null || true

# 启动
pm2 start /www/wwwroot/<项目名>/apps/api/ecosystem.config.cjs

# 验证
pm2 list
sleep 1
curl -s http://127.0.0.1:3001/api/health
'
```

### STEP 7 — 写 Nginx 配置

#### 7A 纯前端静态站模板

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cat > /www/server/panel/vhost/nginx/<项目名>.conf << NGINX_EOF
server {
    listen <外网端口>;
    server_name _;

    root /www/wwwroot/<项目名>/dist;
    index index.html;

    access_log  /www/wwwlogs/<项目名>.access.log;
    error_log   /www/wwwlogs/<项目名>.error.log;

    location / {
        try_files \$uri \$uri/ /index.html;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|svg|ico|webp|woff2?)$ {
        expires 7d;
        add_header Cache-Control "public, max-age=604800";
        try_files \$uri =404;
    }
}
NGINX_EOF

nginx -t && nginx -s reload && echo "Nginx OK"
'
```

#### 7B 前端 + 后端 API 代理模板

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cat > /www/server/panel/vhost/nginx/<项目名>.conf << NGINX_EOF
server {
    listen <外网端口>;
    server_name _;

    root /www/wwwroot/<项目名>/dist;
    index index.html;

    access_log  /www/wwwlogs/<项目名>.access.log;
    error_log   /www/wwwlogs/<项目名>.error.log;

    # API 代理 → Node.js 后端
    location /api/ {
        proxy_pass         http://127.0.0.1:<后端端口>;
        proxy_http_version 1.1;
        proxy_set_header   Host              \$host;
        proxy_set_header   X-Real-IP         \$remote_addr;
        proxy_set_header   X-Forwarded-For   \$proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto \$scheme;
    }

    # SPA 路由回退
    location / {
        try_files \$uri \$uri/ /index.html;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|svg|ico|webp|woff2?)$ {
        expires 7d;
        add_header Cache-Control "public, max-age=604800";
        try_files \$uri =404;
    }
}
NGINX_EOF

nginx -t && nginx -s reload && echo "Nginx OK"
'
```

### STEP 8 — 开放防火墙端口

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
# 宝塔 OS 层防火墙
firewall-cmd --add-port=<外网端口>/tcp --permanent
firewall-cmd --reload
echo "Baota firewall: $(firewall-cmd --query-port=<外网端口>/tcp)"

# 阿里云安全组（云层防护，必须单独开）
aliyun ecs AuthorizeSecurityGroup \
  --SecurityGroupId <ECS_SECURITY_GROUP_ID> \
  --region cn-beijing \
  --IpProtocol tcp \
  --PortRange "<外网端口>/<外网端口>" \
  --SourceCidrIp "0.0.0.0/0" \
  --Description "<项目名>" 2>&1

echo "Security group rule added"
'
```

### STEP 9 — 保存 PM2 开机自启并全链路验证

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
pm2 startup systemd -u root --hp /root 2>&1 | tail -3
pm2 save --force
echo "PM2 startup saved"
'

# 从本地外网验证（等 3 秒安全组生效）
sleep 3
echo "=== 页面 ==="
curl -s --max-time 10 http://<ECS_HOST>:<外网端口>/ | grep -o '<title>.*</title>'

echo "=== API Health ==="
curl -s --max-time 10 http://<ECS_HOST>:<外网端口>/api/health

echo "=== 表单提交 ==="
curl -s --max-time 10 -X POST http://<ECS_HOST>:<外网端口>/api/leads \
  -H "Content-Type: application/json" \
  -d '{"name":"测试","phone":"13800000000","type":"测试","budget":"测试"}'
```

---

## 更新部署（已有项目热更新）

```bash
# 1. 本地打包上传（同 STEP 1-2）
# 2. 服务器端解压 + 构建 + 重启
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
cd /www/wwwroot/<项目名>
tar -xzf /tmp/<项目名>-deploy.tar.gz .
npm install && npm run build
cd apps/api && npm install && npm run build
pm2 restart <pm2进程名>
pm2 list
'
```

---

## Cloud Assistant 兜底部署（SSH 不通时）

适用：第 0 步 `nc -zv <ECS_HOST> 22` 超时 / 出口 IP 在境外 / 网络异常 / 任何 SSH 路径不可用的场景。

### 核心模式
1. **执行通道**：`aliyun ecs RunCommand` 把 shell 脚本下发到 ECS（脚本内容走加密通道，但落地到 `/usr/local/share/aliyun-assist/work/script/`）
2. **文件传输**：服务器**主动**从外部拉，绝不是本地推。
   - **公开 GitHub 仓库**：`curl -L https://codeload.github.com/OWNER/REPO/tar.gz/refs/heads/BRANCH -o /tmp/x.tar.gz`
   - **私有 GitHub 仓库**：`curl -fSL -H "Authorization: token $GH_TOKEN" -H 'Accept: application/vnd.github+json' https://api.github.com/repos/OWNER/REPO/tarball/BRANCH -o /tmp/x.tar.gz`（本地 `$(gh auth token)` 注入）
   - **OSS 中转**（需账号已开通 OSS 服务）：本地 `aliyun oss cp` 上传 → 服务器走 cn-beijing **内网**端点拉，免流量费
3. **轮询结果**：`aliyun ecs DescribeInvocationResults --InvokeId <id>` → 状态字段 `Pending|Running|Success|Failed|Stopped|Timeout`

### 关键事实 / 已知坑（避免下次重蹈）

| 坑 | 说明 |
|----|------|
| **境外 IP 的 22 端口 SYN 包到不了服务器** | tcpdump 实测 0 包；安全组规则添加成功但完全无效。其他非 web 端口（2222、8083 等）也一样被丢；只有"已对 0.0.0.0/0 开放的常用 web 端口"能从境外打通 |
| **服务器 nginx 已占 8080-8085 全部 web 端口** | 想开 alt SSH 端口走 nginx 区段也不行，要在 8086+ 找空位 |
| **服务器无 git** | 兜底路径用 `curl` 拉 tarball，**不要**期望 `git clone/pull` |
| **GitHub tarball 顶层是 `OWNER-REPO-COMMITHASH/`** | 解压必须 `tar -xz --strip-components=1` |
| **OSS 首次使用要在控制台同意服务条款** | 否则 `aliyun oss mb` 报 `UserDisable Ec=0003-00000801`。开通地址：https://common-buy.aliyun.com/?commodityCode=oss |
| **Cloud Assistant CommandContent 上限约 16KB** | 实测 1.7KB 脚本完全够用；脚本会落到 `/usr/local/share/aliyun-assist/work/script/`，里面如果嵌了 token，部署结束应该撤销/换发 token |
| **构建慢，要把 Timeout 调大** | RunCommand `--Timeout 1200`（20 分钟），Next 构建 + npm ci 在 1.8G 内存机大约 5-10 分钟 |

### 通用兜底模板（任何项目通用）

把下面脚本里 6 个 `# ===` 占位符替换为项目实际值，整段直接复制执行：

```bash
# ===== 1. 占位 =====
REPO='OWNER/REPO_NAME'           # GitHub 仓库（私有需要 gh token）
REF='master'                     # 分支或 tag
SITE_DIR='/www/wwwroot/APP_NAME' # 服务器站点目录
DATA_DIR_NAMES='data'            # 要保留的子目录，空格分隔，没有就写 ''
KEEP_FILES='.env'                # 要保留的根文件，空格分隔
BUILD_CMD='npm ci --ignore-scripts --no-audit --no-fund && npm run build'

GH_TOKEN=$(gh auth token)

# ===== 2. 远程脚本：拉源码 + 备份 + 解压 =====
SCRIPT=$(cat <<EOF
set -eo pipefail
SITE_DIR='${SITE_DIR}'; TAR=/tmp/_deploy.tar.gz
rm -f "\$TAR"
http=\$(curl -sSL -o "\$TAR" -w '%{http_code}' --max-time 180 \\
  -H "Authorization: token ${GH_TOKEN}" -H 'Accept: application/vnd.github+json' \\
  "https://api.github.com/repos/${REPO}/tarball/${REF}")
[ "\$http" = "200" ] || { echo "下载失败 HTTP=\$http"; exit 1; }
tar -tzf "\$TAR" >/dev/null && echo "tar OK"
# 备份保留持久化目录与文件
if [ -d "\$SITE_DIR" ]; then
  tmp=\$(mktemp -d)
  for d in ${DATA_DIR_NAMES}; do [ -d "\$SITE_DIR/\$d" ] && { mkdir -p "\$tmp/\$d"; cp -a "\$SITE_DIR/\$d/." "\$tmp/\$d/" 2>/dev/null || true; }; done
  for f in ${KEEP_FILES}; do [ -f "\$SITE_DIR/\$f" ] && cp -a "\$SITE_DIR/\$f" "\$tmp/" 2>/dev/null || true; done
  rm -rf "\${SITE_DIR}-bak" && mv "\$SITE_DIR" "\${SITE_DIR}-bak"
  mkdir -p "\$SITE_DIR"
  for d in ${DATA_DIR_NAMES}; do [ -d "\$tmp/\$d" ] && { mkdir -p "\$SITE_DIR/\$d"; cp -a "\$tmp/\$d/." "\$SITE_DIR/\$d/" 2>/dev/null || true; }; done
  for f in ${KEEP_FILES}; do [ -f "\$tmp/\$f" ] && cp -a "\$tmp/\$f" "\$SITE_DIR/" 2>/dev/null || true; done
fi
cd "\$SITE_DIR" && tar -xzf "\$TAR" --strip-components=1 && rm -f "\$TAR"
echo 'EXTRACT DONE'
EOF
)
IID1=$(aliyun ecs RunCommand --region cn-beijing --Type RunShellScript --Timeout 300 \
  --InstanceId.1 <ECS_INSTANCE_ID> --CommandContent "$SCRIPT" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['InvokeId'])")
while :; do s=$(aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID1 | python3 -c "import sys,json; print(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0]['InvocationStatus'])"); echo "  $s"; case "$s" in Running|Pending) sleep 6;; *) break;; esac; done
aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID1 | python3 -c "import sys,json,base64; print(base64.b64decode(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0].get('Output','')).decode())"

# ===== 3. 远程脚本：构建 + 重启 PM2（自挂 swap 防 OOM） =====
BUILD_SCRIPT=$(cat <<EOF
set -eo pipefail
cd '${SITE_DIR}'; export PATH=\$PATH:/usr/local/bin
SWAP=/swapfile-deploy; mem=\$(free -m | awk '/^Mem:/{print \$2}')
if [ "\$mem" -lt 2560 ] && ! swapon --show 2>/dev/null | grep -q "\$SWAP"; then
  fallocate -l 4G "\$SWAP" 2>/dev/null || dd if=/dev/zero of="\$SWAP" bs=1M count=4096 status=none
  chmod 600 "\$SWAP"; mkswap "\$SWAP" >/dev/null; swapon "\$SWAP"
fi
sysctl -w vm.swappiness=100 >/dev/null 2>&1 || true
export NODE_OPTIONS=--max-old-space-size=1280
${BUILD_CMD}
# 按项目实际 PM2 进程名重启（手动 pm2 restart <name> 或 ecosystem 启动）
pm2 list
nginx -t && nginx -s reload && echo 'NGINX OK'
echo 'BUILD DONE'
EOF
)
IID2=$(aliyun ecs RunCommand --region cn-beijing --Type RunShellScript --Timeout 1200 \
  --InstanceId.1 <ECS_INSTANCE_ID> --CommandContent "$BUILD_SCRIPT" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['InvokeId'])")
while :; do s=$(aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID2 | python3 -c "import sys,json; print(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0]['InvocationStatus'])"); echo "  $(date +%T) $s"; case "$s" in Running|Pending) sleep 15;; *) break;; esac; done
aliyun ecs DescribeInvocationResults --region cn-beijing --InvokeId $IID2 | python3 -c "import sys,json,base64; print(base64.b64decode(json.load(sys.stdin)['Invocation']['InvocationResults']['InvocationResult'][0].get('Output','')).decode())"
```

> 已部署的 portfolio 直接用前面 [portfolio · Path B](#path-b--ssh-不通时境外出口-ip--claude-海外节点) 那个特化脚本；新项目按上面模板填占位符。

---

## systemd 服务管理（非 Node 项目 / 非 PM2 进程时用）

本机服务以 PM2 + 宝塔为主；只有 Java / Python 这类用 systemd 托管的服务才走这里。

```bash
systemctl status <service>              # 状态
journalctl -u <service> -f              # 实时日志
journalctl -u <service> --since "1h ago" # 最近一小时
systemctl restart <service>             # 重启
systemctl enable <service>              # 开机自启
```

常见场景：Java 用 `mvn clean package` 出 jar 后 `systemctl restart`，Python 用 `pip install -r requirements.txt` 后重启。

---

## 常见问题排查

### 外网访问不了
1. 检查宝塔防火墙：`firewall-cmd --list-ports`
2. 检查阿里云安全组（这是最常见原因！）：用 aliyun CLI 查看规则
3. 检查 Nginx 是否监听：`ss -tlnp | grep <端口>`
4. 检查 Nginx 配置：`nginx -t`

### SSH 22 端口超时（境外 IP / 添加安全组规则也无效）
**别浪费时间排查 sshd / firewalld / fail2ban**。直接切 [Cloud Assistant 兜底部署](#cloud-assistant-兜底部署ssh-不通时)。

诊断口令（如果非要确认）：
```bash
# 本地：测连通
nc -zv -G 5 <ECS_HOST> 22         # 超时 = 包到不了

# 用 Cloud Assistant 在服务器抓包确认 SYN 真没到（应该 0 packets）
aliyun ecs RunCommand --region cn-beijing --Type RunShellScript \
  --InstanceId.1 <ECS_INSTANCE_ID> \
  --CommandContent "timeout 15 tcpdump -nn -i any -c 30 'tcp port 22 and host YOUR_LOCAL_IP' 2>&1"
```

通常诊断结果：sshd active，firewalld 放 22/tcp，安全组 priority 1 Accept 你的 IP，但服务器抓包是 0。这就是上游过滤，无解，走兜底。

### PM2 进程挂掉
```bash
pm2 logs <进程名> --lines 100   # 查错误日志
pm2 restart <进程名>
```

### 端口冲突
```bash
ss -tlnp | grep <端口>          # 看是什么进程在占用
```

### Node.js 原生模块编译失败（如 better-sqlite3）
- 用不需要编译的替代：`lowdb`（JSON 文件存储）、`@libsql/client`（云 SQLite）
- 或安装编译工具：`dnf install -y gcc-c++ make python3`

---

## 快速状态检查命令

```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
echo "=== PM2 ==="
pm2 list

echo "=== Nginx 监听端口 ==="
ss -tlnp | grep nginx

echo "=== 磁盘 ==="
df -h /www

echo "=== 宝塔防火墙 ==="
firewall-cmd --list-ports
'
```
