@echo off
setlocal EnableExtensions
title Conectar impressora compartilhada (Windows 11 24H2+)

rem ================================================================
rem  Conecta impressora compartilhada sem senha (convidado) no
rem  Windows 11 24H2+. Corrige erro 0x80070035 / "Erro estendido" /
rem  "O Windows nao pode se conectar a impressora".
rem
rem  Uso: clique duas vezes, NA SESSAO DO USUARIO QUE VAI IMPRIMIR.
rem  O script pede permissao de administrador so para a correcao;
rem  a impressora e adicionada no usuario logado.
rem
rem  Opcional por linha de comando:
rem     conectar-impressora-rede.bat NOME-DO-PC impressora
rem ================================================================

rem ---------- Modo correcao (executado elevado) ----------
if /i "%~1"=="/fix" goto :FIX

rem ---------- Parametros ----------
set "PC=%~1"
set "SHARE=%~2"
if "%PC%"=="" set /p "PC=Nome ou IP do PC da impressora: "
if "%PC%"=="" (
  echo [ERRO] Nenhum PC informado.
  goto :END
)

echo.
echo === 1/4 Testando rede ate %PC% ===
ping -4 -n 2 %PC% >nul
if errorlevel 1 (
  echo [ERRO] %PC% nao responde ao ping. Verifique se o PC esta ligado e na rede.
  goto :END
)
powershell -NoProfile -Command "if ((Test-NetConnection '%PC%' -Port 445 -WarningAction SilentlyContinue).TcpTestSucceeded) {exit 0} else {exit 1}"
if errorlevel 1 (
  echo [ERRO] Porta 445 fechada em %PC%. Verifique o compartilhamento e o firewall do PC da impressora.
  goto :END
)
echo OK - %PC% responde e a porta 445 esta aberta.

echo.
echo === 2/4 Aplicando correcao (pede administrador) ===
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '/fix' -Verb RunAs -Wait"
if errorlevel 1 (
  echo [ERRO] Permissao de administrador negada. Correcao nao aplicada.
  goto :END
)

echo.
echo === 3/4 Compartilhamentos em \\%PC% ===
net view \\%PC%
if errorlevel 1 (
  echo [ERRO] Ainda sem acesso a \\%PC%. Reinicie o PC e rode de novo.
  goto :END
)

if "%SHARE%"=="" set /p "SHARE=Nome do compartilhamento da impressora (veja a lista acima): "
if "%SHARE%"=="" (
  echo Nenhuma impressora informada. Abrindo a pasta para adicionar manualmente.
  start "" explorer "\\%PC%"
  goto :END
)

echo.
echo === 4/4 Adicionando \\%PC%\%SHARE% ===
rundll32 printui.dll,PrintUIEntry /in /n "\\%PC%\%SHARE%"
timeout /t 5 >nul
powershell -NoProfile -Command "if (Get-Printer | Where-Object { $_.Name -like '\\%PC%\%SHARE%' }) {exit 0} else {exit 1}"
if errorlevel 1 (
  echo [AVISO] Nao confirmei a impressora na lista. Confira em Configuracoes ^> Impressoras.
) else (
  echo OK - impressora instalada.
  choice /m "Definir como impressora padrao"
  if not errorlevel 2 rundll32 printui.dll,PrintUIEntry /y /n "\\%PC%\%SHARE%"
)
goto :END

rem ================================================================
:FIX
echo Desligando assinatura SMB obrigatoria e liberando convidado...
powershell -NoProfile -Command "Set-SmbClientConfiguration -RequireSecuritySignature $false -EnableInsecureGuestLogons $true -Force"
echo Configurando RPC de impressao por named pipes...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f >nul
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f >nul
echo Reiniciando spooler...
net stop spooler >nul 2>&1
net start spooler >nul
powershell -NoProfile -Command "Get-SmbClientConfiguration | fl RequireSecuritySignature,EnableInsecureGuestLogons"
timeout /t 3 >nul
exit /b 0

:END
echo.
pause
endlocal
