// How shd I handle like when it all shifted out all bits
// Shd I stop shifting as I am adding bits
// Or shd I stop buy keeping a state variable like running in down counter
// Right now written as free running shifter
// And also need to add about pull up or pull down like that in the future
module shifter #(
    parameter WIDTH = 16 
)(
	input  logic clk,
	input  logic rst_n,
	
	// common
	input  logic start,
	input  logic stop,
	// output logic done, // there is no done signal since shifter is going to be keep shifting and its the FSM job to stop once its done shifting
	
	input  logic load,
	input  logic ena,
	input  logic [WIDTH - 1:0] din,
    output logic dout
);
    logic [WIDTH - 1:0] parallel_in;
    assign dout = parallel_in[WIDTH-1];    

    logic is_running;

	always_ff @(posedge clk) begin
		if (!rst_n) begin
			is_running <= 1'b0;
		end else begin
			// write assertion to check if both start and stop are triggered
			
			// latch behaviour, changes only when start or stop comes other times preseves previous value
			is_running <= is_running;
			if (start) begin
				is_running <= 1'b1;
			end else if (stop) begin
				is_running <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            parallel_in <= WIDTH'('b0);
        end else begin
            if (!is_running & load) begin
                parallel_in <= din;
            end else if (is_running) begin
				if (ena) begin
                    parallel_in <= {parallel_in[WIDTH - 2: 0], 1'b0};
                end
            end
        end
    end
endmodule
