`default_nettype none
`timescale 1ns / 1ps

module tt_um_Suma_Resta #(
    // Cada fase dura 2**SCAN_COUNTER_BITS ciclos. El valor mínimo es cero.
    parameter integer SCAN_COUNTER_BITS = 16
) (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    wire [3:0] a = ui_in[3:0];
    wire [3:0] b = ui_in[7:4];
    wire subtract = uio_in[0];
    wire carry_in = uio_in[1];

    // En resta, al invertir B en 4 bits e invertir Cin se obtiene
    // A + (15 - B) + (1 - Cin), es decir, el resultado desplazado en +16.
    wire [3:0] operand_b = b ^ {4{subtract}};
    wire [4:0] partial = {1'b0, a} + {1'b0, operand_b} + {4'b0000, (carry_in ^ subtract)};
    wire negative = subtract & ~partial[4];

    // Quita el desplazamiento de 16 módulo 32 al restar.
    wire [4:0] result_low = {partial[4] ^ subtract, partial[3:0]};
    wire [4:0] magnitude = negative ? -result_low : result_low;

    // Como 10 es par, magnitude[0] también es el bit 0 de las unidades.
    // La tabla da el cociente (decenas) y el resto de magnitude[4:1] entre 5.
    reg [1:0] tens;
    reg [2:0] half_units;
    always @* begin
        case (magnitude[4:1])
            4'd0:    {tens, half_units} = {2'd0, 3'd0};
            4'd1:    {tens, half_units} = {2'd0, 3'd1};
            4'd2:    {tens, half_units} = {2'd0, 3'd2};
            4'd3:    {tens, half_units} = {2'd0, 3'd3};
            4'd4:    {tens, half_units} = {2'd0, 3'd4};
            4'd5:    {tens, half_units} = {2'd1, 3'd0};
            4'd6:    {tens, half_units} = {2'd1, 3'd1};
            4'd7:    {tens, half_units} = {2'd1, 3'd2};
            4'd8:    {tens, half_units} = {2'd1, 3'd3};
            4'd9:    {tens, half_units} = {2'd1, 3'd4};
            4'd10:   {tens, half_units} = {2'd2, 3'd0};
            4'd11:   {tens, half_units} = {2'd2, 3'd1};
            4'd12:   {tens, half_units} = {2'd2, 3'd2};
            4'd13:   {tens, half_units} = {2'd2, 3'd3};
            4'd14:   {tens, half_units} = {2'd2, 3'd4};
            4'd15:   {tens, half_units} = {2'd3, 3'd0};
            default: {tens, half_units} = 5'bxxxxx;
        endcase
    end
    wire [3:0] units = {half_units, magnitude[0]};

    // El reset asíncrono activo en bajo selecciona las unidades.
    reg [SCAN_COUNTER_BITS+1:0] scan_counter;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            scan_counter <= 0;
        else
            scan_counter <= scan_counter + 1'b1;
    end

    localparam [3:0] GLYPH_MINUS = 4'd10;
    localparam [3:0] GLYPH_BLANK = 4'd15;

    reg [3:0] an;
    reg [3:0] glyph;
    always @* begin
        case (scan_counter[SCAN_COUNTER_BITS+1:SCAN_COUNTER_BITS])
            2'd0: begin
                an = 4'b1110;
                glyph = units;
            end
            2'd1: begin
                an = 4'b1101;
                glyph = {2'b00, tens};
            end
            2'd2: begin
                an = 4'b1011;
                glyph = negative ? GLYPH_MINUS : GLYPH_BLANK;
            end
            default: begin
                an = 4'b1111;
                glyph = GLYPH_BLANK;
            end
        endcase
    end

    // Segmentos activos en bajo, en orden {g,f,e,d,c,b,a}.
    reg [6:0] seg;
    always @* begin
        case (glyph)
            4'd0:        seg = 7'b1000000;
            4'd1:        seg = 7'b1111001;
            4'd2:        seg = 7'b0100100;
            4'd3:        seg = 7'b0110000;
            4'd4:        seg = 7'b0011001;
            4'd5:        seg = 7'b0010010;
            4'd6:        seg = 7'b0000010;
            4'd7:        seg = 7'b1111000;
            4'd8:        seg = 7'b0000000;
            4'd9:        seg = 7'b0010000;
            GLYPH_MINUS: seg = 7'b0111111;
            default:     seg = 7'b1111111;
        endcase
    end

    assign uo_out = {1'b0, seg};
    assign uio_out = {an, 4'b0000};
    assign uio_oe = 8'b1111_0000;

    wire _unused = &{ena, uio_in[7:2], 1'b0};
endmodule

`default_nettype wire
