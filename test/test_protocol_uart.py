# import cocotb
# from cocotb.clock import Clock
# from cocotb.triggers import ClockCycles
# from cocotb.triggers import RisingEdge, ValueChange, ReadOnly


# async def count_clk(clk, state):
#     while (True):
#         await RisingEdge(clk)
#         state["cycles"] += 1

# async def measure_edges(dut, num_edges=9):
#     await ReadOnly()
#     prev_bit = int(dut.uo_out.value[0])
#     cycles = 0

#     for _ in range(num_edges):
#         while True:
#             await RisingEdge(dut.clk)
#             await ReadOnly()
#             cycles += 1
#             curr_bit = int(dut.uo_out.value[0])
#             if curr_bit != prev_bit:
#                 dut._log.info(
#                     f"{prev_bit}->{curr_bit} after {cycles} clock cycles "
#                     f"at {cocotb.utils.get_sim_time('ns')} ns"
#                 )
#                 prev_bit = curr_bit
#                 cycles = 0
#                 break

# def reset_dut_inputs(dut):
#     dut.ui_in.value = 0

# @cocotb.test()
# async def test_simple_down_case(dut):
#     state = {"cycles": 0}

#     dut._log.info("Start")

#     # Set the clock period to 10 us (100 KHz)
#     clock = Clock(dut.clk, 10, unit="us")
#     cocotb.start_soon(clock.start())

#     # Reset
#     dut._log.info("Reset")
#     dut.rst_n.value = 0
#     reset_dut_inputs(dut)
#     await ClockCycles(dut.clk, 10)
#     dut.rst_n.value = 1

#     cocotb.start_soon(count_clk(dut.clk, state))

#     dut.ui_in.value = 1
#     await ClockCycles(dut.clk, 15)
#     dut.ui_in.value = 0

#     cocotb.start_soon(measure_edges(dut))
#     # prev_bit0 = dut.uo_out.value[0]
#     # curr_bit0 = dut.uo_out.value[0]

#     # for i in range(9):
#     #     await ValueChange(dut.uo_out)

#     #     curr_bit0 = dut.uo_out.value[0]
#     #     # do the diff calc only if bit 0 is changed
#     #     if curr_bit0 != prev_bit0:
#     #         prev_bit0 = curr_bit0
#     #         elapsed_clocks = 0
#     #         if (i == 0):            
#     #             prev_cycles = state["cycles"]
#     #             curr_cycles = state["cycles"]
#     #         else:
#     #             curr_cycles = state["cycles"]
#     #             elapsed_clocks = curr_cycles - prev_cycles
#     #             prev_cycles = curr_cycles
                
#     #         dut._log.info(f"edge after {elapsed_clocks} clock pulses")

#     # await ClockCycles(dut.clk, 100)


import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, ReadOnly, RisingEdge


async def count_clk(clk, state):
    while True:
        await RisingEdge(clk)
        state["cycles"] += 1


async def measure_edges(dut, num_edges=9):
    await ReadOnly()
    prev_bit = int(dut.uo_out.value[0])
    cycles = 0

    for _ in range(num_edges):
        while True:
            await RisingEdge(dut.clk)
            await ReadOnly()
            cycles += 1
            curr_bit = int(dut.uo_out.value[0])
            if curr_bit != prev_bit:
                dut._log.info(
                    f"{prev_bit}->{curr_bit} after {cycles} clock cycles "
                    f"at {cocotb.utils.get_sim_time('ns')} ns"
                )
                prev_bit = curr_bit
                cycles = 0
                break


def reset_dut_inputs(dut):
    dut.ui_in.value = 0


@cocotb.test()
async def test_simple_down_case(dut):
    state = {"cycles": 0}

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

    # Start monitoring from IDLE (1) right after reset
    task = cocotb.start_soon(measure_edges(dut, num_edges=10))
    cocotb.start_soon(count_clk(dut.clk, state))

    dut.ui_in.value = 1
    await ClockCycles(dut.clk, 15)
    dut.ui_in.value = 0

    await task
    await ClockCycles(dut.clk, 10)