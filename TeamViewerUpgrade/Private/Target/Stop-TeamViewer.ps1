function Stop-TeamViewer {
    # Stops the TeamViewer service and any TeamViewer processes
    Stop-Service -Name 'TeamViewer*' -Force -ErrorAction SilentlyContinue
    Get-Process -Name 'TeamViewer*', 'tv_w32', 'tv_x64' -ErrorAction SilentlyContinue |
        Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}
