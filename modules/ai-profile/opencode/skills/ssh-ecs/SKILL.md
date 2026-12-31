---
name: ssh-ecs
description: 连接并运维阿里云 ECS 服务器（<ECS_HOST>）。执行命令、查日志、管 PM2 进程、Nginx/宝塔配置、开放安全组端口与 DNS 解析。当用户说"上服务器看看""看日志""重启服务""端口不通""服务器状态"时使用。部署新项目走 deploy-ecs skill。
---

# 阿里云 ECS 运维（日常操作）

> 本 skill = **服务器档案 + 日常运维**。**部署新项目 / 全流程上线走 `deploy-ecs` skill**。
> 两者不重复：这里只管"已经在那台机器上的东西怎么维护"。

## 🔐 凭据（先读）

本文件不存任何明文凭据，密码只从环境变量读：

```bash
# 方式 A（推荐）：keychain 取
export ECS_PW="$(security find-generic-password -a root -s ecs -w)"
# 方式 B：临时输入，不进 history
read -rs "ECS_PW?ECS root 密码: " && export ECS_PW
```

### ✅ 2026-09-28 已完成：密码已轮换 + 公钥已装

- 旧密码（曾进入 GitHub 历史）**已轮换并确认失效**（服务器端 crypt 权威校验通过）
- 新密码 24 位纯字母数字，已存 macOS keychain（`security find-generic-password -a root -s ecs`）
- **SSH 公钥已装到服务器** `/root/.ssh/authorized_keys`，指纹与本地一致：
  `<SSH_FINGERPRINT>`
- 从**国内网络**可直接密钥登录、完全不需要密码：
  ```bash
  ssh -i ~/.ssh/id_ed25519_ecs root@<ECS_HOST> 'pm2 list'
  ```
- 从**境外网络**仍会因阿里云上游丢包超时（与密码无关，见下方），走 `<ECS_HELPER>`

> ⚠️ **`security ... -w` 输出的密码带一个尾随换行**。bash 的 `$(...)` 会自动剥掉，
> 但 **Python `subprocess` 不会** —— 直接拿去调 `chpasswd` 会报 `line 2: missing new password`。
> Python 里必须 `.strip()`。

> 以后新增服务器照这个顺序：**先存 keychain → 再改密 → 装公钥 → 验证**。不要先改密。

---

## 服务器信息
- **IP**: <ECS_HOST>
- **用户**: root
- **实例 ID**: <ECS_INSTANCE_ID>
- **区域**: cn-beijing
- **安全组 ID**: <ECS_SECURITY_GROUP_ID>
- **宝塔面板**: http://<ECS_HOST>:8888
- **规格**: 2核 2GiB（Alibaba Cloud Linux 3.2104）

> ⚠️ **境外网络下 SSH 22 端口必超时**（阿里云上游静默丢 SYN 包，加安全组也没用）。
> 这种情况直接用 Cloud Assistant 通道，不要浪费时间排查 sshd/firewalld：
> ```bash
> <ECS_HELPER> 'pm2 list'      # 免 SSH 执行命令
> <ECS_HELPER> --shell          # 交互式 shell
> <ECS_HELPER> --info           # 实例状态
> ```

---

## 连接方式

### 执行单条/多条命令（推荐）
```bash
sshpass -p "$ECS_PW" ssh -o StrictHostKeyChecking=no root@<ECS_HOST> '
your_command_here
'
```

### 交互式登录（expect 脚本）
```bash
expect ~/.agents/skills/ssh-ecs/login.exp
```

### SCP 上传文件
```bash
sshpass -p "$ECS_PW" scp -o StrictHostKeyChecking=no /local/file root@<ECS_HOST>:/remote/path/
```

---

## 已部署项目清单

### 1. 白熊数字科技官网（baixiong-digital）
- **访问地址**: http://<ECS_HOST>:8082/
- **项目根目录**: `/www/wwwroot/baixiong-digital/`
- **前端构建输出**: `/www/wwwroot/baixiong-digital/dist/`
- **后端代码**: `/www/wwwroot/baixiong-digital/apps/api/`
- **后端环境变量**: `/www/wwwroot/baixiong-digital/apps/api/.env`
- **PM2 配置**: `/www/wwwroot/baixiong-digital/apps/api/ecosystem.config.cjs`
- **Nginx 配置**: `/www/server/panel/vhost/nginx/baixiong-digital.conf`
- **后端端口**: 3001（内网，Nginx 代理 /api/*）
- **Nginx 端口**: 8082（已在安全组和宝塔防火墙放行）
- **ADMIN_API_KEY**: 不落盘在本文件，实时从服务器读：
  ```bash
  grep ADMIN_API_KEY /www/wwwroot/baixiong-digital/apps/api/.env
  ```
- **GitHub**: https://github.com/webxiongda/baixiong-digital-tech-assets

### 2. 面试派（xiong-interview）
- **域名**: xionginterview.click / admin.mianshipai.com
- **前端站点**: `/www/wwwroot/xionginterview.click/`
- **后端项目**: `/www/wwwroot/xiong-interview-hono-backend/`
- **后端配置**: `/www/wwwroot/xiong-interview-hono-backend/.env`
- **后端日志**: `/var/log/hono.log`
- **后台管理**: `/www/wwwroot/admin.mianshipai.com/`
- **Nginx 配置**:
  - `/www/server/panel/vhost/nginx/xiong-interview-site.conf`（端口 80/443）
  - `/www/server/panel/vhost/nginx/xiong-interview-api.conf`（端口 80/443）
  - `/www/server/panel/vhost/nginx/xiong-interview-ip-admin.conf`（端口 8080）
  - `/www/server/panel/vhost/nginx/xiong-interview-ip-api.conf`（端口 8081）

---

## 常用操作命令

### PM2 进程管理
```bash
pm2 list                          # 查看所有进程
pm2 logs baixiong-api --lines 50  # 查看最近50行日志
pm2 restart baixiong-api          # 重启
pm2 stop baixiong-api             # 停止
pm2 delete baixiong-api           # 删除
pm2 startup                       # 配置开机自启
pm2 save                          # 保存当前进程列表
```

### Nginx 操作
```bash
nginx -t                          # 测试配置语法
nginx -s reload                   # 重载配置（不中断服务）
# 宝塔 vhost 配置目录
ls /www/server/panel/vhost/nginx/
```

### 宝塔防火墙端口管理
```bash
firewall-cmd --list-ports                              # 查看已开放端口
firewall-cmd --add-port=8082/tcp --permanent           # 添加端口
firewall-cmd --remove-port=8082/tcp --permanent        # 删除端口
firewall-cmd --reload                                  # 重载规则
```

### 阿里云 CLI（安全组 / DNS）
```bash
# 查看安全组规则
aliyun ecs DescribeSecurityGroupAttribute \
  --SecurityGroupId <ECS_SECURITY_GROUP_ID> \
  --region cn-beijing

# 添加安全组入站规则（开放端口）
aliyun ecs AuthorizeSecurityGroup \
  --SecurityGroupId <ECS_SECURITY_GROUP_ID> \
  --region cn-beijing \
  --IpProtocol tcp \
  --PortRange "8082/8082" \
  --SourceCidrIp "0.0.0.0/0" \
  --Description "说明文字"

# 删除安全组规则
aliyun ecs RevokeSecurityGroup \
  --SecurityGroupId <ECS_SECURITY_GROUP_ID> \
  --region cn-beijing \
  --IpProtocol tcp \
  --PortRange "8082/8082" \
  --SourceCidrIp "0.0.0.0/0"

# 查询 DNS 记录
aliyun alidns DescribeDomainRecords \
  --DomainName xionginterview.click \
  --output cols=RR,Type,Value

# 添加 DNS 记录
aliyun alidns AddDomainRecord \
  --DomainName xionginterview.click \
  --RR "www" \
  --Type "A" \
  --Value "<ECS_HOST>"
```

### 查看服务器状态
```bash
# 端口监听情况
ss -tlnp | grep LISTEN

# 磁盘空间
df -h

# 内存
free -h

# 进程 CPU/内存
top -bn1 | head -20

# Nginx 错误日志
tail -50 /www/wwwlogs/baixiong-digital.error.log
```

---

## 环境信息
- **Node.js**: v20.20.2
- **npm**: 10.8.2
- **PM2**: v7.0.1
- **Nginx**: 宝塔管理版
- **MySQL**: 已安装（端口 3306）
- **PHP**: 已安装
- **aliyun CLI**: v3.2.12（已配置 AK，区域 cn-beijing）
