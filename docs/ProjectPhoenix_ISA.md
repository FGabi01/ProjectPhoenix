# Project Phoenix: 16-Bit ISA Specification (V3.0)

## 1.0 Overview

This document specifies the Instruction Set Architecture (ISA) for the Project Phoenix CPU (Version 3.0). It describes a 16-bit, fixed-width architecture designed for FPGA implementation.

**Key Update (V3.0):** This revision formalizes the memory map to include dedicated, read-only `.text` (code) and `.data` sections, loaded at synthesis time. This complements the existing **Segmented Memory Model**, which is used to access SDRAM and MMIO.

### 1.1 Core Architectural Features

- **Word Size:** 16 bits
    
- **Instruction Size:** 16 bits (Fixed-width)
    
- **Logical Address Space:** 64K Words (16-bit internal pointers)
    
- **Physical Address Space:** 16 MBytes (24-bit external bus, byte-addressable)
    
- **Pipeline:** 5-Stage (IF, ID, EX, MEM, WB)
    
- **Execution Model:** Conditional execution on all instructions (except `HLT` and `LDI`).
    
- **Memory Access:** Load/Store Architecture (Memory accessed only via `LDR`/`STR`).
    

## 2.0 Registers

### 2.1 General Purpose Registers (GPR)

There are 16 general-purpose registers, each 16 bits wide.

|Register|Name|Function|
|---|---|---|
|`R0`|`Zero Register`|Hardwired to `0x0000`. Writes are ignored. Reads return zero.|
|`R1` - `R12`|`General Purpose`|Can be used for any data or addressing.|
|`R13`|`SP` (suggested)|Stack Pointer.|
|`R14`|`LR` (suggested)|Link Register (for subroutines).|
|`R15`|`PC`|**Program Counter.** Holds the 16-bit _logical_ **byte** address of the next instruction. Since all instructions are 16-bits wide (2 bytes), the PC should always hold an even address. It is incremented by 2 to fetch the next sequential instruction.|

### 2.2 Segment Registers (Memory Mapped)

To bridge the 16-bit logical address to the 24-bit physical SDRAM, two 8-bit Segment Registers are defined. These are mapped to the high I/O address space.

|Register|Size|Address|Description|
|---|---|---|---|
|**CS**|8-bit|`0xFFF0`|**Code Segment.** Upper 8 bits of Instruction Fetch address.|
|**DS**|8-bit|`0xFFF1`|**Data Segment.** Upper 8 bits of Load/Store data address.|

**Physical Address Calculation:**

$$\text{Physical Address (24-bit)} = \{ \text{Segment\_Reg}[7:0], \text{Logical\_Addr}[15:0] \}$$

### 2.3 Status Register (SR)

The `SR` holds the ALU flags.

|Bit|Flag|Name|Description|
|---|---|---|---|
|`[0]`|`Z`|**Zero**|Set if result is `0x0000`.|
|`[1]`|`N`|**Negative**|Set if result bit 15 is `1`.|
|`[2]`|`C`|**Carry**|Set if ADD overflows or SUB does not borrow.|
|`[3]`|`V`|**Overflow**|Set if signed arithmetic overflows.|

## 3.0 Conditional Execution

All instructions (except `HLT` and `LDI`) use bits `[11:8]` for condition codes.

|Code|Mnemonic|Description|Flags|
|---|---|---|---|
|`0000`|`EQ`|Equal|`Z == 1`|
|`0001`|`NE`|Not Equal|`Z == 0`|
|`0010`|`GE`|Signed >=|`N == V`|
|`0011`|`GT`|Signed >|`Z == 0 && N == V`|
|`0100`|`LE`|Signed <=|`Z == 1|
|`0101`|`LT`|Signed <|`N != V`|
|`1110`|`AL`|**Always**|(Default)|
|`1111`|`NV`|**Never**|(Forces NOP)|

## 4.0 Instruction Formats

### 4.1 R-Type (Register)

Used for ALU and Memory operations. `[Opcode 15:12] [Cond 11:8] [Rd 7:4] [Rs 3:0]`

### 4.2 I-Type (Shift Immediate)

Used for Shifts. `[Opcode 15:12] [Cond 11:8] [Rd 7:4] [Imm 3:0]`

### 4.3 B-Type (Branch)

Used for `B` (Branch). Offset is in `Rs`. `[Opcode 15:12] [Cond 11:8] [Rs 7:4] [Unused 3:0]`

### 4.4 L-Type (Load Immediate)

Used for `LDI`. **Unconditional.** `[Opcode 15:12] [Rd 11:8] [Imm 7:4] [Shift 3:0]`

### 4.5 C-Type (Control)

Used for `HLT`. `[Opcode 15:12] [Cond 11:8] [Unused 7:0]`

## 5.0 Instruction Set Summary

|Opcode|Mnemonic|Format|Operation|Flags|
|---|---|---|---|---|
|`0000`|`HLT`|C|`if(Cond) Halt Execution`|-|
|`0001`|`CPY`|R|`Rd = Rs`|Flags Cleared|
|`0010`|`LDR`|R|`Rd = Mem[{DS, Rs}]` (Load from address in Rs)|-|
|`0011`|`STR`|R|`Mem[{DS, Rd}] = Rs` (Store Rs to address in Rd)|-|
|`0100`|`ADD`|R|`Rd = Rd + Rs`|Z,N,C,V|
|`0101`|`SUB`|R|`Rd = Rd - Rs`|Z,N,C,V|
|`0110`|`MUL`|R|`Rd = Rd * Rs` (Multi-cycle)|Z,N|
|`0111`|`DIV`|R|`Rd = Rd / Rs` (Multi-cycle)|Z,N|
|`1000`|`AND`|R|`Rd = Rd & Rs`|Z,N|
|`1001`|`OR`|R|`Rd = Rd | Rs`|Z,N|
|`1010`|`XOR`|R|`Rd = Rd ^ Rs`|Z,N|
|`1011`|`INV`|R|`Rd = ~Rd`|Z,N|
|`1100`|`SHR`|I|`Rd = Rd >> Imm`|Flags Cleared|
|`1101`|`SHL`|I|`Rd = Rd << Imm`|Flags Cleared|
|`1110`|`B`|B|`if(Cond) PC = Rs`|-|
|`1111`|`LDI`|L|`Rd = Rd + (Imm << Shift)`|-|

**Note on NOP:** The `HLT` instruction is conditional. To perform an unconditional halt, use `HLTAL`. The canonical `NOP` (No Operation) instruction is `HLTNV` (HLT with a Never condition), which guarantees the halt condition is never met.

### 5.1 Assembler Directives

The Phoenix Assembler supports several directives for organizing code and data.

|Directive|Syntax|Description|
|---|---|---|
|`.text`|`.text`|Switches the current section to the `.text` section for executable code.|
|`.data`|`.data`|Switches the current section to the `.data` section for initialized data.|
|`.word`|`.word <val1>, <val2>, ...`|Reserves one or more 16-bit words in the `.data` section, initialized to the specified values. Values can be constants or labels.|
|`.string`|`.string "my string"`|Reserves space in the `.data` section for an ASCII string, automatically null-terminated and padded to an even number of bytes.|

## 6.0 System Memory Map (V3.0)

The implementation uses a **24-bit Physical Address Space**.

### 6.1 Global Physical Map

|Physical Address|Description|Note|
|---|---|---|
|`0x00_0000` - `0x00_1FFF`|**`.text` Section ROM**|8KB for instructions. Read-only. (CS=0x00)|
|`0x01_0000` - `0x01_1FFF`|**`.data` Section ROM**|8KB for initialized data. Read-only. (DS=0x01)|
|`0x00_2000` - `0x00_FFFF`|**Reserved**| |
|`0x01_2000` - `0xFE_FFFF`|**External SDRAM**|Main memory. Cached.|
|`0xFF_0000` - `0xFF_FEFF`|**Reserved**|Future Expansion.|
|`0xFF_FF00` - `0xFF_FFFF`|**Memory Mapped I/O**|Peripherals. Uncached. (DS=0xFF)|

### 6.2 MMIO Peripheral Map (DS must be `0xFF`)

When `DS` is set to `0xFF`, logical addresses `0xFF00`-`0xFFFF` map here.

|Logical Addr|Peripheral|R/W|Description|
|---|---|---|---|
|`0xFF00`|LEDs|W|Write 4 bits to LEDs.|
|`0xFF01`|Keys|R|Read 4 bits from Buttons.|
|`0xFF02`|Switches|R|Read 4 bits from Switches.|
|`0xFF03`|Buzzer|W|Write 1 to beep.|
|`0xFF10`|UART TX|R/W|Write: TX Data. Read: TX Busy Status (0=Ready).|
|`0xFF11`|UART RX Status|R|Read RX Status Register (e.g., bit 1 for Data Ready).|
|`0xFF12`|UART RX Data|R|Read 8-bit received character.|
|`0xFF20`|7-Seg Data|W|Segment lines.|
|`0xFF21`|7-Seg Dig|W|Digit Select lines.|
|`0xFF30`|PS/2 Data|R/W|Keyboard Data.|
|`0xFF31`|PS/2 Clk|R/W|Keyboard Clock.|
|`0xFFF0`|**CS_REG**|R/W|**Code Segment Register** (Reset=0).|
|`0xFFF1`|**DS_REG**|R/W|**Data Segment Register** (Reset=0).|

## 7.0 Pipeline & Execution Notes

### 7.1 Data Forwarding (V2.1)

Unlike V2.0, the V2.1 architecture implements **Full Data Forwarding**.

- **ALU-to-ALU:** If an instruction in `EX` requires a register being written by the instruction in `MEM` or `WB`, the value is forwarded immediately.
    
- **No Stalls:** Arithmetic sequences (e.g., `ADD` followed by `SUB`) execute at 1 instruction per cycle without stalls.
    

### 7.2 Load-Use Hazards

The only unavoidable data stall occurs during a Load-Use hazard.

- If `LDR R1, [Addr]` is immediately followed by `ADD R2, R1`, the pipeline **must stall for 1 cycle** in the ID stage to wait for the memory data.
    

### 7.3 Multi-Cycle Instructions (MUL/DIV)

- `MUL` and `DIV` operations take multiple cycles in the EX stage.
    
- The Hazard Unit detects these opcodes and freezes the `IF` and `ID` stages.
    
- The pipeline unfreezes only when the ALU asserts the `Done` signal.
    

### 7.4 LDI (Load Immediate) Construction

`LDI` is unconditional and does not affect flags. It is used to construct 16-bit constants over multiple cycles.

**Example: Loading `0xABCD` into R1**

1. `LDI R1, 0xA, 12` $\rightarrow$ `R1 = R1 + (0xA000)`
    
2. `LDI R1, 0xB, 8` $\rightarrow$ `R1 = R1 + (0x0B00)`
    
3. `LDI R1, 0xC, 4` $\rightarrow$ `R1 = R1 + (0x00C0)`
    
4. `LDI R1, 0xD, 0` $\rightarrow$ `R1 = R1 + (0x000D)`
