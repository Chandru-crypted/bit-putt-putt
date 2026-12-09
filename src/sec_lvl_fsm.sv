// Think about endianess and how does the prog who writes 
// the prog has to always ensure he writes the condition and he needs to write all possible input's value
// he can't have dont care of other inputs
// thats always possible right like what if the input is periodic like a tick and you are checking some done flag
// we can ignore tick right cuz we dont know when it will be high ?

// TODO: how we make the transition table programmable ? as of now the control signals are commented
// If the trans table memory is going to be local to this module you need to expose a bus so it can be loaded 
// are u planning to use a bus or a reg and a count while the load sig is high
// didnt add those wires which carries the data to be loaded

// TODO: goal need to make sure the width of one row is in multiples of 8 bits thats it 
// It does not need to be 16bits or multiple of 16 bits right ? Even if we get 16 bit in Dual SPI but we can always send the number of bytes at the start of transaction
module sec_lvl_fsm #(
    parameter NUM_OF_IN = 6,
    parameter NUM_OF_OUT = 6,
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
    localparam WIDTH_OF_ST = $clog2(NUM_OF_ST); // the state reg's width is based on this
    localparam WIDTH_OF_ROW = (NUM_OF_OUT + NUM_OF_IN + NUM_OF_IN + WIDTH_OF_ST + WIDTH_OF_ST);

    // table holds the value of what is the input that will give a transition to another state
    // then transition to two states are possible as the condn can be true or false
    // and also have the output for the current state
    // have another set of input width is for the mask which decides whether the particular input is neeeded for condition
    logic [WIDTH_OF_ROW - 1 : 0] trans_table [0 : NUM_OF_ST - 1]; 
    logic [WIDTH_OF_ROW - 1 : 0] curr_row;

    logic [NUM_OF_IN - 1 : 0] expected_in;
    logic [NUM_OF_IN - 1 : 0] mask;
    logic [WIDTH_OF_ST - 1 : 0] curr_st;
    logic [WIDTH_OF_ST - 1 : 0] next_st;

    localparam INDX_OUT_BEGIN = 0;
    localparam INDX_OUT_END = (INDX_OUT_BEGIN + NUM_OF_OUT) - 1;
    localparam INDX_IN_BEGIN = INDX_OUT_END + 1;
    localparam INDX_IN_END = (INDX_IN_BEGIN + NUM_OF_IN) - 1;
    localparam INDX_MASK_BEGIN = INDX_IN_END + 1;
    localparam INDX_MASK_END = (INDX_MASK_BEGIN + NUM_OF_IN) - 1;
    localparam INDX_POS_NEXT_ST_BEGIN = (INDX_MASK_END + 1);
    localparam INDX_POS_NEXT_ST_END = (INDX_POS_NEXT_ST_BEGIN + WIDTH_OF_ST) - 1;
    localparam INDX_NEG_NEXT_ST_BEGIN = (INDX_POS_NEXT_ST_END + 1);
    localparam INDX_NEG_NEXT_ST_END = (INDX_NEG_NEXT_ST_BEGIN + WIDTH_OF_ST) - 1;

    always_comb begin
        curr_row = trans_table[curr_st];
        expected_in = curr_row[INDX_IN_END:INDX_IN_BEGIN];
        out = curr_row[INDX_OUT_END:INDX_OUT_BEGIN];
        mask = curr_row[INDX_MASK_END:INDX_MASK_BEGIN];
        if ((in & mask) == (expected_in & mask)) begin 
            next_st = curr_row[INDX_POS_NEXT_ST_END:INDX_POS_NEXT_ST_BEGIN];
        end else begin
            next_st = curr_row[INDX_NEG_NEXT_ST_END:INDX_NEG_NEXT_ST_BEGIN];
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            curr_st <= {{WIDTH_OF_ST}{1'b0}}; // start from the 0 index having the first state

            // TODO: just for testing hard coding the values in trans table
            // For UART
            // these are the inputs decided 
                // in[0] = start_tx signal from CSR or host
                // in[1] = bit_tick_done from bit timing gen
                // in[2] = bit count done from the counter local to the FSM
                // in[5:3] = not used
            // these are the outputs decided
                // out[0] = bit 0 of the mux sel
                // out[1] = bit 1 of the mux sel
                // out[2] = start of the shifter 
                // out[3] = stop of the shifter
                // out[4] = start of the local counter 
                // out[5] = stop of the local counter
                //  in future need to think about load signal in out signal and also mux selector to choose from which reg we need to fetch data
            
            // S0 - Init
            // wait for the start tx sig and move to S1, if not met stay in S0 select mux as high since default is high in UART
            // S1 - Start bist
            // Immediately drive 0, as baud rate generator is already running, we will wait for bit tick here and move to S2 immeditaly
            // S2 - First data bit 
            // Since dout is wired to data bit "0" changing the mux will immediately, now will move to next state unconditionally, also emit 
            // counter and shifter start 
            // S3 - Full data
            // Wait for counter finishes 
            // make the start of shifter and coutner low so a pulse is got
            // S4 - DATA_RUN (tx = shifter_dout, start_sh = 0): Holds start_sh = 0 so is_running is not forced high after bit_cnt_done fires, and shifts on each bit_tick. 
            // When bit_cnt_done == 1, advance to STOP_SHIFTER.   
            // S5 - STOP_SHIFTER (tx = shifter_dout, stop_sh = 1): Pulses stop_sh = 1 for 1 clock to stop the shifter and bit counter cleanly, then advances on the next clk to STOP_BIT.   
            // S6 - STOP_BIT (tx = 1): Drives 1 for the stop bit. Wait until bit_tick == 1, then advance to STOP_BAUD.   
            // Usually S6 and S5 can be collapsed in one state if we want to be very sure about the pulse of the stop signal 
            // as continously giving stop pulse to shifter is harmless

            // out -> mux = 01 to drive IDLE
            // in -> check if the start tx sig is high
            // ps st -> S1
            // neg st -> S0
            // {neg_next_st, pos_next_st, in_mask, expected_in, out}
            trans_table[0] <=  {3'd0, 3'd1, 6'b000001, 6'b000001, 6'b000001};

            // out -> mux = 00 to drive 0 for start
            // in -> check if bit tick is high, 
            // mask -> ignore the tx start sig
            // ps st -> S1
            // neg st -> S0
            // {neg_next_st, pos_next_st, in_mask, expected_in, out}
            trans_table[1] <=  {3'd1, 3'd2, 6'b000010, 6'b000010, 6'b000000};

            // uncoditionally move to next staet after driving bit 0
            // out -> mux = 10 to drive data bit 0
            // out -> start shifter and counter
            // in -> ignored
            // mask -> ignore all
            // ps st -> S3
            // neg st -> S3
            // {neg_next_st, pos_next_st, in_mask, expected_in, out}
            trans_table[2] <=  {3'd3, 3'd3, 6'b000000, 6'b000000, 6'b010110};

            // note need to count 8 bit ticks, means all 8 bits are sent
            // out -> mux = 10 to drive 7 bits
            // out -> disable start so we dont trigger after it stopped
            // in -> check if bit count done, ignore bit tick actually
            // mask -> ignore bit tick actually
            // ps st -> S1
            // neg st -> S0
            // {neg_next_st, pos_next_st, in_mask, expected_in, out}
            trans_table[3] <=  {3'd3, 3'd4, 6'b000100, 6'b000100, 6'b000010};

            // note need to count 8 bit ticks means all 8 bits are sent
            // out -> mux = 01 to drive bus IDLE
            // out -> put stop for bit count and shifter
            // in -> check if bit tick came as we are just measuring the stop bit is for entire bit duration, ignore bit count done
            // mask -> ignore bit done
            // ps st -> S1
            // neg st -> S0
            // {neg_next_st, pos_next_st, in_mask, expected_in, out}
            trans_table[4] <=  {3'd4, 3'd0, 6'b000010, 6'b000010, 6'b101001};

        end else begin
            curr_st <= next_st;
        end
    end


endmodule
