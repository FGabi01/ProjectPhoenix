`timescale 1ns / 1ps

// L1 Cache (Direct-Mapped, Write-Through, No-Write-Allocate)
module l1_cache (
    input  logic        clk,
    input  logic        reset,

    // CPU Interface
    input  logic [23:0] cpu_addr,
    input  logic        cpu_read_req,
    input  logic        cpu_write_req,
    input  logic [15:0] cpu_write_data,
    output logic [15:0] cpu_read_data,
    output logic        cpu_wait_request,

    // SDRAM Controller Interface
    output logic [23:0] sdram_addr,
    output logic        sdram_read_req,
    output logic        sdram_write_req,
    output logic [15:0] sdram_write_data,
    input  logic [15:0] sdram_read_data,
    input  logic        sdram_wait_request
);

    localparam LINE_COUNT = 256;
    localparam INDEX_BITS = 8;
    localparam TAG_BITS   = 24 - INDEX_BITS;

    logic [TAG_BITS-1:0] tag_ram [LINE_COUNT-1:0];
    logic [15:0]         data_ram [LINE_COUNT-1:0];
    logic                valid_ram [LINE_COUNT-1:0];

    logic [TAG_BITS-1:0]   addr_tag;
    logic [INDEX_BITS-1:0] addr_index;
	 assign addr_index = cpu_addr[0 +: INDEX_BITS];
	 assign addr_tag = cpu_addr[INDEX_BITS +: TAG_BITS];

    typedef enum logic [2:0] { S_IDLE, S_COMPARE, S_ALLOCATE, S_WRITE, S_READ_HIT } state_t;
    state_t state;
    
    // Pipelining registers for synchronous memory access
    logic [INDEX_BITS-1:0] addr_index_reg;
    logic [TAG_BITS-1:0]   addr_tag_reg;
    logic                  cpu_read_req_reg;
    logic                  cpu_write_req_reg;
    logic                  hit;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            // NOTE: Rely on BRAM initialization to all zeros. The explicit
            // reset of valid_ram is removed to allow BRAM inference.
        end else begin
            // Pipeline input signals for one-cycle delay
            addr_index_reg    <= addr_index;
            addr_tag_reg      <= addr_tag;
            cpu_read_req_reg  <= cpu_read_req;
            cpu_write_req_reg <= cpu_write_req;

            // Synchronous hit calculation (uses registered inputs from previous cycle)
            hit <= valid_ram[addr_index_reg] && (tag_ram[addr_index_reg] == addr_tag_reg);

            case(state)
                S_IDLE:
                    if (cpu_read_req || cpu_write_req) begin
                        state <= S_COMPARE;
                    end
                S_COMPARE: begin
                    // Decisions are based on the pipelined request from the previous cycle
                    if (cpu_read_req_reg) begin
                        if (hit) state <= S_READ_HIT;
                        else state <= S_ALLOCATE;
                    end else begin // cpu_write_req_reg
                        state <= S_WRITE; // Write-through, always go to SDRAM
                    end
                end
                S_ALLOCATE: begin // Waiting for SDRAM read
                    if (!sdram_wait_request) begin
                        data_ram[addr_index_reg] <= sdram_read_data;
                        tag_ram[addr_index_reg] <= addr_tag_reg;
                        valid_ram[addr_index_reg] <= 1'b1;
                        state <= S_IDLE;
                    end
                end
                S_WRITE: begin // Waiting for SDRAM write
                    if (!sdram_wait_request) begin
                        if (hit) data_ram[addr_index_reg] <= cpu_write_data; // Update cache on write hit
                        state <= S_IDLE;
                    end
                end
                S_READ_HIT: state <= S_IDLE;
            endcase

            // Register the read data output to allow RAM inference
            if (state == S_COMPARE && cpu_read_req_reg && hit) begin
                cpu_read_data <= data_ram[addr_index_reg];
            end else if (state == S_ALLOCATE && !sdram_wait_request) begin
                cpu_read_data <= sdram_read_data;
            end
        end
    end
    
    assign cpu_wait_request = (state != S_IDLE);

    assign sdram_addr = {addr_tag_reg, addr_index_reg};
    assign sdram_read_req = (state == S_ALLOCATE);
    assign sdram_write_req = (state == S_WRITE); 
    assign sdram_write_data = cpu_write_data;

endmodule
