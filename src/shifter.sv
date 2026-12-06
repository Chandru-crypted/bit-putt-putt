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
	output logic done,
	
	input  logic load,
	input  logic ena,
	input  logic [WIDTH - 1:0] din,
    output logic dout
);
    logic [WIDTH - 1:0] parellel_in;
    assign dout = parelle_in[WIDTH-1];    
    always @(posedge clk) begin
        if (!rst_n) begin
            parllel_in <= {{WIDTH-1}{1'b0}};
        end else begin
            if (load) begin
                parellel_in <= din;
            end else if (ena) begin
                parellel_in <= {parellel_in[WIDTH - 2: 0], 1'b0};
            end
        end
    end
endmodule