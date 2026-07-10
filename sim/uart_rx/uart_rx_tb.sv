module uart_rx_tb();

localparam DATA_BITS = 8;
localparam PARITY_CHECK = 1;
localparam STOP_BITS = 2;

logic clk;
logic rst_n;

localparam CLK_PERIOD = 10;

initial begin
    clk = 1'b0;
    forever #(CLK_PERIOD/2) clk = ~clk;
end

wire tick_enable;
uart_rx_if vif(.clk(clk), .rst_n(rst_n));
assign vif.tick_enable = tick_enable;

class UartItem;
    rand logic [DATA_BITS-1:0] data;
    rand logic bad_parity_bit;
    rand logic bad_stop_bit;
    rand int delay;

    //delay constraints
    constraint c_delay {
        delay >= 0;
        delay <= 100;
    }

    //errors constraints
    // constraint c_errors {
    //     bad_parity_bit dist {0 := 90, 1 := 10}; //probability 
    //     bad_stop_bit dist {0 := 95, 1 := 5};
    // }

    //print method
    function void print();
        $display("Data: %h | Bad Parity: %b | Bad Stop: %b | Delay: %0d",
            data, bad_parity_bit, bad_stop_bit, delay);
    
    endfunction
endclass

class UartDriver;
    virtual uart_rx_if uart_rx;

    function new(virtual uart_rx_if uart_rx);
        this.uart_rx = uart_rx;
    endfunction

    task drive(UartItem item);
        repeat(item.delay) begin
            @(posedge uart_rx.clk);
        end

        uart_rx.rx = 1'b0;
        wait_bit();

        for(int i = 0; i < DATA_BITS; i++) begin
            uart_rx.rx = item.data[i];
            wait_bit();
        end

        if(PARITY_CHECK) begin
            uart_rx.rx = item.bad_parity_bit ? !(^item.data) : ^item.data;
            wait_bit();
        end


        //stop bit selection
        for(int i = 0; i < STOP_BITS; i++) begin
            uart_rx.rx = item.bad_stop_bit ? 1'b0 : 1'b1;
            wait_bit();
        end
    endtask

    task wait_bit();
        repeat(16) begin
            // Czekaj na zbocze, a potem sprawdzaj, dopóki tick_enable nie będzie jedynką
            do begin
                @(posedge uart_rx.clk);
            end while (uart_rx.tick_enable == 1'b0);
        end
    endtask 
endclass

class UartMonitor;
    virtual uart_rx_if uart_rx;
    mailbox #(logic [DATA_BITS-1:0]) rx_mbx;
    function new(virtual uart_rx_if uart_rx, mailbox #(logic [DATA_BITS-1:0]) rx_mbx);
        this.uart_rx = uart_rx;
        this.rx_mbx = rx_mbx;
    endfunction

    task data_show();
        forever begin
            @(posedge uart_rx.rx_done);
            rx_mbx.put(uart_rx.received_data);
            $display("Data: %h", uart_rx.received_data);
        end
    endtask
endclass

class UartScoreboard;
    mailbox #(logic [DATA_BITS-1:0]) rx_mbx;
    mailbox #(logic [DATA_BITS-1:0]) expected_mbx;
    int fails = 0;

    function new(mailbox #(logic [DATA_BITS-1:0]) rx_mbx, mailbox #(logic [DATA_BITS-1:0]) expected_mbx);
        this.expected_mbx = expected_mbx;
        this.rx_mbx = rx_mbx;
    endfunction

    task check();
        logic [7:0] received_byte;
        logic [7:0] expected_byte;
        forever begin
            rx_mbx.get(received_byte);
            expected_mbx.get(expected_byte);
            if(received_byte != expected_byte) begin
                $display("FAIL!! DATA MISMATCH!");
                $display("Received data: %h | Expected data: %h", received_byte, expected_byte);
                fails = fails + 1;
            end
            else begin
                $display("PASS!");
            end
        end
    endtask    
endclass

tick_generator u_tick_generator (
    .clk(clk),
    .rst_n(rst_n),
    .tick(tick_enable)
);

uart_rx u_uart_rx (
    .clk(clk),
    .rst_n(rst_n),
    .tick_enable(tick_enable),
    .received_data(vif.received_data),
    .rx_done(vif.rx_done),
    .rx(vif.rx)
);

initial begin
    UartItem item;
    UartDriver driver;
    UartMonitor monitor;
    UartScoreboard scoreboard;

    mailbox #(logic [DATA_BITS-1:0])rx_mbx;
    mailbox #(logic [DATA_BITS-1:0])expected_mbx;

    rx_mbx = new(10);
    expected_mbx = new(10);

    rst_n = 1'b0;
    repeat(2) @(posedge clk);
    rst_n = 1'b1;

    driver = new(vif);
    item = new();
    monitor = new(vif, rx_mbx);
    scoreboard = new(rx_mbx, expected_mbx);

    fork begin
        monitor.data_show();
    end
    begin
        scoreboard.check();
    end
    join_none

    for(int i = 0; i < 5; i++) begin
        item.randomize();
        expected_mbx.put(item.data);
        item.print();
        driver.drive(item);

        #1000;
    end

    if(scoreboard.fails > 0) begin
        $display("TEST FAILED!!");
    end
    else begin
        $display("TEST PASSED!!");
    end
    $finish;
end
endmodule