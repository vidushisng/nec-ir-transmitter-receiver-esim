// NEC infrared receiver
// Detects the burst envelope of the (modulated) input, measures the gap after
// each burst, decodes bits (short gap = 0, long gap = 1), rebuilds the 32-bit
// frame and checks that the second copies are the inverse of the first.
// T_CLKS  = clock cycles per time unit T (must match the transmitter)
// CARR_TO = envelope hold time in clocks; must be longer than the carrier
//           half period and much shorter than T_CLKS
`timescale 1ns/1ps
module nec_rx #(
    parameter integer T_CLKS  = 32,
    parameter integer CARR_TO = 4
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       ir_in,
    output reg  [7:0] addr_out,
    output reg  [7:0] cmd_out,
    output reg        valid,     // 1-clock pulse: good frame received
    output reg        err        // 1-clock pulse: bad frame (check failed or timing error)
);
    // thresholds in clock cycles
    localparam [31:0] LEAD_MIN = 12*T_CLKS;  // leader burst nominal 16T
    localparam [31:0] LGAP_MIN = 5*T_CLKS;   // leader gap nominal 8T
    localparam [31:0] LGAP_MAX = 12*T_CLKS;
    localparam [31:0] BIT_THR  = 2*T_CLKS;   // gap >= 2T means 1 (nominal 1T / 3T)
    localparam [31:0] BGAP_MAX = 5*T_CLKS;

    // envelope detector: any edge on ir_in (re)starts a hold timer
    reg        ir_prev, env, env_prev;
    reg [15:0] eto;
    always @(posedge clk) begin
        if (rst) begin
            ir_prev  <= 1'b0;
            eto      <= 16'd0;
            env      <= 1'b0;
            env_prev <= 1'b0;
        end else begin
            ir_prev  <= ir_in;
            if (ir_in != ir_prev) eto <= CARR_TO;
            else if (eto != 16'd0) eto <= eto - 16'd1;
            env_prev <= env;
            env      <= (eto != 16'd0);
        end
    end
    wire rise = env & ~env_prev;    // burst starts
    wire fall = ~env & env_prev;    // burst ends

    localparam [2:0] IDLE = 3'd0, L_BURST = 3'd1, L_GAP = 3'd2,
                     B_BURST = 3'd3, B_GAP = 3'd4, S_BURST = 3'd5;

    reg [2:0]  st;
    reg [31:0] cnt;
    reg [31:0] sh;
    reg [5:0]  nbits;

    always @(posedge clk) begin
        valid <= 1'b0;
        err   <= 1'b0;
        if (rst) begin
            st       <= IDLE;
            cnt      <= 32'd0;
            sh       <= 32'd0;
            nbits    <= 6'd0;
            addr_out <= 8'd0;
            cmd_out  <= 8'd0;
        end else begin
            case (st)
                IDLE: if (rise) begin cnt <= 32'd0; st <= L_BURST; end

                L_BURST: begin
                    if (fall) begin
                        if (cnt >= LEAD_MIN) begin cnt <= 32'd0; st <= L_GAP; end
                        else st <= IDLE;
                    end else cnt <= cnt + 32'd1;
                end

                L_GAP: begin
                    if (rise) begin
                        if (cnt >= LGAP_MIN) begin cnt <= 32'd0; nbits <= 6'd0; st <= B_BURST; end
                        else st <= IDLE;
                    end else if (cnt > LGAP_MAX) begin
                        st  <= IDLE;
                        err <= 1'b1;
                    end else cnt <= cnt + 32'd1;
                end

                B_BURST: if (fall) begin cnt <= 32'd0; st <= B_GAP; end

                B_GAP: begin
                    if (rise) begin
                        sh  <= {(cnt >= BIT_THR), sh[31:1]};   // LSB first
                        cnt <= 32'd0;
                        if (nbits == 6'd31) st <= S_BURST;      // next burst is the stop burst
                        else begin nbits <= nbits + 6'd1; st <= B_BURST; end
                    end else if (cnt > BGAP_MAX) begin
                        st  <= IDLE;
                        err <= 1'b1;
                    end else cnt <= cnt + 32'd1;
                end

                S_BURST: begin
                    if (fall) begin
                        if ((sh[15:8] == ~sh[7:0]) && (sh[31:24] == ~sh[23:16])) begin
                            addr_out <= sh[7:0];
                            cmd_out  <= sh[23:16];
                            valid    <= 1'b1;
                        end else begin
                            err <= 1'b1;
                        end
                        st <= IDLE;
                    end
                end

                default: st <= IDLE;
            endcase
        end
    end
endmodule
