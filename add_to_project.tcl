# =============================================================================
# Script      : add_to_project.tcl
# Description : Run inside an already-open Vivado GUI Tcl Console for uart.xpr
# Usage       : source C:/dev/uart/add_to_project.tcl
# =============================================================================

# Add core UART RTL sources
add_files -norecurse [list \
    C:/dev/uart/rtl/uart_baud_gen.v \
    C:/dev/uart/rtl/uart_tx.v \
    C:/dev/uart/rtl/uart_rx.v \
    C:/dev/uart/rtl/uart_core.v \
]

# Add Simulation testbench
add_files -fileset sim_1 -norecurse [list \
    C:/dev/uart/sim/tb_uart.v \
]

# Set top modules
set_property top uart_core [current_fileset]
set_property top tb_uart [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "=== uart_core RTL and Testbench added to uart.xpr ==="
