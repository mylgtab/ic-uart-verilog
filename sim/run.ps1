# Build and run the UART loopback testbench
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
iverilog -g2012 -o "$root\sim\uart.vvp" "$root\rtl\uart_tx.v" "$root\rtl\uart_rx.v" "$root\rtl\uart_top.v" "$root\tb\tb_uart.v"
vvp "$root\sim\uart.vvp"
