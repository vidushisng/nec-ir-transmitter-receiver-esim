// Self-checking testbench: sends several ADDR/CMD pairs, then single-bit errors.
`timescale 1ns/1ps
module tb_nec;
    parameter integer T_CLKS    = 32;   // clocks per 562.5 us time unit (scaled down)
    parameter integer CARR_HALF = 1;    // carrier half period in clocks
    parameter integer CARR_TO   = 4;    // receiver envelope hold time

    reg        clk = 0, rst = 1, start = 0, inj_en = 0;
    reg  [7:0] addr = 0, cmd = 0;
    reg  [4:0] inj_idx = 0;
    wire       ir_line, burst, busy;
    wire [7:0] rx_addr, rx_cmd;
    wire       rx_valid, rx_err;

    nec_tx #(.T_CLKS(T_CLKS), .CARR_HALF(CARR_HALF)) u_tx (
        .clk(clk), .rst(rst), .start(start), .addr(addr), .cmd(cmd),
        .inj_en(inj_en), .inj_idx(inj_idx),
        .ir_out(ir_line), .burst(burst), .busy(busy));

    nec_rx #(.T_CLKS(T_CLKS), .CARR_TO(CARR_TO)) u_rx (
        .clk(clk), .rst(rst), .ir_in(ir_line),
        .addr_out(rx_addr), .cmd_out(rx_cmd), .valid(rx_valid), .err(rx_err));

    always #5 clk = ~clk;   // 100 MHz simulation clock

    integer valid_cnt = 0, err_cnt = 0, fails = 0;
    always @(posedge clk) begin
        if (rx_valid) valid_cnt <= valid_cnt + 1;
        if (rx_err)   err_cnt   <= err_cnt + 1;
    end

    // frame length measurement (in time units T)
    time t_start = 0, t_end = 0;
    always @(posedge busy) t_start = $time;
    always @(negedge busy) t_end   = $time;

    task send(input [7:0] a, input [7:0] c, input en, input [4:0] idx);
        integer v0, e0;
        begin
            v0 = valid_cnt; e0 = err_cnt;
            addr = a; cmd = c; inj_en = en; inj_idx = idx;
            @(posedge clk); start <= 1;
            @(posedge clk); start <= 0;
            @(posedge busy);
            @(negedge busy);
            repeat (60) @(posedge clk);
            if (!en) begin
                if (valid_cnt == v0 + 1 && err_cnt == e0 && rx_addr == a && rx_cmd == c)
                    $display("PASS  ADDR=%h CMD=%h received OK, frame = %0d T", a, c, (t_end - t_start) / (10*T_CLKS));
                else begin
                    $display("FAIL  ADDR=%h CMD=%h -> got ADDR=%h CMD=%h (valid +%0d, err +%0d)",
                             a, c, rx_addr, rx_cmd, valid_cnt - v0, err_cnt - e0);
                    fails = fails + 1;
                end
            end else begin
                if (err_cnt == e0 + 1 && valid_cnt == v0)
                    $display("PASS  bit %0d flipped (ADDR=%h CMD=%h) -> error detected", idx, a, c);
                else begin
                    $display("FAIL  bit %0d flipped (ADDR=%h CMD=%h) -> error NOT detected", idx, a, c);
                    fails = fails + 1;
                end
            end
            repeat (40) @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("nec.vcd");
        $dumpvars(0, tb_nec);
        repeat (10) @(posedge clk);
        rst = 0;
        repeat (10) @(posedge clk);

        // normal transfers
        send(8'h59, 8'h16, 0, 0);
        send(8'h00, 8'hAD, 0, 0);
        send(8'hFF, 8'h00, 0, 0);
        send(8'hA5, 8'h3C, 0, 0);
        send(8'h12, 8'h34, 0, 0);

        // single-bit errors (address, inverted address, command, inverted command)
        send(8'h59, 8'h16, 1, 5'd3);
        send(8'h59, 8'h16, 1, 5'd12);
        send(8'h59, 8'h16, 1, 5'd20);
        send(8'h59, 8'h16, 1, 5'd31);

        // good frame again after errors
        send(8'h3C, 8'hC3, 0, 0);

        if (fails == 0) $display("ALL TESTS PASSED");
        else            $display("%0d TEST(S) FAILED", fails);
        $finish;
    end
endmodule
