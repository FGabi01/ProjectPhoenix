`timescale 1ns / 1ps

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
    // SDRAM Interface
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

    // --- MEMORY ARRAYS ---
    // No reset on these to ensure Block RAM inference
    logic [TAG_BITS-1:0] tag_ram  [LINE_COUNT-1:0];
    logic [15:0]         data_ram [LINE_COUNT-1:0];
    // Valid bits needs reset -> Registers
    logic                valid_ram [LINE_COUNT-1:0];

    // Internal Signals
    logic [TAG_BITS-1:0] ram_out_tag;
    logic [15:0]         ram_out_data;
    logic [INDEX_BITS-1:0] ram_index_mux; // <--- CRITICAL FIX
    logic                data_write_en;
    logic                tag_write_en;
    logic [15:0]         ram_write_data_mux;
    
    // Addressing
    logic [TAG_BITS-1:0]   addr_tag;
    logic [INDEX_BITS-1:0] addr_index;
    assign addr_index = cpu_addr[0 +: INDEX_BITS];
    assign addr_tag   = cpu_addr[INDEX_BITS +: TAG_BITS];

    // State Machine
    typedef enum logic [2:0] { S_IDLE, S_COMPARE, S_ALLOCATE, S_WRITE, S_READ_HIT } state_t;
    state_t state;

    // Pipeline Registers
    logic [INDEX_BITS-1:0] addr_index_reg;
    logic [TAG_BITS-1:0]   addr_tag_reg;
    logic                  cpu_read_req_reg;
    logic                  cpu_write_req_reg;
	 logic [15:0]           cpu_write_data_reg;

    logic hit_comb;

    // -------------------------------------------------------------------
    // CRITICAL FIX: RAM Address Mux
    // If we are in IDLE, feed the CURRENT cpu_addr to the RAM.
    // This ensures that when we clock into S_COMPARE, the RAM has 
    // already latched the correct address.
    // -------------------------------------------------------------------
    assign ram_index_mux = (state == S_IDLE) ? addr_index : addr_index_reg;

    // Data RAM Inference
    always_ff @(posedge clk) begin
        if (data_write_en) begin
            data_ram[ram_index_mux] <= ram_write_data_mux;
        end
        ram_out_data <= data_ram[ram_index_mux];
    end

    // Tag RAM Inference
    always_ff @(posedge clk) begin
        if (tag_write_en) begin
            tag_ram[ram_index_mux] <= addr_tag_reg;
        end
        ram_out_tag <= tag_ram[ram_index_mux];
    end

    // Hit Detection (Compares synchronous RAM output with registered Tag)
    assign hit_comb = valid_ram[addr_index_reg] && (ram_out_tag == addr_tag_reg);

    // Main FSM
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            for (int i = 0; i < LINE_COUNT; i++) valid_ram[i] <= 1'b0;
            cpu_read_data <= 16'd0;
            // Reset registers
            addr_index_reg <= '0;
            addr_tag_reg   <= '0;
            cpu_read_req_reg <= 0;
            cpu_write_req_reg <= 0;
        end else begin
            // Pipeline Inputs
            addr_index_reg    <= addr_index;
            addr_tag_reg      <= addr_tag;
            cpu_read_req_reg  <= cpu_read_req;
            cpu_write_req_reg <= cpu_write_req;
				cpu_write_data_reg <= cpu_write_data;

            case(state)
                S_IDLE: begin
                    if (cpu_read_req || cpu_write_req) begin
                        state <= S_COMPARE;
                    end
                end

                S_COMPARE: begin
                    if (cpu_read_req_reg) begin
                        if (hit_comb) begin 
                            state <= S_READ_HIT;
                            cpu_read_data <= ram_out_data;
                        end else begin
                            state <= S_ALLOCATE;
                        end
                    end else begin // Write
                        state <= S_WRITE;
                    end
                end

                S_ALLOCATE: begin
                    if (!sdram_wait_request) begin
                        valid_ram[addr_index_reg] <= 1'b1;
                        cpu_read_data <= sdram_read_data;
                        state <= S_READ_HIT;
                    end
                end

                S_WRITE: begin
                    if (!sdram_wait_request) begin
                        state <= S_IDLE;
                    end
                end

                S_READ_HIT: state <= S_IDLE;
            endcase
        end
    end
    
    // Control Signal Logic
    always_comb begin
        data_write_en = 1'b0;
        tag_write_en  = 1'b0;
        ram_write_data_mux = 16'd0;

        if (state == S_ALLOCATE && !sdram_wait_request) begin
            data_write_en = 1'b1;
            tag_write_en  = 1'b1;
            ram_write_data_mux = sdram_read_data;
        end
        else if (state == S_WRITE && !sdram_wait_request && hit_comb) begin
            data_write_en = 1'b1;
            ram_write_data_mux = cpu_write_data_reg;
        end
    end

    assign cpu_wait_request = (state != S_IDLE);
    assign sdram_addr = {addr_tag_reg, addr_index_reg};
    assign sdram_read_req = (state == S_ALLOCATE);
    assign sdram_write_req = (state == S_WRITE);
    assign sdram_write_data = cpu_write_data_reg;

endmodule