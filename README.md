# 🎬 Seerr para Windows 11 (Build Nativo & Instalador Standalone)

[![Build Windows Installer](https://img.shields.io/badge/Platform-Windows%2010%2F11%20(x64)-0078D6?logo=windows)](../../releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Guia completo e scripts automatizados para compilar, empacotar e executar o **[Seerr](https://github.com/seerr-team/seerr)** nativamente como um serviço em segundo plano no **Windows 10/11**, **sem necessidade de Docker, WSL2 ou instalações prévias do Node.js**.

---

## 🎯 Por que este projeto existe?

Oficialmente, o Seerr é distribuído apenas para Linux e contêineres Docker. Para usuários de servidores domésticos em Windows, depender do *Docker Desktop + WSL2* consome gigabytes contínuos de memória RAM apenas para rodar uma aplicação Node.js. 

Este repositório resolve essa limitação através de:
* **Compilação Nativa:** Geração direta dos artefatos de produção em Windows x64.
* **Arquitetura Standalone:** O motor `node.exe` vai embutido no pacote final.
* **Serviço Nativo Invisível:** Inicialização automática antes do login via **Agendador de Tarefas do Windows (`SYSTEM`)**, sem ferramentas de terceiros (NSSM) ou arquivos `.bat` que disparam alertas de antivírus.
* **Atualização Segura:** O instalador atualiza os binários em `C:\Program Files\Seerr\app` mantendo intacto o banco de dados SQLite e configurações em `C:\Program Files\Seerr\config`.

---

## 🚀 Opção 1: Instalação Rápida (Para Usuários Finais)

1. Acesse a aba **[Releases](../../releases)** e baixe o arquivo **`Instalador_Seerr_Windows11_x64.exe`**.
2. Execute o instalador como **Administrador** e conclua o assistente.
   > *Nota:* Como este projeto comunitário não possui assinatura digital comercial paga, o **Windows SmartScreen** pode exibir um aviso na primeira execução. Clique em **"Mais informações"** > **"Executar assim mesmo"**.
3. O painel abrirá automaticamente em **`http://localhost:5055`**.

---

## 🛠️ Opção 2: Tutorial Passo a Passo (Como Criar a Versão do Zero)

Se você deseja compilar o código-fonte oficial do Seerr por conta própria no seu Windows 11, siga as etapas abaixo (ou consulte o **[Guia Técnico Completo](docs/TUTORIAL_COMPLETO.md)**).

### Etapa 1: Pré-requisitos no Ambiente de Build
Instale no Windows 11:
* **[Git para Windows](https://git-scm.com/download/win)**
* **[Node.js (v22 LTS)](https://nodejs.org/)** *(marque a opção "Automatically install the necessary tools" para incluir Python e Visual Studio C++ Build Tools)*
* **[Inno Setup](https://jrsoftware.org/isdl.php)** *(para gerar o instalador `.exe`)*

### Etapa 2: Baixar e Compilar o Código-Fonte
Abra o **Prompt de Comando (CMD) como Administrador** e execute:

```bat
mkdir C:\Temp\Seerr
cd /d C:\Temp\Seerr
git clone --depth 1 --branch main https://github.com/seerr-team/seerr.git app_release
cd /d C:\Temp\Seerr\app_release

:: Instala o PNPM e libera compatibilidade de versão do motor Node
npm install -g pnpm
echo engine-strict=false > .npmrc

:: Compila para produção ignorando binários pesados de teste
set CYPRESS_INSTALL_BINARY=0
set NEXT_TELEMETRY_DISABLED=1
pnpm install --frozen-lockfile
pnpm build
```

### Etapa 3: Otimizar e Embutir o Motor Portátil
Remova os arquivos de desenvolvimento para reduzir o tamanho final e copie o executável `node.exe` para dentro da pasta compilada:

```bat
cd /d C:\Temp\Seerr\app_release
pnpm prune --prod
rmdir /s /q ".git" "src" "server" ".next\cache"
copy "C:\Program Files\nodejs\node.exe" "C:\Temp\Seerr\app_release\node.exe"
```

Crie um arquivo chamado **`.env`** dentro de `C:\Temp\Seerr\app_release` com:
```env
NODE_ENV=production
PORT=5055
CONFIG_DIRECTORY=C:\Program Files\Seerr\config
```

### Etapa 4: Gerar o Instalador `.exe`
1. Copie o arquivo **`tarefa_seerr.xml`** deste repositório para dentro de `C:\Temp\Seerr\app_release`.
2. Abra o arquivo **`projeto_seerr.iss`** no **Inno Setup Compiler** e pressione **`Ctrl + F9`** (*Build > Compile*).
3. O instalador estará pronto na pasta `Output/`.

---

## 🤖 Automação na Nuvem (GitHub Actions)

Este repositório inclui o workflow **`.github/workflows/build-release.yml`**. Ao fazer um *Fork* deste projeto:
1. Vá na aba **Actions** > **Gerar Instalador Windows (Seerr)**.
2. Clique em **Run workflow**, informe a tag desejada (ex: `main`) e execute.
3. Em poucos minutos, uma nova **Release** será publicada automaticamente com o `.exe` atualizado.

---

## ⚖️ Créditos e Licença

* O código-fonte da aplicação pertence ao projeto oficial **[seerr-team/seerr](https://github.com/seerr-team/seerr)** (Licença MIT).
* Os scripts de automação e empacotamento para Windows são distribuídos sob a mesma **[Licença MIT](LICENSE)**.
