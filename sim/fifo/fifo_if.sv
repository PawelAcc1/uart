interface fifo_if (input logic clk, input logic rst_n);
    logic rx_done;
    logic [7:0] received_data;
    logic rd_uart;
    logic [7:0] data_out;
    logic empty;
    logic full;
endinterface