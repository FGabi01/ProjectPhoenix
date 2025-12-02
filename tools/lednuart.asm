main:
    XOR R2, R2
    XOR R3, R3
    LDI R3, 0x1, 0

loop:
    XOR R1, R1
    LDI R1, 0xF, 12
    LDI R1, 0xF, 8

    CPY R4, R2
    CPY R2, R3
    SUB R2, R4
    STR R2, [R1]
    
    LDI R1, 0x1, 4
    XOR R8, R8
    LDI R8, 0x4, 4
    LDI R8, 0x1, 0
    STR R8, [R1]

    LDI R6, 0x4, 0x4
    LDI R6, 0xF, 0x0

sleep0:
    LDI R7, 0xF, 0xc
    LDI R7, 0xF, 0x8
    LDI R7, 0xF, 0x4
    LDI R7, 0xF, 0x0
sleep1:
    SUB R7, R3
    BNE .sleep1
    SUB R6, R3
    BNE .sleep0
    BAL .loop
