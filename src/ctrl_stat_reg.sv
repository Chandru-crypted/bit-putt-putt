module ctrl_stat_reg (
    input clk,
    input rst_n,
	output logic [7:0] bit_tick_din,
    output logic [7:0] shifter_scratch_reg, // Just for testing now so we can also prog what to send
); // TODO: not yet thought of how the CSR is interfaced with the dual SPI target

    always_ff @(posedge clk) begin
        if (rst_n) begin
            prescale_din <= ;
            bit_tick_din <= ;
            frame_counter <= ;
        end
    end

endmodule