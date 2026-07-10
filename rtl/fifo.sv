module fifo #(
    parameter LENGHT = 4,
    parameter DATA_BITS = 8
)(
    input logic clk,
    input logic rst_n,
    input logic rx_done,
    input logic [DATA_BITS-1:0] received_data,
    input logic rd_uart,
    output logic [DATA_BITS-1:0] data_out,
    output logic empty,
    output logic full
);

logic [DATA_BITS-1:0] memory [LENGHT-1:0];

logic [$clog2(LENGHT)-1:0] read_ptr;
logic [$clog2(LENGHT)-1:0] write_ptr;

logic [$clog2(LENGHT):0] counter;

always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        read_ptr <= '0;
        write_ptr <= '0;
        data_out <= '0;
        counter <= '0;
    end
    else begin
        if(rx_done && !full) begin
            memory[write_ptr] <= received_data;
            write_ptr <= write_ptr + 1;
        end
        if(rd_uart && !empty) begin
            data_out <= memory[read_ptr];
            read_ptr <= read_ptr + 1;
        end

        if ((rx_done && !full) && !(rd_uart && !empty)) begin
            counter <= counter + 1; // Tylko zapisujemy
        end
        else if (!(rx_done && !full) && (rd_uart && !empty)) begin
            counter <= counter - 1; // Tylko odczytujemy
        end
    end
end

assign empty = (counter == 0);
assign full  = (counter == LENGHT);

endmodule