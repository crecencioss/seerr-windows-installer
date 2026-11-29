# DOCUMENTAÇÃO TÉCNICA: EMPACOTAMENTO, COMPILAÇÃO NATIVA E AUTOMAÇÃO DE INSTALADOR DO SEERR PARA WINDOWS 11

---

## 1 INTRODUÇÃO

O gerenciamento automatizado de solicitações de mídia em servidores domésticos (como Plex, Jellyfin e Emby) consolidou-se por meio de plataformas web de código aberto, destacando-se o **Seerr** (projeto unificado sucessor do Overseerr e Jellyseerr). Contudo, a arquitetura oficial de distribuição dessa ferramenta foi concebida exclusivamente para ambientes Linux, sendo disponibilizada apenas por meio de contêineres Docker ou compilação manual em sistemas Unix.

### 1.1 Justificativa e Problema (A Dor do Usuário Windows)

Para usuários e administradores de servidores que operam nativamente no **Microsoft Windows 10 ou Windows 11**, a ausência de um instalador executável nativo (`.exe` ou `.msi`) impõe barreiras técnicas significativas:
* **Sobrecarga de recursos computacionais:** A exigência do *Docker Desktop* aliado ao subsistema *WSL2* (Windows Subsystem for Linux) consome gigabytes contínuos de memória RAM e processamento para virtualizar um kernel Linux apenas para executar uma aplicação Node.js.
* **Complexidade de configuração e manutenção:** A adaptação manual do código-fonte exige conhecimentos avançados em compiladores C++, gerenciamento de versões do Node.js, resolução de caminhos de sistema e criação de serviços em segundo plano.
* **Inexistência de persistência nativa simplificada:** Sem um pacote estruturado, atualizações da aplicação frequentemente sobrescrevem configurações locais ou exigem comandos manuais repetitivos.

### 1.2 Objetivo

Este documento estabelece a metodologia completa para adaptar, compilar, empacotar e automatizar a criação de um **instalador e atualizador autossuficiente (standalone) nativo para Windows 11 (x64)** a partir do código-fonte aberto do Seerr (Licença MIT), eliminando a dependência de Docker ou virtualização e garantindo execução contínua em segundo plano com atualização segura.

---

## 2 ARQUITETURA DA SOLUÇÃO E PRÉ-REQUISITOS

A solução baseia-se na compilação nativa do código-fonte TypeScript/Next.js em ambiente Windows, seguida pelo isolamento do binário de execução (`node.exe`) e pela criação de uma tarefa agendada nativa de sistema (`SYSTEM`).

### 2.1 Ferramentas Necessárias (Ambiente de Desenvolvimento)

Para realizar o processo localmente antes da automação em nuvem, o ambiente Windows 11 deve conter:
1. **Git para Windows (CLI):** Para clonagem e controle de versão do repositório oficial (`https://github.com/seerr-team/seerr.git`).
2. **Node.js (v22 LTS ou superior):** Motor de execução JavaScript, acompanhado das ferramentas nativas de compilação (*Visual Studio Build Tools* com pacote *Desenvolvimento para desktop com C++* e *Python 3*) necessárias para compilar módulos binários como o banco de dados SQLite.
3. **PNPM:** Gerenciador de pacotes exigido pelo arquivo `pnpm-lock.yaml` do projeto.
4. **Inno Setup (v6 ou v7):** Compilador open-source responsável por empacotar a aplicação compilada em um instalador `.exe` padrão do Windows.

---

## 3 METODOLOGIA DE COMPILAÇÃO LOCAL E PREPARAÇÃO

### 3.1 Estruturação de Diretórios

Para evitar conflitos de permissão e perda de dados durante futuras atualizações, a arquitetura separa estritamente o código da aplicação dos dados persistentes do usuário:
* **`C:\Program Files\Seerr\app`:** Diretório de execução contendo o código compilado (`dist` e `.next`), dependências de produção (`node_modules`), motor `node.exe`, arquivo de variáveis `.env` e definição de tarefa `.xml`.
* **`C:\Program Files\Seerr\config`:** Diretório isolado contendo o banco de dados SQLite, tokens de autenticação e arquivos de log.

### 3.2 Clonagem e Compilação do Código-Fonte

No Prompt de Comando (CMD) executado como Administrador, realiza-se o download e a geração dos artefatos de produção:

```bat
mkdir C:\Temp\Seerr
cd /d C:\Temp\Seerr
git clone --depth 1 --branch main https://github.com/seerr-team/seerr.git app_release
cd /d C:\Temp\Seerr\app_release

:: Instalação do gerenciador de pacotes e desbloqueio de versão do motor Node
npm install -g pnpm
echo engine-strict=false > .npmrc

:: Instalação de dependências e compilação ignorando binários pesados de teste
set CYPRESS_INSTALL_BINARY=0
set NEXT_TELEMETRY_DISABLED=1
pnpm install --frozen-lockfile
pnpm build
```

*(Nota: Caso o Next.js exiba um prompt interativo sugerindo atualização de segurança durante o `pnpm build`, selecione **Skip** para manter a integridade das dependências bloqueadas pelo `pnpm-lock.yaml`).*

### 3.3 Otimização e Limpeza (Redução de Tamanho e Tempo de Extração)

Para evitar instaladores excessivamente grandes e lentos devido a milhares de arquivos de desenvolvimento, aplica-se a poda de dependências (`prune`) e a remoção de código-fonte bruto já compilado:

```bat
cd /d C:\Temp\Seerr\app_release
pnpm prune --prod
rmdir /s /q ".git"
rmdir /s /q "src"
rmdir /s /q "server"
rmdir /s /q ".next\cache"
```

### 3.4 Embutimento do Motor Portátil e Configuração Nativa

Para tornar o pacote independente de instalações prévias do Node.js no computador de destino, copia-se o executável `node.exe` para a raiz da pasta compilada e cria-se o arquivo `.env` lido nativamente pela aplicação:

1. **Cópia do executável portátil:**
   ```bat
   copy "C:\Program Files\nodejs\node.exe" "C:\Temp\Seerr\app_release\node.exe"
   ```
2. **Criação do arquivo `C:\Temp\Seerr\app_release\.env`:**
   ```env
   NODE_ENV=production
   PORT=5055
   CONFIG_DIRECTORY=C:\Program Files\Seerr\config
   ```

---

## 4 REGISTRO COMO SERVIÇO NATIVO DO WINDOWS 11

Em vez de utilizar utilitários de terceiros (como NSSM) ou arquivos em lote (`.bat`) que acionam bloqueios heurísticos de antivírus, utiliza-se uma definição XML nativa do **Agendador de Tarefas do Windows**, vinculada à conta interna `SYSTEM` (`S-1-5-18`).

### 4.1 Arquivo de Definição da Tarefa (`tarefa_seerr.xml`)

Salve o conteúdo abaixo como `C:\Temp\Seerr\app_release\tarefa_seerr.xml`:

```xml
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <Triggers>
    <BootTrigger>
      <Enabled>true</Enabled>
    </BootTrigger>
  </Triggers>
  <Principals>
    <Principal id="Author">
      <UserId>S-1-5-18</UserId>
      <RunLevel>HighestAvailable</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>C:\Program Files\Seerr\app\node.exe</Command>
      <Arguments>dist/index.js</Arguments>
      <WorkingDirectory>C:\Program Files\Seerr\app</WorkingDirectory>
    </Exec>
  </Actions>
</Task>
```

---

## 5 EMPACOTAMENTO DO INSTALADOR E ATUALIZADOR (INNO SETUP)

O script `projeto_seerr.iss` instrui o Inno Setup a compilar a pasta `app_release` em um executável padrão, configurando permissões na pasta `config`, encerrando processos antigos antes de atualizar e preservando os dados do usuário.

```iss
#ifndef MyAppVersion
  #define MyAppVersion "3.5.2"
#endif

[Setup]
AppName=Seerr Media Manager
AppVersion={#MyAppVersion}
DefaultDirName={autopf}\Seerr
ArchitecturesInstallIn64BitMode=x64compatible
DisableDirPage=yes
DefaultGroupName=Seerr
OutputDir=Output
OutputBaseFilename=Instalador_Seerr_Windows11_x64_v{#MyAppVersion}
Compression=lzma2/normal
SolidCompression=no
PrivilegesRequired=admin

[Dirs]
Name: "{app}\config"; Permissions: everyone-full

[InstallDelete]
; Remove apenas binarios antigos da pasta app, preservando integralmente a pasta config
Type: filesandordirs; Name: "{app}\app"

[Files]
Source: "app_release\*"; DestDir: "{app}\app"; Excludes: ".git\*,.git,*.md,*.map,*.ts,*.tsx"; Flags: ignoreversion recursesubdirs createallsubdirs

[Run]
Filename: "schtasks.exe"; Parameters: "/create /tn ""SeerrMediaManager"" /xml ""{app}\app\tarefa_seerr.xml"" /f"; Flags: waituntilterminated
Filename: "schtasks.exe"; Parameters: "/run /tn ""SeerrMediaManager"""; Flags: waituntilterminated
Filename: "http://localhost:5055"; Description: "Abrir o Seerr no navegador"; Flags: postinstall shellexec skipifsilent

[UninstallRun]
Filename: "schtasks.exe"; Parameters: "/delete /tn ""SeerrMediaManager"" /f"; Flags: waituntilterminated
Filename: "taskkill.exe"; Parameters: "/F /IM node.exe"; Flags: waituntilterminated

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec('schtasks.exe', '/end /tn "SeerrMediaManager"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill.exe', '/F /IM node.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(1500);
  Result := '';
end;
```

---

## 6 AUTOMAÇÃO CONTÍNUA VIA GITHUB ACTIONS (CI/CD)

Para eliminar a necessidade de recompilação manual em máquinas locais a cada nova versão lançada pela equipe oficial do Seerr, utiliza-se um fluxo de trabalho automatizado no **GitHub Actions**.

### 6.1 Fluxo de Trabalho (`.github/workflows/build-release.yml`)

```yaml
name: Gerar Instalador Windows (Seerr)

on:
  workflow_dispatch:
    inputs:
      seerr_version:
        description: 'Versao ou branch do Seerr (ex: main ou v3.5.2)'
        required: true
        default: 'main'
  schedule:
    - cron: '0 4 * * 0'

permissions:
  contents: write

jobs:
  build-windows:
    runs-on: windows-latest

    steps:
      - name: Baixar scripts de empacotamento
        uses: actions/checkout@v4

      - name: Configurar Node.js 22 e PNPM
        uses: actions/setup-node@v4
        with:
          node-version: '22'
      - run: npm install -g pnpm

      - name: Clonar repositorio oficial do Seerr
        shell: pwsh
        run: |
          $ref = "${{ github.event.inputs.seerr_version }}"
          if ([string]::IsNullOrWhiteSpace($ref)) { $ref = "main" }
          git clone --depth 1 --branch $ref https://github.com/seerr-team/seerr.git app_release

      - name: Compilar e limpar dependencias de desenvolvimento
        working-directory: app_release
        shell: pwsh
        env:
          CYPRESS_INSTALL_BINARY: '0'
          NEXT_TELEMETRY_DISABLED: '1'
        run: |
          echo "engine-strict=false" | Out-File -FilePath ".npmrc" -Encoding ascii
          pnpm install --frozen-lockfile
          pnpm build
          pnpm prune --prod
          Remove-Item -Recurse -Force -ErrorAction SilentlyContinue ".git", "src", "server", ".next/cache"

      - name: Preparar ambiente standalone
        shell: pwsh
        run: |
          Copy-Item (Get-Command node).Source -Destination "app_release\node.exe"
          Copy-Item "tarefa_seerr.xml" -Destination "app_release\tarefa_seerr.xml"
          $envContent = @(
            "NODE_ENV=production"
            "PORT=5055"
            "CONFIG_DIRECTORY=C:\Program Files\Seerr\config"
          )
          $envContent | Out-File -FilePath "app_release\.env" -Encoding ascii

      - name: Compilar instalador com Inno Setup
        shell: pwsh
        run: |
          $pkg = Get-Content "app_release\package.json" | ConvertFrom-Json
          $ver = $pkg.version
          echo "APP_VERSION=$ver" >> $env:GITHUB_ENV
          choco install innosetup -y --no-progress
          & "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" "/DMyAppVersion=$ver" "projeto_seerr.iss"

      - name: Publicar Release no GitHub
        uses: softprops/action-gh-release@v2
        with:
          tag_name: "v${{ env.APP_VERSION }}-win64"
          name: "Seerr Windows 11 Standalone v${{ env.APP_VERSION }}"
          body: "Instalador nativo automatizado do Seerr v${{ env.APP_VERSION }} para Windows 10/11 (x64)."
          files: "Output/Instalador_Seerr_Windows11_x64_v${{ env.APP_VERSION }}.exe"
```

---

## 7 RESOLUÇÃO DE PROBLEMAS E DIAGNÓSTICO (TROUBLESHOOTING)

Durante a implementação e distribuição, os seguintes incidentes técnicos foram mapeados e solucionados:

| Problema / Sintoma | Causa Raiz | Solução Aplicada |
| :--- | :--- | :--- |
| **Erro `ERR_PNPM_UNSUPPORTED_ENGINE` durante o `pnpm install`** | O arquivo `package.json` do Seerr trava a execução estritamente no Node.js v22, bloqueando versões mais recentes (como v26). | Criação de um arquivo `.npmrc` local contendo `engine-strict=false` antes da instalação dos pacotes. |
| **Travamento no pós-instalador do Node.js (PowerShell)** | Conflito silencioso entre o instalador automático do *Visual Studio Build Tools* e instalações prévias do *Visual Studio Installer*. | Encerramento da janela travada e verificação/instalação manual da carga de trabalho *Desenvolvimento para desktop com C++* no Visual Studio Installer. |
| **Erro 1053 ao tentar usar `New-Service` ou `sc.exe` nativos** | O executável `node.exe` não responde aos sinais de controle do Gerenciador de Serviços do Windows (SCM). | Substituição do registro de serviço tradicional pelo **Agendador de Tarefas do Windows** configurado com gatilho `BootTrigger` e conta `SYSTEM`. |
| **Falha silenciosa ao iniciar via conta `SYSTEM` (`'pnpm' não é reconhecido`)** | O gerenciador `pnpm` fica instalado no perfil do usuário local (`AppData`), inacessível à conta `SYSTEM`. | Execução direta do binário absoluto `node.exe dist/index.js` com variáveis definidas em arquivo `.env`. |
| **Erro `Could not find a production build in the '.next' directory`** | Ausência ou corrupção da pasta `.next` (ou do arquivo `.next\BUILD_ID`) após limpeza de diretórios ou interrupção do build. | Execução de `git checkout -- .` (se necessário) seguida de `pnpm build` completo antes de iniciar o servidor. |
| **Tela azul "You are offline" mesmo após o servidor subir** | Cache persistente do *Service Worker* (PWA) retido pelo navegador após uma queda anterior do servidor. | Limpeza dos dados do site via DevTools (`F12 > Application > Storage > Clear site data`) ou teste em aba anônima (`Ctrl + Shift + N`). |
| **Erro `ERR_CONNECTION_REFUSED` ao acessar pelo IP da rede local** | Bloqueio padrão do Firewall do Windows Defender para conexões de entrada na porta `5055` via IP da placa de rede. | Teste inicial via `http://localhost:5055` e liberação da regra de entrada TCP para a porta `5055` ou para o executável `node.exe`. |
| **Erro de "Nome de arquivo muito longo" ao copiar `node_modules`** | Limite legado de 260 caracteres da API do Windows Explorer (`MAX_PATH`). | Utilização do utilitário de linha de comando `robocopy` para manipulação e cópia de diretórios profundos. |
| **Instalador `.exe` gigante e instalação demorada** | Inclusão de milhares de arquivos de desenvolvimento (`devDependencies`), histórico `.git`, caches do Next.js e uso de compressão sólida (`SolidCompression=yes`). | Execução de `pnpm prune --prod`, exclusão de `.git`, `src`, `server` e `.next\cache`, e alteração para `SolidCompression=no`. |
| **Bloqueio pelo Windows Defender (`Erro 225` / Falso Positivo)** | Executáveis gerados pelo Inno Setup sem assinatura digital comercial que executam scripts `.bat` ocultos acionam a heurística do antivírus. | Remoção de scripts `.bat` (uso de `.env` + XML nativo), compilação sem autoexecução (`Ctrl+F9`), assinatura via certificado (`SignPath` ou autoassinado) e submissão do binário ao portal *Microsoft Security Intelligence*. |

---

## 8 CONSIDERAÇÕES FINAIS

A metodologia documentada demonstra que é plenamente viável converter aplicações web modernas desenvolvidas para ecossistemas Linux/Docker em softwares nativos de primeira classe no Windows 11. Por meio do isolamento de diretórios, do embutimento do motor `node.exe` e da automação via GitHub Actions, elimina-se a barreira técnica de entrada para usuários finais, proporcionando uma experiência de instalação e atualização em clique único com baixo consumo de recursos de hardware.
