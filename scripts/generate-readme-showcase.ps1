param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '..\src\image\readme')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'rich-presence-paths.ps1')
Add-Type -AssemblyName System.Drawing

$richDirectory = Join-Path $PSScriptRoot '..\src\image\rich-presence'
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

function New-RoundedRectanglePath {
    param([System.Drawing.Rectangle]$Rectangle, [int]$Radius)

    $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $diameter = 2 * $Radius
    $path.AddArc($Rectangle.Left, $Rectangle.Top, $diameter, $diameter, 180, 90)
    $path.AddArc(($Rectangle.Right - $diameter), $Rectangle.Top, $diameter, $diameter, 270, 90)
    $path.AddArc(($Rectangle.Right - $diameter), ($Rectangle.Bottom - $diameter), $diameter, $diameter, 0, 90)
    $path.AddArc($Rectangle.Left, ($Rectangle.Bottom - $diameter), $diameter, $diameter, 90, 90)
    $path.CloseFigure()
    return $path
}

function Save-ArtworkGallery {
    param([string]$FileName, [array]$Samples, [int]$Columns = 3)

    $rows = [int][Math]::Ceiling($Samples.Count / $columns)
    $margin = 34
    $gap = 22
    $cardWidth = 364
    $cardHeight = 340
    $artSize = 242
    $width = (2 * $margin) + ($columns * $cardWidth) + (($columns - 1) * $gap)
    $height = (2 * $margin) + ($rows * $cardHeight) + (($rows - 1) * $gap)

    $canvas = [System.Drawing.Rectangle]::new(0, 0, $width, $height)
    $bitmap = [System.Drawing.Bitmap]::new($width, $height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $background = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        $canvas,
        [System.Drawing.ColorTranslator]::FromHtml('#281835'),
        [System.Drawing.ColorTranslator]::FromHtml('#100D1D'),
        [single]36
    )
    $surface = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#1A1328'))
    $border = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#4A365F'), 2)
    $labelColor = [System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#FFF3EC'))
    $labelFont = [System.Drawing.Font]::new('Segoe UI', 35, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $labelFormat = [System.Drawing.StringFormat]::new()
    try {
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $labelFormat.Alignment = [System.Drawing.StringAlignment]::Center
        $labelFormat.LineAlignment = [System.Drawing.StringAlignment]::Center
        $graphics.FillRectangle($background, $canvas)

        for ($index = 0; $index -lt $Samples.Count; $index++) {
            $sample = $Samples[$index]
            $column = $index % $columns
            $row = [int][Math]::Floor($index / $columns)
            $x = $margin + ($column * ($cardWidth + $gap))
            $y = $margin + ($row * ($cardHeight + $gap))
            $card = New-RoundedRectanglePath ([System.Drawing.Rectangle]::new($x, $y, $cardWidth, $cardHeight)) 22
            $assetPath = Join-Path $richDirectory (Get-RichPresenceAssetPath $sample.Key)
            try {
                $graphics.FillPath($surface, $card)
                $graphics.DrawPath($border, $card)
                $art = [System.Drawing.Image]::FromFile($assetPath)
                try {
                    $artX = $x + (($cardWidth - $artSize) / 2)
                    $artBox = [System.Drawing.Rectangle]::new($artX, ($y + 20), $artSize, $artSize)
                    $graphics.DrawImage($art, $artBox, 0, 0, $art.Width, $art.Height, [System.Drawing.GraphicsUnit]::Pixel)
                }
                finally {
                    $art.Dispose()
                }
                $labelBox = [System.Drawing.RectangleF]::new($x, ($y + 266), $cardWidth, 62)
                $graphics.DrawString($sample.Label, $labelFont, $labelColor, $labelBox, $labelFormat)
            }
            finally {
                $card.Dispose()
            }
        }

        $bitmap.Save((Join-Path $OutputDirectory $FileName), [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $labelFormat.Dispose()
        $labelFont.Dispose()
        $labelColor.Dispose()
        $border.Dispose()
        $surface.Dispose()
        $background.Dispose()
        $graphics.Dispose()
        $bitmap.Dispose()
    }
}

Save-ArtworkGallery -FileName 'artwork-gallery.png' -Columns 4 -Samples @(
    @{ Label = 'Filled Text'; Key = 'javascript' }
    @{ Label = 'Outline'; Key = 'javascript-outline' }
    @{ Label = 'Language Logo'; Key = 'javascript-logo' }
    @{ Label = 'Editor Icon'; Key = 'cube_2d_dark' }
    @{ Label = 'Neon Mono'; Key = 'javascript-mono' }
    @{ Label = 'Tech Card'; Key = 'javascript-card' }
    @{ Label = 'Pixel Arcade'; Key = 'javascript-pixel' }
    @{ Label = 'Paper Fold'; Key = 'javascript-paper' }
)

Save-ArtworkGallery -FileName 'editor-gallery.png' -Samples @(
    @{ Label = 'Cursor'; Key = 'typescript-card-cursor' }
    @{ Label = 'VS Code'; Key = 'typescript-card-vscode' }
    @{ Label = 'TaxCode'; Key = 'typescript-card-taxcode' }
)

Write-Output "Generated artwork-gallery.png and editor-gallery.png in $([System.IO.Path]::GetFullPath($OutputDirectory))"
