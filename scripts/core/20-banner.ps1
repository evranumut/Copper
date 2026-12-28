# =============================================================================
# Copper - CONSOLE BANNER (PURE ASCII / 90 KOLON)
# =============================================================================

function ConvertTo-ConsoleRgb([string]$color) {
    $hex = $color.TrimStart('#')
    return '{0};{1};{2}' -f [Convert]::ToInt32($hex.Substring(0, 2), 16),
        [Convert]::ToInt32($hex.Substring(2, 2), 16),
        [Convert]::ToInt32($hex.Substring(4, 2), 16)
}

function Show-ModernHeader([switch]$Refresh) {
    $Esc = [char]27
    $Reset = "$Esc[0m"
    $Indent = "  "

    $C_Orange = "$Esc[38;5;208m"
    $C_LightO = "$Esc[38;5;214m"
    $C_Green  = "$Esc[32m"
    $C_Gray   = "$Esc[90m"
    $C_White  = "$Esc[97m"

    if ($script:ThemeName -eq 'CopperSlate') {
        $background = ConvertTo-ConsoleRgb $script:Theme.WindowBg
        $accent = ConvertTo-ConsoleRgb $script:Theme.ActiveBtnColor
        $title = ConvertTo-ConsoleRgb $script:Theme.HeaderTitleFg
        $detail = ConvertTo-ConsoleRgb $script:Theme.HeaderDetailFg
        $Reset = "$Esc[0;48;2;${background}m"
        $Indent = "$Reset  "
        $C_Orange = "$Esc[38;2;${accent}m"
        $C_LightO = $C_Orange
        $C_Green = "$Esc[38;2;${title}m"
        $C_Gray = "$Esc[38;2;${detail}m"
        $C_White = $C_Green
        Write-Host "$Reset$Esc[2J$Esc[H" -NoNewline
    } elseif ($Refresh) {
        Write-Host "$Reset$Esc[2J$Esc[H" -NoNewline
    }

    $Top = "\u250C" + ("\u2500" * 88) + "\u2510"
    $Mid = "\u251C" + ("\u2500" * 88) + "\u2524"
    $Bot = "\u2514" + ("\u2500" * 88) + "\u2518"

    Write-Host ""
    Write-Host (Decode-U "${Indent}${C_Orange}${Top}${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}    \u2588\u2588\u2588\u2588\u2588\u2588\u2557   \u2588\u2588\u2588\u2588\u2588\u2588\u2557  \u2588\u2588\u2588\u2588\u2588\u2588\u2557   \u2588\u2588\u2588\u2588\u2588\u2588\u2557   \u2588\u2588\u2588\u2588\u2588\u2588\u2588\u2557  \u2588\u2588\u2588\u2588\u2588\u2588\u2557  ${C_Orange}\u2502${Reset}  ${C_White}v4.0${Reset}                   ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}   \u2588\u2588\u2554\u2550\u2550\u2550\u2550\u255d  \u2588\u2588\u2554\u2550\u2550\u2550\u2588\u2588\u2557 \u2588\u2588\u2554\u2550\u2550\u2588\u2588\u2557  \u2588\u2588\u2554\u2550\u2550\u2588\u2588\u2557  \u2588\u2588\u2554\u2550\u2550\u2550\u2550\u255d  \u2588\u2588\u2554\u2550\u2550\u2588\u2588\u2557 ${C_Orange}\u2502${Reset}  ${C_LightO}Windows 10 / 11${Reset}        ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}   \u2588\u2588\u2551       \u2588\u2588\u2551   \u2588\u2588\u2551 \u2588\u2588\u2588\u2588\u2588\u2588\u2554\u255d  \u2588\u2588\u2588\u2588\u2588\u2588\u2554\u255d  \u2588\u2588\u2588\u2588\u2588\u2557    \u2588\u2588\u2588\u2588\u2588\u2588\u2554\u255d ${C_Orange}\u2502${Reset}  ${C_LightO}PowerShell + WPF${Reset}       ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}   \u2588\u2588\u2551       \u2588\u2588\u2551   \u2588\u2588\u2551 \u2588\u2588\u2554\u2550\u2550\u2550\u255d   \u2588\u2588\u2554\u2550\u2550\u2550\u255d   \u2588\u2588\u2554\u2550\u2550\u255d    \u2588\u2588\u2554\u2550\u2550\u2588\u2588\u2557 ${C_Orange}\u2502${Reset}  ${C_Gray}100% Pure ASCII UI${Reset}     ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}   \u255a\u2588\u2588\u2588\u2588\u2588\u2588\u2557  \u255a\u2588\u2588\u2588\u2588\u2588\u2588\u2554\u255d \u2588\u2588\u2551       \u2588\u2588\u2551       \u2588\u2588\u2588\u2588\u2588\u2588\u2588\u2557  \u2588\u2588\u2551  \u2588\u2588\u2551 ${C_Orange}\u2502${Reset}  ${C_Gray}Runspace Threading${Reset}     ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}${C_LightO}    \u255a\u2550\u2550\u2550\u2550\u2550\u255d   \u255a\u2550\u2550\u2550\u2550\u2550\u255d  \u255a\u2550\u255d       \u255a\u2550\u255d       \u255a\u2550\u2550\u2550\u2550\u2550\u2550\u255d  \u255a\u2550\u255d  \u255a\u2550\u255d ${C_Orange}\u2502${Reset}  ${C_Gray}by Umut Evran${Reset}          ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}\u2502${Reset}    ${C_Gray}Post-Install & Script Automation Engine                                             ${C_Orange}\u2502${Reset}")
    Write-Host (Decode-U "${Indent}${C_Orange}${Mid}${Reset}")
    Write-Host (Decode-U ("${Indent}${C_Orange}\u2502${Reset}   ${C_Green}\u26A1${Reset} ${C_White}Copper Haz\u0131r${Reset}${C_Gray}  |  ${Reset}${C_White}Pure ASCII UI${Reset}${C_Gray}  |  ${Reset}${C_White}Runspace Threading Aktif${Reset}" + (" " * 25) + "${C_Orange}\u2502${Reset}"))
    Write-Host (Decode-U "${Indent}${C_Orange}${Bot}${Reset}")
    Write-Host ""
    try { $Host.UI.RawUI.WindowTitle = "Copper" } catch {}
}
Show-ModernHeader
