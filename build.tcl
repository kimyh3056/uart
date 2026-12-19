# =============================================================================
# Script      : build.tcl
# Description : Register uart_core RTL & Testbench and run Synthesis check
# Usage       : vivado -mode batch -source C:/dev/uart/build.tcl
# =============================================================================

open_project C:/dev/uart/uart.xpr

add_files -norecurse [list \
    C:/dev/uart/rtl/uart_baud_gen.v \
    C:/dev/uart/rtl/uart_tx.v \
    C:/dev/uart/rtl/uart_rx.v \
    C:/dev/uart/rtl/uart_core.v \
]

add_files -fileset sim_1 -norecurse [list \
    C:/dev/uart/sim/tb_uart.v \
]

set_property top uart_core [current_fileset]
set_property top tb_uart [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

reset_run synth_1
launch_runs synth_1 -jobs 6
wait_on_run synth_1

puts "=== Synthesis Complete ==="
close_project
