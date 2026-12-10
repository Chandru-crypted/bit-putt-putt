import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

def reset_dut_inputs(dut):
    dut.ui_in.value = 0

@cocotb.test()
async def test_simple_down_case(dut):
    dut._log.info("Start")

    # Set the clock period to 10 us (100 KHz)
    clock = Clock(dut.clk, 10, unit="us")
    cocotb.start_soon(clock.start())

    # Reset
    dut._log.info("Reset")
    dut.rst_n.value = 0
    reset_dut_inputs(dut)
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    
    dut.ui_in.value = 1

    await ClockCycles(dut.clk, 15)

    dut.ui_in.value = 0
    
    await ClockCycles(dut.clk, 100)

