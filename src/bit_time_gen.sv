// the master FSM controls the start, stop, load inputs
// TODO: change the arch to use just a simple 16 bit counter instead of 2 8 bit counter 

module bit_time_gen (
	input  logic clk,
	input  logic rst_n,
	
	// common
	input  logic start,
	input  logic stop,
	output logic done,   // TODO: shd we add a buffer here since it will be routed to many modules?

	input  logic load,
	input  logic [7:0] prescale_din,
	input  logic [7:0] bit_tick_din
);
    wire prescalar_done;

    down_counter prescalar #(
        IS_AUTO_RELOAD = 1'b1
    )
    (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .stop(stop),
        .done(prescalar_done),
        .load(load),
        .ena(clk),
        .din(),
    );

    down_counter prescalar #(
        IS_AUTO_RELOAD = 1'b1
    )
    (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .stop(stop),
        .done(done),
        .load(load),
        .ena(prescalar_done),
        .din(bit_tick_din),
    );    

endmodule