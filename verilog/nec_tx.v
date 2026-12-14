// NEC infrared transmitter
// Frame: 9 ms leader burst, 4.5 ms gap, ADDR, ~ADDR, CMD, ~CMD (LSB first), stop burst.
// Time unit T = 562.5 us. Leader burst = 16T, leader gap = 8T,
// bit 0 = 1T burst + 1T gap, bit 1 = 1T burst + 3T gap, stop = 1T burst.
// T_CLKS    = clock cycles per time unit T (scale down for simulation)
// CARR_HALF = clock cycles per half period of the carrier
`timescale 1ns/1ps
module nec_tx #(
    parameter integer T_CLKS    = 32,
    parameter integer CARR_HALF = 1
)(
    input  wire       clk,
    input  wire       rst,       // active high, synchronous
    input  wire       start,     // one-clock pulse to send a frame
    input  wire [7:0] addr,
    input  wire [7:0] cmd,
    input  wire       inj_en,    // test only: corrupt one bit of the frame
    input  wire [4:0] inj_idx,   // which bit (0..31) to flip when inj_en = 1
    output wire       ir_out,    // modulated output (carrier during bursts)
    output wire       burst,     // envelope (1 during every burst)
    output reg        busy
);
    localparam [2:0] IDLE = 3'd0, L_BURST = 3'd1, L_GAP = 3'd2,
                     B_BURST = 3'd3, B_GAP = 3'd4, S_BURST = 3'd5;

    reg [2:0]  st;
    reg [31:0] cnt;
    reg [31:0] frame;
    reg [5:0]  bitn;

    // carrier generator (free running square wave)
    reg        carr;
    reg [15:0] ccnt;
    always @(posedge clk) begin
        if (rst) begin
            carr <= 1'b0;
            ccnt <= 16'd0;
        end else if (ccnt == CARR_HALF - 1) begin
            ccnt <= 16'd0;
            carr <= ~carr;
        end else begin
            ccnt <= ccnt + 16'd1;
        end
    end

    assign burst  = (st == L_BURST) || (st == B_BURST) || (st == S_BURST);
    assign ir_out = burst & carr;

    // control FSM
    always @(posedge clk) begin
        if (rst) begin
            st    <= IDLE;
            cnt   <= 32'd0;
            frame <= 32'd0;
            bitn  <= 6'd0;
            busy  <= 1'b0;
        end else begin
            case (st)
                IDLE: begin
                    busy <= 1'b0;
                    if (start) begin
                        frame <= {~cmd, cmd, ~addr, addr} ^
                                 (inj_en ? (32'd1 << inj_idx) : 32'd0);
                        bitn  <= 6'd0;
                        cnt   <= 32'd0;
                        busy  <= 1'b1;
                        st    <= L_BURST;
                    end
                end
                L_BURST: begin
                    if (cnt == 16*T_CLKS - 1) begin cnt <= 32'd0; st <= L_GAP; end
                    else cnt <= cnt + 32'd1;
                end
                L_GAP: begin
                    if (cnt == 8*T_CLKS - 1) begin cnt <= 32'd0; st <= B_BURST; end
                    else cnt <= cnt + 32'd1;
                end
                B_BURST: begin
                    if (cnt == T_CLKS - 1) begin cnt <= 32'd0; st <= B_GAP; end
                    else cnt <= cnt + 32'd1;
                end
                B_GAP: begin
                    if (cnt == (frame[0] ? 3*T_CLKS : T_CLKS) - 1) begin
                        cnt   <= 32'd0;
                        frame <= {1'b0, frame[31:1]};
                        if (bitn == 6'd31) st <= S_BURST;
                        else begin bitn <= bitn + 6'd1; st <= B_BURST; end
                    end else cnt <= cnt + 32'd1;
                end
                S_BURST: begin
                    if (cnt == T_CLKS - 1) begin
                        cnt  <= 32'd0;
                        busy <= 1'b0;
                        st   <= IDLE;
                    end else cnt <= cnt + 32'd1;
                end
                default: st <= IDLE;
            endcase
        end
    end
endmodule
