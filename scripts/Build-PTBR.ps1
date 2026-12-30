#Requires -Version 5.1
<#
Compilador local de traducao nao oficial. Nao baixa nem executa softwares
de terceiros, nao altera DLLs, nao desbloqueia DLCs e nao distribui arquivos do jogo.

Preview (padrao): valida e monta a alteracao em memoria, sem gravar nada.
Build: grava uma copia de teste em OutputPath, sem tocar no jogo.


#>
[CmdletBinding()]
param(
    [ValidateSet('Preview','Build')]
    [string]$Action = 'Preview',
    [string]$GameDirectory = '',
    [string]$OutputPath = '',
    [string]$SourceAsset = '',
    [string]$TranslationPath = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
if (!$TranslationPath) { $TranslationPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'translations\PTBR-v7.tsv' }
$ExpectedOriginalHash = 'B28F9D5C8BED671236A0BAE751C5188A2FB9389408F62D82E391B4E3D16F7354'
$GameAsset = if ($GameDirectory) { Join-Path $GameDirectory 'TheEscapists2_Data\resources.assets' } else { $null }

$Utf8 = New-Object System.Text.UTF8Encoding($false, $true)
$TableOrder=@('Localization','LocalizationSteam','LocalizationEditor','LocalizationItems','LocalizationTutorial','LocalizationQuests','LocalizationSpeech_Transport_Train','LocalizationSpeech_Transport_Plane','LocalizationSpeech_Transport_Boat','LocalizationSpeech_POW','LocalizationSpeech_Gulag','LocalizationSpeech_Dictatorship','LocalizationSpeech_OilRig','LocalizationSpeech_Tutorial','LocalizationSpeech_CenterPerks','LocalizationSpeech_DLC03','LocalizationSpeech_DLC05','LocalizationSpeech_WildWest','Localization_DLC06','LocalizationSpeech','Localization_DLC05','Localization_DLC02','LocalizationSpeech_DLC02','LocalizationSpeech_Cutscenes','LocalizationSpeech_DLC04','LocalizationSpeech_Area17','LocalizationSpeech_Space','Localization_DLC03','LocalizationSpeech_DLC06','Localization_DLC04','LocalizationSpeech_GDC_CenterPerks')

function Get-Sha256([byte[]]$Bytes, [int]$Offset=0, [int]$Length=-1) {
    if ($Length -eq -1) { $Length = $Bytes.Length - $Offset }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($Bytes,$Offset,$Length)).Replace('-','') }
    finally { $sha.Dispose() }
}

function Get-BE32([byte[]]$Bytes,[int]$Offset) {
    [byte[]]$tmp = $Bytes[$Offset..($Offset+3)]
    [Array]::Reverse($tmp)
    return [BitConverter]::ToUInt32($tmp,0)
}

function Set-BE32([byte[]]$Bytes,[int]$Offset,[uint32]$Value) {
    [byte[]]$tmp=[BitConverter]::GetBytes($Value)
    [Array]::Reverse($tmp)
    [Array]::Copy($tmp,0,$Bytes,$Offset,4)
}

function Set-LE32([byte[]]$Bytes,[int]$Offset,[uint32]$Value) {
    [Array]::Copy([BitConverter]::GetBytes($Value),0,$Bytes,$Offset,4)
}

function Align-Up([long]$Value,[int]$Alignment) {
    return [long]([Math]::Ceiling($Value / [double]$Alignment) * $Alignment)
}

function Read-SerializedInfo([byte[]]$Bytes) {
    if ($Bytes.Length -lt 20) { throw 'Arquivo muito pequeno.' }
    $metadataSize = Get-BE32 $Bytes 0
    $fileSize = Get-BE32 $Bytes 4
    $version = Get-BE32 $Bytes 8
    $dataOffset = Get-BE32 $Bytes 12
    if ($version -ne 17 -or $Bytes[16] -ne 0 -or $fileSize -ne $Bytes.Length -or $dataOffset -lt 20 -or $dataOffset -ge $fileSize -or $metadataSize -gt $dataOffset) {
        throw 'Formato Unity inesperado. Nenhum arquivo foi alterado.'
    }
    $ms = [IO.MemoryStream]::new($Bytes,$false)
    $r = [IO.BinaryReader]::new($ms)
    try {
        $ms.Position=20
        $unity=''
        while (($c=$r.ReadByte()) -ne 0) {
            $unity += [char]$c
            if ($unity.Length -gt 60) { throw 'Versao Unity invalida.' }
        }
        if ($unity -ne '5.5.0p4') { throw "Versao Unity nao suportada: $unity" }
        $platform=$r.ReadInt32()
        $tree=$r.ReadByte()
        $nt=$r.ReadInt32()
        if ($platform -ne 5 -or $tree -ne 0 -or $nt -lt 1 -or $nt -gt 10000) { throw 'Metadados de plataforma/tipos diferentes do esperado.' }
        $types=[Collections.Generic.List[int]]::new()
        for ($i=0;$i -lt $nt;$i++) {
            $class=$r.ReadInt32()
            $null=$r.ReadByte()
            $null=$r.ReadInt16()
            if ($class -eq 114) { $ms.Position+=16 }
            $ms.Position+=16
            if ($ms.Position -ge $dataOffset) { throw 'Tabela de tipos invalida.' }
            $types.Add($class)
        }
        $count=$r.ReadInt32()
        if ($count -lt 1 -or $count -gt 100000) { throw 'Contagem de objetos invalida.' }
        $objects=[Collections.Generic.List[object]]::new()
        for ($i=0;$i -lt $count;$i++) {
            $ms.Position=Align-Up $ms.Position 4
            if ($ms.Position+20 -gt $dataOffset) { throw 'Tabela de objetos ultrapassa os metadados.' }
            $id=$r.ReadInt64()
            $offsetPosition=[int]$ms.Position
            $offset=$r.ReadUInt32()
            $size=$r.ReadUInt32()
            $typeIndex=$r.ReadInt32()
            if ($typeIndex -lt 0 -or $typeIndex -ge $nt -or ([long]$dataOffset+$offset+$size) -gt $Bytes.Length) { throw 'Objeto Unity fora dos limites.' }
            $objects.Add([pscustomobject]@{
                Id=$id; Offset=[long]$offset; Size=[long]$size; Class=$types[$typeIndex]; Meta=$offsetPosition
            })
        }
        return [pscustomobject]@{Unity=$unity;DataOffset=[int]$dataOffset;Objects=$objects;Count=$count}
    }
    finally { $r.Dispose(); $ms.Dispose() }
}

function Find-Localization([byte[]]$Bytes,$Info,[string]$Table='Localization') {
    $found=[Collections.Generic.List[object]]::new()
    foreach ($obj in $Info.Objects) {
        if ($obj.Class -ne 49 -or $obj.Size -lt 8) { continue }
        $start=[int]($Info.DataOffset+$obj.Offset)
        $nameLength=[BitConverter]::ToInt32($Bytes,$start)
        if ($nameLength -ne $Table.Length) { continue }
        $name=$Utf8.GetString($Bytes,$start+4,$nameLength)
        if ($name -cne $Table) { continue }
        $scriptLengthOffset=[int]($start+(Align-Up (4+$nameLength) 4))
        $scriptLength=[BitConverter]::ToInt32($Bytes,$scriptLengthOffset)
        $scriptStart=$scriptLengthOffset+4
        $scriptEnd=[long]$scriptStart+$scriptLength
        $objectEnd=[long]$start+$obj.Size
        if ($scriptLength -le 0 -or $scriptEnd -gt $objectEnd) { throw 'TextAsset com tamanho invalido.' }
        $paddedEnd=Align-Up $scriptEnd 4
        if ($paddedEnd -gt $objectEnd) { throw 'Alinhamento invalido no TextAsset.' }
        $found.Add([pscustomobject]@{
            Object=$obj; Start=$start; End=[int]$objectEnd; ScriptStart=$scriptStart;
            ScriptLengthOffset=$scriptLengthOffset; ScriptLength=$scriptLength; PaddedEnd=[int]$paddedEnd;
            Text=$Utf8.GetString($Bytes,$scriptStart,$scriptLength)
        })
    }
    if ($found.Count -ne 1) { throw "Esperava exatamente uma tabela $Table; foram encontradas $($found.Count)." }
    return $found[0]
}

# Dicionario editavel: apenas chaves e a nossa traducao, sem reproduzir o texto
# original. O hash completo do jogo e validado antes de usar este dicionario.
function Read-TranslationMap([string]$Path) {
    $tables=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $section=''
    foreach ($line in [IO.File]::ReadAllLines($Path,$Utf8)) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#')) { continue }
        if ($line.StartsWith('@')) {
            $section=$line.Substring(1).Trim()
            if ($section -notin $TableOrder -or $tables.ContainsKey($section)) { throw "Secao invalida: $section" }
            $tables.Add($section,[Collections.Generic.List[object]]::new())
            continue
        }
        if (!$section) { throw 'Traducao antes de uma secao de tabela.' }
        $parts=$line.Split(@([char]9),2)
        if ($parts.Length -ne 2 -or !$parts[0] -or !$parts[1] -or $parts[1].Contains("`t")) { throw "Linha de traducao invalida: $line" }
        $key=$parts[0]; $occurrence=0
        if ($key -match '^(.*)#([1-9][0-9]*)$') { $key=$Matches[1]; $occurrence=[int]$Matches[2] }
        if ($key.StartsWith('!')) { $key=$key.Substring(1) } else { $key='Text.'+$key }
        $tables[$section].Add([pscustomobject]@{Key=$key;Occurrence=$occurrence;Translation=$parts[1];Used=0})
    }
    if ($tables.Count -ne $TableOrder.Count) { throw 'O dicionario nao contem todas as tabelas esperadas.' }
    return ,$tables
}

function Get-FormatTokens([string]$Value) {
    # Verifica variaveis, botoes, icones, marcadores numericos, escapes e percentuais.
    $tokens=[regex]::Matches($Value,'\[(?:IN|TICON)=[^\]\r\n]+\]|\$[A-Za-z_][A-Za-z0-9_]*|\\[nrt]|\{[0-9]+[^}]*\}|%')
    return (($tokens | ForEach-Object Value) -join [char]0)
}

function Edit-Text([string]$Text,[object[]]$Map,[switch]$Quiet) {
    if (!$Text.StartsWith("Text ID`tEnglish`t",[StringComparison]::Ordinal)) { throw 'Cabecalho TSV inesperado.' }
    $byKey=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $seen=[Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
    foreach ($m in $Map) {
        $m.Used=0
        if (!$byKey.ContainsKey($m.Key)) { $byKey.Add($m.Key,[Collections.Generic.List[object]]::new()) }
        if (@($byKey[$m.Key] | Where-Object { $_.Occurrence -eq $m.Occurrence -or $_.Occurrence -eq 0 -or $m.Occurrence -eq 0 }).Count) { throw "Mapeamento duplicado: $($m.Key)" }
        $byKey[$m.Key].Add($m)
    }
    $sb=[Text.StringBuilder]::new($Text.Length+4096)
    $cursor=0; $matched=0; $changed=0
    $rows=[regex]::Matches($Text,'(?m)^(?<key>[^\t\r\n]+)\t(?<value>[^\t\r\n]*)(?=\t|\r?$)')
    foreach ($row in $rows) {
        $key=$row.Groups['key'].Value.TrimEnd()
        $field=$row.Groups['value']
        if (!$byKey.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($field.Value)) { continue }
        if (!$seen.ContainsKey($key)) { $seen.Add($key,0) }
        $seen[$key]++
        $entry=@($byKey[$key] | Where-Object { $_.Occurrence -eq 0 -or $_.Occurrence -eq $seen[$key] })
        if ($entry.Count -eq 0) { continue }
        if ($entry.Count -ne 1) { throw "Selecao ambigua: $key" }
        $entry=$entry[0]
        $old=$field.Value
        $stripped=$old.TrimEnd()
        $tail=$old.Substring($stripped.Length)
        $body=$stripped.TrimStart()
        $head=$stripped.Substring(0,$stripped.Length-$body.Length)
        $quoted=$body.StartsWith('"') -and $body.EndsWith('"')
        if ($body.StartsWith('"') -xor $body.EndsWith('"')) { throw "Campo TSV com aspas incompletas: $key" }
        if ($quoted) { $body=$body.Substring(1,$body.Length-2) }
        $translation=$entry.Translation
        if ((Get-FormatTokens $body) -cne (Get-FormatTokens $translation)) { throw "Variavel, icone ou quebra de linha divergente: $key" }
        if ($translation.Contains('"') -or $translation.Contains("`r") -or $translation.Contains("`n")) { throw "Traducao contem delimitador TSV: $key" }
        if ($quoted) { $replacement=$head+'"'+$translation+'"'+$tail } else { $replacement=$head+$translation+$tail }
        $null=$sb.Append($Text,$cursor,$field.Index-$cursor)
        $null=$sb.Append($replacement)
        $cursor=$field.Index+$field.Length
        $entry.Used++; $matched++
        if ($replacement -cne $old) { $changed++ }
    }
    $null=$sb.Append($Text,$cursor,$Text.Length-$cursor)
    $unused=@($Map | Where-Object { $_.Used -eq 0 })
    if ($unused.Count) { throw ('Chaves nao encontradas: '+(($unused | ForEach-Object { $_.Key+'#'+$_.Occurrence }) -join ', ')) }
    if (!$Quiet) { Write-Host ("  {0} campos conferidos; {1} efetivamente alterados." -f $matched,$changed) }
    return [pscustomobject]@{Text=$sb.ToString();Matched=$matched;Changed=$changed}
}

function Edit-AssetTable([byte[]]$Original,[string]$Table,[object[]]$Map,[switch]$Quiet) {
    $info=Read-SerializedInfo $Original
    $loc=Find-Localization $Original $info $Table
    if (!$Quiet) { Write-Host "`nTabela $Table" }
    $edited=Edit-Text $loc.Text $Map -Quiet:$Quiet
    $text=$edited.Text
    [byte[]]$script=$Utf8.GetBytes($text)
    # A UTF-8 precisa ser reversivel: nao perder bytes de outras linguas.
    [byte[]]$oldScript=$Utf8.GetBytes($loc.Text)
    if ((Get-Sha256 $oldScript) -ne (Get-Sha256 $Original $loc.ScriptStart $loc.ScriptLength)) { throw 'UTF-8 original nao e reversivel.' }
    if ([regex]::Matches($text,"`t").Count -ne [regex]::Matches($loc.Text,"`t").Count -or [regex]::Matches($text,"`n").Count -ne [regex]::Matches($loc.Text,"`n").Count) {
        throw 'O numero de delimitadores TSV foi alterado.'
    }
    $oldSize=$loc.Object.Size
    $prefix=$loc.ScriptStart-$loc.Start
    $suffix=$loc.End-$loc.PaddedEnd
    $newScriptAligned=Align-Up $script.Length 4
    $newSize=$prefix+$newScriptAligned+$suffix
    $shift=Align-Up ($newSize-$oldSize) 8
    $extraPadding=$shift-($newSize-$oldSize)
    $newLength=[long]$Original.Length+$shift
    if ($newLength -gt [int]::MaxValue -or $newLength -lt $info.DataOffset -or $extraPadding -lt 0) { throw 'Tamanho de saida invalido.' }
    [byte[]]$result=New-Object byte[] ([int]$newLength)
    [Array]::Copy($Original,0,$result,0,$loc.ScriptStart)
    Set-LE32 $result $loc.ScriptLengthOffset ([uint32]$script.Length)
    [Array]::Copy($script,0,$result,$loc.ScriptStart,$script.Length)
    [Array]::Copy($Original,$loc.PaddedEnd,$result,($loc.ScriptStart+$newScriptAligned),$suffix)
    # Preserva o restante do arquivo byte por byte e mantem o alinhamento dos objetos seguintes.
    [Array]::Copy($Original,$loc.End,$result,($loc.End+$shift),($Original.Length-$loc.End))
    Set-BE32 $result 4 ([uint32]$newLength)
    foreach ($o in $info.Objects) {
        if ($o.Id -eq $loc.Object.Id) { Set-LE32 $result ($o.Meta+4) ([uint32]$newSize); continue }
        if ($o.Offset -ge ($loc.Object.Offset+$oldSize)) { Set-LE32 $result $o.Meta ([uint32]($o.Offset+$shift)); continue }
        if (($o.Offset+$o.Size) -gt $loc.Object.Offset -and $o.Offset -lt ($loc.Object.Offset+$oldSize)) { throw 'Outro objeto sobrepoe a localizacao.' }
    }

    # Reabre o resultado com o parser; verifica offset, classe, ID e tamanho de TODOS os objetos.
    $after=Read-SerializedInfo $result
    $afterLoc=Find-Localization $result $after $Table
    if ($after.Count -ne $info.Count -or $afterLoc.Object.Id -ne $loc.Object.Id -or $afterLoc.Text -cne $text -or $afterLoc.Object.Size -ne $newSize) { throw 'Releitura do resultado falhou.' }
    for ($i=0;$i -lt $info.Count;$i++) {
        $a=$info.Objects[$i]; $b=$after.Objects[$i]
        if ($a.Id -ne $b.Id -or $a.Class -ne $b.Class) { throw 'Identidade dos objetos modificada.' }
        if ($a.Id -eq $loc.Object.Id) { continue }
        $expectedOffset=$a.Offset
        if ($a.Offset -ge ($loc.Object.Offset+$oldSize)) { $expectedOffset+=$shift }
        if ($b.Offset -ne $expectedOffset -or $a.Size -ne $b.Size) { throw 'Objeto nao relacionado foi modificado.' }
    }
    # Compara as duas regioes de dados que nao pertencem ao TextAsset.
    $beforeData=$loc.Start-$info.DataOffset
    if ((Get-Sha256 $Original $info.DataOffset $beforeData) -ne (Get-Sha256 $result $info.DataOffset $beforeData)) { throw 'Dados anteriores ao TextAsset foram alterados.' }
    $tail=$Original.Length-$loc.End
    if ((Get-Sha256 $Original $loc.End $tail) -ne (Get-Sha256 $result ($loc.End+$shift) $tail)) { throw 'Dados posteriores ao TextAsset foram alterados.' }
    if (!$Quiet) {
        Write-Host "`nVALIDACAO OK" -ForegroundColor Green
        Write-Host ("Unity {0}; {1} objetos verificados; {2} campos alterados." -f $info.Unity,$info.Count,$edited.Changed)
        Write-Host ("Origem SHA-256:  {0}" -f (Get-Sha256 $Original))
        Write-Host ("Resultado SHA-256: {0}" -f (Get-Sha256 $result))
        Write-Host "Tamanho da tabela: $($loc.ScriptLength) -> $($script.Length) bytes"
    }
    return ,$result
}

function New-PatchedAsset([byte[]]$Original,[switch]$Quiet) {
    if ((Get-Sha256 $Original) -cne $ExpectedOriginalHash) {
        throw 'Use o arquivo original Steam verificado. Nenhum arquivo sera alterado.'
    }
    $tables=Read-TranslationMap $TranslationPath
    $info=Read-SerializedInfo $Original
    $edits=[Collections.Generic.List[object]]::new()
    $byId=[Collections.Generic.Dictionary[long,object]]::new()
    $num=0; $matched=0; $changed=0
    foreach ($table in $TableOrder) {
        $num+=$tables[$table].Count
        $loc=Find-Localization $Original $info $table
        if (!$Quiet) { Write-Host "Tabela $table" }
        $edited=Edit-Text $loc.Text ($tables[$table].ToArray()) -Quiet:$Quiet
        $text=$edited.Text
        [byte[]]$script=$Utf8.GetBytes($text)
        [byte[]]$oldScript=$Utf8.GetBytes($loc.Text)
        if ((Get-Sha256 $oldScript) -cne (Get-Sha256 $Original $loc.ScriptStart $loc.ScriptLength)) { throw "UTF-8 nao reversivel: $table" }
        if ([regex]::Matches($text,([string][char]9)).Count -ne [regex]::Matches($loc.Text,([string][char]9)).Count -or [regex]::Matches($text,([string][char]10)).Count -ne [regex]::Matches($loc.Text,([string][char]10)).Count) { throw "Delimitadores alterados: $table" }
        $prefix=$loc.ScriptStart-$loc.Start
        $suffix=$loc.End-$loc.PaddedEnd
        $newAligned=Align-Up $script.Length 4
        $newSize=$prefix+$newAligned+$suffix
        $shift=Align-Up ($newSize-$loc.Object.Size) 8
        if ($shift-($newSize-$loc.Object.Size) -lt 0) { throw "Alinhamento invalido: $table" }
        $e=[pscustomobject]@{Table=$table; Loc=$loc; Script=$script; Text=$text; NewAligned=$newAligned; NewSize=$newSize; Shift=$shift; Suffix=$suffix; BeforeShift=0}
        $edits.Add($e); $byId.Add([long]$loc.Object.Id,$e)
        $matched+=$edited.Matched; $changed+=$edited.Changed
    }
    $ordered=@($edits|Sort-Object {$_.Loc.Start})
    $totalShift=[long]0; $lastEnd=$info.DataOffset
    foreach ($e in $ordered) {
        if ($e.Loc.Start -lt $lastEnd) { throw 'TextAssets sobrepostos.' }
        $e.BeforeShift=$totalShift
        $totalShift+=$e.Shift; $lastEnd=$e.Loc.End
    }
    $newLength=[long]$Original.Length+$totalShift
    if ($newLength -gt [int]::MaxValue -or $newLength -lt $info.DataOffset) { throw 'Tamanho de saida invalido.' }
    [byte[]]$result=New-Object byte[] ([int]$newLength)
    $cursor=0; $delta=[long]0
    foreach ($e in $ordered) {
        $l=$e.Loc
        [Array]::Copy($Original,$cursor,$result,($cursor+$delta),($l.ScriptStart-$cursor))
        Set-LE32 $result ([int]($l.ScriptLengthOffset+$delta)) ([uint32]$e.Script.Length)
        [Array]::Copy($e.Script,0,$result,($l.ScriptStart+$delta),$e.Script.Length)
        [Array]::Copy($Original,$l.PaddedEnd,$result,($l.ScriptStart+$delta+$e.NewAligned),$e.Suffix)
        $cursor=$l.End; $delta+=$e.Shift
    }
    [Array]::Copy($Original,$cursor,$result,($cursor+$delta),($Original.Length-$cursor))
    Set-BE32 $result 4 ([uint32]$newLength)
    $sortedObjects=@($info.Objects|Sort-Object Offset)
    $delta=[long]0; $j=0
    foreach ($o in $sortedObjects) {
        $absolute=$info.DataOffset+$o.Offset
        while ($j -lt $ordered.Count -and $ordered[$j].Loc.End -le $absolute) {
            $delta+=$ordered[$j].Shift; $j++
        }
        if ($o.Offset+$delta -lt 0) { throw 'Offset negativo.' }
        Set-LE32 $result $o.Meta ([uint32]($o.Offset+$delta))
        if ($byId.ContainsKey([long]$o.Id)) {
            $e=$byId[[long]$o.Id]
            if ($e.BeforeShift -ne $delta -or $absolute -ne $e.Loc.Start) { throw 'Offset do TextAsset inesperado.' }
            Set-LE32 $result ($o.Meta+4) ([uint32]$e.NewSize)
        } elseif ($j -lt $ordered.Count -and $absolute+$o.Size -gt $ordered[$j].Loc.Start -and $absolute -lt $ordered[$j].Loc.End) { throw 'Objeto sobreposto.' }
    }
    $after=Read-SerializedInfo $result
    if ($after.Count -ne $info.Count -or $after.DataOffset -ne $info.DataOffset) { throw 'Metadados modificados.' }
    $afterById=[Collections.Generic.Dictionary[long,object]]::new()
    foreach($o in $after.Objects){$afterById.Add([long]$o.Id,$o)}
    $delta=[long]0;$j=0
    foreach($o in $sortedObjects){
        $absolute=$info.DataOffset+$o.Offset
        while($j -lt $ordered.Count -and $ordered[$j].Loc.End -le $absolute){$delta+=$ordered[$j].Shift;$j++}
        $b=$afterById[[long]$o.Id]
        $size=$o.Size
        if($byId.ContainsKey([long]$o.Id)){$size=$byId[[long]$o.Id].NewSize}
        if($b.Id -ne $o.Id -or $b.Class -ne $o.Class -or $b.Size -ne $size -or $b.Offset -ne $o.Offset+$delta){throw 'Objeto nao corresponde ao esperado.'}
    }
    # Hashes de todas as regioes que nao foram autorizadas a mudar.
    $cursor=$info.DataOffset;$delta=[long]0
    foreach($e in $ordered){
        $l=$e.Loc
        $len=$l.Start-$cursor
        if((Get-Sha256 $Original $cursor $len) -cne (Get-Sha256 $result ($cursor+$delta) $len)){throw 'Dados nao relacionados modificados.'}
        $r=Find-Localization $result $after $e.Table
        if($r.Text -cne $e.Text -or $r.Object.Id -ne $l.Object.Id -or $r.Object.Size -ne $e.NewSize){throw "Releitura falhou: $($e.Table)"}
        if((Get-Sha256 $Original $l.PaddedEnd $e.Suffix) -cne (Get-Sha256 $result ($l.ScriptStart+$delta+$e.NewAligned) $e.Suffix)){throw 'Sufixo do TextAsset alterado.'}
        $cursor=$l.End;$delta+=$e.Shift
    }
    $len=$Original.Length-$cursor
    if((Get-Sha256 $Original $cursor $len) -cne (Get-Sha256 $result ($cursor+$delta) $len)){throw 'Dados finais nao relacionados modificados.'}
    if (!$Quiet) {
        Write-Host "VALIDACAO OK: Unity $($info.Unity); $($info.Count) objetos; $($tables.Count) tabelas; $matched campos conferidos; $changed campos alterados; $num entradas no dicionario."
        Write-Host ("SHA-256 FINAL v7: {0}" -f (Get-Sha256 $result))
    }
    return ,$result
}




if (!$SourceAsset) {
    if (!$GameAsset) { throw 'Informe -SourceAsset ou -GameDirectory.' }
    $SourceAsset = $GameAsset
}
if (!(Test-Path -LiteralPath $SourceAsset -PathType Leaf)) { throw 'Arquivo original nao encontrado.' }
[byte[]]$source = [IO.File]::ReadAllBytes($SourceAsset)
[byte[]]$patched = New-PatchedAsset $source
if ($Action -eq 'Build') {
    if ([string]::IsNullOrWhiteSpace($OutputPath)) { throw 'Informe -OutputPath.' }
    $full = [IO.Path]::GetFullPath($OutputPath)
    if (Test-Path -LiteralPath $full) { throw 'A saida deve ser um arquivo novo.' }
    [IO.File]::WriteAllBytes($full, $patched)
    if ((Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash -cne (Get-Sha256 $patched)) { throw 'Copia nao conferiu.' }
    Write-Host "Copia local de teste criada: $full" -ForegroundColor Green
}
