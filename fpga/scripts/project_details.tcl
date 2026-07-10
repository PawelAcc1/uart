# Copyright (C) 2025  AGH University of Science and Technology
# MTM UEC2
# Author: Piotr Kaczmarczyk
#
# Description:
# Project detiles required for generate_bitstream.tcl
# Make sure that project_name, top_module and target are correct.
# Provide paths to all the files required for synthesis and implementation.
# Depending on the file type, it should be added in the corresponding section.
# If the project does not use files of some type, leave the corresponding section commented out.

#-----------------------------------------------------#
#                   Project details                   #
#-----------------------------------------------------#
# Project name                                  -- EDIT
set project_name top_step_project

# Top module name                               -- EDIT
set top_module top_step_basys3

# FPGA device
set target xc7a35tcpg236-1

#-----------------------------------------------------#
#                    Design sources                   #
#-----------------------------------------------------#
# Specify .xdc files location                   -- EDIT
set xdc_files {
    constraints/top_step_basys3.xdc
}

# Specify SystemVerilog design files location   -- EDIT
set sv_files {
    ../rtl/fifo.sv
    ../rtl/uart_rx.sv
    ../rtl/tick_generator.sv
}

# Specify Verilog design files location         -- EDIT
set verilog_files {
    ../rtl/adder.v
    ../rtl/alu.v
    ../rtl/branch_ctl.v
    ../rtl/control_unit.v
    ../rtl/debounce.v
    ../rtl/decode.v
    ../rtl/disp_hex_mux.v
    ../rtl/flopenr.v
    ../rtl/flopr.v 
    ../rtl/imem.v
    ../rtl/micro.v
    ../rtl/mux2.v
    ../rtl/regfile.v
    ../rtl/top_step.v
    ../rtl/program_memory.v
    rtl/top_step_basys3.v
}

# Specify VHDL design files location            -- EDIT
# set vhdl_files {
#    path/to/file.vhd
# }

# Specify files for a memory initialization     -- EDIT
# set mem_files {
#    path/to/file.data
# }
