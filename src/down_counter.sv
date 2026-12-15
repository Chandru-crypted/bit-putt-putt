/**
* A generic counter so it can be modifed for different use
* The done signal raises at the exact same clock the count turns zero
* The done signal is a pulse signal
* There is no error in this module
**/

module down_counter #(
	parameter bit DONE_REGISTERED = 1'b1,
	parameter logic IS_AUTO_RELOAD = 1'b0, // default no auto reload
	parameter WIDTH_OF_DIN = 16
) 
(
	input  logic clk,
	input  logic rst_n,
	
	// common
	input  logic start,
	input  logic stop,
	output logic done, // pulse signal
	
	input  logic load,
	input  logic ena,
	input  logic [WIDTH_OF_DIN - 1:0] din,
	output logic last // level signal stays high until the done pulse goes low
);
	
	logic [WIDTH_OF_DIN - 1 :0] count;
	logic is_running;
	wire terminal_step = is_running && ena && (count == WIDTH_OF_DIN'(1)); // check if count is currently one as in the next clock it will be 0, and we are running and another ena signal comes up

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
			end else if (terminal_step && !IS_AUTO_RELOAD) begin							
				is_running <= 1'b0; // do not stop running if auto reload is enabled
			end

		end
	end

	always_ff @(posedge clk) begin
		if (!rst_n) begin
			count <= WIDTH_OF_DIN'(0);
		end else begin
			// raise an assert if load is raised during running

			// default assignment
			count <= count;

			if ((!is_running & load) | (is_running & IS_AUTO_RELOAD & terminal_step)) begin
				// either load only when counter is not running OR 
				// load the counter when running and if IS_AUTO_RELOAD is enabled, normal behaviour does not allow								
				// ignore load signal when running
				count <= din;
			end
			else if (is_running) begin
				if (ena) begin
					count <= count - 1;
				end
			end

		end
  	end

    generate
        if (DONE_REGISTERED) begin : gen_reg_done
            always_ff @(posedge clk) begin
                if (!rst_n) begin
                    done <= 1'b0;
                end else begin
                    done <= terminal_step;
                end
            end
        end else begin : gen_comb_done
            assign done = terminal_step;
        end
    endgenerate

	always_ff @(posedge clk) begin
		if (!rst_n) begin
			last <= 1'b0;
		end else begin
			last <= is_running && (count == WIDTH_OF_DIN'(1));
		end
	end

endmodule
