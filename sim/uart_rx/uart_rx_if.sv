interface uart_rx_if (input logic clk, input logic rst_n);
    logic rx;
    logic tick_enable;
    logic [7:0] received_data;
    logic rx_done;
endinterface