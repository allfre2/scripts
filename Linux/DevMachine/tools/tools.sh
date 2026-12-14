#!/usr/bin/env bash

install_tools() {
    sudo apt update

    sudo apt install git -y

    sudo apt install gh -y

    sudo apt install curl -y

    sudo apt install wget -y

    # NVM (Node Version Manager) to manage Node.js versions
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.8/install.sh | bash
    source ~/.bashrc
    nvm install lts

    # Go programming language and related tools
    LATEST_GO_PACKAGE=$(curl -sL 'https://go.dev/dl/?mode=json' \
    | python3 -c 'import sys,json; print(json.load(sys.stdin)[0]["version"])')
    wget "https://go.dev/dl/${LATEST_GO_PACKAGE}.linux-amd64.tar.gz"
    sudo rm -rf /usr/local/go
    sudo tar -C /usr/local -xzf ${LATEST_GO_PACKAGE}.linux-amd64.tar.gz
    # Add to PATH permanently
    echo 'export PATH=/usr/local/go/bin:$PATH' >> ~/.profile
    source ~/.profile
    go version

    # .NET SDK 10.0
    wget https://dot.net/v1/dotnet-install.sh -O dotnet-install.sh
    chmod +x ./dotnet-install.sh
    ./dotnet-install.sh --channel 10.0
    rm ./dotnet-install.sh

    # sudo apt-get remove docker docker-engine docker.io containerd runc
    sudo apt install -y docker docker-ce docker-ce-cli docker-buildx docker-buildx-plugin docker.io docker-clean docker-compose docker-compose-plugin docker-compose-v2 docker-registry docker-secrets-engine

    # postman
    wget https://dl.pstmn.io/download/latest/linux64 -O postman.tar.gz
    sudo tar -xzf postman.tar.gz -C /opt/
    sudo ln -s /opt/Postman/Postman /usr/bin/postman
    install -t ~/.local/share/applications/ /opt/Postman/app/resources/Postman.desktop

    # insomnia
    curl -fsSLo kong-insomnia.asc 'https://packages.konghq.com/public/insomnia/gpg.474B9148D779222B.key'
    gpg --dearmor < kong-insomnia.asc | sudo tee /etc/apt/keyrings/kong-insomnia.gpg
    sudo rm kong-insomnia.asc
    echo "deb [signed-by=/etc/apt/keyrings/kong-insomnia.gpg] https://packages.konghq.com/public/insomnia/deb/ubuntu focal main" | sudo tee /etc/apt/sources.list.d/insomnia.list
    sudo apt update
    sudo apt install insomnia
    
    # Dbeaver
    wget -O - https://dbeaver.io/debs/dbeaver.gpg.key | sudo gpg --dearmor -o /usr/share/keyrings/dbeaver.gpg.key
    echo "deb [signed-by=/usr/share/keyrings/dbeaver.gpg.key] https://dbeaver.io/debs/dbeaver-ce /" | sudo tee /etc/apt/sources.list.d/dbeaver.list
    sudo apt update
    sudo apt install dbeaver-ce
    
    # VSCode
    curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor -o /usr/share/keyrings/microsoft.gpg
    sudo tee /etc/apt/sources.list.d/vscode.sources > /dev/null <<'EOF'
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg
EOF
    sudo apt update
    sudo apt install code

    # Brave browser
    sudo curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
    sudo curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources
    sudo apt update
    sudo apt install brave-browser

    # Bruno
    sudo mkdir -p /etc/apt/keyrings
    curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x9FA6017ECABE0266" \
    | gpg --dearmor | sudo tee /etc/apt/keyrings/bruno.gpg > /dev/null
    sudo chmod 644 /etc/apt/keyrings/bruno.gpg
    echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/bruno.gpg] http://debian.usebruno.com/ bruno stable" \
    | sudo tee /etc/apt/sources.list.d/bruno.list
    sudo apt update && sudo apt install bruno

    # draw.io
    wget https://github.com/jgraph/drawio-desktop/releases/latest/download/drawio-amd64-32.8.0.deb
    sudo apt install ./draw.io-amd64.deb

    # Tilix, terminal emulator (found it to be very useful for development)
    sudo apt install tilix

    # Lazygit (kinda useful)
    go install github.com/jesseduffield/lazygit@latest

    # Fuzzy finder (I'm sure it will be useful at some point)
    sudo apt install fzf
}
