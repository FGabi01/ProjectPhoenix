# Project Phoenix: TODO List

## Phase 0: Architecture & Tooling
- [X] Define System Architecture & create Assembler.

## Phase 1: The Math Engine
- [X] Implement `alu.sv` & `tb_alu.sv` (ADD, SUB, Logic, Flags).
- [X] Add `SHL` and `SHR` logic and test vectors to ALU.
- [X] Create `reg_file.sv` & `tb_reg_file.sv`.
- [X] Create `segment_regs.sv` & `tb_segment_regs.sv`.

## Phase 2: Control Logic
- [X] Implement `decoder.sv` & `tb_decoder.sv`.
- [X] Create `pc_unit.sv` & `tb_pc_unit.sv`.

## Phase 3: Pipeline Construction
- [X] Build Fetch & Decode stages with `if_id` register.
- [X] Build Execute stage with `id_ex` & `ex_mem` registers.
- [X] Create `cpu_tb.sv` for pipeline integration testing.

## Phase 4: Hazards & Memory
- [X] Add `ram_internal.sv` and `mem_stage.sv` & test with `cpu_tb.sv`.
- [X] Implement `hazard_unit.sv` & verify with `cpu_tb.sv`.
- [X] Implement `forwarding_unit.sv` & verify with `cpu_tb.sv`.

## Phase 5: External World
- [X] Implement `sdram_controller.sv` & `tb_sdram.sv`.
- [X] Create `l1_cache.sv` & `tb_cache.sv`.
- [X] Implement `uart_tx.sv` for serial transmission (115200 8N1).
- [X] Implement `uart_rx.sv` for serial reception (115200 8N1).
- [X] Create `tb_uart.sv` to test both modules.

## Phase 6: System Boot & Integration
- [X] Create `boot_rom.sv` & `tb_boot_rom.sv`.
- [X] Implement `mmio_decoder.sv` to route peripheral access.
- [X] Integrate all components in `top.sv` for synthesis.

## Phase 7: Interrupts & Exceptions
- [X] Implement exception logic & verify with `cpu_tb.sv`.

## Phase 8: ISA Finalization
- [X] Fully implement `DIV` instruction in ALU.

## Phase 9: Finalization & Synthesis
- [x] Synthesize the final design for the target FPGA.
- [x] Develop a comprehensive test bootrom for hardware validation.
- [x] Write the final bootrom with a defined application.

## Future Work
- [x] Support separate .text and .data sections (e.g. .text at 0x0... and .data at 0x1...).
  - [ ] Update ISA to formally define `.text` and `.data` sections.
  - [ ] Update assembler to support section directives (`.text`, `.data`).
  - [ ] Update assembler to generate separate output files for each section, to be loaded at synthesis time.
