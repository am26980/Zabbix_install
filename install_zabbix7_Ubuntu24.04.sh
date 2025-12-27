#!/bin/bash
set -e

### 基本参数 ###
ZABBIX_DB="zabbix"
ZABBIX_USER="zabbix"
ZABBIX_PASS="Zabbix@123"
MYSQL_ROOT_PASS="Mysql@123"

[ $(id -u) -ne 0 ] && echo "请用 root 运行" && exit 1

echo ">>> 使用阿里云 Ubuntu 24.04 源"
cat > /etc/apt/sources.list <<EOF
deb https://mirrors.aliyun.com/ubuntu/ noble main restricted universe multiverse
deb https://mirrors.aliyun.com/ubuntu/ noble-updates main restricted universe multiverse
deb https://mirrors.aliyun.com/ubuntu/ noble-security main restricted universe multiverse
EOF

apt update

echo ">>> 基础环境"
apt install -y wget curl gnupg lsb-release language-pack-zh-hans

locale-gen zh_CN.UTF-8
update-locale LANG=zh_CN.UTF-8

echo ">>> 添加 Zabbix 7 阿里云源"
wget https://mirrors.aliyun.com/zabbix/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest+ubuntu24.04_all.deb
dpkg -i zabbix-release_latest+ubuntu24.04_all.deb
apt update

echo ">>> 安装组件"
apt install -y mysql-server nginx zabbix-server-mysql zabbix-nginx-conf \
zabbix-frontend-php zabbix-sql-scripts zabbix-agent \
php8.3-fpm php8.3-mysql php8.3-gd php8.3-bcmath php8.3-xml php8.3-ldap

systemctl enable mysql --now

echo ">>> 初始化 MySQL (修复 1419 / 1050 / 1049)"
mysql -uroot <<EOF
ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '$MYSQL_ROOT_PASS';
SET GLOBAL log_bin_trust_function_creators = 1;
DROP DATABASE IF EXISTS zabbix;
CREATE DATABASE zabbix CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
CREATE USER IF NOT EXISTS 'zabbix'@'localhost' IDENTIFIED BY '$ZABBIX_PASS';
GRANT ALL PRIVILEGES ON zabbix.* TO 'zabbix'@'localhost';
FLUSH PRIVILEGES;
EOF

echo ">>> 导入官方数据库"
zcat /usr/share/zabbix-sql-scripts/mysql/server.sql.gz | mysql -uzabbix -p$ZABBIX_PASS zabbix

mysql -uroot -p$MYSQL_ROOT_PASS -e "SET GLOBAL log_bin_trust_function_creators = 0;"
systemctl restart mysql

echo ">>> 配置 Zabbix"
sed -i "s/^# DBPassword=.*/DBPassword=$ZABBIX_PASS/" /etc/zabbix/zabbix_server.conf

echo ">>> 配置 Nginx"
sed -i "s/#        listen          8080;/        listen 80;/" /etc/zabbix/nginx.conf
sed -i "s/#        server_name     example.com;/        server_name _;/" /etc/zabbix/nginx.conf

systemctl enable zabbix-server zabbix-agent nginx php8.3-fpm --now

echo "================================================"
echo " Zabbix 7 LTS 安装完成"
echo " 访问: http://服务器IP/"
echo " 默认账户: Admin / zabbix"
echo "================================================"
