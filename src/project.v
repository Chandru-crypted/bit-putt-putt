/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_example (
	input  wire [7:0] ui_in,    // Dedicated inputs
	output wire [7:0] uo_out,   // Dedicated outputs
	input  wire [7:0] uio_in,   // IOs: Input path
	output wire [7:0] uio_out,  // IOs: Output path
	output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
	input  wire       ena,      // always 1 when the design is powered, so you can ignore it
	input  wire       clk,      // clock
	input  wire       rst_n     // reset_n - low to reset
);

	// All output pins must be assigned. If not used, assign to 0.
	// assign uo_out  = ui_in + uio_in;  // Example: ou_out is the sum of ui_in and uio_in
	assign uio_out = 0;
	assign uio_oe  = 0;

	// List all unused inputs to prevent warnings
	wire _unused = &{ena, clk, rst_n, 1'b0};

	localparam WIDTH_OF_REG = 16;
	
	wire bit_tick;
	wire [WIDTH_OF_REG - 1 : 0] bit_tick_din;
	
	wire [WIDTH_OF_REG - 1 : 0] shifter_scratch_reg;

	wire [WIDTH_OF_REG - 1 : 0]bit_count_din;
	wire bit_count_done;

	wire [5:0] out_fsm2;
	wire [5:0] in_fsm2;

	wire [1:0] out_mux_sel = {out_fsm2[1], out_fsm2[0]};
	wire shifter_dout;

	reg [7:0] uo_out_r;
	assign uo_out = uo_out_r;

	wire start_bit_time_gen;
	reg [3:0] delayed_start_bit_time_gen;
	assign start_bit_time_gen = delayed_start_bit_time_gen[3];
	always @(posedge clk) begin
		if (!rst_n) begin
			delayed_start_bit_time_gen <= 4'd0;
		end else begin
			delayed_start_bit_time_gen <= {delayed_start_bit_time_gen[2:0], 1'b1};
		end
	end

	wire start_tx;
	reg [10:0] delayed_start_tx;
	assign start_tx = delayed_start_tx[10];
	always @(posedge clk) begin
		if (!rst_n) begin
			delayed_start_tx <= 11'd0;
		end else begin
			delayed_start_tx <= {delayed_start_tx[9:0], ui_in[0]};
		end
	end

	assign in_fsm2 = {3'd0, bit_count_done, bit_tick, start_tx};	

	ctrl_stat_reg #(
		.WIDTH_OF_REG(WIDTH_OF_REG)
	) csr (
		.clk(clk),
		.rst_n(rst_n),
		.bit_tick_din(bit_tick_din),
		.shifter_scratch_reg(shifter_scratch_reg),
		.bit_count_din(bit_count_din)
	);

    down_counter #(
        .IS_AUTO_RELOAD(1'b1),
		.WIDTH_OF_DIN(WIDTH_OF_REG)
	) bit_time_gen (
        .clk(clk),
        .rst_n(rst_n),
        .start(start_bit_time_gen),
        .stop(1'b0),
        .done(bit_tick),
        .load(1'b1),
        .ena(1'b1),
        .din(bit_tick_din),
		.last() // no need of last signal in bit time gen
    );

	sec_lvl_fsm #(
		.NUM_OF_IN(6),
		.NUM_OF_OUT(6),
		.NUM_OF_ST(8)
	) fsm2 (
        .clk(clk),
        .rst_n(rst_n),
		.in(in_fsm2),
		.out(out_fsm2)
	);

	// output mux
	always @(*) begin
		case (out_mux_sel)
			2'b00 : uo_out_r = {7'b0, 1'b0};
			2'b01 : uo_out_r = {7'b0, 1'b1};
			2'b10 : uo_out_r = {7'b0, shifter_dout};
			default : uo_out_r = 8'b0;
		endcase
	end

	shifter shift (
        .clk(clk),
        .rst_n(rst_n),
		.start(out_fsm2[2]),
		.stop(out_fsm2[3]),
		.load(1'b1), // for now tying with high so when not running it will always load
		.ena(bit_tick),
		.din(shifter_scratch_reg),
		.dout(shifter_dout)
	);

    down_counter #(
        .IS_AUTO_RELOAD(1'b0),
		.WIDTH_OF_DIN(WIDTH_OF_REG),
		.DONE_REGISTERED(1'b0)
	) bit_counter (
        .clk(clk),
        .rst_n(rst_n),
        .start(out_fsm2[4]),
        .stop(out_fsm2[5]),
        .done(),
        .load(1'b1), // for now tying with high so when not running it will always load
        .ena(bit_tick),
        .din(bit_count_din),
		.last(bit_count_done)
    );


endmodule

