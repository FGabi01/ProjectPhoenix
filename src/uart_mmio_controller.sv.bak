module uart_mmio_controller (
    input  logic        clk,
    input  logic        reset,

    // CPU Interface
    input  logic [15:0] cpu_addr,       // From ALU Result
    input  logic        mem_read_req,
    input  logic        mem_write_req,
    input  logic [15:0] cpu_data_in,
    output logic [15:0] mmio_read_data,

    // UART Hardware Interface
    input  logic        uart_rx_valid_pulse, // 1-cycle pulse from UART RX
    input  logic [7:0]  uart_rx_data,        // Data from UART RX
    input  logic        uart_tx_busy,        // From UART TX
    output logic        uart_tx_start,       // Trigger for UART TX
    output logic [7:0]  uart_tx_data         // Data to UART TX
);

    // --- 1. The Sticky Bit Logic (Fixes the Freeze) ---
    logic       rx_data_available;
    logic [7:0] rx_buffer;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_data_available <= 1'b0;
            rx_buffer <= 8'h00;
        end else begin
            // If UART hardware says "New Data", grab it and RAISE the flag
            if (uart_rx_valid_pulse) begin
                rx_buffer <= uart_rx_data;
                rx_data_available <= 1'b1; 
            end
            // If CPU Reads the Data Register (0xFF10), CLEAR the flag
            else if (mem_read_req && (cpu_addr == 16'hFF10)) begin
                rx_data_available <= 1'b0;
            end
        end
    end

    // --- 2. TX Logic ---
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            uart_tx_start <= 1'b0;
            uart_tx_data <= 8'h00;
        end else begin
            uart_tx_start <= 1'b0; // Default to 0 (Pulse)
            // If CPU Writes to Data Register (0xFF10), start TX
            if (mem_write_req && (cpu_addr == 16'hFF10)) begin
                uart_tx_data <= cpu_data_in[7:0];
                uart_tx_start <= 1'b1;
            end
        end
    end

    // --- 3. Read MUX (Matches Assembly Map) ---
    always_comb begin
        mmio_read_data = 16'h0000;
        
        // Address 0xFF10: DATA Register
        if (cpu_addr == 16'hFF10) begin
            mmio_read_data = {8'h00, rx_buffer};
        end
        
        // Address 0xFF11: STATUS Register
        // Bit 1: RX_VALID (Sticky)
        // Bit 0: TX_BUSY  (Live)
        else if (cpu_addr == 16'hFF11) begin
            mmio_read_data = {14'b0, rx_data_available, uart_tx_busy};
        end
    end

endmodule