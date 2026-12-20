$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath($PSScriptRoot)
$listener = $null
foreach ($port in 4173..4183) {
    try {
        $candidate = New-Object System.Net.HttpListener
        $candidate.Prefixes.Add("http://localhost:${port}/")
        $candidate.Start()
        $listener = $candidate
        break
    } catch {
        if ($candidate) { $candidate.Close() }
    }
}
if (-not $listener) {
    Write-Host 'Could not start the local preview on ports 4173–4183.'
    exit 1
}
$types = @{
    '.html' = 'text/html; charset=utf-8'
    '.css' = 'text/css; charset=utf-8'
    '.js' = 'text/javascript; charset=utf-8'
    '.png' = 'image/png'
    '.jpg' = 'image/jpeg'
    '.jpeg' = 'image/jpeg'
    '.svg' = 'image/svg+xml'
    '.ico' = 'image/x-icon'
    '.woff2' = 'font/woff2'
    '.webp' = 'image/webp'
    '.json' = 'application/json'
    '.mp3' = 'audio/mpeg'
    '.wav' = 'audio/wav'
    '.m4a' = 'audio/mp4'
    '.ogg' = 'audio/ogg'
}
try {
    Write-Host "Aphrodate preview is running at http://localhost:${port}/"
    Write-Host 'Close this window or press Ctrl+C to stop the preview.'
    Start-Process "http://localhost:${port}/"
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        try {
            $relative = [Uri]::UnescapeDataString($context.Request.Url.AbsolutePath).TrimStart('/')
            if (-not $relative) { $relative = 'index.html' }
            $file = [System.IO.Path]::GetFullPath((Join-Path $root $relative))
            $prefix = $root.TrimEnd('\') + '\'
            if (-not $file.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or -not [System.IO.File]::Exists($file)) {
                $context.Response.StatusCode = 404
            } else {
                $extension = [System.IO.Path]::GetExtension($file).ToLowerInvariant()
                $context.Response.ContentType = $types[$extension]
                if (-not $context.Response.ContentType) { $context.Response.ContentType = 'application/octet-stream' }
                $bytes = [System.IO.File]::ReadAllBytes($file)
                $context.Response.ContentLength64 = $bytes.Length
                $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
        } catch {
            try { $context.Response.StatusCode = 500 } catch {}
        } finally {
            $context.Response.Close()
        }
    }
} finally {
    $listener.Close()
}
