module fifo_tb;

localparam DATA_BITS = 8;
localparam LENGHT = 4;

logic clk;
logic rst_n;
fifo_if vif(.clk(clk), .rst_n(rst_n));

localparam CLK_PERIOD = 10;
initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD/2) clk = ~clk;
end

class FifoItem;
    rand logic [DATA_BITS-1:0] data;
    rand logic read_enable;
    rand logic write_enable;
    rand int delay;

    constraint c_delay {
        delay >= 0;
        delay <= 100;
    }

    function void print();
        $display("Data: %h | Read: %b | Write: %b", data, read_enable, write_enable);
    endfunction
endclass

class FifoDriver;
    virtual fifo_if fifo;

    function new(virtual fifo_if fifo);
        this.fifo = fifo;
    endfunction;

    task drive(FifoItem item);
        repeat(item.delay) begin
            @(posedge fifo.clk);
        end

        fifo.received_data = item.data;
        fifo.rd_uart = item.read_enable;
        fifo.rx_done = item.write_enable;

        @(posedge fifo.clk);

        fifo.rd_uart = 1'b0;
        fifo.rx_done = 1'b0;
    endtask
endclass

class FifoMonitor;
    mailbox #(logic [DATA_BITS-1:0]) read_mbx;
    mailbox #(logic [DATA_BITS-1:0]) write_mbx;
    virtual fifo_if fifo;

    function new (
        virtual fifo_if fifo, 
        mailbox #(logic [DATA_BITS-1:0]) read_mbx, 
        mailbox #(logic [DATA_BITS-1:0]) write_mbx
    );
        this.read_mbx = read_mbx;
        this.write_mbx = write_mbx;
        this.fifo = fifo;
    endfunction

    task data_write();
        forever begin
            @(posedge fifo.clk) 
            if(fifo.full == 0 && fifo.rx_done == 1) begin
                write_mbx.put(fifo.received_data);
                $display("Data to write: %h", fifo.received_data);
            end
        end
    endtask

    task data_read();
        forever begin
            @(posedge fifo.clk) 
            if(fifo.empty == 0 && fifo.rd_uart == 1) begin
                @(negedge fifo.clk); //wait for stable data
                read_mbx.put(fifo.data_out);
                $display("Data to read: %h", fifo.data_out);
            end
        end
    endtask

    task run();
        fork begin
            data_write();
        end
        begin
            data_read();
        end
        join_none
    endtask
endclass

class FifoScoreboard;
    mailbox #(logic [DATA_BITS-1:0]) read_mbx;
    mailbox #(logic [DATA_BITS-1:0]) write_mbx;
    logic [DATA_BITS-1:0] virtual_fifo[$];
    logic [DATA_BITS-1:0] read_data_buffer;
    logic [DATA_BITS-1:0] write_data_buffer;
    int fails = 0;

    function new(
        mailbox #(logic [DATA_BITS-1:0]) read_mbx, 
        mailbox #(logic [DATA_BITS-1:0]) write_mbx
    );
        this.read_mbx = read_mbx;
        this.write_mbx = write_mbx;
    endfunction

    task data_write();
        forever begin
            write_mbx.get(write_data_buffer);
            virtual_fifo.push_back(write_data_buffer);
        end
    endtask

    task data_read();
        forever begin
            read_mbx.get(read_data_buffer);
            if(virtual_fifo.size() == 0) begin
                fails++;
                $display("FAIL! FIFO EMPTY");
            end
            else if(read_data_buffer != virtual_fifo.pop_front()) begin
                fails++;
                $display("FAIL! DATA MISMATCH!");
            end
            else begin
                $display("PASS!");
            end
        end
    endtask

    task run_check();
        fork begin
            data_write();
        end
        begin
            data_read();
        end
        join_none
    endtask
endclass

fifo #(
    .DATA_BITS(DATA_BITS),
    .LENGHT(LENGHT)
) u_fifo (
    .clk(clk),
    .rst_n(rst_n),
    .rx_done(vif.rx_done),
    .received_data(vif.received_data),
    .rd_uart(vif.rd_uart),
    .data_out(vif.data_out),
    .empty(vif.empty),
    .full(vif.full)
);

initial begin
    FifoItem item;
    FifoDriver driver;
    FifoMonitor monitor;
    FifoScoreboard scoreboard;

    mailbox #(logic [DATA_BITS-1:0]) read_mbx;
    mailbox #(logic [DATA_BITS-1:0]) write_mbx;

    read_mbx = new(100);
    write_mbx = new(100);

    rst_n = 1'b0;
    vif.rd_uart = 1'b0;
    vif.rx_done = 1'b0;
    repeat(2) @(posedge clk);
    rst_n = 1'b1;

    driver = new(vif);
    item = new();
    monitor = new(vif, read_mbx, write_mbx);
    scoreboard = new(read_mbx, write_mbx);

    monitor.run();
    scoreboard.run_check();

    for(int i = 0; i < 50; i++) begin
        $display("==================================");
        item.randomize();
        item.print();
        driver.drive(item);
        $display("==================================");
    end

    $display("TEST RESULTS");
    if(scoreboard.fails > 0) begin
        $display("TEST FAILED!!");
    end
    else begin
        $display("TEST PASSED!!");
    end
    $finish;
end

endmodule