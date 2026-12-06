import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

def reset_dut_inputs(dut):
    dut.start.value = 0
    dut.stop.value = 0
    dut.load.value = 0
    dut.ena.value = 0
    dut.din.value = 0
    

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

    # after reset the done flag shd not  be high
    assert dut.done.value == 0

    dut.din.value = 10
    dut.load.value = 1
    await ClockCycles(dut.clk, 1) # Wait for one clock cycle to see the output values
    dut.load.value = 0 # deassert load sig
    await ClockCycles(dut.clk, 1) # Wait for one clock cycle to see the output values

    dut.start.value = 1
    dut.stop.value = 0
    dut.ena.value = 0
    await ClockCycles(dut.clk, 1)

    dut.start.value = 0
    dut.ena.value = 0  # 1-cycle delay before enabling decrements
    await ClockCycles(dut.clk, 1)

    dut.ena.value = 1
    await ClockCycles(dut.clk, 1)    

    for i in range(10):
        await ClockCycles(dut.clk, 1)
        # dut._log.info(
        #     f"ena_edge={i+1} count={int(dut.count.value)} "
        #     f"running={int(dut.is_running.value)} done={int(dut.done.value)}"
        # )        

    assert dut.done.value == 1
    
    dut.ena.value = 0
    await ClockCycles(dut.clk, 1)

    assert dut.done.value == 0

@cocotb.test()
async def test_ena_continously_high(dut):
    # Since the metronome tick can be keep on repeating 
    # we need to check if this bothers the timer to fire again
    # with auto_reload not enabled
    # since a state variable tracks running state, so it wont decrement the counter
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

    # after reset the done flag shd not  be high
    assert dut.done.value == 0

    dut.din.value = 10
    dut.load.value = 1
    await ClockCycles(dut.clk, 1) # Wait for one clock cycle to see the output values
    dut.load.value = 0 # deassert load sig
    await ClockCycles(dut.clk, 1) # Wait for one clock cycle to see the output values

    dut.start.value = 1
    dut.stop.value = 0
    dut.ena.value = 0
    await ClockCycles(dut.clk, 1)

    dut.start.value = 0
    dut.ena.value = 0  # 1-cycle delay before enabling decrements
    await ClockCycles(dut.clk, 1)

    dut.ena.value = 1
    await ClockCycles(dut.clk, 1)    

    for i in range(10):
        await ClockCycles(dut.clk, 1)
        # dut._log.info(
        #     f"ena_edge={i+1} count={int(dut.count.value)} "
        #     f"running={int(dut.is_running.value)} done={int(dut.done.value)}"
        # )        

    assert dut.done.value == 1
    
    dut.ena.value = 1 # keep on ena high
    await ClockCycles(dut.clk, 1)

    for i in range(10):
        await ClockCycles(dut.clk, 1)
        # dut._log.info(
        #     f"ena_edge={i+1} count={int(dut.count.value)} "
        #     f"running={int(dut.is_running.value)} done={int(dut.done.value)}"
        # )        

    assert dut.count.value == 0
    assert dut.done.value == 0

# TODO: Test auto reload feature