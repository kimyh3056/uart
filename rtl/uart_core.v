// =============================================================================
// Module      : uart_core
// Description : Reusable Universal UART Core IP (8N1, 16x oversampling)
//               Integrates uart_baud_gen, uart_tx, and uart_rx into a single
//               drop-in module for sensor/peripheral communication.
//
// Parameters  : CLK_FREQ  - System clock frequency in Hz (default: 125 MHz)
//               BAUD_RATE - Target baud rate in bps (default: 115200 bps)
//
// Interfaces  :
//   [TX] Assert i_tx_start (1 clk) when o_tx_busy == 0 with i_tx_data valid.
//        o_tx_done pulses HIGH for 1 clk after stop bit completes.
//   [RX] o_rx_done pulses HIGH for 1 clk when valid byte is latched on o_rx_data.
//        o_rx_err pulses HIGH for 1 clk on framing error (invalid stop bit).
// =============================================================================
`timescale 1ns / 1ps

module uart_core #(
    parameter integer CLK_FREQ  = 125_000_000,
    parameter integer BAUD_RATE = 115_200
) (
    input  wire       i_clk,
    input  wire       i_rst_n,

    // TX parallel interface
    input  wire       i_tx_start,
    input  wire [7:0] i_tx_data,
    output wire       o_tx_busy,
    output wire       o_tx_done,

    // RX parallel interface
    output wire [7:0] o_rx_data,
    output wire       o_rx_done,
    output wire       o_rx_err,

    // Serial pins (connect to external sensor / transceiver)
    input  wire       i_rx_serial,
    output wire       o_tx_serial
);

    wire w_tick_16x;

    uart_baud_gen #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_baud_gen (
        .i_clk      (i_clk),
        .i_rst_n    (i_rst_n),
        .o_tick_16x (w_tick_16x)
    );

    uart_tx u_uart_tx (
        .i_clk       (i_clk),
        .i_rst_n     (i_rst_n),
        .i_tick_16x  (w_tick_16x),
        .i_tx_start  (i_tx_start),
        .i_tx_data   (i_tx_data),
        .o_tx_serial (o_tx_serial),
        .o_tx_busy   (o_tx_busy),
        .o_tx_done   (o_tx_done)
    );

    uart_rx u_uart_rx (
        .i_clk       (i_clk),
        .i_rst_n     (i_rst_n),
        .i_tick_16x  (w_tick_16x),
        .i_rx_serial (i_rx_serial),
        .o_rx_data   (o_rx_data),
        .o_rx_done   (o_rx_done),
        .o_rx_err    (o_rx_err)
    );

endmodule
