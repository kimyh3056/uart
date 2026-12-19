// =============================================================================
// Module      : uart_tx
// Description : UART Transmitter (8N1, LSB-first, 16x tick driven)
// =============================================================================
`timescale 1ns / 1ps

module uart_tx (
    input  wire       i_clk,
    input  wire       i_rst_n,
    input  wire       i_tick_16x,
    input  wire       i_tx_start,
    input  wire [7:0] i_tx_data,
    output reg        o_tx_serial,
    output wire       o_tx_busy,
    output reg        o_tx_done
);

    localparam [1:0] ST_IDLE  = 2'd0;
    localparam [1:0] ST_START = 2'd1;
    localparam [1:0] ST_DATA  = 2'd2;
    localparam [1:0] ST_STOP  = 2'd3;

    reg [1:0] r_state;
    reg [3:0] r_tick_cnt;
    reg [2:0] r_bit_idx;
    reg [7:0] r_shift_reg;

    assign o_tx_busy = (r_state != ST_IDLE);

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            r_state     <= ST_IDLE;
            r_tick_cnt  <= 4'd0;
            r_bit_idx   <= 3'd0;
            r_shift_reg <= 8'd0;
            o_tx_serial <= 1'b1;
            o_tx_done   <= 1'b0;
        end else begin
            o_tx_done <= 1'b0;

            case (r_state)
                ST_IDLE: begin
                    o_tx_serial <= 1'b1;
                    r_tick_cnt  <= 4'd0;
                    r_bit_idx   <= 3'd0;
                    if (i_tx_start) begin
                        r_shift_reg <= i_tx_data;
                        o_tx_serial <= 1'b0; // Drive start bit immediately
                        r_state     <= ST_START;
                    end
                end

                ST_START: begin
                    o_tx_serial <= 1'b0;
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd15) begin
                            r_tick_cnt  <= 4'd0;
                            o_tx_serial <= r_shift_reg[0];
                            r_state     <= ST_DATA;
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                ST_DATA: begin
                    o_tx_serial <= r_shift_reg[0];
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd15) begin
                            r_tick_cnt <= 4'd0;
                            if (r_bit_idx == 3'd7) begin
                                r_bit_idx   <= 3'd0;
                                o_tx_serial <= 1'b1; // Drive stop bit
                                r_state     <= ST_STOP;
                            end else begin
                                r_bit_idx   <= r_bit_idx + 1'b1;
                                r_shift_reg <= {1'b0, r_shift_reg[7:1]};
                                o_tx_serial <= r_shift_reg[1];
                            end
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                ST_STOP: begin
                    o_tx_serial <= 1'b1;
                    if (i_tick_16x) begin
                        if (r_tick_cnt == 4'd15) begin
                            r_tick_cnt <= 4'd0;
                            o_tx_done  <= 1'b1;
                            r_state    <= ST_IDLE;
                        end else begin
                            r_tick_cnt <= r_tick_cnt + 1'b1;
                        end
                    end
                end

                default: begin
                    r_state     <= ST_IDLE;
                    o_tx_serial <= 1'b1;
                end
            endcase
        end
    end

endmodule
