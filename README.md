# Mosquitto MQTT 服务器部署

这是一个用于部署 Mosquitto MQTT 服务器的 Ansible 项目。它负责安装 Mosquitto、配置 SSL/TLS 证书（CA 证书、服务器证书和客户端证书）以及设置基本的认证。

## 目录结构和文件作用

```
. # 项目根目录
├── ansible.cfg        # Ansible 配置文件，定义了全局行为和权限提升设置。
├── inventory_file     # Ansible Inventory 文件，定义了要部署的目标主机及其连接信息。
├── Makefile           # 自动化部署和管理脚本，封装了常用的 Ansible 命令和操作。
├── mosquitto.conf     # Mosquitto MQTT 服务器的配置文件，定义了监听端口、SSL/TLS 设置、认证方式等。
└── mosquitto.yml      # Ansible Playbook 主文件，包含了 Mosquitto 部署的所有任务和流程。
```

### `ansible.cfg` (Ansible 配置文件)

该文件定义了 Ansible 的全局行为和权限提升（become）设置。主要配置如下：
- `host_key_checking = False`: 禁用主机密钥检查（开发/测试环境常用，生产环境不推荐）。
- `timeout = 30`: SSH 连接超时时间。
- `gathering = smart`: 智能地收集目标主机的事实信息。
- `[privilege_escalation]`: 权限提升配置，确保 Ansible 任务以特权用户（如 root）执行。
  - `become = True`: 默认启用权限提升。
  - `become_method = sudo`: 使用 `sudo` 命令进行权限提升。
  - `become_user = root`: 提升到 `root` 用户。
  - `become_ask_pass = True`: 在执行需要权限提升的任务时，提示输入 `sudo` 密码。

### `inventory_file` (Ansible Inventory 文件)

定义了 Ansible 要管理的目标主机和连接方式。例如：
```ini
[mqtt_servers]
10.38.245.92 ansible_ssh_user=ubuntu
```
- `[mqtt_servers]`: 定义了一个名为 `mqtt_servers` 的主机组。
- `10.38.245.92`: 目标服务器的 IP 地址。
- `ansible_ssh_user=ubuntu`: 指定使用 `ubuntu` 用户通过 SSH 连接目标主机。

### `mosquitto.conf` (Mosquitto MQTT 服务器配置文件)

这是 Mosquitto 运行时的主要配置文件。关键配置项包括：
- `listener 1883`: 配置非加密的 MQTT 监听端口。
- `listener 8883`: 配置 SSL/TLS 加密的 MQTT 监听端口。
- `cafile /etc/mosquitto/certs/ca.crt`: 指定 CA 证书路径，用于客户端验证服务器证书。
- `certfile /etc/mosquitto/certs/server.crt`: 指定服务器证书路径，服务器用于向客户端证明身份。
- `keyfile /etc/mosquitto/certs/server.key`: 指定服务器私钥路径，用于 SSL/TLS 握手和数据加密。
- `require_certificate false`: (默认) 不强制要求客户端提供证书。客户端可以通过用户名/密码认证。
- `use_identity_as_username false`: (默认) 不将客户端证书的 CN 作为用户名。
- `allow_anonymous false`: 禁用匿名访问。
- `password_file /etc/mosquitto/passwd`: 指定用户密码文件路径。

### `mosquitto.yml` (Ansible Playbook 主文件)

该文件定义了部署 Mosquitto 的所有自动化任务，包括：
- **系统更新和软件包安装** (`mosquitto`, `mosquitto-clients`, `openssl`)。
- **证书生成**：包括 CA 证书、服务器证书和客户端证书的生成流程。
- **Mosquitto 配置复制**：将 `mosquitto.conf` 复制到目标服务器。
- **证书权限设置**：确保证书文件拥有正确的权限。
- **Mosquitto 用户创建**：创建用于认证的 MQTT 用户。
- **服务管理**：启动和管理 Mosquitto 服务。

## 证书生成流程

此 Playbook 自动化了以下证书生成步骤，所有证书都由自签名的 CA 签发：

1.  **创建证书目录**: 确保 `/etc/mosquitto/certs` 目录存在并具有正确权限。
2.  **生成 CA 私钥**: 使用 `openssl genrsa` 生成 CA 的私钥 (`ca.key`)。
3.  **生成 CA 证书**: 使用 `openssl req -x509` 命令，利用 CA 私钥自签名生成 CA 证书 (`ca.crt`)。此证书是信任链的根。
4.  **生成服务器私钥**: 使用 `openssl genrsa` 生成服务器的私钥 (`server.key`)。
5.  **生成服务器证书签名请求 (CSR)**: 使用 `openssl req -new` 命令生成服务器的 CSR (`server.csr`)，其中包含服务器的信息 (CN 为 `10.38.245.92`)。
6.  **生成服务器证书**: 使用 `openssl x509` 命令，利用 CA 证书 (`ca.crt`) 和 CA 私钥 (`ca.key`) 签发服务器证书 (`server.crt`)。
7.  **生成客户端私钥**: (可选，通过 `make client-cert` 执行) 使用 `openssl genrsa` 生成客户端的私钥 (`client.key`)。
8.  **生成客户端证书签名请求 (CSR)**: (可选) 使用 `openssl req -new` 生成客户端的 CSR (CN 为 `10.38.211.67`)。
9.  **生成客户端证书**: (可选) 利用 CA 证书和 CA 私钥签发客户端证书 (`client.crt`)。

## 认证过程

此部署支持以下认证方式：

### **1. 服务器认证（客户端验证服务器）**

-   **目的**：客户端验证所连接的 MQTT 服务器是否是真实的服务器，防止中间人攻击。
-   **过程**：
    1.  服务器向客户端发送其**服务器证书**和**CA 证书**。
    2.  客户端使用其预先信任的 **CA 证书**（即服务器发送的 `ca.crt`）来验证服务器证书是否由该 CA 签发，并检查服务器证书的通用名称 (CN) 是否与连接的主机名或 IP 地址匹配。
-   **结果**：如果验证成功，客户端将信任服务器，并与服务器建立加密连接。

### **2. 客户端认证（服务器验证客户端）**

**A. 用户名/密码认证 (默认启用)**

-   **目的**：服务器验证连接的客户端是否拥有合法凭据。
-   **过程**：
    1.  客户端在连接请求中发送用户名和密码。
    2.  Mosquitto 服务器根据 `password_file /etc/mosquitto/passwd` 中的记录进行验证。
-   **结果**：如果用户名和密码匹配，客户端被授权连接。这是默认的客户端认证方式。

**B. 客户端证书认证 (需要 Mosquitto 配置 `require_certificate true`)**

-   **目的**：服务器验证客户端是否持有由信任的 CA 签发的有效客户端证书，提供更高级别的身份验证。
-   **过程**：
    1.  服务器在 TLS 握手过程中请求客户端发送其**客户端证书**。
    2.  服务器使用其信任的 **CA 证书**（`ca.crt`）来验证客户端证书是否由该 CA 签发，并检查证书的有效性。
-   **结果**：如果客户端证书验证成功，客户端被授权连接。此方式通常与 `use_identity_as_username true` 结合使用，将证书的 CN 或其他信息作为客户端的用户名。

## 使用说明 (Makefile 命令)

通过运行 `make help` 可以查看所有可用的命令。

-   `make deploy`: 完整部署 Mosquitto MQTT 服务器（安装软件包、生成证书、配置、启动服务）。**默认不生成客户端证书**。
-   `make client-cert`: **只生成客户端证书**（客户端私钥、CSR 和客户端证书），不执行其他部署步骤。这要求 CA 证书和私钥已存在。
-   `make run`: 等同于 `make deploy`，执行完整的 Mosquitto 部署。
-   `make test`: 运行测试脚本，验证 Mosquitto 服务状态、端口监听、证书和 MQTT 连接。
-   `make verify`: 验证生成的 CA 证书、服务器证书和客户端证书的参数和有效期。
-   `make status`: 检查 Mosquitto 服务的当前运行状态。
-   `make logs`: 实时查看 Mosquitto 的日志输出。
-   `make clean`: 清理 `/etc/mosquitto/certs` 目录下的所有证书文件，并停止 Mosquitto 服务。
-   `make certs`: 重新创建空的证书目录 `/etc/mosquitto/certs`，并设置正确的权限。在重新部署证书之前可以使用。
-   `make check`: 检查 `mosquitto.conf` 配置文件的语法。
-   `make restart`: 重启 Mosquitto 服务。

**注意**：`make deploy` 和 `make run` 命令在执行时会提示输入 sudo 密码，因为 `ansible.cfg` 中配置了 `become_ask_pass = True`。
