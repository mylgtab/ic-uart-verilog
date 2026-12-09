# Synthesise uart_top with yowasp-yosys and print the cell statistics
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$yosys = "yowasp-yosys"
$cmd = "read_verilog -sv rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v; hierarchy -top uart_top; flatten; proc; opt; fsm; opt; techmap; opt; stat"
Push-Location $root
try { & $yosys -p $cmd } finally { Pop-Location }
