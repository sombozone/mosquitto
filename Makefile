# Mosquitto MQTT 服务器部署 Makefile

.PHONY: help run test verify clean deploy status logs

# 默认目标
help:
	@echo "可用的 make 目标："
	@echo "  run          - 运行 Ansible playbook 部署 Mosquitto"
	@echo "  client-cert  - 只生成客户端证书"
	@echo "  test         - 运行测试脚本"
	@echo "  verify       - 验证证书参数"
	@echo "  deploy       - 部署并检查状态"
	@echo "  status       - 检查 Mosquitto 服务状态"
	@echo "  logs         - 查看 Mosquitto 日志"
	@echo "  clean        - 清理证书文件并停止服务"
	@echo "  help         - 显示此帮助信息"

# 运行 Ansible playbook
run:
	ansible-playbook -i inventory_file mosquitto.yml --skip-tags client-cert

# 只生成客户端证书
client-cert:
	ansible-playbook -i inventory_file mosquitto.yml --tags client-cert

# 运行测试脚本
test:
	./test_mosquitto.sh

# 验证证书参数
verify:
	./verify_cert_params.sh

# 部署并检查状态
deploy: run status

# 检查服务状态
status:
	sudo systemctl status mosquitto

# 查看日志
logs:
	sudo journalctl -u mosquitto -f

# 清理证书文件并停止服务
clean:
	sudo rm -rf /etc/mosquitto/certs/*
	sudo systemctl stop mosquitto
	@echo "证书文件已清理，服务已停止"

# 重新生成证书
certs:
	sudo rm -rf /etc/mosquitto/certs/*
	sudo mkdir -p /etc/mosquitto/certs
	sudo chown mosquitto:mosquitto /etc/mosquitto/certs
	sudo chmod 755 /etc/mosquitto/certs
	@echo "证书目录已重新创建，请运行 make run 重新部署"

# 检查配置文件语法
check:
	sudo mosquitto -c /etc/mosquitto/mosquitto.conf -t

# 重启服务
restart:
	sudo systemctl restart mosquitto
	sudo systemctl status mosquitto
