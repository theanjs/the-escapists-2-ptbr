@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Local, offline preflight. Never changes PowerShell execution policy.
rem Only the verified scripts may be unblocked, after an explicit S/Y answer.
set "TE2_ROOT=%~dp0.."
set "TE2_ACTION=%~1"
if /I "%TE2_ACTION%"=="Install" goto verify
if /I "%TE2_ACTION%"=="Uninstall" goto verify
if /I "%TE2_ACTION%"=="Check" goto verify
echo Acao invalida / Invalid action.
exit /b 1

:verify
powershell.exe -NoLogo -NoProfile -Command ^
  "$ErrorActionPreference='Stop';" ^
  "try {" ^
  "  Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1') -ErrorAction Stop;" ^
  "  $root=(Resolve-Path -LiteralPath $env:TE2_ROOT).Path;" ^
  "  $policy=$null; try { $policy=[string](Get-ExecutionPolicy -ErrorAction Stop) } catch { Write-Host 'Nao foi possivel consultar a politica; a execucao ainda seguira a politica vigente. / Could not read policy; execution will still follow the current policy.' -ForegroundColor Yellow };" ^
  "  if ($policy -in @('AllSigned','Restricted','Undefined')) { throw ('Politica do PowerShell nao permite estes scripts sem assinatura / PowerShell policy does not allow these unsigned scripts: '+$policy+'. Nenhuma politica sera alterada / No policy will be changed.') };" ^
  "  $files=@(@{Name='scripts\Manage-PTBR.ps1'; Script=$true; Hash=@('009373CB1A489232BE647D48979A128C36906EB1E1D06F67351434CB494625C2','C0EBC5CDAC529F7AF4AACF3A67A5F153930CA8B963751F4075A4E0AF0DAE7562')});" ^
  "  if ($env:TE2_ACTION -ne 'Uninstall') {" ^
  "    $files+=@(@{Name='scripts\Build-PTBR.ps1';Script=$true;Hash=@('2C26494B16427E840C36BF1B5DCF66243FB33715A665AF8E28EE2551FC6675D1','7D7CE6603CF3D58FD18DE68BE17D65E978DD0BD61699FB3E9F251E111EE05C14','05DD223E1CC932541A333443183B5E4BAEDB83ED2DD1BFAACBE6C25AAF960F77')},@{Name='translations\PTBR-v7.tsv';Script=$false;Hash=@('1B3BDD38A7FC14ACE975EC6DDE89CB59EEB60ED673F0CE44644C66D500FE47DB','C80BECF023009CC9F7198A8E9FADB21FB956C2540D9A785FD370125FA5B4DB7C')});" ^
  "  };" ^
  "  $marked=@();" ^
  "  foreach ($entry in $files) {" ^
  "    $path=Join-Path $root $entry.Name; $item=Get-Item -LiteralPath $path;" ^
  "    if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw ('Arquivo invalido / Invalid file: '+$entry.Name) };" ^
  "    $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash;" ^
  "    if ($entry.Hash -cnotcontains $hash) { throw ('Hash inesperado. Baixe o ZIP oficial novamente / Integrity check failed. Download the official ZIP again: '+$entry.Name) };" ^
  "    Write-Host ('OK: '+$entry.Name) -ForegroundColor Green;" ^
  "    if ($entry.Script -and (Get-Item -LiteralPath $path -Stream Zone.Identifier -ErrorAction SilentlyContinue)) { $marked+=@(@{Path=$path;Hash=$hash;Name=$entry.Name}) };" ^
  "  };" ^
  "  if ($marked.Count -gt 0) {" ^
  "    Write-Host ''; Write-Host 'O Windows marcou scripts baixados da internet. / Windows marked downloaded scripts.' -ForegroundColor Yellow;" ^
  "    $marked | ForEach-Object { Write-Host ('  '+$_.Path) };" ^
  "    Write-Host 'Hashes conferidos. Isso confirma a integridade, nao a confianca no autor. / Hashes verified; this checks integrity, not publisher trust.';" ^
  "    Write-Host 'Autorize somente se voce revisou o codigo e confia na origem. / Proceed only if you reviewed the code and trust the source.';" ^
  "    Write-Host 'A politica do PowerShell e o antivirus nao serao alterados. / PowerShell policy and antivirus will not be changed.';" ^
  "    $reply=Read-Host 'Desbloquear somente estes scripts / Unblock these scripts only? [S/Y/N]';" ^
  "    if ($reply -notmatch '^[sSyY]$') { Write-Host 'Cancelado: arquivos permanecem bloqueados. / Cancelled: files remain blocked.'; exit 3 };" ^
  "    foreach ($entry in $marked) { if ((Get-FileHash -LiteralPath $entry.Path -Algorithm SHA256).Hash -cne $entry.Hash) { throw 'Arquivo alterado durante a verificacao / File changed during verification.' } };" ^
  "    foreach ($entry in $marked) { Unblock-File -LiteralPath $entry.Path; if (Get-Item -LiteralPath $entry.Path -Stream Zone.Identifier -ErrorAction SilentlyContinue) { throw ('Nao foi possivel desbloquear / Could not unblock: '+$entry.Name) } };" ^
  "    Write-Host 'Scripts verificados e desbloqueados com sua autorizacao. / Verified scripts unblocked with your consent.' -ForegroundColor Green;" ^
  "  };" ^
  "  exit 0;" ^
  "} catch { Write-Host ('ERRO / ERROR: '+$_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "result=%errorlevel%"
if not "%result%"=="0" exit /b %result%
if /I "%TE2_ACTION%"=="Check" exit /b 0

rem A normal -File invocation respects the effective execution policy.
powershell.exe -NoLogo -NoProfile -File "%~dp0Manage-PTBR.ps1" -Action "%TE2_ACTION%"
exit /b %errorlevel%
