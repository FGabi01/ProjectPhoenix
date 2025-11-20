`timescale 1ns / 1ps

// A simple behavioral model of an SDRAM chip for simulation.
// It is not cycle-accurate but responds to basic commands from the controller.
module sdram_model (
    input  logic        clk, // This is sdram_clk
    input  logic        cke,
    input  logic        cs_n,
    input  logic        ras_n,
    input  logic        cas_n,
    input  logic        we_n,
    input  logic [1:0]  ba,
    input  logic [11:0] a,
    inout  wire  [15:0] dq
);

    // Use an associative array for memory to save simulation resources.
    // It will only store addresses that are written to.
    logic [15:0] mem [logic [21:0]];

    // SDRAM Commands
    localparam CMD_ACTIVE = 4'b0011;
    localparam CMD_READ   = 4'b0101;
    localparam CMD_WRITE  = 4'b0100;

    logic [3:0] command;
    assign command = {cs_n, ras_n, cas_n, we_n};

    logic [11:0] active_row [0:3];
    logic [21:0] current_addr;
    logic [2:0]  read_latency;
    logic        is_reading;
    logic [15:0] read_data_out;

    // The data bus is driven by this model only during a read operation.
    // Otherwise, it is high-impedance (Z), allowing the controller to drive it.
    assign dq = is_reading ? read_data_out : 16'hZZZZ;

    always @(posedge clk) begin
        if (cke && !cs_n) begin // Command only valid if chip is selected and enabled
            case (command)
                CMD_ACTIVE: begin
                    active_row[ba] <= a;
                end
                CMD_WRITE: begin
                    // Column address is in `a` during write command. Reconstruct address.
                    current_addr <= {ba, active_row[ba], a[7:0]};
                    mem[current_addr] <= dq;
                end
                CMD_READ: begin
                    current_addr <= {ba, active_row[ba], a[7:0]};
                    read_latency <= 2; // Start CAS latency countdown of 2 cycles
                end
            endcase
        end

        // Handle read data output
        if (read_latency > 0) begin
            read_latency <= read_latency - 1;
            if (read_latency == 1) begin // On the last cycle of latency
                is_reading <= 1'b1;
                // Look up data using the address captured when READ was issued
                if (mem.exists(current_addr)) begin
                    read_data_out <= mem[current_addr];
                end else begin
                    read_data_out <= 16'hDEAD; // Default value for uninitialized memory
                end
            end
        end else begin
            is_reading <= 1'b0;
        end
    end

endmodule
