#!/bin/bash

proxy_host="proxy01.pmpr.parana"
proxy_port="8080"
proxy_validado=false

while [ "$proxy_validado" = false ]; do
    echo
    read -p "Informe o USUÁRIO do proxy: " proxy_user
    read -s -p "Informe a SENHA do proxy: " password
    echo

    proxy_url="http://$proxy_user:$password@$proxy_host:$proxy_port"

    echo -e "\n🔌 Testando proxy... $proxy_url"

    response=$(curl --proxy "$proxy_url" --silent --connect-timeout 5 -I https://www.google.com 2>/dev/null | grep "HTTP")

    echo $response

    if [[ "$response" != *"407 Proxy Authentication Required"* ]]; then
        echo -e "✅ Proxy validado com sucesso.\n"
        proxy_validado=true
    else
        echo -e "❌ Falha ao conectar usando o proxy informado. Tente novamente.\n"
        proxy_validado=false
    fi
done

# === APT ===
echo "💾 Configurando proxy do APT..."
sudo bash -c "cat > /etc/apt/apt.conf.d/95proxy" <<EOF
Acquire::http::Proxy "$proxy_url";
Acquire::https::Proxy "$proxy_url";
EOF

# === Environment ===
echo "💾 Exportando variáveis de ambiente para proxy..."
export http_proxy="$proxy_url"
export https_proxy="$proxy_url"

if ! grep -q "$proxy_url" ~/.bashrc; then
    echo -e "\nexport http_proxy=\"$proxy_url\"\nexport https_proxy=\"$proxy_url\"" >> ~/.bashrc
fi

# === wget ===
echo "💾 Configurando proxy do wget (~/.wgetrc)..."
cat > ~/.wgetrc <<EOF
use_proxy = on
http_proxy = $proxy_url
https_proxy = $proxy_url
ftp_proxy = $proxy_url
EOF

chmod 600 ~/.wgetrc

# === corkscrew ===
echo "📦 Instalando corkscrew..."
sudo apt update
sudo apt install -y corkscrew

authfile="$HOME/.ssh/proxy-auth"
mkdir -p ~/.ssh
echo "$proxy_user:$password" > "$authfile"
chmod 600 "$authfile"

ssh_config="$HOME/.ssh/config"
echo "🛠️ Configurando SSH para GitHub via corkscrew..."
if ! grep -q "github.com" "$ssh_config" 2>/dev/null; then
cat >> "$ssh_config" <<EOF

Host github.com
  Hostname ssh.github.com
  Port 443
  ProxyCommand corkscrew $proxy_host $proxy_port %h %p $authfile
EOF
chmod 600 "$ssh_config"
fi

# === test ===
echo -e "\n🔌 Testando SSH com GitHub..."
ssh -T git@github.com

echo -e "\n✅ Finalizado. Se você viu uma mensagem de boas-vindas do GitHub, está tudo pronto!"
