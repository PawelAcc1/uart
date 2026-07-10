module uart_tx_tb;

    localparam DATA_BITS = 8;
    localparam PARITY_CHECK = 1;
    localparam STOP_BITS = 2;
    localparam CLK_PERIOD = 10;

    logic rst_n;
    logic clk;
    wire tick_enable;
    
    uart_tx_if vif(.clk(clk), .rst_n(rst_n));

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // --------------------------------------
    // 1. TRANSAKCJA
    // --------------------------------------
    class UartItem;
        rand logic [DATA_BITS-1:0] data;
        rand int delay;

        constraint c_delay {
            delay >= 0;
            delay <= 100;
        }

        function void print();
            $display("[GENERATOR] Wylosowano Data: %h | Delay: %0d", data, delay);
        endfunction
    endclass

    // --------------------------------------
    // 2. DRIVER
    // --------------------------------------
    class UartDriver;
        virtual uart_tx_if uart_tx;

        function new(virtual uart_tx_if uart_tx);
            this.uart_tx = uart_tx;
        endfunction

        task drive(UartItem item);
            repeat(item.delay) begin
                @(posedge uart_tx.clk);
            end

            uart_tx.data_in = item.data;
            uart_tx.tx_start = 1'b1;
            @(posedge uart_tx.clk);
            uart_tx.tx_start = 1'b0;

            @(posedge uart_tx.tx_done);
        endtask
    endclass

    // --------------------------------------
    // 3. MONITOR
    // --------------------------------------
    class UartMonitor;
        virtual uart_tx_if uart_tx;
        mailbox #(logic [8 + STOP_BITS:0]) tx_mbx;
        
        logic [7:0] data_buffer;
        logic parity_buffer;
        logic [STOP_BITS-1:0] stop_buffer;
     
        function new(virtual uart_tx_if uart_tx, mailbox #(logic [8 + STOP_BITS:0]) tx_mbx);
            this.tx_mbx = tx_mbx;
            this.uart_tx = uart_tx;
        endfunction

        task read_data();
            forever begin
                @(negedge uart_tx.tx);
                wait_half_bit(); // Lądowanie w środku bitu startu
                wait_bit();      // Skok do pierwszego bitu danych
                
                for(int i = 0; i < DATA_BITS; i++) begin
                    data_buffer[i] = uart_tx.tx;
                    wait_bit();
                end

                if(PARITY_CHECK) begin
                    parity_buffer = uart_tx.tx;
                    wait_bit();
                end

                for(int i = 0; i < STOP_BITS; i++) begin
                    stop_buffer[i] = uart_tx.tx;
                    wait_bit();
                end

                // Pakowanie i wysyłanie: {Stop, Parzystość, Dane}
                tx_mbx.put({stop_buffer, parity_buffer, data_buffer});
            end
        endtask

        task wait_half_bit();
            repeat(8) begin
                do begin
                    @(posedge uart_tx.clk);
                end while(uart_tx.tick_enable == 1'b0);
            end
        endtask

        task wait_bit();
            repeat(16) begin
                do begin
                    @(posedge uart_tx.clk);
                end while(uart_tx.tick_enable == 1'b0);
            end
        endtask
    endclass

    // --------------------------------------
    // 4. SCOREBOARD (SEDZIA)
    // --------------------------------------
    class UartScoreboard;
        mailbox #(logic [8 + STOP_BITS:0]) tx_mbx;
        mailbox #(logic [8 + STOP_BITS:0]) expected_mbx;
        int fails = 0;

        function new(mailbox #(logic [8 + STOP_BITS:0]) tx_mbx, mailbox #(logic [8 + STOP_BITS:0]) expected_mbx);
            this.tx_mbx = tx_mbx;
            this.expected_mbx = expected_mbx;
        endfunction

        task check();
            logic [8 + STOP_BITS:0] received_data;
            logic [8 + STOP_BITS:0] expected_val;
            
            forever begin
                tx_mbx.get(received_data);
                expected_mbx.get(expected_val);

                if(received_data == expected_val) begin
                    $display("[SCOREBOARD] PASS! Pelna zgodnosc ramki (Data: %h)", received_data[DATA_BITS-1:0]);
                end
                else begin
                    fails = fails + 1;
                    
                    if(received_data[DATA_BITS-1:0] != expected_val[DATA_BITS-1:0]) begin
                        $display("[SCOREBOARD] FAIL! DATA MISMATCH! Exp = %h | Rec = %h", 
                            expected_val[DATA_BITS-1:0], received_data[DATA_BITS-1:0]); 
                    end
                    if(PARITY_CHECK && (received_data[DATA_BITS] != expected_val[DATA_BITS])) begin
                        $display("[SCOREBOARD] FAIL! PARITY MISMATCH! Exp = %b | Rec = %b", 
                            expected_val[DATA_BITS], received_data[DATA_BITS]);
                    end
                    if(STOP_BITS != 1 && (received_data[DATA_BITS + STOP_BITS - 1 : DATA_BITS + 1] != expected_val[DATA_BITS + STOP_BITS - 1 : DATA_BITS + 1])) begin
                        $display("[SCOREBOARD] FAIL! STOP BIT MISMATCH! Exp = %b | Rec = %b", 
                            expected_val[DATA_BITS + STOP_BITS - 1 : DATA_BITS + 1], 
                            received_data[DATA_BITS + STOP_BITS - 1 : DATA_BITS + 1]);
                    end
                end
            end
        endtask
    endclass

    // --------------------------------------
    // INSTANCJE SPRZETOWE (DUT)
    // --------------------------------------
    tick_generator u_tick_generator (
        .clk(clk),
        .rst_n(rst_n),
        .tick(tick_enable)
    );

    assign vif.tick_enable = tick_enable;

    uart_tx #( 
        .DATA_BITS(DATA_BITS),
        .STOP_BITS(STOP_BITS),
        .PARITY_CHECK(PARITY_CHECK)
    ) u_uart_tx (
        .clk(clk),
        .rst_n(rst_n),
        .tick_enable(tick_enable),
        .data_in(vif.data_in),
        .tx_start(vif.tx_start),
        .tx(vif.tx),
        .tx_done(vif.tx_done)
    );

    // --------------------------------------
    // GLOWNY BLOK URUCHAMIAJACY (MAIN)
    // --------------------------------------
    initial begin
        UartItem item;
        UartDriver driver;
        UartMonitor monitor;
        UartScoreboard scoreboard;

        mailbox #(logic [8 + STOP_BITS:0]) tx_mbx;
        mailbox #(logic [8 + STOP_BITS:0]) expected_mbx;

        tx_mbx = new(10);
        expected_mbx = new(10);

        // 1. Reset
        rst_n = 1'b0;
        vif.tx_start = 1'b0;
        vif.data_in = '0;
        repeat(2) @(posedge clk);
        rst_n = 1'b1;

        // 2. Inicjalizacja klas
        driver = new(vif);
        item = new();
        monitor = new(vif, tx_mbx);
        scoreboard = new(tx_mbx, expected_mbx);

        // 3. Odpalenie procesów w tle
        fork 
            monitor.read_data();
            scoreboard.check();
        join_none

        // 4. Petla symulacyjna
        for(int i = 0; i < 5; i++) begin
            logic [8 + STOP_BITS:0] expected_vector;
            logic expected_parity;
            
            item.randomize();
            item.print();
            
            // Budowa poprawnego wektora dla Sedziego
            expected_parity = (PARITY_CHECK) ? ^item.data : 1'b0; 
            expected_vector = { {STOP_BITS{1'b1}}, expected_parity, item.data };
            
            expected_mbx.put(expected_vector);
            driver.drive(item);

            #2000;
        end

        // 5. Podsumowanie
        $display("\n===================================");
        if(scoreboard.fails > 0) begin
            $display("          TEST FAILED!!            ");
        end
        else begin
            $display("          TEST PASSED!!            ");
        end
        $display("===================================\n");
            
        $finish;
    end
endmodule