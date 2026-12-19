// =============================================================================
// Module      : uart_rx
// Description : UART Receiver (8N1, LSB-first, 16x oversampling)
//               - 2-FF input synchronizer for metastability protection
//               - Mid-bit start verification (false start glitch rejection)
//               - Framing error detection on stop bit
// =============================================================================
`timescale 1ns / 1ps

module uart_rx (
    input  wire       i_clk,
    input  wire       i_rst_n,
    input  wire       i_tick_16x,
    input  wire       i_rx_serial,
    output reg  [7:0] o_rx_data,
    output reg        o_rx_done,
    output reg        o_rx_err
);

    localparam [1:0] ST_IDLE  = 2'd0;
    localparam [1:0] ST_START = 2'd1;
    localparam [1:0] ST_DATA  = 2'd2;
    localparam [1:0] ST_STOP  = 2'd3;

    // 2-FF synchronizer
    reg r_rx_sync1;
    reg r_rx_sync2;

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            r_rx_sync1 <= 1'b1;
            r_rx_sync2 <= 1'b1;
        end else begin
            r_rx_sync1 <= i_rx_serial;
            r_rx_sync2 <= r_rx_sync1;
        end
    end

    reg [1:0] r_state;
    reg [3:0] r_tick_cnt;
    reg [2:0] r_bit_idx;
    reg [7:0] r_shift_reg;

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            r_state     <= ST_IDLE;
            r_tick_cnt  <= 4'd0;
            r_bit_idx   <= 3'd0;
            r_shift_reg <= 8'd0;
            o_rx_data   <= 8'd0;
            o_rx_done   <= 1'b0;
            o_rx_err    <= 1'b0;
        end else begin
            o_rx_done <= 1'b0;
            o_rx_err  <= 1'b0;

            case (r_state)
                ST_IDLE: begin
                    r_tick_cnt <= 4'd0;
                    r_bit_idx  <= 3'd0;
                    if (r_rx_sync2 == 1'b0) begin
                        r_state <= ST_START;
                    end
                end

                ST_START: begin
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd7) begin
                            if (r_rx_sync2 == 1'b0) begin
                                r_tick_cnt <= 4'd0;
                                r_state    <= ST_DATA;
                            end else begin
                                // False start (glitch)
                                r_tick_cnt <= 4'd0;
                                r_state    <= ST_IDLE;
                            end
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                ST_DATA: begin
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd15) begin
                            r_tick_cnt  <= 4'd0;
                            r_shift_reg <= {r_rx_sync2, r_shift_reg[7:1]};
                            if (r_bit_idx == 3'd7) begin
                                r_bit_idx <= 3'd0;
                                r_state   <= ST_STOP;
                            end else begin
                                r_bit_idx <= r_bit_idx + 1'b1;
                            end
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                ST_STOP: begin
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd15) begin
                            r_tick_cnt <= 4'd0;
                            r_state    <= ST_IDLE;
                            if (r_rx_sync2 == 1'b1) begin
                                o_rx_data <= r_shift_reg;
                                o_rx_done <= 1'b1;
                            end else begin
                                o_rx_err  <= 1'b1;
                            end
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                default: begin
                    r_state <= ST_IDLE;
                end
            endcase
        end
    end

endmodule
