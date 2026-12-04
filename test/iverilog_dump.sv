`timescale 1ns/1ps

module iverilog_dump;
  initial begin
    $dumpfile("sim_build/unit_down_counter/waves.fst");
    $dumpvars(0);
  end
endmodule