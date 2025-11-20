`timescale 1ns / 1ps

// Simplified SDRAM controller, focused on state machine and command generation.
// Based on typical values for a 100MHz SDRAM.
module sdram_controller (
    input  logic        clk,
    input  logic        reset,

    // CPU Interface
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
    output logic [1:0]  sdram_ba,
    output logic [11:0] sdram_a,
    inout  wire  [15:0] sdram_dq
);

    // SDRAM parameters (64Mbit, 4 banks, 16-bit wide)
    localparam ROW_BITS = 12;
    localparam COL_BITS = 8;
    localparam BANK_BITS = 2;

    // Timing parameters (in clock cycles @ 100MHz)
`ifdef SIMULATION
    localparam T_INIT_WAIT = 10; // Shorten for simulation
`else
    localparam T_INIT_WAIT = 20000; // 200us
`endif
    localparam T_RFC       = 7;
    localparam T_RP        = 2;
    localparam T_RCD       = 2;
    localparam T_CAS       = 2;
    localparam T_WR        = 2; // Write Recovery time
    localparam T_REFRESH   = 780; // ~7.8us

    // SDRAM Commands
    localparam CMD_NOP           = 4'b0111;
    localparam CMD_ACTIVE        = 4'b0011;
    localparam CMD_READ          = 4'b0101;
    localparam CMD_WRITE         = 4'b0100;
    localparam CMD_PRECHARGE     = 4'b0010;
    localparam CMD_AUTO_REFRESH  = 4'b0001;
    localparam CMD_LOAD_MODE_REG = 4'b0000;

    typedef enum logic [3:0] {
        S_INIT_WAIT, S_INIT_PRECHARGE, S_INIT_REFRESH, S_INIT_SET_MODE,
        S_IDLE, S_ACTIVATE, S_READ_WAIT, S_WRITE_CMD, S_WRITE_WAIT, S_PRECHARGE_WAIT
    } state_t;
    
    state_t state;
    logic [15:0] timer;
    logic [2:0] refresh_count;
    
    logic [15:0] write_data_reg;
    logic [15:0] read_data_reg;
    logic        is_read_op_reg;
    logic [BANK_BITS-1:0] bank_addr_reg;
    logic [ROW_BITS-1:0]  row_addr_reg;
    logic [COL_BITS-1:0]  col_addr_reg;
    
    // Decode address
    logic [BANK_BITS-1:0] bank_addr = addr[COL_BITS + ROW_BITS +: BANK_BITS];
    logic [ROW_BITS-1:0]  row_addr  = addr[COL_BITS +: ROW_BITS];
    logic [COL_BITS-1:0]  col_addr  = addr[0 +: COL_BITS];

    // Assign physical SDRAM clock and CKE
    assign sdram_clk = clk;
    assign sdram_cke = 1'b1;

    // Data bus handling
    assign sdram_dq = (state == S_WRITE_CMD) ? write_data_reg : 16'hZZZZ;
    assign read_data = read_data_reg;
    
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_INIT_WAIT;
            timer <= 0;
            refresh_count <= 0;
            read_data_reg <= 16'h0;
        end else begin
            timer <= timer + 1;
            
            case(state)
                S_INIT_WAIT: if (timer == T_INIT_WAIT) begin state <= S_INIT_PRECHARGE; timer <= 0; end
                S_INIT_PRECHARGE: if (timer == T_RP) begin state <= S_INIT_REFRESH; refresh_count <= 0; timer <= 0; end
                S_INIT_REFRESH: if (timer == T_RFC) begin
                    timer <= 0;
                    if (refresh_count == 7) state <= S_INIT_SET_MODE;
                    else begin state <= S_INIT_REFRESH; refresh_count <= refresh_count + 1; end
                end
                S_INIT_SET_MODE: if (timer == 2) begin state <= S_IDLE; timer <= 0; end
                S_IDLE: begin
                    if (read_req || write_req) begin
                        state <= S_ACTIVATE;
                        timer <= 0;
                        write_data_reg <= write_data;
                        is_read_op_reg <= read_req;
                        bank_addr_reg  <= bank_addr;
                        row_addr_reg   <= row_addr;
                        col_addr_reg   <= col_addr;
                    end
                end
                S_ACTIVATE: if (timer == T_RCD) begin
                    timer <= 0;
                    if (is_read_op_reg) state <= S_READ_WAIT;
                    else state <= S_WRITE_CMD;
                end
                S_READ_WAIT: if (timer == T_CAS) begin
                    read_data_reg <= sdram_dq;
                    state <= S_PRECHARGE_WAIT;
                    timer <= 0;
                end
                S_WRITE_CMD: begin
                    state <= S_WRITE_WAIT;
                    timer <= 0;
                end
                S_WRITE_WAIT: if (timer == T_WR) begin
                    state <= S_PRECHARGE_WAIT;
                    timer <= 0;
                end
                S_PRECHARGE_WAIT: if (timer == T_RP) begin
                    state <= S_IDLE;
                    timer <= 0;
                end
            endcase
        end
    end
    
    always_comb begin
        {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_NOP;
        sdram_ba = 2'b0;
        sdram_a = 12'b0;
        wait_request = 1'b1;
        
        case(state)
            S_INIT_PRECHARGE: {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_PRECHARGE;
            S_INIT_REFRESH: {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_AUTO_REFRESH;
            S_INIT_SET_MODE: begin
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_LOAD_MODE_REG;
                // Mode: Burst=1, CAS=2
                sdram_a = 12'b000000100000;
            end
            S_IDLE: wait_request = 1'b0;
            S_ACTIVATE: begin
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_ACTIVE;
                sdram_ba = bank_addr_reg;
                sdram_a = row_addr_reg;
            end
            S_READ_WAIT: begin
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_READ;
                sdram_ba = bank_addr_reg;
                sdram_a = {4'b0, col_addr_reg};
            end
            S_WRITE_CMD: begin
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_WRITE;
                sdram_ba = bank_addr_reg;
                sdram_a = {4'b0, col_addr_reg};
            end
            S_WRITE_WAIT: begin
                // This state is for write recovery time (tWR). No command is issued.
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_NOP;
            end
            S_PRECHARGE_WAIT: begin
                {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} = CMD_PRECHARGE;
                sdram_a = 12'h400; // A10=1 to precharge all banks
            end
        endcase
    end
endmodule
