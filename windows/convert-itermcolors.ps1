<#
.SYNOPSIS
    Convierte un archivo .itermcolors (exportado de iTerm2 en tu Mac, o descargado)
    en un esquema de Windows Terminal y lo guarda en .\schemes\

.EXAMPLE
    .\windows\convert-itermcolors.ps1 '.\Mi Tema.itermcolors'
    .\windows\configure-terminal.ps1 -ColorScheme 'Mi Tema'
#>
param(
    [Parameter(Mandatory)][string]$Path,
    [string]$Name
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
if (-not $Name) { $Name = [IO.Path]::GetFileNameWithoutExtension($Path) }

[xml]$xml = Get-Content -LiteralPath $Path -Raw
$top = $xml.plist.dict
$inv = [Globalization.CultureInfo]::InvariantCulture

function ConvertTo-Hex($dict) {
    $c = @{ r = 0.0; g = 0.0; b = 0.0 }
    $nodes = @($dict.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })
    for ($i = 0; $i -lt $nodes.Count - 1; $i += 2) {
        $k = $nodes[$i].InnerText
        if ($k -notin 'Red Component', 'Green Component', 'Blue Component') { continue }   # p. ej. "Color Space: sRGB"
        $v = [double]::Parse($nodes[$i + 1].InnerText, $inv)
        switch ($k) {
            'Red Component'   { $c.r = $v }
            'Green Component' { $c.g = $v }
            'Blue Component'  { $c.b = $v }
        }
    }
    '#{0:X2}{1:X2}{2:X2}' -f [int][math]::Round($c.r * 255), [int][math]::Round($c.g * 255), [int][math]::Round($c.b * 255)
}

$map = @{
    'Ansi 0 Color' = 'black';  'Ansi 1 Color' = 'red';    'Ansi 2 Color' = 'green';  'Ansi 3 Color' = 'yellow'
    'Ansi 4 Color' = 'blue';   'Ansi 5 Color' = 'purple'; 'Ansi 6 Color' = 'cyan';   'Ansi 7 Color' = 'white'
    'Ansi 8 Color' = 'brightBlack'; 'Ansi 9 Color' = 'brightRed'; 'Ansi 10 Color' = 'brightGreen'; 'Ansi 11 Color' = 'brightYellow'
    'Ansi 12 Color' = 'brightBlue'; 'Ansi 13 Color' = 'brightPurple'; 'Ansi 14 Color' = 'brightCyan'; 'Ansi 15 Color' = 'brightWhite'
    'Background Color' = 'background'; 'Foreground Color' = 'foreground'
    'Cursor Color' = 'cursorColor'; 'Selection Color' = 'selectionBackground'
}

$scheme = [ordered]@{ name = $Name }
$nodes = @($top.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })
for ($i = 0; $i -lt $nodes.Count - 1; $i += 2) {
    $key = $nodes[$i].InnerText
    if ($map.ContainsKey($key)) { $scheme[$map[$key]] = ConvertTo-Hex $nodes[$i + 1] }
}
foreach ($required in 'background', 'foreground', 'black', 'white') {
    if (-not $scheme.Contains($required)) { throw "El archivo no parece un .itermcolors válido (falta $required)." }
}

$out = Join-Path $Root ("schemes\" + ($Name.ToLower() -replace '[^a-z0-9]+', '-') + '.json')
$scheme | ConvertTo-Json | Set-Content -Path $out -Encoding UTF8
Write-Host "[ok] $out" -ForegroundColor Green
Write-Host "Aplícalo con:  pwsh .\windows\configure-terminal.ps1 -ColorScheme '$Name'"
