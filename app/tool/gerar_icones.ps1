# Gera todos os icones do Tatu a partir de design/icone/tatu-logo.png
# (1024 x 1024, quadrado e opaco). Rodar na raiz do repositorio:
#   powershell -ExecutionPolicy Bypass -File app/tool/gerar_icones.ps1
# O icone pequeno da notificacao (uma cor so) e a parte: drawable/ic_aviso.xml.
Add-Type -AssemblyName System.Drawing
$raiz = (Resolve-Path "$PSScriptRoot/../..").Path
$fonte = [System.Drawing.Image]::FromFile("$raiz/design/icone/tatu-logo.png")

function New-Icone($destino, [int]$lado, [double]$canto = 0, [double]$area = 1, [bool]$opaco = $false) {
  $formato = if ($opaco) { 'Format24bppRgb' } else { 'Format32bppArgb' }
  $b = New-Object System.Drawing.Bitmap($lado, $lado, [System.Drawing.Imaging.PixelFormat]::$formato)
  $g = [System.Drawing.Graphics]::FromImage($b)
  $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
  # Sem isso a borda mistura com transparente.
  $attr = New-Object System.Drawing.Imaging.ImageAttributes
  $attr.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
  $dentro = [int][math]::Round($lado * $area); $m = [int](($lado - $dentro) / 2)
  $menor = New-Object System.Drawing.Bitmap($dentro, $dentro)
  $gm = [System.Drawing.Graphics]::FromImage($menor)
  $gm.InterpolationMode = 'HighQualityBicubic'; $gm.PixelOffsetMode = 'HighQuality'
  $gm.DrawImage($fonte, (New-Object System.Drawing.Rectangle(0, 0, $dentro, $dentro)), 0, 0, $fonte.Width, $fonte.Height, 'Pixel', $attr)
  $gm.Dispose()
  if ($m -gt 0) {
    # Android: so os 72 do meio (de 108) aparecem; a sobra repete a borda.
    for ($y = 0; $y -lt $lado; $y++) {
      for ($x = 0; $x -lt $lado; $x++) {
        $sx = [math]::Min([math]::Max($x - $m, 0), $dentro - 1)
        $sy = [math]::Min([math]::Max($y - $m, 0), $dentro - 1)
        $b.SetPixel($x, $y, $menor.GetPixel($sx, $sy))
      }
    }
  } elseif ($canto -gt 0) {
    $d = [single]($lado * $canto * 2); $w = [single]$lado
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc(0, 0, $d, $d, 180, 90); $p.AddArc($w - $d, 0, $d, $d, 270, 90)
    $p.AddArc($w - $d, $w - $d, $d, $d, 0, 90); $p.AddArc(0, $w - $d, $d, $d, 90, 90); $p.CloseFigure()
    $t = New-Object System.Drawing.TextureBrush($menor)
    $g.FillPath($t, $p); $t.Dispose()
  } else { $g.DrawImageUnscaled($menor, 0, 0) }
  $g.Dispose(); $menor.Dispose()
  $b.Save("$raiz/$destino", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}

$redondo = 0.225
$res = 'app/android/app/src/main/res'
foreach ($d in @(@('mdpi', 48), @('hdpi', 72), @('xhdpi', 96), @('xxhdpi', 144), @('xxxhdpi', 192))) {
  New-Icone "$res/mipmap-$($d[0])/ic_launcher.png" $d[1] $redondo
  New-Icone "$res/mipmap-$($d[0])/ic_launcher_fundo.png" ($d[1] * 9 / 4) 0 (2 / 3) $true
}
$ios = 'app/ios/Runner/Assets.xcassets/AppIcon.appiconset'
Get-ChildItem "$raiz/$ios/*.png" | ForEach-Object {
  $null = $_.Name -match 'Icon-App-([\d.]+)x[\d.]+@(\d)x'
  New-Icone "$ios/$($_.Name)" ([int]([double]$Matches[1] * [int]$Matches[2])) 0 1 $true
}
foreach ($p in 'app', 'painel') {
  New-Icone "$p/web/favicon.png" 64 $redondo
  foreach ($n in 192, 512) {
    New-Icone "$p/web/icons/Icon-$n.png" $n 0 1 $true
    New-Icone "$p/web/icons/Icon-maskable-$n.png" $n 0 1 $true
  }
}
New-Icone 'docs/email/imagens/tatu-logo-96.png' 96 $redondo
# Foto do Tatu nas mensagens (o app recorta em circulo).
New-Item -ItemType Directory -Force "$raiz/app/assets/marca" | Out-Null
New-Icone 'app/assets/marca/tatu.png' 192 0 1 $true
$fonte.Dispose()

# Aviso no navegador do Android: so a forma, branca e sem fundo (as mesmas
# listras de drawable/ic_aviso.xml).
$b = New-Object System.Drawing.Bitmap(96, 96)
$g = [System.Drawing.Graphics]::FromImage($b)
$g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
$g.ScaleTransform(96 / 720, 96 / 720); $g.TranslateTransform(-152, -152)
$g.FillEllipse([System.Drawing.Brushes]::White, 184, 184, 656, 656)
$g.CompositingMode = 'SourceCopy'
function Add-Curva($p, $x0, $y0, $cx, $cy, $x1, $y1) {
  $p.AddBezier([single]$x0, [single]$y0, [single]($x0 + 2 * ($cx - $x0) / 3), [single]($y0 + 2 * ($cy - $y0) / 3),
    [single]($x1 + 2 * ($cx - $x1) / 3), [single]($y1 + 2 * ($cy - $y1) / 3), [single]$x1, [single]$y1)
}
foreach ($l in @(@(313, 300, 345, 397, 345, 367), @(471, 452, 506, 553, 498, 517), @(620, 615, 657, 702, 658, 666), @(763, 770, 795, 850, 826, 811))) {
  $p = New-Object System.Drawing.Drawing2D.GraphicsPath
  Add-Curva $p $l[0] 180 $l[1] 480 $l[2] 860
  Add-Curva $p $l[3] 860 $l[4] 480 $l[5] 180
  $p.CloseFigure(); $g.FillPath([System.Drawing.Brushes]::Transparent, $p)
}
$g.Dispose(); $b.Save("$raiz/app/web/icons/aviso-96.png", [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
