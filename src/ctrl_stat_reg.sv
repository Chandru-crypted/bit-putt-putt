module ctrl_stat_reg #(
    parameter WIDTH_OF_REG = 16
)(
    input clk,
    input rst_n,
	output logic [WIDTH_OF_REG - 1:0] bit_tick_din,
    output logic [WIDTH_OF_REG - 1:0] shifter_scratch_reg, // Just for testing now so we can also prog what to send
    output logic [WIDTH_OF_REG - 1:0] bit_count_din
); // TODO: not yet thought of how the CSR is interfaced with the dual SPI target

    always_ff @(posedge clk) begin
        if (rst_n) begin
            bit_tick_din <= WIDTH_OF_REG'(5);
            shifter_scratch_reg <= WIDTH_OF_REG'('b1010101000000000);
            bit_count_din <= WIDTH_OF_REG'(8);
        end
    end

endmodule
