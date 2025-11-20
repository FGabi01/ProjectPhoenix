// File: src/sdram_controller.sv
`timescale 1ns / 1ps

module sdram_controller (
    input  logic        clk,            // System Clock (133MHz) - Logic
    input  logic        clk_sdram,      // Phase Shifted Clock - Pin Driver
    input  logic        reset,

    // CPU/Cache Interface
    input  logic [23:0] addr,
    input  logic        read_req,
    input  logic        write_req,
    input  logic [15:0] write_data,
    output logic [15:0] read_data,
    output logic        wait_request,   

    // SDRAM Physical Interface
    output logic        sdram_clk,      
    output logic        sdram_cke,
    output logic        sdram_cs_n,
    output logic        sdram_ras_n,
    output logic        sdram_cas_n,
    output logic        sdram_we_n,
    output logic [1:0]  sdram_dqm,      // Added DQM
    output logic [1:0]  sdram_ba,
    output logic [11:0] sdram_a,
    inout  wire  [15:0] sdram_dq
);

    // SDRAM Timing Parameters (133MHz / 7.5ns)
    localparam T_INIT_WAIT = 27000; 
    localparam T_RP        = 3;        
    localparam T_RFC       = 9;       
    localparam T_RCD       = 3;       
    localparam T_CAS       = 3;       
    localparam T_WR        = 2;        
    localparam T_REFRESH   = 2000; // Refresh every ~15us

    // Commands {CS_N, RAS_N, CAS_N, WE_N}
    localparam CMD_NOP           = 4'b0111;
    localparam CMD_ACTIVE        = 4'b0011;
    localparam CMD_READ          = 4'b0101;
    localparam CMD_WRITE         = 4'b0100;
    localparam CMD_PRECHARGE     = 4'b0010;
    localparam CMD_AUTO_REFRESH  = 4'b0001;
    localparam CMD_LOAD_MODE_REG = 4'b0000;

    // State Definitions
    typedef enum logic [3:0] {
        S_INIT_WAIT, S_INIT_PRECHARGE, S_INIT_REFRESH, S_INIT_SET_MODE,
        S_IDLE, S_ACTIVATE, S_READ_WAIT, S_WRITE_CMD, S_WRITE_WAIT, S_PRECHARGE_WAIT
    } state_t;

    state_t state;
    logic [15:0] timer;
    logic [3:0]  refresh_count;
    
    // Data Path Registers
    logic [15:0] write_data_reg;
    logic [15:0] read_data_reg;
    logic        is_read_op_reg;
    logic        dq_output_enable; // Controls Tristate

    // Address Parsing
    logic [1:0]  bank_addr;
    logic [11:0] row_addr;
    logic [7:0]  col_addr;

    assign bank_addr = addr[23:22]; // Simplified for example (adjust based on your map)
    assign row_addr  = addr[21:10];
    assign col_addr  = addr[9:0]; // Using lower bits for col

    // --- Physical Output Assignments ---
    // 1. Clock passed through from PLL c1
    assign sdram_clk = clk_sdram;
    // 2. CKE always high
    assign sdram_cke = 1'b1;
    // 3. DQM always low (active) to enable data
    assign sdram_dqm = 2'b00;
    // 4. Tristate DQ bus
    assign sdram_dq  = dq_output_enable ? write_data_reg : 16'hZZZZ;
    // 5. Read Data Output
    assign read_data = read_data_reg;
    // 6. Wait Request (Combinational for immediate backpressure)
    assign wait_request = (state != S_IDLE);

    // --- Registered Command/Control Logic ---
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_INIT_WAIT;
            timer <= 0;
            refresh_count <= 0;
            read_data_reg <= 0;
            write_data_reg <= 0;
            dq_output_enable <= 0;
            
            // Reset Outputs to NOP
            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_NOP;
            sdram_ba <= 0;
            sdram_a  <= 0;
        end else begin
            // Default: Maintain NOP on outputs to create command pulses
            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_NOP;
            
            timer <= timer + 1;

            case(state)
                // ---------------------------------------------------------
                // Initialization
                // ---------------------------------------------------------
                S_INIT_WAIT: begin
                    if (timer >= T_INIT_WAIT) begin 
                        state <= S_INIT_PRECHARGE;
                        timer <= 0;
                        // Issue Precharge Command on transition
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_PRECHARGE;
                        sdram_a[10] <= 1'b1; // All Banks
                    end
                end

                S_INIT_PRECHARGE: begin
                    if (timer >= T_RP) begin 
                        state <= S_INIT_REFRESH;
                        refresh_count <= 0; 
                        timer <= 0;
                        // Issue Refresh Command on transition
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_AUTO_REFRESH;
                    end
                end

                S_INIT_REFRESH: begin
                    if (timer >= T_RFC) begin
                        if (refresh_count == 8) begin
                            state <= S_INIT_SET_MODE;
                            timer <= 0;
                            // Issue Mode Set Command
                            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_LOAD_MODE_REG;
                            // CAS=3, Burst=1, Sequential
                            sdram_a <= 12'b000_0_00_011_0_000; 
                        end else begin
                            refresh_count <= refresh_count + 1;
                            timer <= 0;
                            // Issue Refresh Command (Repeat)
                            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_AUTO_REFRESH;
                        end
                    end
                end

                S_INIT_SET_MODE: begin
                    if (timer >= 2) begin // tMRD
                        state <= S_IDLE;
                        timer <= 0;
                    end
                end

                // ---------------------------------------------------------
                // Normal Operation
                // ---------------------------------------------------------
                S_IDLE: begin
                    // Refresh Priority
                    if (timer >= T_REFRESH) begin
                        state <= S_INIT_REFRESH;
                        refresh_count <= 8; // Do 1 refresh
                        timer <= 0;
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_AUTO_REFRESH;
                    end 
                    // Read/Write Request
                    else if (read_req || write_req) begin
                        state <= S_ACTIVATE;
                        timer <= 0;
                        is_read_op_reg <= read_req;
                        write_data_reg <= write_data;
                        
                        // Issue ACTIVATE Command
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_ACTIVE;
                        sdram_ba <= bank_addr;
                        sdram_a  <= row_addr;
                    end
                end

                S_ACTIVATE: begin
                    if (timer >= T_RCD) begin
                        timer <= 0;
                        sdram_ba <= bank_addr;
                        // Column Addr + A10 Low (No Auto-Precharge)
                        sdram_a  <= {4'b0, col_addr}; 
                        sdram_a[10] <= 1'b0; 

                        if (is_read_op_reg) begin
                            state <= S_READ_WAIT;
                            // Issue READ Command
                            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_READ;
                        end else begin
                            state <= S_WRITE_CMD;
                            // Issue WRITE Command
                            {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_WRITE;
                            dq_output_enable <= 1'b1; // Enable Output Bus
                        end
                    end
                end

                S_READ_WAIT: begin
                    // Wait for CAS Latency (CL=3)
                    // Data available on pin 1 cycle before we register it? 
                    // Simple: Wait CL, then capture.
                    if (timer >= T_CAS) begin
                        read_data_reg <= sdram_dq; // Capture Data
                        state <= S_PRECHARGE_WAIT;
                        timer <= 0;
                        // Issue PRECHARGE Command
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_PRECHARGE;
                        sdram_a[10] <= 1'b0; // Single bank
                    end
                end

                S_WRITE_CMD: begin
                    // Write command was pulsed in previous state transition.
                    // We just hold here to ensure Data is driven long enough.
                    state <= S_WRITE_WAIT;
                    timer <= 0;
                end

                S_WRITE_WAIT: begin
                    if (timer >= T_WR) begin
                        state <= S_PRECHARGE_WAIT;
                        timer <= 0;
                        dq_output_enable <= 1'b0; // Turn off Tri-state
                        // Issue PRECHARGE Command
                        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} <= CMD_PRECHARGE;
                        sdram_a[10] <= 1'b0;
                    end
                end

                S_PRECHARGE_WAIT: begin
                    if (timer >= T_RP) begin
                        state <= S_IDLE;
                        timer <= 0;
                    end
                end
            endcase
        end
    end

endmodule