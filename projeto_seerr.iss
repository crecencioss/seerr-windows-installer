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
; Cria a pasta config apenas se ela ainda nao existir, preservando dados antigos
Name: "{app}\config"; Permissions: everyone-full

[InstallDelete]
; Limpa a pasta app antiga para evitar conflitos de versao, sem tocar na pasta config
Type: filesandordirs; Name: "{app}\app"

[Files]
Source: "app_release\*"; DestDir: "{app}\app"; Excludes: ".git\*,.git,.github\*,.husky\*,*.md,*.map,*.ts,*.tsx,*.d.ts,test\*,tests\*,__tests__\*"; Flags: ignoreversion recursesubdirs createallsubdirs

[Run]
; Registra a tarefa atualizada, inicia o servico e abre o navegador
Filename: "schtasks.exe"; Parameters: "/create /tn ""SeerrMediaManager"" /xml ""{app}\app\tarefa_seerr.xml"" /f"; Flags: waituntilterminated
Filename: "schtasks.exe"; Parameters: "/run /tn ""SeerrMediaManager"""; Flags: waituntilterminated
Filename: "http://localhost:5055"; Description: "Abrir o Seerr no navegador"; Flags: postinstall shellexec skipifsilent

[UninstallRun]
Filename: "schtasks.exe"; Parameters: "/delete /tn ""SeerrMediaManager"" /f"; Flags: waituntilterminated
Filename: "taskkill.exe"; Parameters: "/F /IM node.exe"; Flags: waituntilterminated

[Code]
// Encerra o Seerr automaticamente antes de instalar/atualizar para liberar os arquivos
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec('schtasks.exe', '/end /tn "SeerrMediaManager"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill.exe', '/F /IM node.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(1500);
  Result := '';
end;
