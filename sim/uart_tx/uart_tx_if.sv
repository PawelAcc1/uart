interface uart_tx_if (input logic clk, input logic rst_n);
    logic tx;
    logic tick_enable;
    logic [7:0] data_in;
    logic tx_start;
    logic tx_done;
endinterface