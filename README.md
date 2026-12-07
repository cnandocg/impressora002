# Impressora compartilhada não conecta no Windows 11 (24H2+)

Correção para quando o Windows 11 24H2 ou mais novo não consegue acessar uma pasta ou impressora compartilhada **sem senha** (acesso de convidado) em outro PC da rede.

Sintomas comuns:

- `O Windows não pode acessar \\PC` com código **0x80070035** (caminho da rede não encontrado)
- **"Erro estendido"** ao abrir `\\PC`
- **"O Windows não pôde se conectar à impressora"** ao instalar a impressora

## Como executar

1. Abra o **Prompt de Comando como administrador** na máquina que não conecta (Iniciar → digite `cmd` → botão direito → *Executar como administrador*).
2. Cole os comandos da seção abaixo, um por vez, e tecle Enter.
3. Na sessão do usuário que vai imprimir, abra o Explorer, digite `\\NOME-DO-PC` na barra de endereço e dê dois cliques na impressora.

> Troque `NOME-DO-PC` pelo nome ou IP do computador onde a impressora está instalada.

## Comandos

### 1. Desligar a assinatura SMB obrigatória e liberar o acesso de convidado

```bat
powershell -NoProfile -Command "Set-SmbClientConfiguration -RequireSecuritySignature $false -EnableInsecureGuestLogons $true -Force"
```

- `RequireSecuritySignature $false`: o Windows 11 24H2+ exige assinatura SMB, e uma sessão de convidado não consegue assinar. Desligar isso remove o erro 0x80070035.
- `EnableInsecureGuestLogons $true`: permite abrir compartilhamentos sem usuário e senha.
- `-Force`: aplica sem pedir confirmação.

### 2. Fazer a impressão usar RPC por named pipes

```bat
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f
```

O Windows 11 conecta impressoras compartilhadas por RPC sobre TCP, que exige usuário autenticado. Com convidado a instalação falha.

- `RpcUseNamedPipeProtocol = 1`: volta a usar named pipes (SMB) para conectar à impressora.
- `RpcProtocols = 7`: permite todos os protocolos RPC (TCP + named pipes).
- `/f`: sobrescreve sem perguntar.

### 3. Reiniciar o spooler de impressão

```bat
net stop spooler
net start spooler
```

Reinicia o serviço de impressão para ele carregar a nova configuração.

## Diagnóstico (opcional, antes de corrigir)

Estes comandos só leem informações e não mudam nada.

```bat
ping -4 -n 2 NOME-DO-PC
powershell -NoProfile -Command "Test-NetConnection NOME-DO-PC -Port 445 | fl RemoteAddress,TcpTestSucceeded"
powershell -NoProfile -Command "Get-SmbClientConfiguration | fl RequireSecuritySignature,EnableInsecureGuestLogons"
reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC"
```

| Resultado | Significado |
| --- | --- |
| Ping falha ou `TcpTestSucceeded : False` | Problema de rede ou firewall no PC da impressora (esta correção não resolve) |
| `RequireSecuritySignature : True` | Precisa do comando 1 |
| `EnableInsecureGuestLogons : False` | Precisa do comando 1 |
| `reg query` diz que não encontrou a chave | Precisa do comando 2 |

## Script automático

O arquivo `conectar-impressora-rede.bat` faz tudo de uma vez: testa a rede, aplica a correção (pede administrador), lista os compartilhamentos e adiciona a impressora.

Dê dois cliques nele **na sessão do usuário que vai imprimir**, ou rode passando o PC e a impressora:

```bat
conectar-impressora-rede.bat NOME-DO-PC NOME-DA-IMPRESSORA
```

## Como desfazer

Para voltar ao padrão do Windows 11, rode como administrador:

```bat
powershell -NoProfile -Command "Set-SmbClientConfiguration -RequireSecuritySignature $true -EnableInsecureGuestLogons $false -Force"
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /f
net stop spooler & net start spooler
```

## Aviso de segurança

Com essa correção a máquina passa a aceitar compartilhamentos sem assinatura e sem senha, o que facilita ataques de um equipamento malicioso na mesma rede. Use apenas em rede local confiável. A alternativa mais segura é criar um usuário com senha no PC da impressora e conectar com ele.
