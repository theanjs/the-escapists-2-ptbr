#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Install','Uninstall')][string]$Action = 'Install',
    [string]$GameDirectory = '',
    [switch]$ConfirmPath
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$base = 'B28F9D5C8BED671236A0BAE751C5188A2FB9389408F62D82E391B4E3D16F7354'
$currentVersion = '52241F38430F1246705457A40255A4EFD6B34B1C7BF6B18215D343474786CF0B'
$known = @(
    'ECD4DBB3D7AC72776F7D1A6DAC42F09635C9DC00DD87CBAF3BBE4DC235B39C3F',
    '9F26E967C8949006B310E23C49054FF2FA8EFEEBD3F8EED37DE7A88E374BEDBF',
    'B56A5002773FAB3AA3A8FB05A3A663FB2A315C8E449A2C64A03D5499B44B8D59',
    '1EDAD4328F380CD6BC301A13F9C9A8760946D25E7B0AFA264E9F1A59126D549B',
    '7EEB7A8AC3B92B03E6E16D8F5D1241AA193C805EE9F7F7455FC38924D4793732',
    '4701E2919A1AECC2FEA256706C11FB1F201016D1A00793023F10F533D198CE1B',
    $currentVersion
)

function Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Assert-GameClosed {
    if (Get-Process -Name TheEscapists2 -ErrorAction SilentlyContinue) {
        throw 'Feche o jogo antes de continuar. / Close the game before continuing.'
    }
}
function Is-GameDirectory([string]$Path) {
    return ($Path -and (Test-Path -LiteralPath (Join-Path $Path 'TheEscapists2_Data\resources.assets') -PathType Leaf))
}
function Get-GameDirectories {
    $steam = @()
    $reg = Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['SteamPath']) { $steam += [string]$reg.SteamPath }
    $reg = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['InstallPath']) { $steam += [string]$reg.InstallPath }
    if (${env:ProgramFiles(x86)}) { $steam += (Join-Path ${env:ProgramFiles(x86)} 'Steam') }
    if ($env:ProgramFiles) { $steam += (Join-Path $env:ProgramFiles 'Steam') }
    $libraries = @($steam)
    foreach ($s in ($steam | Select-Object -Unique)) {
        if (!$s -or !(Test-Path -LiteralPath $s -PathType Container)) { continue }
        $vdf = Join-Path $s 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf -PathType Leaf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '(?m)^\s*"path"\s*"([^"\r\n]+)"')) {
                $libraries += $m.Groups[1].Value.Replace('\\','\')
            }
        }
    }
    $found = @()
    foreach ($lib in ($libraries | Select-Object -Unique)) {
        if (!$lib -or !(Test-Path -LiteralPath $lib -PathType Container)) { continue }
        $common = Join-Path $lib 'steamapps\common'
        $candidate = Join-Path $common 'The Escapists 2'
        if (Is-GameDirectory $candidate) { $found += (Resolve-Path -LiteralPath $candidate).Path }
        $manifest = Join-Path $lib 'steamapps\appmanifest_641990.acf'
        if (Test-Path -LiteralPath $manifest -PathType Leaf) {
            $m = [regex]::Match([IO.File]::ReadAllText($manifest),'(?m)^\s*"installdir"\s*"([^"\r\n]+)"')
            if ($m.Success) {
                $candidate = Join-Path $common $m.Groups[1].Value
                if (Is-GameDirectory $candidate) { $found += (Resolve-Path -LiteralPath $candidate).Path }
            }
        }
    }
    $found | Select-Object -Unique
}

$temp = $null; $rollback = $null
try {
    Write-Host "The Escapists 2 - PT-BR v7 / $Action" -ForegroundColor Cyan
    if (!$GameDirectory) {
        $found = @(Get-GameDirectories)
        if ($found.Count -eq 1) { $GameDirectory = $found[0] }
        else {
            if ($found.Count -gt 1) { Write-Host ('Pastas encontradas / Found: ' + ($found -join '; ')) }
            $GameDirectory = (Read-Host 'Cole a pasta do jogo / Paste the game folder').Trim().Trim('"')
        }
    }
    if (!(Is-GameDirectory $GameDirectory)) { throw 'Pasta invalida / Invalid game folder.' }
    $GameDirectory = (Resolve-Path -LiteralPath $GameDirectory).Path
    $asset = Join-Path $GameDirectory 'TheEscapists2_Data\resources.assets'
    $backup = $asset + '.ptbr-prototipo.bak'
    if (!(Test-Path -LiteralPath $asset -PathType Leaf)) { throw 'Arquivo do jogo ausente / Game asset missing.' }
    $hasBackup = Test-Path -LiteralPath $backup -PathType Leaf
    if ((Test-Path -LiteralPath $backup) -and !$hasBackup) { throw 'Conflito no caminho do backup / Backup path conflict.' }
    $hash = Hash $asset
    if ($hasBackup -and (Hash $backup) -cne $base) { throw 'Backup nao verificado / Backup hash mismatch.' }
    if ($hash -cne $base -and $known -cnotcontains $hash) { throw 'Versao desconhecida. Verifique a integridade dos arquivos na Steam. / Unsupported game version; verify game files in Steam.' }
    if ($hash -cne $base -and !$hasBackup) { throw 'Backup original ausente. Verifique os arquivos na Steam. / Original backup missing; verify game files in Steam.' }
    if ($Action -eq 'Install' -and $hash -ceq $currentVersion) { Write-Host 'V7 ja instalada / Already installed.' -ForegroundColor Green; exit 0 }
    if ($Action -eq 'Uninstall' -and $hash -ceq $base) { Write-Host 'Arquivo original ja presente / Already original.' -ForegroundColor Green; exit 0 }
    Assert-GameClosed
    Write-Host "Pasta / Folder: $GameDirectory"
    Write-Host 'Somente resources.assets sera alterado. / Only resources.assets will be changed.'
    if (!$ConfirmPath) {
        $reply = Read-Host 'Continuar / Continue? [S/Y/N]'
        if ($reply -notmatch '^[sSyY]$') { Write-Host 'Cancelado / Cancelled.'; exit 0 }
    }
    $id = [Guid]::NewGuid().ToString('N')
    $temp = $asset + '.ptbr-update-' + $id + '.tmp'
    $targetHash = $base
    if ($Action -eq 'Install') {
        $source = $asset
        if ($hasBackup) { $source = $backup }
        Write-Host 'Gerando a traducao localmente; aguarde alguns minutos. / Building the patch locally; please wait a few minutes.'
        & (Join-Path $PSScriptRoot 'Build-PTBR.ps1') -Action Build -SourceAsset $source -OutputPath $temp
        $targetHash = $currentVersion
    } else {
        [IO.File]::Copy($backup,$temp,$false)
    }
    if ((Hash $temp) -cne $targetHash) { throw 'Hash da saida inesperado / Output hash mismatch.' }
    Assert-GameClosed
    if ((Hash $asset) -cne $hash) { throw 'Arquivo do jogo mudou durante a operacao / Game asset changed during operation.' }
    if ($hasBackup -and (Hash $backup) -cne $base) { throw 'Backup mudou durante a operacao / Backup changed during operation.' }
    if (!$hasBackup -and (Test-Path -LiteralPath $backup)) { throw 'Backup apareceu durante a operacao / Backup appeared during operation.' }
    if ($hasBackup) { $rollback = $asset + '.ptbr-prev-' + $id + '.tmp'; $destinationBackup = $rollback }
    else { $destinationBackup = $backup }
    [IO.File]::Replace($temp,$asset,$destinationBackup)
    if ((Hash $asset) -cne $targetHash -or (Hash $backup) -cne $base) { throw 'Falha na verificacao final. Preserve as copias e nao abra o jogo. / Final check failed. Keep backups and do not launch the game.' }
    if ($rollback -and (Test-Path -LiteralPath $rollback -PathType Leaf)) { Remove-Item -LiteralPath $rollback -Force }
    if ($Action -eq 'Install') { Write-Host 'V7 instalada! Abra o jogo e selecione English. / V7 installed! Launch the game and select English.' -ForegroundColor Green }
    else { Write-Host 'Original restaurado e backup preservado. / Original restored and backup preserved.' -ForegroundColor Green }
    exit 0
} catch {
    Write-Host ('ERRO / ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    if ($rollback -and (Test-Path -LiteralPath $rollback -PathType Leaf)) { Write-Host "Copia de emergencia / Recovery copy: $rollback" }
    exit 1
} finally {
    if ($temp -and (Test-Path -LiteralPath $temp -PathType Leaf)) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
}
