// =============================================================================
// Testbench   : tb_uart
// Description : Verification testbench for reusable uart_core IP
//               1) TX -> RX loopback (corner-case byte patterns)
//               2) Full-duplex simultaneous TX & RX operation
//               3) Back-to-back multi-byte sensor packet reception
//               4) False-start glitch rejection
//               5) Framing error detection (invalid stop bit)
// =============================================================================
`timescale 1ns / 1ps

module tb_uart;

    localparam integer CLK_FREQ      = 125_000_000;
    localparam integer BAUD_RATE     = 115_200;
    localparam integer CLK_PERIOD_NS = 8;    // 125 MHz
    localparam integer BIT_TIME_NS   = 8681; // ~1 / 115200 s

    reg        clk;
    reg        rst_n;
    integer    err_cnt;

    // 125 MHz clock
    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // -------------------------------------------------------------------------
    // DUT: uart_core
    // -------------------------------------------------------------------------
    reg        r_tx_start;
    reg  [7:0] r_tx_data;
    wire       w_tx_busy;
    wire       w_tx_done;
    wire       w_tx_serial;

    reg        r_rx_mux_sel; // 0: loopback (o_tx_serial), 1: external sensor/tb
    reg        r_rx_ext;
    wire       w_rx_serial = r_rx_mux_sel ? r_rx_ext : w_tx_serial;

    wire [7:0] w_rx_data;
    wire       w_rx_done;
    wire       w_rx_err;

    uart_core #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) dut (
        .i_clk       (clk),
        .i_rst_n     (rst_n),
        .i_tx_start  (r_tx_start),
        .i_tx_data   (r_tx_data),
        .o_tx_busy   (w_tx_busy),
        .o_tx_done   (w_tx_done),
        .o_rx_data   (w_rx_data),
        .o_rx_done   (w_rx_done),
        .o_rx_err    (w_rx_err),
        .i_rx_serial (w_rx_serial),
        .o_tx_serial (w_tx_serial)
    );

    // -------------------------------------------------------------------------
    // Helper Tasks
    // -------------------------------------------------------------------------
    task send_and_check_loopback;
        input [7:0] test_byte;
        begin
            @(posedge clk);
            r_tx_data  <= test_byte;
            r_tx_start <= 1'b1;
            @(posedge clk);
            r_tx_start <= 1'b0;

            @(posedge w_rx_done);
            if (w_rx_data !== test_byte || w_rx_err) begin
                $display("[FAIL] Test 1: Expected 0x%02h, got 0x%02h (err=%b)",
                         test_byte, w_rx_data, w_rx_err);
                err_cnt = err_cnt + 1;
            end else begin
                $display("[PASS] Test 1: Loopback 0x%02h OK", test_byte);
            end

            wait (!w_tx_busy);
            repeat (10) @(posedge clk);
        end
    endtask

    // Emulate an external UART sensor sending 1 byte (8N1)
    task ext_send_byte;
        input [7:0] data_byte;
        integer i;
        begin
            r_rx_ext = 1'b0; // Start bit
            #(BIT_TIME_NS);
            for (i = 0; i < 8; i = i + 1) begin
                r_rx_ext = data_byte[i];
                #(BIT_TIME_NS);
            end
            r_rx_ext = 1'b1; // Stop bit
            #(BIT_TIME_NS);
        end
    endtask

    // Capture DUT TX serial line independently (emulates external sensor RX)
    task ext_capture_tx_byte;
        output [7:0] captured;
        integer i;
        begin
            @(negedge w_tx_serial); // Wait for start bit
            #(BIT_TIME_NS / 2);     // Mid start bit
            for (i = 0; i < 8; i = i + 1) begin
                #(BIT_TIME_NS);
                captured[i] = w_tx_serial;
            end
            #(BIT_TIME_NS);         // Mid stop bit
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Verification Sequence
    // -------------------------------------------------------------------------
    reg [7:0] tx_captured;
    reg [7:0] rx_captured;
    reg [7:0] pkt_buf [0:3];
    integer   pkt_idx;

    initial begin
        err_cnt      = 0;
        rst_n        = 1'b0;
        r_tx_start   = 1'b0;
        r_tx_data    = 8'h00;
        r_rx_mux_sel = 1'b0;
        r_rx_ext     = 1'b1;

        repeat (20) @(posedge clk);
        rst_n = 1'b1;
        repeat (20) @(posedge clk);

        $display("============================================================");
        $display("  Starting uart_core IP Verification");
        $display("============================================================");

        // --- TEST 1: TX -> RX Loopback ---
        $display("--- Test 1: TX -> RX Loopback (Corner Cases) ---");
        send_and_check_loopback(8'h55);
        send_and_check_loopback(8'hAA);
        send_and_check_loopback(8'h00);
        send_and_check_loopback(8'hFF);
        send_and_check_loopback(8'h3C);
        send_and_check_loopback(8'hA5);

        // --- TEST 2: Full-Duplex Simultaneous TX & RX ---
        $display("--- Test 2: Full-Duplex Simultaneous TX & RX ---");
        r_rx_mux_sel = 1'b1;
        r_rx_ext     = 1'b1;
        #(BIT_TIME_NS);

        fork
            // TX sends 0xC3 while RX simultaneously receives 0x7E
            begin
                @(posedge clk);
                r_tx_data  <= 8'hC3;
                r_tx_start <= 1'b1;
                @(posedge clk);
                r_tx_start <= 1'b0;
                wait (w_tx_done);
            end
            begin
                ext_capture_tx_byte(tx_captured);
            end
            begin
                ext_send_byte(8'h7E);
            end
            begin
                @(posedge w_rx_done);
                rx_captured = w_rx_data;
            end
        join

        if (tx_captured === 8'hC3 && rx_captured === 8'h7E && !w_rx_err) begin
            $display("[PASS] Test 2: Full-Duplex TX=0x%02h, RX=0x%02h OK",
                     tx_captured, rx_captured);
        end else begin
            $display("[FAIL] Test 2: Full-Duplex TX=0x%02h (exp 0xC3), RX=0x%02h (exp 0x7E)",
                     tx_captured, rx_captured);
            err_cnt = err_cnt + 1;
        end

        // --- TEST 3: Back-to-Back 4-Byte Sensor Packet Reception ---
        $display("--- Test 3: Back-to-Back 4-Byte Sensor Packet RX ---");
        pkt_idx = 0;
        fork
            begin
                ext_send_byte(8'hAA);
                ext_send_byte(8'h55);
                ext_send_byte(8'h12);
                ext_send_byte(8'h34);
            end
            begin
                while (pkt_idx < 4) begin
                    @(posedge w_rx_done);
                    pkt_buf[pkt_idx] = w_rx_data;
                    pkt_idx = pkt_idx + 1;
                end
            end
        join

        if (pkt_buf[0] === 8'hAA && pkt_buf[1] === 8'h55 &&
            pkt_buf[2] === 8'h12 && pkt_buf[3] === 8'h34) begin
            $display("[PASS] Test 3: Back-to-back packet 0x%02h 0x%02h 0x%02h 0x%02h OK",
                     pkt_buf[0], pkt_buf[1], pkt_buf[2], pkt_buf[3]);
        end else begin
            $display("[FAIL] Test 3: Packet mismatch: 0x%02h 0x%02h 0x%02h 0x%02h",
                     pkt_buf[0], pkt_buf[1], pkt_buf[2], pkt_buf[3]);
            err_cnt = err_cnt + 1;
        end

        // --- TEST 4: False Start Glitch Rejection ---
        $display("--- Test 4: False Start Glitch Rejection ---");
        #(BIT_TIME_NS * 2);
        r_rx_ext = 1'b0;
        #(BIT_TIME_NS / 8); // Short 1/8-bit glitch
        r_rx_ext = 1'b1;
        #(BIT_TIME_NS * 12);
        if (w_rx_done || w_rx_err) begin
            $display("[FAIL] Test 4: Glitch falsely triggered RX");
            err_cnt = err_cnt + 1;
        end else begin
            $display("[PASS] Test 4: Short start glitch cleanly rejected");
        end

        // --- TEST 5: Framing Error Detection (Stop Bit = 0) ---
        $display("--- Test 5: Framing Error Detection ---");
        begin : blk_framing_err
            reg err_seen;
            integer b;
            err_seen = 1'b0;
            fork
                begin
                    r_rx_ext = 1'b0; #(BIT_TIME_NS);
                    for (b = 0; b < 8; b = b + 1) begin
                        r_rx_ext = b[0];
                        #(BIT_TIME_NS);
                    end
                    r_rx_ext = 1'b0; // Invalid stop bit
                    #(BIT_TIME_NS);
                    r_rx_ext = 1'b1;
                    #(BIT_TIME_NS * 2);
                end
                begin
                    @(posedge w_rx_err);
                    err_seen = 1'b1;
                end
            join
            if (err_seen) begin
                $display("[PASS] Test 5: Framing error detected as expected");
            end else begin
                $display("[FAIL] Test 5: Framing error NOT detected");
                err_cnt = err_cnt + 1;
            end
        end

        $display("============================================================");
        if (err_cnt == 0) begin
            $display("  ALL TESTS PASSED (0 errors)");
        end else begin
            $display("  TESTS FAILED (%0d errors)", err_cnt);
        end
        $display("============================================================");
        $finish;
    end

endmodule
