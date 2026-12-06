// Think about endianess and how does the prog who writes 
// the prog has to always ensure he writes the condition and he needs to write all possible input's value
// he can't have dont care of other inputs
// thats always possible right like what if the input is periodic like a tick and you are checking some done flag
// we can ignore tick right cuz we dont know when it will be high ?

// TODO: how we make the transition table programmable ? as of now the control signals are commented
// If the trans table memory is going to be local to this module you need to expose a bus so it can be loaded 
// are u planning to use a bus or a reg and a count while the load sig is high
// didnt add those wires which carries the data to be loaded

module sec_lvl_fsm #(
    parameter NUM_OF_IN = 6;
    parameter NUM_OF_OUT = 6;
    parameter NUM_OF_ST = 8
)(
    input clk,
    input rst_n,
    
	// // common
	// input  logic start,
	// input  logic stop,
	// output logic done,
	
	// input  logic load,   

    input logic [NUM_OF_IN - 1:0] in,
    output logic [NUM_OF_OUT - 1:0] out
);
    local parameter WIDTH_OF_ST = $clog2(NUM_OF_ST); // the state reg's width is based on this

    // table hols the value of what is the input that will give a transition to another state
    // then transition to two states are possible as the condn can be true or false
    // and also have the output for the current state
    logic [(NUM_OF_IN + NUM_OF_OUT + WIDTH_OF_ST + WIDTH_OF_ST)] trans_table [NUM_OF_ST]; 
    logic [(NUM_OF_IN + NUM_OF_OUT + WIDTH_OF_ST + WIDTH_OF_ST)] curr_row;

    logic [NUM_OF_IN - 1 : 0] expected_in;
    logic [WIDTH_OF_ST - 1 : 0] curr_st;
    logic [WIDTH_OF_ST - 1 : 0] next_st;

    localparam INDX_OUT_BEGIN = 0;
    localparam INDX_OUT_END = (INDX_OUT_BEGIN + NUM_OF_OUT) - 1;
    localparam INDX_IN_BEGIN = INDX_OUT_END + 1;
    localparam INDX_IN_END = (INDX_IN_BEGIN + NUM_OF_IN);
    localparam INDX_POS_NEXT_ST_BEGIN = (INDX_IN_END + 1);
    localparam INDX_POS_NEXT_ST_END = (INDX_POS_NEXT_ST_BEGIN + WIDTH_OF_ST);
    localparam INDX_NEG_NEXT_ST_BEGIN = (INDX_POS_NEXT_ST_END + 1);
    localparam INDX_NEG_NEXT_ST_END = (INDX_NEG_NEXT_ST_BEGIN + WIDTH_OF_ST);

    always_comb begin
        curr_row = trans_table[curr_st];
        expected_in = curr_row[INDX_IN_END:INDX_IN_BEGIN];
        out = curr_row[INDX_OUT_END:INDX_OUT_BEGIN];
        if (in == expected_in) begin 
            next_st = curr_row[INDX_POS_NEXT_ST_END:INDX_POS_NEXT_ST_BEGIN];
        end else begin
            next_st = curr_row[INDX_POS_NEXT_ST_END:INDX];
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            curr_st <= 1'b0; // start from the 0 index having the first state
        end else begin
            curr_st <= next_st;
        end
    end


endmodule