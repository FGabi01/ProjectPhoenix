#!/usr/bin/env python3

"""
Project Phoenix 16-Bit ISA Assembler (V2) - Two-Pass

This script translates Project Phoenix assembly language, including labels
and data directives, into its 16-bit hexadecimal machine code representation.

It assembles in two passes:
1.  **Pass 1:** Builds a 'symbol table' by finding all labels (e.g., 'my_label:')
    and recording their memory addresses.
2.  **Pass 2:** Generates the machine code, using the symbol table to
    substitute label names with their actual addresses.

New Features:
-   Labels:           `my_label:`
-   Sections:         `.text`, `.data`
-   Data Directives:  `.word 0x1234, 10`, `.string "Hello"`
-   Pseudo-Instruction: `LOAD_ADDR Rd, my_label`

Usage:
    python phoenix_assembler_v2.py <input_file.asm> <output_file.hex>

Example:
    ; input_file.asm
    .text
    ; Load the address of 'my_message' into R1
    LOAD_ADDR R1, my_message

    ; Load the first word of the string ('He') into R2
    LDR R2, [R1]
    
    ; Halt
    HLT

    .data
my_message:
    .string "Hello" ; Will be packed, null-terminated, and padded
my_data:
    .word 0xABCD, 10

Output (output_file.hex):
    0x1E10  ; CPY R1, R0 (to clear R1)
    0xF10C  ; LDI R1, 0x0, 0xC
    0xF108  ; LDI R1, 0x0, 0x8
    0xF104  ; LDI R1, 0x0, 0x4
    0xF160  ; LDI R1, 0x6, 0x0  (R1 now holds 0x0006)
    0x2E12  ; LDR R2, [R1]
    0x0000  ; HLT
    0x4865  ; 'He'
    0x6C6C  ; 'll'
    0x6F00  ; 'o' + '\0' padding
    0xABCD  ; from .word
    0x000A  ; from .word
"""

import sys
import re

# --- ISA Definition Data ---

REGISTERS = {
    'R0': 0, 'R1': 1, 'R2': 2, 'R3': 3,
    'R4': 4, 'R5': 5, 'R6': 6, 'R7': 7,
    'R8': 8, 'R9': 9, 'R10': 10, 'R11': 11,
    'R12': 12, 'R13': 13, 'R14': 14, 'R15': 15,
    'SP': 13, 'LR': 14, 'PC': 15
}

OPCODES = {
    'HLT': (0b0000, 'C'), 'CPY': (0b0001, 'R'), 'LDR': (0b0010, 'R'),
    'STR': (0b0011, 'R'), 'ADD': (0b0100, 'R'), 'SUB': (0b0101, 'R'),
    'MUL': (0b0110, 'R'), 'DIV': (0b0111, 'R'), 'AND': (0b1000, 'R'),
    'OR':  (0b1001, 'R'), 'XOR': (0b1010, 'R'), 'INV': (0b1011, 'R'),
    'SHR': (0b1100, 'I'), 'SHL': (0b1101, 'I'), 'B':   (0b1110, 'B'),
    'LDI': (0b1111, 'L'),
}

CONDITIONS = {
    'EQ': 0b0000, 'NE': 0b0001, 'GE': 0b0010, 'GT': 0b0011,
    'LE': 0b0100, 'LT': 0b0101, 'AL': 0b1110, 'NV': 0b1111
}

# --- Helper Functions ---

def parse_register(reg_str, allow_r15=False):
    reg = reg_str.strip().upper()
    if reg not in REGISTERS:
        raise ValueError(f"Invalid register '{reg_str}'.")
    val = REGISTERS[reg]
    if val == 15 and not allow_r15:
        raise ValueError(
            f"Invalid use of R15/PC. Only B (Branch) can use R15."
        )
    return val

def parse_immediate(imm_str, bits=4, allow_labels=False, symbol_table=None):
    imm_str = imm_str.strip()
    
    # Check if it's a label
    if allow_labels and imm_str.upper() in (name.upper() for name in symbol_table):
        return symbol_table[imm_str]
        
    try:
        if imm_str.lower().startswith('0x'):
            val = int(imm_str, 16)
        else:
            val = int(imm_str, 10)
    except ValueError:
        raise ValueError(f"Invalid immediate value '{imm_str}'.")
    
    max_val = (1 << bits) - 1
    min_val = 0
    
    if bits == 16: # For .word
        max_val = (1 << 16) - 1
        min_val = -(1 << 15)
        if val < min_val or val > max_val:
             raise ValueError(
                f"Value '{imm_str}' ({val}) out of 16-bit range."
            )
        if val < 0: # Handle 16-bit two's complement
            val = val & 0xFFFF
        return val
    else: # For 4-bit immediate
        if not (0 <= val <= max_val):
            raise ValueError(
                f"Immediate value '{imm_str}' ({val}) is out of range. "
                f"Must be a {bits}-bit unsigned value (0 to {max_val})."
            )
        return val

def parse_line(line):
    """
    Parses a line into its components: label, mnemonic, and operands.
    Returns: (label, mnemonic, operands)
    e.g., "my_label: ADD R1, R2 ; comment"
    -> ("my_label", "ADD", "R1, R2")
    """
    label, mnemonic, operands = None, None, None
    
    # Strip comments
    if ';' in line:
        line = line[:line.find(';')]
    line = line.strip()
    
    if not line:
        return None, None, None # Empty line

    # Check for label
    if ':' in line:
        parts = line.split(':', 1)
        label = parts[0].strip()
        if not re.match(r'^[a-zA-Z_][a-zA-Z0-9_]*$', label):
            raise ValueError(f"Invalid label name: '{label}'")
        line = parts[1].strip()

    if not line:
        return label, None, None # Line with only a label
        
    # Get mnemonic and operands
    parts = line.split(maxsplit=1)
    mnemonic = parts[0]
    if len(parts) > 1:
        operands = parts[1].strip()
        
    return label, mnemonic, operands


def parse_mnemonic_cond(mnemonic_str):
    """
    Splits a mnemonic (e.g., 'ADDNE') into its base ('ADD') and condition ('NE').
    """
    mnemonic_str = mnemonic_str.upper()
    
    # Handle unconditional instructions
    if mnemonic_str == 'HLT' or mnemonic_str == 'LDI':
        return (mnemonic_str, None, OPCODES[mnemonic_str][1])
    
    # Handle pseudo-instructions
    if mnemonic_str == 'LOAD_ADDR':
        return ('LOAD_ADDR', None, 'PSEUDO')

    cond_str = 'AL'  # Default
    base_op_str = mnemonic_str
    
    if len(mnemonic_str) > 2:
        if ("B." in mnemonic_str):
            base_op_str = mnemonic_str.split('.')[0]
            cond_str = mnemonic_str.split('.')[1]
        else:
            suffix = mnemonic_str[-2:]
            if suffix in CONDITIONS:
                cond_str = suffix
                base_op_str = mnemonic_str[:-2]

    if base_op_str not in OPCODES:
        raise ValueError(f"Unknown instruction base '{base_op_str}'")
        
    op_type = OPCODES[base_op_str][1]
    return (base_op_str, cond_str, op_type)

# --- Instruction Format Builders (Pass 2) ---

def build_r_type(opcode, cond, operands_str, base_op):
    opcode_val = OPCODES[base_op][0]
    cond_val = CONDITIONS[cond]
    operands_str = operands_str.replace('[', ' ').replace(']', ' ')
    ops = [o.strip() for o in operands_str.split(',') if o.strip()]
    rd, rs = 0, 0
    try:
        if base_op == 'LDR':
            if len(ops) != 2: raise ValueError("LDR expects 'Rd, [Rs]'")
            rd, rs = parse_register(ops[0]), parse_register(ops[1])
        elif base_op == 'STR':
            if len(ops) != 2: raise ValueError("STR expects 'Rs, [Rd]'")
            rs, rd = parse_register(ops[0]), parse_register(ops[1])
        elif base_op == 'INV':
            if len(ops) != 1: raise ValueError("INV expects 'Rd'")
            rd, rs = parse_register(ops[0]), 0
        else:
            if len(ops) != 2: raise ValueError(f"{base_op} expects 'Rd, Rs'")
            rd, rs = parse_register(ops[0]), parse_register(ops[1])
    except ValueError as e:
        raise ValueError(f"Operand error for {base_op}: {e}")
    return [(opcode_val << 12) | (cond_val << 8) | (rd << 4) | rs]

def build_i_type(opcode, cond, operands_str, base_op):
    opcode_val = OPCODES[base_op][0]
    cond_val = CONDITIONS[cond]
    ops = [o.strip() for o in operands_str.split(',') if o.strip()]
    if len(ops) != 2:
        raise ValueError(f"{base_op} expects 'Rd, Imm'")
    try:
        rd = parse_register(ops[0])
        imm = parse_immediate(ops[1], bits=4)
    except ValueError as e:
        raise ValueError(f"Operand error for {base_op}: {e}")
    return [(opcode_val << 12) | (cond_val << 8) | (rd << 4) | imm]

def build_b_type(opcode, cond, operands_str, base_op):
    opcode_val = OPCODES[base_op][0]
    cond_val = CONDITIONS[cond]
    rs_str = operands_str.strip()
    if not rs_str:
        raise ValueError("B (Branch) expects one register operand 'Rs'")
    try:
        rs = parse_register(rs_str, allow_r15=True)
    except ValueError as e:
        raise ValueError(f"Operand error for {base_op}: {e}")
    return [(opcode_val << 12) | (cond_val << 8) | (rs << 4) | 0]

def build_l_type(opcode, operands_str, base_op):
    opcode_val = OPCODES[base_op][0]
    ops = [o.strip() for o in operands_str.split(',') if o.strip()]
    if len(ops) != 3:
        raise ValueError(f"{base_op} expects 'Rd, Imm, SHL'")
    try:
        rd = parse_register(ops[0])
        imm = parse_immediate(ops[1], bits=4)
        shl = parse_immediate(ops[2], bits=4)
    except ValueError as e:
        raise ValueError(f"Operand error for {base_op}: {e}")
    return [(opcode_val << 12) | (rd << 8) | (imm << 4) | shl]

def build_c_type(opcode, operands_str, base_op):
    if operands_str:
        raise ValueError("HLT instruction takes no operands")
    return [0x0000]

def build_pseudo_load_addr(operands_str, symbol_table):
    """
    Expands `LOAD_ADDR Rd, label` into 5 instructions:
    1. CPY Rd, R0         ; Clear Rd
    2. LDI Rd, Imm, 0xC   ; Load bits 15-12
    3. LDI Rd, Imm, 0x8   ; Load bits 11-8
    4. LDI Rd, Imm, 0x4   ; Load bits 7-4
    5. LDI Rd, Imm, 0x0   ; Load bits 3-0
    """
    ops = [o.strip() for o in operands_str.split(',') if o.strip()]
    if len(ops) != 2:
        raise ValueError("LOAD_ADDR expects 'Rd, label'")
    
    rd = parse_register(ops[0])
    label = ops[1]
    
    if label.upper() not in (name.upper() for name in symbol_table):
        raise ValueError(f"Undefined label: '{label}'")
    
    addr = symbol_table[label]
    
    # 1. CPY Rd, R0 (Opcode 0001, Cond 1110, Rd, Rs=R0)
    inst1 = (OPCODES['CPY'][0] << 12) | (CONDITIONS['AL'] << 8) | (rd << 4) | 0
    
    # 2-5. LDI instructions (Opcode 1111)
    # L-Type: | Opcode | Rd | Imm | SHL |
    opcode_ldi = OPCODES['LDI'][0] << 12
    rd_field = rd << 8
    
    imm_a = (addr >> 12) & 0xF
    imm_b = (addr >> 8) & 0xF
    imm_c = (addr >> 4) & 0xF
    imm_d = (addr >> 0) & 0xF
    
    inst2 = opcode_ldi | rd_field | (imm_a << 4) | 0xC
    inst3 = opcode_ldi | rd_field | (imm_b << 4) | 0x8
    inst4 = opcode_ldi | rd_field | (imm_c << 4) | 0x4
    inst5 = opcode_ldi | rd_field | (imm_d << 4) | 0x0
    
    return [inst1, inst2, inst3, inst4, inst5]

# --- Data Directive Builders (Pass 2) ---

def build_word_data(operands_str, symbol_table):
    """
    Parses `.word 0x12, 34, my_label`
    Returns a list of 16-bit integer values.
    """
    ops = [o.strip() for o in operands_str.split(',') if o.strip()]
    if not ops:
        raise ValueError(".word directive requires at least one value")
    
    words = []
    for op in ops:
        val = parse_immediate(op, bits=16, allow_labels=True, symbol_table=symbol_table)
        words.append(val)
    return words

def build_string_data(operands_str):
    """
    Parses `.string "Hello"`
    Returns a list of 16-bit packed integer values.
    """
    match = re.match(r'^"([^"]*)"$', operands_str)
    if not match:
        raise ValueError('.string directive expects a double-quoted string')
    
    s = match.group(1)
    
    # Get bytes for string + null terminator
    b = list(s.encode('ascii'))
    b.append(0) # Null terminator
    
    # Pad with a second null if length is odd
    if len(b) % 2 != 0:
        b.append(0)
        
    words = []
    for i in range(0, len(b), 2):
        # Pack two 8-bit bytes into one 16-bit word (big-endian)
        word = (b[i] << 8) | b[i+1]
        words.append(word)
        
    return words
    
# --- Assembler Passes ---

def pass_one(lines):
    """
    First pass: builds the symbol table.
    Returns: (symbol_table, parsed_lines_info)
    """
    print("  Starting Pass 1: Building symbol table...")
    symbol_table = {}
    parsed_lines_info = [] # To store info for pass 2
    
    current_address = 0
    current_section = '.text' # Default section
    
    for line_number, line_text in enumerate(lines, 1):
        try:
            label, mnemonic, operands = parse_line(line_text)
            
            # Store label if it exists
            if label:
                if label.upper() in (name.upper() for name in symbol_table):
                    raise ValueError(f"Duplicate label definition: '{label}'")
                symbol_table[label] = current_address
                
            if not mnemonic:
                continue # Skip lines with only labels or comments
                
            # Handle directives
            if mnemonic.startswith('.'):
                if mnemonic == '.text':
                    current_section = '.text'
                elif mnemonic == '.data':
                    current_section = '.data'
                elif mnemonic == '.word':
                    if current_section != '.data':
                        raise ValueError(".word directive only allowed in .data section")
                    # Count words
                    num_words = len(operands.split(','))
                    current_address += num_words
                elif mnemonic == '.string':
                    if current_section != '.data':
                        raise ValueError(".string directive only allowed in .data section")
                    # Calculate packed words
                    match = re.match(r'^"([^"]*)"$', operands)
                    if not match:
                        raise ValueError('.string expects a double-quoted string')
                    str_len = len(match.group(1))
                    # +1 for null, +1 for padding if needed, /2 for words
                    num_words = (str_len + 1 + 1) // 2
                    current_address += num_words
                else:
                    raise ValueError(f"Unknown directive: '{mnemonic}'")
            
            # Handle instructions
            elif current_section == '.text':
                if mnemonic.upper() == 'LOAD_ADDR':
                    current_address += 5 # Expands to 5 instructions
                else:
                    current_address += 1 # All other instructions are 1 word
            
            elif current_section == '.data':
                raise ValueError(
                    f"Instruction '{mnemonic}' found in .data section. "
                    "Use .word or .string."
                )

            # Save info for pass 2
            parsed_lines_info.append({
                'line_num': line_number,
                'line_text': line_text,
                'label': label,
                'mnemonic': mnemonic,
                'operands': operands,
                'section': current_section
            })

        except ValueError as e:
            print(f"\n--- ASSEMBLY ERROR (Pass 1, Line {line_number}) ---", file=sys.stderr)
            print(f"  Line: \"{line_text.strip()}\"", file=sys.stderr)
            print(f"  Error: {e}", file=sys.stderr)
            return None, None # Indicate failure

    print(f"  Pass 1 Complete. Found {len(symbol_table)} symbols.")
    return symbol_table, parsed_lines_info


def pass_two(symbol_table, parsed_lines_info):
    """
    Second pass: generates machine code.
    Returns: list of hex code strings
    """
    print("  Starting Pass 2: Generating machine code...")
    assembled_code = []

    for line_info in parsed_lines_info:
        mnemonic = line_info['mnemonic']
        operands = line_info['operands']
        section = line_info['section']
        
        if not mnemonic:
            continue # Skip label-only lines

        try:
            generated_words = [] # Can be one or more words
            
            if section == '.text' and not mnemonic.startswith('.'):
                # --- Handle Instructions ---
                base_op, cond_str, op_type = parse_mnemonic_cond(mnemonic)
                
                if op_type == 'R':
                    generated_words = build_r_type(
                        base_op, cond_str, operands, base_op
                    )
                elif op_type == 'I':
                    generated_words = build_i_type(
                        base_op, cond_str, operands, base_op
                    )
                elif op_type == 'B':
                    generated_words = build_b_type(
                        base_op, cond_str, operands, base_op
                    )
                elif op_type == 'L':
                    generated_words = build_l_type(
                        base_op, operands, base_op
                    )
                elif op_type == 'C':
                    generated_words = build_c_type(
                        base_op, operands, base_op
                    )
                elif op_type == 'PSEUDO':
                    if base_op == 'LOAD_ADDR':
                        generated_words = build_pseudo_load_addr(
                            operands, symbol_table
                        )
                
            elif section == '.data' and mnemonic.startswith('.'):
                # --- Handle Data Directives ---
                if mnemonic == '.word':
                    generated_words = build_word_data(operands, symbol_table)
                elif mnemonic == '.string':
                    generated_words = build_string_data(operands)
            
            # Convert integer words to hex strings
            for word in generated_words:
                assembled_code.append(f"0x{word:04X}")

        except ValueError as e:
            print(f"\n--- ASSEMBLY ERROR (Pass 2, Line {line_info['line_num']}) ---", file=sys.stderr)
            print(f"  Line: \"{line_info['line_text'].strip()}\"", file=sys.stderr)
            print(f"  Error: {e}", file=sys.stderr)
            return None # Indicate failure
            
    print("  Pass 2 Complete.")
    return assembled_code

# --- Main Assembler Function ---

def assemble(input_file, output_file):
    print(f"Assembling '{input_file}' -> '{output_file}'...")
    
    with open(input_file, 'r') as f_in:
        lines = f_in.readlines()

    # --- Pass 1 ---
    symbol_table, parsed_lines_info = pass_one(lines)
    if symbol_table is None:
        return False # Pass 1 failed
        
    # --- Pass 2 ---
    assembled_lines = pass_two(symbol_table, parsed_lines_info)
    if assembled_lines is None:
        return False # Pass 2 failed

    # Write all assembled lines to the output file
    with open(output_file, 'wb') as f_out:
        for hex_code in assembled_lines:
            # Convert hex string (e.g., "0xABCD") to an integer
            value = int(hex_code, 16)
            
            # Convert the 16-bit integer into 2 raw bytes.
            # We use big-endian, so 0xABCD becomes the byte sequence b'\xAB\xCD'.
            binary_data = value.to_bytes(2, byteorder='big')
            
            # Write the raw bytes to the file
            f_out.write(binary_data)
            
    print(f"\nAssembly successful. {len(assembled_lines)} words written.")
    return True  # Indicate success

# --- Script Execution ---

def main():
    if len(sys.argv) != 3:
        print("Usage: python3 phoenix_asm.py <input_file.asm> <output_file.hex>")
        print("See script comments for full documentation and an example.")
        sys.exit(1)
        
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    
    if not assemble(input_file, output_file):
        sys.exit(1)  # Exit with an error code if assembly failed

if __name__ == "__main__":
    main()
