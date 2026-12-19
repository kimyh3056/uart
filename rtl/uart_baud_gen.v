// =============================================================================
// Module      : uart_baud_gen
// Description : 16x oversampling baud rate tick generator
//               Default: 125 MHz -> 115200 bps (16x = 1,843,200 Hz)
//               Divisor = round(125_000_000 / 1_843_200) = 68 (error: -0.27%)
// =============================================================================
`timescale 1ns / 1ps

module uart_baud_gen #(
    parameter integer CLK_FREQ  = 125_000_000,
    parameter integer BAUD_RATE = 115_200
) (
    input  wire i_clk,
    input  wire i_rst_n,
    output reg  o_tick_16x
);

    localparam integer OVERSAMPLE = 16;
    localparam integer BAUD_DIV   = (CLK_FREQ + (BAUD_RATE * OVERSAMPLE / 2)) / (BAUD_RATE * OVERSAMPLE);
    localparam integer CNT_WIDTH  = (BAUD_DIV > 1) ? $clog2(BAUD_DIV) : 1;

    reg [CNT_WIDTH-1:0] r_cnt;

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            r_cnt      <= {CNT_WIDTH{1'b0}};
            o_tick_16x <= 1'b0;
        end else begin
            if (r_cnt == BAUD_DIV - 1) begin
                r_cnt      <= {CNT_WIDTH{1'b0}};
                o_tick_16x <= 1'b1;
            end else begin
                r_cnt      <= r_cnt + 1'b1;
                o_tick_16x <= 1'b0;
            end
        end
    end

endmodule
