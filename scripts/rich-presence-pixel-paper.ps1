# Five-by-seven glyphs use one bit per pixel and a slash between rows.
$arcadeGlyphs = @{
    'A' = '01110/11011/10001/11111/11011/11011/11011'
    'B' = '11110/11011/11011/11110/11011/11011/11110'
    'C' = '01111/11000/11000/11000/11000/11000/01111'
    'D' = '11110/11011/11011/11011/11011/11011/11110'
    'E' = '11111/11000/11000/11110/11000/11000/11111'
    'F' = '11111/11000/11000/11110/11000/11000/11000'
    'G' = '01111/11000/11000/11011/11011/11011/01111'
    'H' = '11011/11011/11011/11111/11011/11011/11011'
    'I' = '11111/00100/00100/00100/00100/00100/11111'
    'J' = '00111/00011/00011/00011/11011/11011/01110'
    'K' = '11011/11011/11110/11100/11110/11011/11011'
    'L' = '11000/11000/11000/11000/11000/11000/11111'
    'M' = '10001/11011/11111/10101/10001/10001/10001'
    'N' = '11001/11001/11101/10101/10111/10011/10011'
    'O' = '01110/11011/11011/11011/11011/11011/01110'
    'P' = '11110/11011/11011/11110/11000/11000/11000'
    'Q' = '01110/11011/11011/11011/11011/01110/00011'
    'R' = '11110/11011/11011/11110/11100/11010/11011'
    'S' = '01111/11000/11000/01110/00011/00011/11110'
    'T' = '11111/00100/00100/00100/00100/00100/00100'
    'U' = '11011/11011/11011/11011/11011/11011/01110'
    'V' = '11011/11011/11011/11011/11011/01010/00100'
    'W' = '10001/10001/10001/10101/11111/11011/10001'
    'X' = '11011/11011/01010/00100/01010/11011/11011'
    'Y' = '11011/11011/01010/00100/00100/00100/00100'
    'Z' = '11111/00011/00010/00100/01000/11000/11111'
    '+' = '00000/00100/00100/11111/00100/00100/00000'
    '#' = '01010/01010/11111/01010/11111/01010/01010'
    '-' = '00000/00000/00000/11111/00000/00000/00000'
}

function Mix-ArtworkColor {
    param([System.Drawing.Color]$Start, [System.Drawing.Color]$End, [double]$Amount)
    return [System.Drawing.Color]::FromArgb(
        [int]($Start.R + ($End.R - $Start.R) * $Amount),
        [int]($Start.G + ($End.G - $Start.G) * $Amount),
        [int]($Start.B + ($End.B - $Start.B) * $Amount)
    )
}

function Fill-SteppedSquare {
    param(
        [System.Drawing.Graphics]$Graphics,
        [System.Drawing.Brush]$Brush,
        [int]$X, [int]$Y, [int]$Size, [int]$Step
    )

    $Graphics.FillRectangle($Brush, ($X + 2 * $Step), $Y, ($Size - 4 * $Step), $Size)
    $Graphics.FillRectangle($Brush, ($X + $Step), ($Y + $Step), ($Size - 2 * $Step), ($Size - 2 * $Step))
    $Graphics.FillRectangle($Brush, $X, ($Y + 2 * $Step), $Size, ($Size - 4 * $Step))
}

function Draw-ArcadeText {
    param(
        [System.Drawing.Graphics]$Graphics,
        [string]$Text,
        [System.Drawing.Brush]$Fill,
        [System.Drawing.Brush]$Shadow
    )

    $columns = 6 * $Text.Length - 1
    $unit = [int][Math]::Min(24, [Math]::Floor(392 / $columns))
    $left = [int][Math]::Floor((512 - $columns * $unit) / 2)
    $top = [int][Math]::Floor((488 - 7 * $unit) / 2)
    $letters = [System.Drawing.Drawing2D.GraphicsPath]::new()
    try {
        foreach ($character in $Text.ToUpperInvariant().ToCharArray()) {
            $glyph = $arcadeGlyphs[[string]$character]
            if (-not $glyph) { throw "Pixel Arcade glyph is missing for '$character'." }
            $rows = $glyph.Split('/')
            for ($row = 0; $row -lt $rows.Count; $row++) {
                for ($column = 0; $column -lt $rows[$row].Length; $column++) {
                    if ($rows[$row][$column] -eq '1') {
                        $pixel = [System.Drawing.Rectangle]::new(($left + $column * $unit), ($top + $row * $unit), $unit, $unit)
                        $letters.AddRectangle($pixel)
                    }
                }
            }
            $left += 6 * $unit
        }

        $state = $Graphics.Save()
        try {
            $Graphics.TranslateTransform(6, 10)
            $Graphics.FillPath($Shadow, $letters)
        }
        finally { $Graphics.Restore($state) }
        $Graphics.FillPath($Fill, $letters)
    }
    finally { $letters.Dispose() }
}

function New-PixelArcadeAsset {
    param([string]$Name, [string]$Text, [string]$Color, [string]$Editor)

    $canvas = New-Canvas
    $graphics = $canvas.Graphics
    $accent = [System.Drawing.ColorTranslator]::FromHtml($Color)
    $dark = [System.Drawing.ColorTranslator]::FromHtml('#151125')
    $screen = [System.Drawing.ColorTranslator]::FromHtml('#24213D')
    $frame = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent ([System.Drawing.Color]::LavenderBlush) 0.32))
    $shade = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent $dark 0.58))
    $panel = [System.Drawing.SolidBrush]::new($screen)
    $ink = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent ([System.Drawing.Color]::FloralWhite) 0.72))
    $badge = [System.Drawing.SolidBrush]::new($dark)
    $scanline = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#2D294B'))

    try {
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
        $graphics.Clear($dark)
        Fill-SteppedSquare $graphics $shade 24 34 464 12
        Fill-SteppedSquare $graphics $frame 24 24 464 12
        Fill-SteppedSquare $graphics $panel 40 40 432 10
        for ($y = 66; $y -le 446; $y += 12) {
            $graphics.DrawLine($scanline, 58, $y, 453, $y)
        }
        $graphics.FillRectangle($frame, 68, 76, 16, 16)
        $graphics.FillRectangle($shade, 92, 76, 16, 16)
        $graphics.FillRectangle($shade, 116, 76, 16, 16)
        $graphics.FillRectangle($frame, 68, 404, 50, 12)
        $graphics.FillRectangle($shade, 126, 404, 24, 12)
        Draw-ArcadeText -Graphics $graphics -Text $Text -Fill $ink -Shadow $shade
        if ($Editor) {
            Fill-SteppedSquare $graphics $frame 374 374 116 8
            Fill-SteppedSquare $graphics $badge 382 382 100 6
            Draw-EmbeddedEditorGlyph -Graphics $graphics -Editor $Editor -InsetBadge
        }
    }
    finally {
        foreach ($resource in $scanline, $badge, $ink, $panel, $shade, $frame) { $resource.Dispose() }
    }

    $suffix = if ($Editor) { "-pixel-$Editor" } else { '-pixel' }
    Save-Canvas -Canvas $canvas -Name "$Name$suffix"
}

function New-PaperFoldAsset {
    param([string]$Name, [string]$Text, [string]$Color, [string]$Editor)

    $canvas = New-Canvas
    $graphics = $canvas.Graphics
    $accent = [System.Drawing.ColorTranslator]::FromHtml($Color)
    $navy = [System.Drawing.ColorTranslator]::FromHtml('#182239')
    $cream = [System.Drawing.ColorTranslator]::FromHtml('#FFF9EC')
    $surface = Mix-ArtworkColor $accent ([System.Drawing.Color]::Lavender) 0.38
    $paper = [System.Drawing.SolidBrush]::new($cream)
    $shadow = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $surface $navy 0.23))
    $fold = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent $cream 0.65))
    $rule = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent $cream 0.64))
    $ink = [System.Drawing.SolidBrush]::new((Mix-ArtworkColor $accent $navy 0.78))
    $badge = [System.Drawing.SolidBrush]::new($navy)
    $points = [System.Drawing.Point[]]@(
        [System.Drawing.Point]::new(64, 42), [System.Drawing.Point]::new(350, 42),
        [System.Drawing.Point]::new(446, 138), [System.Drawing.Point]::new(446, 460),
        [System.Drawing.Point]::new(64, 460)
    )
    $corner = [System.Drawing.Point[]]@($points[1], [System.Drawing.Point]::new(350, 138), $points[2])
    $crease = [System.Drawing.Point[]]@($corner[1], $corner[2], [System.Drawing.Point]::new(350, 147))
    $format = [System.Drawing.StringFormat]::new()
    $format.Alignment = [System.Drawing.StringAlignment]::Center
    $format.LineAlignment = [System.Drawing.StringAlignment]::Center
    $format.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
    $size = Get-FittedFontSize -Graphics $graphics -Text $Text -Family $fontFamily -Style $fontStyle -MaxWidth 340 -MaxHeight 216 -Maximum 190
    $font = [System.Drawing.Font]::new($fontFamily, $size, $fontStyle, [System.Drawing.GraphicsUnit]::Pixel)

    try {
        $graphics.Clear($surface)
        $state = $graphics.Save()
        try {
            $graphics.TranslateTransform(13, 15)
            $graphics.FillPolygon($shadow, $points)
        }
        finally { $graphics.Restore($state) }
        $graphics.FillPolygon($paper, $points)
        $graphics.FillPolygon($rule, $crease)
        $graphics.FillPolygon($fold, $corner)
        $graphics.FillRectangle($rule, 96, 352, 110, 11)
        $graphics.FillRectangle($rule, 96, 375, 68, 11)
        $graphics.DrawString($Text, $font, $ink, [System.Drawing.RectangleF]::new(76, 128, 358, 218), $format)
        if ($Editor) {
            $graphics.FillEllipse($paper, 373, 373, 118, 118)
            $graphics.FillEllipse($badge, 380, 380, 104, 104)
            Draw-EmbeddedEditorGlyph -Graphics $graphics -Editor $Editor -InsetBadge
        }
    }
    finally {
        foreach ($resource in $font, $format, $badge, $ink, $rule, $fold, $shadow, $paper) { $resource.Dispose() }
    }

    $suffix = if ($Editor) { "-paper-$Editor" } else { '-paper' }
    Save-Canvas -Canvas $canvas -Name "$Name$suffix"
}
